# Đấu nối Arty A7-35T với màn hình VGA

Phương án dùng **Digilent Pmod VGA**, hai cáp nối Pmod **2×6, đủ 12 dây, nối thẳng từng chân**, một cáp VGA và màn hình có ngõ vào VGA. Arty A7 không có sẵn đầu VGA. Pmod VGA nhận RGB444 và HS/VS từ FPGA rồi tạo tín hiệu màu analog bằng DAC điện trở. Không nối trực tiếp chân RGB 3,3 V của FPGA vào đầu VGA của màn hình. [Tài liệu Pmod VGA của Digilent](https://digilent.com/reference/_media/reference/pmod/pmodvga/pmodvga_rm.pdf)

## Cách cắm

1. Tắt nguồn kit trước khi cắm.
2. Nối **JB trên Arty → J1 trên Pmod VGA**, chân 1 đến chân 1, …, chân 12 đến chân 12.
3. Nối **JC trên Arty → J2 trên Pmod VGA** theo cùng cách.
4. Kiểm tra dấu chân 1 trên cả hai bo và hai đầu cáp. Không suy đoán hướng cáp chỉ theo màu dây.
5. Nối cáp VGA từ Pmod đến màn hình, chọn ngõ vào VGA, rồi cấp nguồn và nạp chương trình.

Cả hai đầu Pmod đều dùng chân **5 và 11 là GND**, **6 và 12 là 3,3 V**. Không cấp 5 V vào Pmod. Cáp phải giữ đúng thứ tự chân, không dùng cáp đảo hai hàng. Dùng dây ngắn để giảm nhiễu hình ảnh. Các số 1…12 dưới đây là **số chân vật lý của đầu Pmod**, không phải chỉ số mảng Verilog. [Sơ đồ Pmod VGA Rev. C](https://digilent.com/reference/_media/reference/pmod/pmodvga/pmodvga_sch.pdf)

## Bảng chân đã dùng trong XDC

| Arty | Chân FPGA | Pmod VGA | Tín hiệu Verilog |
|---|---|---|---|
| JB1 | E15 | J1.1 / R0 | `vga_r[0]` |
| JB2 | E16 | J1.2 / R1 | `vga_r[1]` |
| JB3 | D15 | J1.3 / R2 | `vga_r[2]` |
| JB4 | C15 | J1.4 / R3 | `vga_r[3]` |
| JB7 | J17 | J1.7 / B0 | `vga_b[0]` |
| JB8 | J18 | J1.8 / B1 | `vga_b[1]` |
| JB9 | K15 | J1.9 / B2 | `vga_b[2]` |
| JB10 | J15 | J1.10 / B3 | `vga_b[3]` |
| JC1 | U12 | J2.1 / G0 | `vga_g[0]` |
| JC2 | V12 | J2.2 / G1 | `vga_g[1]` |
| JC3 | V10 | J2.3 / G2 | `vga_g[2]` |
| JC4 | V11 | J2.4 / G3 | `vga_g[3]` |
| JC7 | U14 | J2.7 / HS | `vga_hs` |
| JC8 | V14 | J2.8 / VS | `vga_vs` |
| JC9 | T13 | J2.9 / NC | Không dùng |
| JC10 | U13 | J2.10 / NC | Không dùng |

Bit `[0]` là bit màu thấp nhất, `[3]` cao nhất. Bảng trên được đối chiếu với [Master XDC Arty A7-35 của Digilent](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc) và [bảng J1/J2 trong manual Pmod VGA](https://digilent.com/reference/_media/reference/pmod/pmodvga/pmodvga_rm.pdf). Master XDC ghi áp dụng cho bo Rev. D/E; nếu bo của bạn mang revision khác, đối chiếu sơ đồ bo đó trước khi nạp.

## Điều khiển trên kit

| Phần tử | Chân FPGA | Chức năng |
|---|---|---|
| BTN0 | D9 | Trái |
| BTN1 | C9 | Phải |
| BTN2 | B9 | Lên |
| BTN3 | B8 | Xuống |
| SW0 | A8 | Gạt lên 1 để reset; gạt về 0 để chơi ván mới |
| Clock 100 MHz | E3 | Nguồn clock đầu vào |

Các chân này cũng lấy từ Master XDC ở trên. Chọn nút theo tên in trên kit.

## Khi không có hình

- Kiểm tra màn hình đã chọn VGA và SW0 đã trở về 0.
- Kiểm tra đúng **J1→JB, J2→JC**, đủ hai cáp, đúng chân 1 và có GND/3,3 V.
- Nếu màn hình báo có tín hiệu nhưng màu sai: kiểm tra thứ tự RGB và hai hàng chân Pmod.
- Nếu màn hình chỉ có HDMI/DisplayPort: cần bộ chuyển **VGA vào → HDMI/DisplayPort ra có nguồn**, đúng chiều; nên dùng màn hình VGA trực tiếp cho lần thử đầu.
- Kiểm tra Vivado đã chọn đúng `xc7a35ticsg324-1L`, không chọn Arty A7-100T.

Thiết kế xuất 640×480, pixel clock 25,2 MHz, tổng 800×525, tương ứng 60 Hz. XDC chỉ định chuẩn I/O LVCMOS33. VGA không đưa clock lấy mẫu trở lại FPGA nên XDC không gán một thông số `set_output_delay` tùy ý cho màn hình; cần kiểm tra timing nội bộ sau triển khai và kiểm tra tín hiệu thật trên kit.
