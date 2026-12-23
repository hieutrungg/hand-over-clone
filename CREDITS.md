# CREDITS

| Asset | Nguồn / công cụ | Prompt hoặc giấy phép |
|---|---|---|

- Âm thanh (game/sfx.gd): tự tổng hợp bằng code trong dự án, không dùng asset ngoài.
| assets/audio/click,safe,mine,chop,trap,turn.ogg | Kenney "Impact Sounds" 1.0 (impactWood_light_000, impactGlass_light_000, impactPunch_heavy_000, impactMetal_heavy_000, impactMetal_medium_000, impactBell_heavy_000), https://kenney.nl/assets/impact-sounds | CC0 (assets/audio/LICENSE_kenney_impact_sounds.txt) |
| assets/models/round_wooden_table_01 | Poly Haven, Ulan Cabanilla, https://polyhaven.com/a/round_wooden_table_01 (bản 1k glTF) | CC0 |
| assets/models/Lantern_01 | Poly Haven, Rajil Jose Macatangay, https://polyhaven.com/a/Lantern_01 (bản 1k glTF) | CC0 |
| assets/models/ArmChair_01 | Poly Haven, Kirill Sannikov, https://polyhaven.com/a/ArmChair_01 (bản 1k glTF) | CC0 |
| assets/models/characters (Superhero_Male/Female_FullBody + texture) | Quaternius "Universal Base Characters" [Standard] (itch.io, bản miễn phí), https://quaternius.com/packs/universalbasecharacters.html. Hai file T_Eye_Normal_png.png, T_Hair_1_Normal_png.png là bản sao của T_Eye_Normal.png, T_Hair_1_Normal.png vì gói thiếu hai file glTF tham chiếu | CC0 (assets/models/characters/LICENSE_universal_base_characters.txt) |
| assets/models/* (GothicCabinet_01, vintage_grandfather_clock_01, ornate_mirror_01, hanging_picture_frame_01, wooden_bookshelf_worn, potted_plant_01, ClassicNightstand_01, brass_candleholders, Rockingchair_01, marble_bust_01, bench_vice_01, old_military_compressor, metal_tool_chest, Television_01, boombox, old_military_crate, hanging_industrial_lamp, drill_press_01, wicker_basket_01, vintage_telephone_wall_clock) | Poly Haven (bản 1k glTF), tải bằng tools/fetch_polyhaven.js từ api.polyhaven.com; trang từng mô hình: https://polyhaven.com/a/<id> | CC0. Dùng để bày biện căn phòng (game/atmosphere.gd). hanging_industrial_lamp là đèn trên bàn (game/room_lamp.gd) |
| Quần áo, tóc của nhân vật | Quần áo cắt từ lưới Superhero_Male/Female (Quaternius, ở trên) bằng `game/wardrobe.gd`; tóc dựng bằng code | CC0 |
| Búp bê của máy Doll | Mô hình Superhero_Female (Quaternius, ở trên) phủ vật liệu sứ và váy đỏ dựng bằng khối | CC0 |
| Sàn ván, giấy dán tường, thảm | Tự viết bằng shader trong dự án (game/shaders) | Không dùng ảnh ngoài |
