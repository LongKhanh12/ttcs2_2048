# Game 2048 VGA trên FPGA Arty A7-35T

![FPGA](https://img.shields.io/badge/FPGA-Artix--7-blue)
![Board](https://img.shields.io/badge/Board-Arty%20A7--35T-green)
![Language](https://img.shields.io/badge/Language-Verilog-orange)
![Display](https://img.shields.io/badge/Display-VGA%20640%C3%97480-purple)

Đồ án thiết kế game **2048** bằng Verilog, chạy trên kit Digilent Arty A7-35T và xuất hình qua Pmod VGA. Người chơi dùng các nút nhấn trên kit để di chuyển và gộp ô, hướng tới giá trị 2048.

**Sinh viên:** Nguyễn Long Khánh — **MSSV:** DT070226  
**Lớp:** L02  
**Giảng viên hướng dẫn:** Nguyễn Thanh Ngọc

## Video thực nghiệm

[Xem thư mục video thực nghiệm trên Google Drive](https://drive.google.com/drive/folders/1b9qq_TbRkavpPOBWcPFPFZh5iZwvshg1?usp=drive_link). Quyền xem phụ thuộc vào cài đặt chia sẻ của thư mục Drive.

## Chức năng

- Bàn cờ 4×4, gộp các ô cùng giá trị, cập nhật điểm và sinh ô mới sau lượt đi hợp lệ.
- Hiển thị bàn cờ, điểm và trạng thái thắng/thua trên VGA 640×480, 60 Hz.
- Dùng bốn nút nhấn để điều khiển; SW0 để bắt đầu ván mới.
- Xử lý hoàn toàn bằng phần cứng Verilog; không cần Vitis hay MicroBlaze.

![Giao diện dựng từ mô phỏng](docs/preview.png)

*Hình trên được dựng từ mô phỏng bộ hiển thị.*

## Kiến trúc

```mermaid
flowchart LR
    CLK[Xung nhịp 100 MHz] --> CLOCK[Tạo xung pixel 25,2 MHz]
    BTN[Nút nhấn và SW0] --> FILTER[Chống rung]
    CLOCK --> FILTER
    FILTER --> GAME[Điều khiển game 2048]
    GAME --> MOVE[Dồn và gộp ô]
    MOVE --> GAME
    CLOCK --> VGA[Tạo thời gian VGA]
    GAME --> RENDER[Vẽ bàn cờ và điểm]
    VGA --> RENDER
    RENDER --> PMOD[Pmod VGA và màn hình]
```

## Phần cứng và điều khiển

Kit Arty A7-35T, Digilent Pmod VGA, màn hình VGA và cáp kết nối. Nối **J1 Pmod VGA → JB**, **J2 Pmod VGA → JC**, đúng chiều chân 1; xem [hướng dẫn đấu dây](docs/wiring.md).

| Điều khiển | Chức năng |
|---|---|
| BTN0 / BTN1 | Trái / phải |
| BTN2 / BTN3 | Lên / xuống |
| SW0 | Gạt lên rồi xuống để bắt đầu ván mới |

## Cấu trúc repository

| Thư mục | Nội dung |
|---|---|
| `rtl/` | Các module Verilog thiết kế |
| `sim/` | Các testbench kiểm thử |
| `constraints/` | File XDC gán chân Arty A7-35T và Pmod VGA |
| `scripts/` | Tcl tạo project, build và chạy mô phỏng |
| `vivado_sources/` | Bộ mã gộp và hướng dẫn tạo project trong Vivado |
| `docs/` | Đấu nối, kết quả kiểm tra và báo cáo công cụ |
| `bao_cao/` | Báo cáo đầy đủ, mã LaTeX, hình và đề cương |

## Tạo project trong Vivado

Chọn FPGA **xc7a35ticsg324-1L**, top thiết kế `arty_2048_top` và top mô phỏng `tb_top`. Có thể tạo tự động bằng Tcl Console trong Vivado:

```tcl
source {C:/duong-dan/ttcs2_2048/scripts/create_project.tcl}
```

Thay đường dẫn bằng vị trí repository thực tế. Project được tạo trong `build/vivado/`; chạy Behavioral Simulation hoặc Synthesis → Implementation → Generate Bitstream. Để tự thêm file thủ công, xem `vivado_sources/HUONG_DAN.txt`. Không thêm đồng thời bộ code gộp và các file trong `rtl/` vì trùng module.

## Kết quả

- Các testbench cho khối gộp ô, điều khiển game, timing VGA, vẽ hình và top đã chạy trong mô phỏng; xem [kết quả kiểm tra](docs/validation.md).
- Báo cáo Vivado trong `docs/reports/`: WNS +4,965 ns, WHS +0,106 ns; 2.002 LUT và 466 flip-flop cho bản build đã lưu.
- Video thực nghiệm cho thấy màn hình hiển thị game và điểm thay đổi khi chơi. Các trường hợp reset, thắng và thua cần tiếp tục kiểm tra trên kit.

## Báo cáo

- [Báo cáo đầy đủ PDF](bao_cao/bao_cao_latex/main.pdf) và [nguồn LaTeX](bao_cao/bao_cao_latex/main.tex) (biên dịch bằng XeLaTeX).
- [Đề cương PDF](bao_cao/de_cuong/DT070226-Nguyen_Long_Khanh.pdf) và [nguồn LaTeX](bao_cao/de_cuong/main.tex)
- [Sơ đồ khối](bao_cao/hinh/01_so_do_khoi.png), [lưu đồ](bao_cao/hinh/02_luu_do_luot_di.png) và ảnh sóng Vivado trong `bao_cao/bao_cao_latex/hinh/`.
