# Quy tắc code — Table of Hands

Spec: `docs/HANDOVER_DEV_SPEC.md` (cách làm) và `docs/HANDOVER_GAMEPLAY_SPEC.md` (luật). Task nằm ở `tasks/`.

- Chỉ dùng **Godot 4.x stable bản thường (không .NET)** và **GDScript có kiểu**. Không C#, không GDExtension, không addon.
- Mọi biến, tham số, giá trị trả về đều có kiểu. Cảnh báo kiểu để ở mức lỗi trong `project.godot`.
- Không dùng API Godot 3 (`yield`, `export var`, `KinematicBody`, `rset`, `instance()`...). Không chắc API thì tra docs.godotengine.org chứ không đoán.
- Logic luật chơi nằm trong `sim/` (không import Node, không đụng cảnh). Cảnh chỉ vẽ và gửi lệnh.
- Mọi con số cân bằng trong `data/balance.json`. Mọi thẻ trong `data/cards.json`. Không viết cứng.
- Chữ người chơi thấy luôn qua khóa dịch (`tr("KEY")`), file `i18n/translations.csv` cột `keys,en,vi`.
- Không thêm asset có bản quyền, không chép hình/âm/chữ từ game gốc. Mỗi asset ngoài ghi `CREDITS.md`.
- Ảnh 2D chỉ tạo qua CLI tạo ảnh (xem DEV_SPEC mục 10.1); còn lại dựng bằng primitive.
- Không báo "xong" nếu chưa chạy test; báo cáo kết quả thật, kể cả test trượt.
- Không commit, không push khi chưa được chủ dự án yêu cầu.

## Lệnh (Godot 4.5.1, bản console)
```
GODOT="D:/GoDot/Godot_v4.5.1-stable_win64.exe/Godot_v4.5.1-stable_win64_console.exe"
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/smoke_test.tscn
```
