# Hướng C cho quái thú Card War

Mục tiêu là nhận ra biểu cảm và dáng nhân vật ngay ở kích thước quân cờ. Khi phóng to, bề mặt có độ cong, bóng tím nhẹ và một dải sáng hẹp trên mép đón sáng. Các quyết định sau dựa trên 21 ảnh tham khảo do người dùng cung cấp. Đây là cách diễn giải cho Card War.

![Thiên Mã Kẹo ở ba mức sáng trong Godot](pegasus-lighting.png)

## Dấu hiệu cần giữ

| Nhóm ảnh | Chi tiết quan sát được | Cách áp dụng |
|---|---|---|
| 1–3 | Lông trắng vẫn đọc được ở vùng sáng. Vật cứng có mảng phản chiếu rõ. | Giữ tông trắng kem, hạ độ bóng da và chỉ tăng độ bóng tại men kẹo, mắt hoặc phụ kiện. |
| 4–5 | Các lọn bờm gộp thành khối lớn. Ánh sáng ban ngày và ánh tím cho hai cảm giác khác nhau. | Ưu tiên đường cong lớn, tách lớp bằng màu, thêm dải sáng mảnh ở mép trên. Giữ hình mắt khi đổi ánh sáng. |
| 6–9 | Bụng, lưng và khoang miệng phân biệt rõ qua nhiều góc nhìn. | Dùng mảng màu chính liên tục qua các đoạn thân. Kiểm tra mặt trong miệng và hàm từ dưới lên khi há miệng. |
| 10–13 | Các điểm sáng trên nền tối vẫn rõ khi nền cảnh đổi màu. | Kiểm tra tương phản mắt và miệng. Dùng một điểm sáng có chủ ý. Tránh quầng sáng tràn vào viền. |
| 14–18 | Hình mắt, mí và khóe miệng truyền đạt biểu cảm khi thu nhỏ. | Kiểm tra trạng thái nghỉ, chớp mắt, vui và trúng đòn ở cỡ quân cờ nếu có các biểu cảm này. |
| 19–21 | Mai cứng bắt nắng mạnh, chân bo tròn và vùng bụng dịu hơn. | Điều chỉnh độ bóng theo bề mặt, kiểm tra góc chéo để đọc được chân và nếp gấp. |

## Chọn vật liệu

- Tách hai vùng sáng và tối lớn. Làm mềm ranh giới trên mặt cong. Giữ bóng lạnh dưới cằm và giữa các lớp, tránh bôi màu tối lên vùng mắt di động.
- Lấy màu viền từ màu cục bộ. Viền mảnh ở phía đón sáng, rõ hơn ở chân và mặt khuất. Quan sát viền trên nền sáng lẫn nền tối và lúc thu nhỏ.
- Bắt đầu với chất liệu lì cho da và lông. Giữ phản sáng gọn cho mũi, men và các chi tiết bóng. Với lưới một bề mặt, muốn chỉnh độ bóng riêng từng vùng thì thêm mặt nạ vật liệu hoặc tách bề mặt có chọn lọc.
- Ưu tiên khối và màu đặc trưng của nhân vật do người dùng cung cấp. Trên Thiên Mã Kẹo, giữ nguyên cặp mắt xanh và vàng, sừng kẹo, cổ xoắn, thân bánh, cánh bánh quế, chân ngắn và đuôi cầu vồng. Giữ sự ngộ nghĩnh của đôi mắt lệch hướng.

## Thiết lập thử trong Godot

Hai shader trong `assets/` dùng nguồn sáng cố định theo máy ảnh. Ba bảng màu ở hàm `set_light` của công cụ xem mô hình là mô phỏng tĩnh do người dựng chọn. Khi đổi môi trường thật, truyền các tham số tương ứng từ cảnh nếu cần.

| Tham số | Điểm xuất phát | Tác dụng |
|---|---|---|
| `transition` | 0,155 | Làm dịu đường chuyển sáng tối |
| `shadow_tint` | (0,763 · 0,742 · 0,872) | Giữ sắc tím nhẹ ở mặt khuất |
| `rim_strength` | 0,74 | Giới hạn ánh viền ở phía đón sáng |
| `sheen` | 0,085 | Độ phản sáng dịu của bề mặt |
| `outline_width` | Khoảng 0,2% kích thước lớn nhất khi tỉ lệ lưới bằng 1 | Độ nở lớp viền trong hệ tọa độ cục bộ |
| `min_pixels` | 0,8 | Mục tiêu độ dày khi nhìn từ xa, giới hạn nở tối đa 2,1 lần |

Đây là thông số khởi điểm cho bản thử. Độ nét của mắt, nếp bờm và tỉ lệ đầu phụ thuộc vào hình học và cách vẽ họa tiết. Kiểm tra lại sau mỗi thay đổi ở hai cỡ hiển thị.
