# Kỷ Jura 3D

Map `map_jurassic_3d` dùng [jurassic_arena.tscn](jurassic_arena.tscn) và được tải riêng từ `/packs/arena3d_jurassic_v1.pck`. Khi thay nội dung của gói đã phát hành, cập nhật cùng phiên bản trong catalog, script export và test bố cục.

## Bàn đấu và phong cảnh

- [jurassic_arena.gd](jurassic_arena.gd) tạo 10 ô bằng `ConnectedLandPad`. [court.gdshader](court.gdshader) dùng cùng bảng đường biên với vùng bấm, vùng sáng và hiệu ứng trạng thái của các sân liền khác.
- [build_jurassic.py](../../tools/build_jurassic.py) dựng khủng long, địa hình, cây cối, cầu và hóa thạch. Hai tệp đầu ra là `landscape.glb` và `visibility.png`. Các kênh RGB của ảnh lưu độ sáng mặt đất theo ba mức đồ họa. Kênh alpha xác định bờ nước.
- Khi đổi nhóm chất lượng, giữ danh sách `MEDIUM` và `HIGH` của công cụ dựng đồng bộ với `_arrange_props()` để bóng đổ khớp với cảnh.
- [Yoshi](https://sketchfab.com/3d-models/yoshi-9d6d7b5685a442039a555b2c1cd887c4) của [akennedy007](https://sketchfab.com/akennedy007) theo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) như ghi trong [GLB gốc](../../assets/refergraphic/mario_world/yoshi.glb). [Script Blender](../../tools/build_jurassic_yoshi.py) hạ tay, chuẩn hóa kích thước và ghép hai ảnh bề mặt. [Shader](companion.gdshader) thêm chuyển động gật đầu. Gói Kỷ Jura chạy độc lập với gói Mario.

## Dựng lại

Chạy từ `games/card-war/client`. Chỉ cần Blender 5.3 nếu thay mô hình Yoshi. Công cụ Python hỗ trợ `--count` để kiểm tra số tam giác và `--draft` để thử nhanh. Dùng lệnh dưới đây cho bản đầy đủ.

```sh
uv run --no-project --python 3.12 --with numpy --with pillow --with embreex python tools/build_jurassic.py
blender -b --factory-startup --python-exit-code 1 --python tools/build_jurassic_yoshi.py
godot --headless --import
godot --headless --script res://tools/validate_arena3d.gd -- --scene=res://arena3d/jurassic/jurassic_arena.tscn
pwsh -File ../export-web.ps1
```
