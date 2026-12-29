---
name: card-war-creature-3d
description: Dựng hoặc sửa mô hình quái thú 3D cho Card War từ ảnh nhiều góc, bản xoay nhân vật hoặc mô tả kèm ảnh. Dùng khi cần dựng Blender, xuất GLB, làm rig, thử phong cách hoạt hình bóng mềm hoặc kiểm tra mô hình trên sân Godot. Phân biệt với nhập thông số lá bài hay thiết kế bản đồ.
---

# Dựng quái thú 3D cho Card War

Đọc ảnh trước khi chọn cách dựng. Tách ảnh định hình nhân vật khỏi ảnh chỉ dẫn màu, ánh sáng và chất liệu. Dùng [hướng dẫn tạo hình và ánh sáng](references/art-direction.md) khi người dùng chọn hướng C hoặc muốn giữ phong cách của Thiên Mã Kẹo. Yêu cầu cụ thể của từng lần dựng được ưu tiên.

## Từ ảnh đến khối

1. Nhận diện các góc trong một tờ tổng hợp hoặc nhiều ảnh. Xác định phía trái và phải theo nhân vật bằng dấu hiệu bất đối xứng. Ghi lại bộ phận bắt buộc, màu và thay đổi riêng, chẳng hạn rút ngắn cẳng chân nhưng giữ nguyên móng. Khi ảnh thiếu góc, suy ra phần khuất đơn giản từ những gì đã thấy. Chỉ hỏi thêm nếu lựa chọn ảnh hưởng đáng kể đến nhận diện hoặc rig.
2. Đặt mốc mặt sàn, đỉnh đầu, mắt, vai, hông và điểm nối phụ kiện. Quy đổi về cùng chiều cao thân trước khi so tỉ lệ. Dùng ảnh trước để đo bề ngang, ảnh nghiêng để đo chiều sâu, góc sau và trên để đặt điểm nối. Nếu các tư thế khác nhau, ưu tiên ảnh ít biến dạng phối cảnh cho từng phép đo.
3. Dựng khối chính bằng Blender trong tệp riêng. So đường bao trực giao ở cùng tỉ lệ trước khi thêm chi tiết. Dùng mặt cong liên tục cho má, cổ và bờm. Giữ độ dày thật cho các phần nhìn thấy ở góc nghiêng. Kiểm tra mặt sau, giao khối, nếp gấp khi cử động và bóng tiếp xúc.
4. Tạo hình mắt và miệng để đọc được ở cỡ quân cờ. Đặt điểm chớp sáng có chủ ý. Tách màu theo vật liệu hoặc dùng màu đỉnh. Giảm chi tiết rung khi thu nhỏ. Kiểm soát số tam giác và số bề mặt từ giai đoạn dựng.
5. Xuất nguồn chỉnh sửa được và GLB. Trong Godot, khi xoay bằng 0, mẫu Card War nhìn về +Z, trục đứng +Y, gốc ở giữa chân trên mặt sàn. Kiểm tra hướng sau khi xuất. Khi cần chuyển động, chọn xương theo giải phẫu, thử biến dạng ở các khớp và khóa bàn chân chịu lực. Đối chiếu các clip với máy khách hiện có.

## Đối chiếu và bàn giao

- Ở dự án webgame, xem `games/card-war/client/tools/creatures_3d/`, `scripts/arena3d/creature_3d_host.gd` và kiểm thử liên quan trong thư mục client. Mẫu Pegasus có hướng quay và xử lý vật liệu riêng. Xác minh từng nhân vật mới đi qua đúng nhánh hiển thị.
- Dùng [công cụ xem năm góc](references/preview.md) cho GLB phù hợp. Công cụ nhận mô hình đã dựng. Người thực hiện chịu trách nhiệm suy ra hình khối, dựng lưới, làm rig và sửa sai lệch so với ảnh. Mở ảnh kết quả, kiểm tra tư thế và đối chiếu từng mốc trước khi chốt.
- Khi tích hợp, giữ nguyên camera, giới hạn zoom và quy tắc chơi trừ khi có yêu cầu thay đổi. Kiểm tra hai hàng quân, góc gần, góc mặc định và góc xoay trong BattleScene. So chi phí của cùng cảnh trước và sau. Kiểm tra bóng dưới chân, phản hồi trúng đòn, trạng thái hạ gục và hiển thị dự phòng.
- Giao tệp theo phạm vi yêu cầu. Với bản dựng mới, ưu tiên nguồn Blender hoặc script dựng lại, GLB và ảnh đối chiếu. Nêu rõ phần tự suy ra, phần chưa kiểm tra và trạng thái tích hợp. Giữ bản thử phong cách riêng khi người dùng chỉ đang chọn hướng hình ảnh.
