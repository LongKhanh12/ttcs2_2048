# Kết quả kiểm chứng

Ngày hoàn tất: **13/11/2026**. Thiết bị đích: **xc7a35ticsg324-1L**, Arty A7-35T.

## Mô phỏng chức năng

**Cả năm bộ kiểm thử đều PASS bằng Vivado Simulator 2026.1 và Icarus Verilog 13.0.** Đã chạy chính các script đi kèm: `scripts/simulate.tcl` và `scripts/simulate.ps1`.

| Bộ kiểm thử | Kết quả và phạm vi |
|---|---|
| `tb_move_2048` | PASS — 20.736 tổ hợp hàng bốn ô, từ ô trống tới 2048; kiểm tra kết quả gộp và điểm bằng mô hình tham chiếu độc lập |
| `tb_game_2048` | PASS — 4.010 kiểm tra khởi tạo, ca biên và nước đi; gồm 1.000 bàn ngẫu nhiên thử đủ bốn hướng, lượt không đổi, sinh đúng một ô, thắng/thua và dừng nhận lượt sau khi kết thúc |
| `tb_vga_timing` | PASS — quét đủ 420.000 pixel/khung; 307.200 pixel hiển thị; kiểm tra HS, VS, khoảng trống và quay về đầu khung |
| `tb_renderer_2048` | PASS — màu ô, nét số, vùng trống, trạng thái, 1.000 giá trị điểm so với phép chia thập phân độc lập và số điểm sáng của các số 2–32768 |
| `tb_top` | PASS — khởi động, loại xung nút ngắn, giữ nút chỉ có một lượt, nhả/nhấn lại, chụp bàn trong khoảng trống dọc, RGB/HS/VS cùng độ trễ và chơi lại bằng SW0 |

Ảnh [preview.png](preview.png) được dựng bằng cách quét từng pixel từ chính bộ hiển thị RTL trong mô phỏng. Đây là bàn minh họa có ô 2048; không phải ảnh chụp kit thật.

Icarus có thông báo `@* is sensitive to all 4 words in array cells`; đó là thông báo về danh sách nhạy đầy đủ của mạch tổ hợp, không phải một ca kiểm thử thất bại.

## Tổng hợp, triển khai và file nạp

Đã dùng **Vivado 2026.1** tại `E:/Vivado/2026.1/Vivado` để chạy `scripts/build.tcl`: tổng hợp, đặt/nối mạch, báo cáo và tạo bitstream thành công. Bản dựng cuối không có lỗi hoặc cảnh báo nghiêm trọng.

| Chỉ tiêu sau route | Giá trị |
|---|---:|
| Clock pixel | 25,2 MHz |
| WNS — dư thời gian setup nhỏ nhất | 4.965 ns |
| TNS — tổng vi phạm setup | 0.000 ns |
| WHS — dư thời gian hold nhỏ nhất | 0.106 ns |
| THS — tổng vi phạm hold | 0.000 ns |
| WPWS — dư độ rộng xung nhỏ nhất | 3.000 ns |
| Slice LUTs | 2002 / 20.800 |
| Flip-flops | 466 / 41.600 |
| Block RAM / DSP | 0 / 0 |
| MMCM / BUFG | 1 / 2 |
| DRC | 0 mục vi phạm |

Không có thanh ghi thiếu clock, endpoint nội bộ chưa ràng buộc hoặc vòng tổ hợp trong báo cáo timing. Đường nút nhấn/công tắc được loại khỏi kiểm tra quan hệ pha chỉ tới tầng đồng bộ thứ nhất; tầng thứ hai và phần xử lý tiếp theo vẫn được kiểm tra timing.

Các ngõ ra VGA analog và LED không có clock lấy mẫu bên ngoài, nên báo cáo còn liệt kê các ngõ ra không gán `set_output_delay`. Không tự đặt thông số thời gian của màn hình. `report_cdc` không thay thế kiểm tra nút bất đồng bộ: báo cáo này chỉ phân tích đường giữa hai clock đã được khai báo; thiết kế dùng hai tầng đồng bộ có thuộc tính `ASYNC_REG` cho các nút và SW0.

Tạo file bitstream bằng các bước trong README để nạp cho part nêu trên và sơ đồ **Pmod VGA J1→JB, J2→JC**.

Báo cáo đầy đủ: [timing](reports/timing_summary.rpt), [tài nguyên](reports/utilization.rpt), [DRC](reports/drc.rpt), [CDC](reports/cdc.rpt).

## Thực nghiệm phần cứng

Video người thực hiện cung cấp cho thấy game hiển thị trên màn hình, bàn cờ thay đổi khi nhấn nút và điểm tăng. Cần tiếp tục kiểm tra riêng reset SW0, thắng và thua trên kit. Xem đường dẫn video trong README.
