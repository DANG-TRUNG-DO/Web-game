# Xem trước GLB bằng Godot

Chạy bằng Godot 4.8 Compatibility với cửa sổ thật. Trỏ `$godot` đến bản console trên máy, `$skill` đến thư mục chứa SKILL.md và `$client` đến dự án Godot. Ví dụ PowerShell sau chạy từ thư mục gốc webgame. Thay đường dẫn sau khi giải nén ở vị trí khác.

```powershell
$godot = "$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe"
$skill = (Resolve-Path '.agents/skills/card-war-creature-3d').Path
$client = (Resolve-Path 'games/card-war/client').Path
$model = Join-Path $client 'arena3d/creatures/candy/pegasus.glb'
$output = Join-Path $env:TEMP ("card-war-" + [guid]::NewGuid())
& $godot --path $client --rendering-driver opengl3 --windowed --resolution 720x540 --audio-driver Dummy --script "$skill/scripts/check_views.gd" -- $model $output
if ($LASTEXITCODE -ne 0) { throw "Kiểm tra nhật ký Godot" }
Get-ChildItem -LiteralPath $output
```

Công cụ mở GLB bằng GLTFDocument, áp dụng shader trong bộ nhớ, giữ cùng tỉ lệ ở năm góc và chụp khung đầu của Idle nếu có. Hai đối số sau dấu `--` là đường dẫn tuyệt đối tới GLB và thư mục kết quả. Dùng thư mục mới để giữ ảnh các lần trước.

- `views.png` gồm chính diện, nghiêng, sau, ba phần tư và trên xuống. So chiều rộng đầu, tầm cánh, vị trí mắt, bàn chân, độ dày phụ kiện và các điểm nối. Góc trước và nghiêng là góc trực giao nên các chi đối xứng có thể che nhau.
- `lighting.png` gồm ban ngày, nắng chiều và chạng vạng. Kiểm tra màu trắng có bị cháy, mảng tối có lẫn nhau và phần viền có quá nổi hay không. Bóng tiếp đất là bóng minh họa. Kiểm tra chân bằng hình học và bằng cảnh đấu thật.

Phạm vi thử nghiệm là GLB tự chứa có pháp tuyến, màu đỉnh tuyến tính hoặc màu nền vật liệu đặc. Công cụ dừng khi gặp chất liệu có ảnh màu nền hoặc độ trong suốt. Với các mô hình ấy, giữ UV và dùng shader thích hợp để xem lại. Mẫu này không mô phỏng mọi thuộc tính PBR, nguồn sáng động hay chuyển động cả trận.

Để thử trên sân, tạo riêng một ShaderMaterial cho mỗi cách phối màu. Gán `assets/candy_soft_cel.gdshader` cho bề mặt và `assets/candy_ink.gdshader` cho next_pass. Đồng bộ `use_colors` và `material_rgb` của cả hai. Khi dùng màu vật liệu thuần, tắt `use_colors` và truyền RGB tuyến tính. Tôn trọng `flash_color` cùng `flash_amount` của máy khách. Không sửa tài nguyên dùng chung giữa các quân. Theo dõi lượt vẽ và số phần tử hình học trong cùng SubViewport ở cùng mức zoom. Lớp viền vẽ lại lưới nên cần thử cả mức chi tiết thấp.
