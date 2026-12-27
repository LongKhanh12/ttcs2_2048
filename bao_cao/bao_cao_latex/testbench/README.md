# Testbench dùng cho ảnh Vivado

Hai file `tb_report.v` và `tb_report_vga.v` tạo các trường hợp minh họa trong báo cáo. Trong Vivado, thêm các file RTL trong `rtl/` của repository vào Design Sources, thêm hai testbench này vào Simulation Sources, chọn top tương ứng `tb_report` hoặc `tb_report_vga`, rồi chạy Behavioral Simulation với `run all` và Zoom Fit.

Testbench dùng phép đặt trực tiếp dữ liệu bàn cờ hoặc bộ đếm VGA để đi nhanh tới tình huống cần quan sát. Đây là kích thích mô phỏng, không phải tín hiệu điều khiển thực tế. Bộ kiểm thử đầy đủ vẫn ở thư mục `sim/`.
