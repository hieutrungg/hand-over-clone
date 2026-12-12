# HANDS OVER clone — Đặc tả phát triển phần mềm

Tên tạm của bản clone: **Table of Hands** (đổi tên được, miễn không trùng tên và hình của bản gốc).
Tài liệu này là **kế hoạch làm việc: Claude viết toàn bộ code, scene, test và tài liệu; chỉ gọi CLI (Antigravity) khi cần tạo ảnh**. Không dùng GPT/Codex.
Luật chơi nằm ở `HANDOVER_GAMEPLAY_SPEC.md` (gọi tắt **GS**). Tài liệu này không lặp lại luật, chỉ nói **làm thế nào** và **theo thứ tự nào**. Chỗ nào GS đánh dấu [ĐỀ XUẤT] hoặc [CHƯA RÕ], code phải đọc số từ `balance.json` để sửa không cần động vào logic.

---

## 1. Phân vai và quy trình

| Vai | Làm gì | Không làm gì |
|---|---|---|
| **Claude** | Viết code GDScript, scene, test, dữ liệu JSON/CSV, tài liệu; giữ `RULES.md`; viết và cập nhật task; chạy test; quyết định bước kế | Không tự tạo ảnh/texture; không tự đổi luật ngoài GS mà không báo bạn |
| **CLI tạo ảnh (Antigravity)** | Chỉ tạo ảnh: icon thẻ, mặt thẻ, texture, concept, UI sprite. Claude gọi và đưa prompt cụ thể | Không viết code, không sửa file ngoài `assets/` |
| **Bạn (chủ dự án)** | Quyết định luật còn mở, chơi thử, duyệt ảnh, duyệt commit | |

### 1.1 Vòng làm việc cho mỗi task
1. Claude ghi task theo **mẫu ở mục 1.2** vào `tasks/T-xxx.md`.
2. Claude tạo nhánh `feat/T-xxx-ten-ngan` (khi đã có Git), làm đúng phạm vi, chạy test được liệt kê.
3. Claude điền báo cáo cuối `tasks/T-xxx.md`: file đã đổi, kết quả test thật (kể cả trượt), chỗ chưa làm.
4. Bạn xem kết quả và chấp nhận hoặc yêu cầu sửa. Claude không commit/push khi bạn chưa yêu cầu.
5. Cần ảnh: Claude gọi CLI tạo ảnh (mục 10.1), kiểm tra file nhận về rồi mới đưa vào `assets/` và ghi `CREDITS.md`.

### 1.2 Mẫu task
```
# T-xxx Tên task
Mục tiêu: một câu.
Đọc trước: GS mục nào, file nào.
Phạm vi: được sửa file nào. KHÔNG được sửa file nào.
Làm: các bước.
Tiêu chí nghiệm thu: danh sách kiểm tra được bằng máy.
Test phải chạy: lệnh cụ thể, kết quả mong đợi.
Báo cáo: Claude điền (file đổi, kết quả test, chưa làm).
```

### 1.3 Quy tắc code (chép vào `CLAUDE.md` ở gốc repo; Claude tự tuân thủ)
- Chỉ dùng **Godot 4.x stable bản thường (không .NET)** và **GDScript có kiểu**. Không C#, không GDExtension, không addon.
- Mọi biến, tham số, giá trị trả về đều có kiểu. Bật cảnh báo kiểu ở mức lỗi trong `project.godot`.
- Không dùng API Godot 3 (`yield`, `export var`, `KinematicBody`, `rset`, `instance()`...). Không chắc API thì tra docs.godotengine.org chứ không đoán.
- Logic luật chơi nằm trong `sim/` (không import Node, không đụng cảnh). Cảnh chỉ vẽ và gửi lệnh.
- Mọi con số cân bằng trong `data/balance.json`. Mọi thẻ trong `data/cards.json`. Không viết cứng.
- Chữ người chơi thấy luôn qua khóa dịch (`tr("KEY")`), file `i18n/translations.csv` cột `keys,en,vi`.
- Không thêm asset có bản quyền, không chép hình/âm/chữ từ game gốc. Mỗi asset ngoài ghi `CREDITS.md`.
- Không báo "xong" nếu chưa chạy test; báo cáo kết quả thật, kể cả test trượt.
- Không commit, không push khi chưa được chủ dự án yêu cầu.

---

## 2. Công nghệ

| Hạng mục | Chọn | Lý do |
|---|---|---|
| Engine | Godot 4.x, Forward+ hoặc Mobile renderer (chọn Forward+ cho ánh sáng tối) | Đã quen ở dự án khác của bạn, có sẵn multiplayer cấp cao |
| Ngôn ngữ | GDScript có kiểu | Một ngôn ngữ cho cả AI và người |
| Mạng | `ENetMultiplayerPeer`, UDP cổng 7777, **host là server và cũng là người chơi** | Giống mô hình game gốc (Host/Client) |
| Phòng | **Mã phòng 6 ký tự** do host tạo, client nhập mã + IP (MVP) | GS mục 12F |
| Voice | MVP dùng Discord ngoài game | Tránh SDK voice |
| Test | Cảnh test chạy headless, in `PASS`/`FAIL`, thoát mã 0 hoặc 1 | Không cần addon |
| Dữ liệu | JSON (`cards.json`, `balance.json`) + CSV dịch | AI sửa cân bằng không đụng code |

Lệnh chuẩn:
- Nhập tài nguyên và kiểm lỗi: `godot --headless --path . --import`
- Kiểm cú pháp một file: `godot --headless --path . --check-only --script res://duong/dan/file.gd`
- Chạy bài test: `godot --headless --path . res://tests/<ten>.tscn`

---

## 3. Cấu trúc thư mục

```
res://
  CLAUDE.md  RULES.md  CREDITS.md
  tasks/                     task và báo cáo, do Claude viết
  data/
    cards.json               26 thẻ (mục 6.1)
    balance.json             mọi hằng số cân bằng (mục 6.2)
  sim/                       LOGIC THUẦN, không Node, không cảnh
    rng.gd  events.gd  match_state.gd  player_state.gd  round_state.gd
    rule_engine.gd           vòng lượt, kiểm lệnh, phát sự kiện
    card_def.gd  card_registry.gd  card_effects.gd
    machines/
      machine.gd             lớp trừu tượng
      jaw_machine.gd  box_machine.gd  doll_machine.gd  wire_machine.gd
    bot_brain.gd
  net/
    net.gd                   autoload: tạo/vào phòng, RPC, ẩn thông tin
    room_code.gd
  game/
    table_scene.tscn/.gd     bàn, ghế, người chơi, camera
    machines_view/           cảnh 3D từng máy (chỉ vẽ)
    cards_view/              thẻ 3D/2D, màn chọn thẻ
    ghost/                   chế độ bóng ma
  ui/
    main_menu/  lobby/  hud/  draft/  result/  settings/
  i18n/translations.csv
  assets/                    asset đã duyệt (có ghi CREDITS.md)
  tests/                     cảnh test headless
```

---

## 4. Kiến trúc cốt lõi

### 4.1 Nguyên tắc
1. **Tách mô phỏng và hiển thị.** `sim/` chạy được không cần cảnh; cảnh chỉ đọc trạng thái và gửi lệnh. Nhờ đó chạy được 1000 ván bot headless.
2. **Host là nguồn sự thật.** Chỉ host chạy `RuleEngine`. Client gửi **lệnh** (`Command`), host kiểm tra, áp dụng, phát **sự kiện** (`GameEvent`).
3. **Thông tin riêng không rời host.** Vị trí mìn và thẻ trong tay người khác không bao giờ vào gói tin gửi cho client không có quyền biết.
4. **Mọi ngẫu nhiên do host tung** bằng `Rng` có seed riêng, ghi seed vào log để tái hiện lỗi.
5. **Một đường duy nhất để đổi trạng thái:** `RuleEngine.apply(command) -> Array[GameEvent]`. Không sửa `MatchState` ở chỗ khác.

### 4.2 Luồng dữ liệu
```
Client UI --Command--> Net (rpc_id(1)) --> Host: RuleEngine.validate/apply
                                              |-- sự kiện công khai --> mọi peer
                                              |-- sự kiện riêng      --> đúng peer
Mọi peer: Net nhận GameEvent --> ClientState.apply_event --> View cập nhật
```

### 4.3 Lệnh (Command) client gửi host
| Lệnh | Tham số | Host kiểm |
|---|---|---|
| `ready` | bool | trong phòng chờ |
| `pick_cards` | `Array[int]` chỉ số trong `offered` | đang DRAFT, đúng số lượng, chưa chọn |
| `choose_keep_replace` | `KEEP` hoặc `REPLACE` | đúng pha |
| `start_turn` | – | đúng lượt, chưa bắt đầu |
| `use_card` | `card_id` hoặc chỉ số tay | đúng lượt, đúng pha thẻ, không Silence, còn thẻ, chưa vượt giới hạn thẻ/lượt |
| `press` | `button_index` (Jaw), `input` (máy khác) | đúng lượt, chưa quá giờ, nút chưa bấm |
| `end_turn` | – | cho phép khi đã đủ số lần bấm hoặc Pass |
| `gesture` | 1 đến 4 | chống spam (giới hạn tần suất) |
| `ghost_whisper` | loại | chỉ ghost, có lượt thì thầm |

### 4.3b Sự kiện (GameEvent)
Công khai: `MatchStarted`, `DraftStarted(offered_count, pick)`, `RoundStarted`, `TurnStarted(player, seconds)`, `CardUsed(player, card_id)`, `ButtonPressed(player, index, result)`, `LifeLost(player, hands_left)`, `PlayerEliminated`, `RoundEnded`, `MatchEnded(winner)`, `DirectionChanged`, `EventCardResult(kind, targets)`.
Riêng: `HandDealt(offered[5])` (chỉ người đó), `ScanResult(index, state)`, `HintResult(index)`, `StolenNotice(card_id)` (người bị lấy), `StealResult(card_id)` (người lấy).

### 4.4 Khung máy trừu tượng (`sim/machines/machine.gd`)
```gdscript
class_name Machine
extends RefCounted

func reset_round(rng: Rng, round_index: int, player_count: int, cfg: Dictionary) -> void: pass
func begin_turn(player_id: int) -> void: pass
func handle_input(player_id: int, input: Dictionary) -> TurnResult: return null
func apply_card(card_id: StringName, ctx: Dictionary) -> Array[GameEvent]: return []
func supports_card(card_id: StringName) -> bool: return false
func public_view() -> Dictionary: return {}
func private_view(player_id: int) -> Dictionary: return {}   # Scan/Hint
func serialize() -> Dictionary: return {}
```
`TurnResult` gồm: `safe: bool`, `damage: int`, `ended_round: bool`, `events: Array[GameEvent]`.

### 4.5 `RuleEngine` — thuật toán một vòng (ngắn gọn)
```
start_round():
    reset máy, chọn người đi đầu ngẫu nhiên, chạy DRAFT cho từng người
    chờ mọi người pick_cards -> bắt đầu lượt
turn(player):
    phát TurnStarted(player, balance.turn_seconds)
    pha thẻ: nhận use_card (tối đa balance.max_cards_per_turn), trừ khi effects có SILENCE
    pha thao tác: nhận press/start_turn theo máy; bắt buộc N lần bấm (N = 1, hoặc 2 nếu DOUBLE_TURN)
    áp thứ tự: RESCUE -> TRAP -> hậu quả máy (mìn/áp suất)
    quá giờ: tự bấm ngẫu nhiên hoặc phạt theo balance.timeout_policy
    hết lượt: gỡ effects hết hạn của người này; chọn người kế theo direction và bỏ người đã bị loại
end_round: người hết mạng -> ghost; còn 1 người -> MatchEnded; còn >=2 -> round mới (KEEP/REPLACE)
```

### 4.6 Chia thẻ (khớp video, GS 12F và 12G)
- Mỗi người nhận **5 thẻ gợi ý, có thể trùng** (trọng số GS 5.5) và chọn `cards_to_pick` thẻ.
- **Suy luận có khả năng cao:** `cards_to_pick = hand_target - số thẻ giữ lại`. Với `hand_target = 3`: tay trống thì chọn 3/3, còn 1 thẻ thì chọn 2/2. Khớp với hai video (3/3 và 2/2). **KEEP** giữ thẻ còn lại rồi chọn thêm; **REPLACE** bỏ hết rồi chọn 3. Gắn nhãn [SUY LUẬN]; đặt `hand_target` trong `balance.json`.
- Chờ mọi người xác nhận mới bắt đầu vòng ("waiting for other players").

---

## 5. Máy chơi

| Máy | Mức ưu tiên | Ghi chú triển khai |
|---|---|---|
| **Jaw** | MVP | Lưới `rows × cols` (mặc định 3×6 = 18, chỉnh được), `mines` mặc định 1; SPACE mở hàm, bấm nút trong lưới; mìn kết thúc vòng; Rescue/Trap/Sabotage/Removal/Mix-Up/Scan/Hint/Reverse |
| **Box (Glove)** | Sau MVP | Crank: SPACE/chuột; `clicks_required` mặc định 6; Pressure/Relief/Weaken/Strengthen/Transfer/Heal. Chuột phải quay nhanh |
| **Doll** | Sau MVP | Chu kỳ đỏ/xanh, `grace_ms` giảm dần; 3 mạng |
| **Buzz Wire** | Sau MVP | Đường dây dạng danh sách điểm; chạm là mất mạng; dây phát sáng đỏ như teaser |

Mỗi máy có `balance.json` riêng (mục 6.2). Thêm máy mới không được sửa `RuleEngine`.

---

## 6. Dữ liệu

### 6.1 `data/cards.json` (mẫu, thêm đủ 26 thẻ theo GS mục 5)
```json
{
  "version": 1,
  "cards": [
    { "id": "scan",   "name_key": "CARD_SCAN",   "desc_key": "CARD_SCAN_DESC",
      "group": "info", "weight": 8, "machines": ["jaw"], "effect": "scan",
      "target": "self", "duration": "turn_end" },
    { "id": "trap",   "name_key": "CARD_TRAP",   "desc_key": "CARD_TRAP_DESC",
      "group": "attack", "weight": 3, "machines": ["jaw"], "effect": "trap",
      "target": "next", "duration": "one_turn", "stackable": false,
      "params": { "lose_hand_chance": 0.20 } },
    { "id": "double_turn", "name_key": "CARD_DOUBLE", "desc_key": "CARD_DOUBLE_DESC",
      "group": "attack", "weight": 5, "machines": ["jaw", "box"], "effect": "double_turn",
      "target": "next", "duration": "one_turn", "stackable": false },
    { "id": "event",  "name_key": "CARD_EVENT",  "desc_key": "CARD_EVENT_DESC",
      "group": "attack", "weight": 2, "machines": ["jaw", "box", "doll", "wire"], "effect": "event",
      "target": "table", "params": { "kinds": ["gunman", "spiders", "infant"] } }
  ]
}
```
`effect` là khóa trong `CardEffects` (một hàm cho mỗi hiệu ứng). Thêm thẻ không sửa `RuleEngine`.

### 6.2 `data/balance.json` (mọi giá trị là [ĐỀ XUẤT] trừ khi GS ghi [XÁC NHẬN])
```json
{
  "players": { "min": 2, "max": 5 },
  "lives": 3,
  "hands": 2,
  "turn_seconds": 30,
  "timeout_policy": "random_press",
  "hand_target": 3,
  "offered_cards": 5,
  "max_hand": 6,
  "max_cards_per_turn": 2,
  "difficulty": { "relaxed": 0.8, "normal": 1.0, "hard": 1.2, "extreme": 1.5 },
  "jaw":  { "rows": 3, "cols": 6, "mines": 1, "endgame_extra_mine_at": 2 },
  "box":  { "clicks_required": 6, "pressure_plus": 3, "relief_minus": 3, "threshold": 40, "gain": 7 },
  "doll": { "grace_ms_start": 400, "grace_step": 100, "cycle_min_s": 1.5, "cycle_max_s": 4.0 },
  "wire": { "lives_lost_on_touch": 1, "time_limit_s": 20 },
  "ghost": { "whispers_per_round": 1 },
  "result": { "return_to_lobby_s": 9 }
}
```

### 6.3 Khóa dịch bắt buộc từ đầu
`UI_*`, `HUD_*`, `CARD_*`, `CARD_*_DESC`, `MSG_*`, `ERR_*`, `WORLD_*`. Ngôn ngữ mặc định `en`, thêm `vi`. Tên người chơi, IP, mã phòng không dịch.

---

## 7. Mạng

### 7.1 Phòng
- Host tạo phòng, sinh **mã 6 ký tự** (chữ số + chữ in hoa, bỏ ký tự dễ nhầm `0 O 1 I`).
- Client nhập IP (hoặc IP Radmin/Tailscale) + mã. Host kiểm mã, kiểm `GAME_VERSION`, kiểm số người.
- `max_clients = max_players + 1` để người thừa nhận được lời từ chối `ERR_ROOM_FULL` rồi bị ngắt sau vài giây.
- Phòng chờ là **cảnh**: bốn đến năm ô treo dây, READY, INVITE (hiện IP + mã để sao chép), LEAVE.

### 7.2 RPC (Godot 4)
- Client gửi lệnh: `@rpc("any_peer", "call_local", "reliable")` gọi bằng `rpc_id(1, ...)`.
- Host phát sự kiện công khai: `@rpc("authority", "call_local", "reliable")`.
- Sự kiện riêng: `rpc_id(peer_id, ...)` chỉ tới người có quyền.
- Không gửi `Object` hay `Node` qua RPC. Chỉ gửi giá trị đơn giản, `Dictionary`, `StringName`.
- Đồng bộ tư thế đầu/tay tần số thấp (≈10 Hz) bằng `unreliable_ordered`; lượt và kết quả bằng `reliable`.
- Host rời thì trận kết thúc gọn (MVP).

### 7.3 Chống gian lận cơ bản
- Host kiểm mọi lệnh (đúng lượt, đủ điều kiện, chưa hết giờ, đúng giới hạn).
- Không bao giờ gửi `mine_positions`, thẻ người khác, kết quả rút thẻ chưa mở.
- Giới hạn tần suất `gesture`, `use_card`.
- Test (mục 9) bắt gói tin client để chắc không lộ thông tin riêng.

---

## 8. Giao diện và cảnh

| Màn | Thành phần | Ghi chú |
|---|---|---|
| Menu chính | PLAY (tạo/vào phòng), SETTINGS, EXIT TO DESKTOP | GS 12F |
| Settings | Tab GAME, AUDIO, VIDEO, LANGUAGE | VIDEO: độ phân giải, FPS, VSync, toàn màn hình; AUDIO: thiết bị |
| Phòng chờ | Cảnh ô treo dây, READY, INVITE, SETTINGS, LEAVE, mã phòng | host chỉnh luật phòng ở đây |
| Chọn thẻ | `CHOOSE CARDS x/n`, 5 thẻ có mô tả, CONFIRM, "chờ người khác" | khóa chọn khi đủ `n` |
| Bàn | Camera ngồi, nhìn quanh giới hạn, máy giữa bàn, thẻ đã dùng đặt lên bàn | |
| HUD | Banner YOUR TURN + đồng hồ, nhãn phím (SPACE/TAB/1–4), log sự kiện màu, tay/mạng mọi người, biểu tượng micro | |
| Thẻ trong tay | TAB mở, A/D đổi thẻ, LMB dùng, TAB cất | |
| Kết thúc trận | Nhân vật thắng giơ nắm đấm, "<TÊN> wins", KE LOBI/MENU, tự về phòng chờ sau `return_to_lobby_s` | |
| Ghost | Camera tự do trong phạm vi bàn, nút thì thầm, cược nhẹ (tuỳ chọn) | |

Phím: **SPACE** thực hiện lượt, **TAB** thẻ, **A/D** đổi thẻ, **LMB** dùng thẻ, **1–4** cử chỉ, **F** (sự kiện đứa trẻ), **RMB** quay nhanh ở Box.

---

## 9. Kiểm thử

| Bài test | Nội dung | Pass khi |
|---|---|---|
| `sim_cards_test` | Mỗi thẻ một test theo bảng GS 5.2 | 26/26 đạt |
| `sim_interactions_test` | Mimic chép Steal; Return với Event; Cleanse qua Silence; Rescue vs mìn; Double Turn + Trap | đúng kết quả |
| `sim_walkthrough_test` | Chạy lại **ví dụ GS 12A** từng bước | khớp từng dòng |
| `sim_fuzz_test` | 1000 ván bot ngẫu nhiên, 2 đến 5 người | không kẹt, đúng một người thắng, mọi vòng kết thúc trong `2 × số_nút` lượt |
| `sim_determinism_test` | Cùng seed, cùng lệnh cho kết quả giống hệt | trùng byte |
| `net_privacy_test` | Bắt gói client: không có mìn, không có thẻ người khác | không rò |
| `net_multi_test` | 1 host + 4 client + 1 người thừa (tiến trình riêng) | người thừa bị từ chối, 5 người vào bàn |
| `ui_i18n_test` | Mọi khóa `CARD_*`, `UI_*` có `en` và `vi` | không khóa thiếu |

Test sim chạy headless trong vài giây, làm trước mọi đồ họa.

---

## 10. Asset và tạo nội dung

Ưu tiên **hình khối và primitive do Claude dựng bằng code/scene** cho MVP (bàn, ghế, máy Jaw, avatar khối hộp). **Chỉ ảnh 2D** (mặt thẻ, icon, texture, UI sprite, concept) mới gọi CLI tạo ảnh. Mô hình 3D thật và âm thanh: dùng nguồn giấy phép rõ ràng do bạn chọn, Claude không tự tạo.

### 10.1 Gọi CLI tạo ảnh
- Claude chỉ gọi khi cần ảnh, mỗi lần một lô nhỏ cùng loại, prompt mô tả rõ kích thước, phong cách, nền trong suốt hay không.
- Lệnh gọi cụ thể: **[CẦN BẠN CHO]** tên lệnh CLI và cách truyền prompt (ví dụ `antigravity ...`). Claude sẽ ghi vào đây khi biết.
- Ảnh nhận về lưu `assets/` theo nhóm; Claude kiểm kích thước, bạn duyệt nội dung; ghi nguồn và prompt vào `CREDITS.md`.
- Không dùng prompt nhắc tới tên/hình của game gốc.

| Nhóm | Cần có | Ghi chú |
|---|---|---|
| Bàn và phòng | Bàn tròn gỗ có vành kim loại, 5 ghế, nhà kho/chuồng trại, đèn lồng, đèn treo | Teaser cho thấy cánh đồng ngô ban đêm; làm sau |
| Máy Jaw | Đế, hàm trên/dưới, **lưới nút** trên đường ray, răng viền đỏ, hoạt ảnh mở/đóng hàm | Đừng sao chép model gốc; tự vẽ |
| Thẻ | 26 mặt thẻ (icon + tên + mô tả), mặt sau chung | Mô tả đọc theo GS 5 |
| Nhân vật | 5 avatar đơn giản, tay có thể mất (băng gạc/trống), 4 cử chỉ tay | |
| Người dẫn trò | 1 nhân vật mặc tạp dề | |
| Âm thanh | Nhịp tim, kim loại đóng, bấm nút, lật thẻ, thì thầm ghost, im lặng căng thẳng, hai tiếng nổ cho Event | Giấy phép rõ ràng |
| UI | Banner lượt, log màu, thẻ chọn, kết quả | |
| Máy sau MVP | Box: crank và găng; Doll: búp bê và đèn đỏ/xanh; Buzz Wire: dây đỏ phát sáng + vòng cầm tay | |

Mọi asset ngoài phải ghi `CREDITS.md`. Không dùng hình, âm, chữ của game gốc.

---

## 11. Lộ trình và danh sách task

Mỗi giai đoạn kết thúc bằng một bản **chạy thử được**. Claude không mở giai đoạn sau khi giai đoạn trước chưa đạt.

| GĐ | Task | Kết quả | Test |
|---|---|---|---|
| **0** | T-000 Khởi tạo repo Godot, `CLAUDE.md`, `RULES.md`, `balance.json` rỗng, bộ test headless mẫu | Repo chạy `--import` sạch | `--import` không lỗi |
| **1 Sim** | T-101 `Rng`, `Events`, `MatchState`, `PlayerState`, `RoundState` | Dữ liệu và serialize | `sim_determinism_test` |
| | T-102 `Machine` + `JawMachine` (lưới, mìn, Sabotage/Removal/Mix-Up/Scan/Hint/Reverse) | Máy Jaw hoàn chỉnh | test Jaw |
| | T-103 `CardRegistry` + `cards.json` 26 thẻ + `CardEffects` | Thẻ chạy | `sim_cards_test` |
| | T-104 `RuleEngine` vòng lượt, draft 5→pick, KEEP/REPLACE, Silence/Bound/Double/Trap/Rescue | Ván hoàn chỉnh headless | `sim_walkthrough_test`, `sim_interactions_test` |
| | T-105 `BotBrain` + fuzz | Mô phỏng 1000 ván | `sim_fuzz_test` |
| **2 Cảnh** | T-201 Bàn, ghế, camera, máy Jaw dạng khối hộp, thẻ trong tay | Chơi một mình với bot, thấy cả vòng | chạy tay |
| | T-202 HUD, banner lượt, log màu, màn chọn thẻ, màn kết thúc | Giao diện đủ | `ui_i18n_test` |
| **3 Mạng** | T-301 `Net` phòng, mã 6 ký tự, READY, từ chối người thừa | 2 đến 5 vào phòng | `net_multi_test` |
| | T-302 Lệnh/sự kiện qua RPC, thông tin riêng | Cùng trạng thái mọi máy, không rò | `net_privacy_test` |
| **4** | T-401 Mạng sống/tay, loại người, ghost, thắng trận, chơi lại | Trận trọn vẹn | chạy tay 3 instance |
| **5** | T-501 Event (gunman, spiders, infant + phím F), cử chỉ 1–4 | Đủ 26 thẻ | `sim_cards_test` |
| **6** | T-601 Âm thanh, ánh sáng, hoạt ảnh bẫy và mất tay | Có không khí | chạy tay |
| **7** | T-701 `BoxMachine` + 6 thẻ Glove | Máy thứ hai | test Box |
| | T-702 `DollMachine`, T-703 `WireMachine`, độ khó | Chọn máy ở phòng chờ | test từng máy |
| **8** | T-801 Cân bằng, sửa lỗi, export Windows | Bản bạn bè chạy được | chơi thử |

**MVP = GĐ 0 đến GĐ 4** (Jaw, mạng 2 đến 5 người, thẻ nền, ghost cơ bản).

---

## 12. Rủi ro và cách xử lý

| Rủi ro | Xử lý |
|---|---|
| Luật thật khác đề xuất (số nút, mìn, giờ lượt, số vòng) | Mọi số trong `balance.json`; sửa không đụng code; ghi quan sát vào GS mục 13 |
| Mô tả thẻ mơ hồ (Mix-Up, Rescue, Reverse) | Chốt trong `RULES.md`, test riêng, đổi được bằng cờ `balance.json` |
| Rò thông tin ẩn qua mạng | `net_privacy_test`; không bao giờ gửi mìn cho client |
| Code lệch kiến trúc | Luật cứng ở `CLAUDE.md`; mỗi task có phạm vi file rõ; test chạy trước khi báo xong |
| Ảnh AI sai phong cách hoặc dính bản quyền | Bạn duyệt từng lô; prompt không nhắc game gốc; ghi `CREDITS.md` |
| Bản quyền | Không dùng asset, tên, chữ của game gốc; ghi `CREDITS.md` |
| Mất đồng bộ khi client rớt | MVP: host rời thì trận hết; client rớt thì đánh dấu bị loại sau khi hết lượt |
| Chưa có số liệu thật | Nhờ bạn chơi demo (Steam app 5224010) và ghi lại các điểm ở GS mục 13 |

---

## 13. Việc cần bạn làm (chủ dự án)
1. Cài Godot 4.x stable (không .NET) và cho biết đường dẫn `godot.exe` (hoặc thêm vào PATH) để Claude chạy test.
2. Khởi tạo repo Git (`git init`).
3. Cho biết lệnh CLI tạo ảnh (mục 10.1).
4. Bảo Claude làm task **T-000**, rồi lần lượt các task theo bảng mục 11.
4. Chơi thử demo thật, ghi lại các số ở GS mục 13 để đóng bớt [ĐỀ XUẤT].
