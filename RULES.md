# RULES — Tình huống luật đã chốt

Nơi ghi các quyết định luật mà GS đánh dấu [ĐỀ XUẤT] hoặc [CHƯA RÕ]. Mỗi mục: tình huống, cách chốt, khóa `balance.json` liên quan (nếu có).

## Thẻ (T-103)

| Tình huống | Cách chốt | Ghi chú |
|---|---|---|
| Thẻ nào chia cho máy nào | Theo `machines` trong `cards.json`. Jaw có đúng 20 thẻ (khớp bộ demo 20 thẻ); thẻ Glove và Heal chỉ ở `box` | Heal chưa gán cho Doll/Wire |
| Trọng số | GS 5.5; Heal = 1 (ít hơn Event = 2); 5 thẻ Glove = 4 (GS không nêu) | Sửa trong `cards.json` |
| Heal khi đầy máu | Không được rút; nếu vẫn chơi thì không làm gì. Hồi 1 mạng và trả lại 1 tay | |
| Hiệu ứng cùng loại | Không cộng dồn (mọi trạng thái), trừ Sabotage | GS 5.3 mục 4 |
| "Người kế" | Người **sống** kế tiếp theo chiều hiện tại, xác định **lúc chơi thẻ**; chỉ còn mình bạn thì không có hiệu ứng | Reverse rồi mới Double Turn sẽ nhắm người theo chiều mới |
| Hết hạn hiệu ứng | `turn_end`: khi lượt của **chủ hiệu ứng** kết thúc (hiệu ứng lên người kế hết khi lượt người kế xong); `round_end`: hết vòng | `CardEffects.on_turn_end/on_round_end` |
| Sabotage | Hoãn đến hết lượt người chơi thẻ (đúng "sau lượt của bạn"); vòng đã kết thúc thì bỏ | |
| Pass | Đặt dấu `pass`; vô hiệu nếu đang bị Bound. RuleEngine kết thúc lượt khi thấy dấu | |
| Rescue | Đặt dấu `rescue` đến hết lượt; RuleEngine tiêu thụ khi bấm trúng mìn (T-104) | |
| Return | Thẻ kế tiếp bạn chơi quay về tay, trừ Return và Event; cờ bị dùng hết dù có trả hay không | |
| Mimic | Chép `last_played_card` (không phân biệt ai chơi); sau đó Mimic trở thành thẻ cuối nên không bị chép lại; chép không có gì thì mất không | GS nói "người khác chơi"; cần xem video |
| Reset | Chọn ngẫu nhiên trong số người sống (kể cả người chơi), ghi vào `RoundState.forced_next` | RuleEngine dùng rồi xóa |
| Steal | Từ một đối thủ **sống** có thẻ; không giới hạn tay tối đa khi nhận (Steal mất 1 được 1 nên không cần `max_hand`) | Thẻ riêng tư: `StealResult` cho người trộm, `StolenNotice` cho nạn nhân |
| Shuffle / Replacement | Rút thẻ ngẫu nhiên theo máy hiện tại, giữ nguyên số lượng; không ra Heal cho người đầy máu | |
| Event | Chọn đều giữa gunman / spiders / infant (`params.kinds`). Gunman: loại một người sống ngẫu nhiên (có thể là bạn). Infant: gắn `infant_attack`, `resolve_infant` quyết định sống/chết theo F | Tùy chọn phòng tắt Event để sau |
| Người bị loại | `lives = 0`, ghost, mất hết thẻ và hiệu ứng | RuleEngine xử lý nếu đó là người đang có lượt |
| Cleanse | Gỡ Silence, Bound, Trap, Double Turn; giữ Rescue, Return... | Mìn không bị gỡ |
| Thẻ Glove | Chuyển cho `Machine.apply_card` với `ctx {player, direction, target}`; target của Pressure/Transfer là người kế | Ngữ nghĩa số (áp suất, click) làm ở T-701; Relief nhắm chính người chơi |

## Vòng lượt (T-104)

| Tình huống | Cách chốt | Ghi chú |
|---|---|---|
| Chọn thẻ đầu vòng | Tay trống: chọn `hand_target` trong `offered_cards` thẻ gợi ý. Còn thẻ: KEEP (chọn thêm `hand_target - số thẻ`) hoặc REPLACE (bỏ hết, chọn `hand_target`). Đủ thẻ rồi thì KEEP xong ngay | DEV_SPEC 4.6 [SUY LUẬN] |
| Hết giờ chọn thẻ | Quá `draft_seconds` (45 giây): ai chưa xong thì KEEP thẻ cũ và được bốc ngẫu nhiên phần thiếu, phát `TurnTimeout`. `turn_seconds <= 0` thì chọn thẻ cũng không giới hạn | Tránh một người bỏ máy làm kẹt cả bàn |
| Bắt đầu vòng | Chờ mọi người sống chọn xong; người đi đầu ngẫu nhiên mỗi vòng; chiều lượt đặt lại kim đồng hồ; `last_played_card` và `forced_next` xóa | Ghost không chọn thẻ |
| Pha thẻ | Chỉ trước thao tác đầu của lượt, kể cả thao tác dở dang (một bước Doll, một màu Simon, một đoạn Wire); tối đa `max_cards_per_turn` | Lệnh sai: `card_phase_over`, `card_limit`, `silenced`... |
| Số lần bấm | 1, hoặc 2 nếu người đó có Double Turn lúc lượt bắt đầu. Đủ số lần thì lượt tự kết thúc (không cần lệnh `end_turn`) | Mìn ở lần bấm đầu kết thúc vòng, không bấm lần hai |
| Pass | Dùng xong là kết thúc lượt ngay, không bấm. Bị Bound thì thẻ vẫn mất nhưng lượt không kết thúc | GS 5.2 |
| Thứ tự khi bấm | Rescue → Trap → mìn. Rescue chỉ tiêu hao khi bấm trúng mìn: không mất mạng nhưng vòng vẫn kết thúc | GS 5.3 mục 6 |
| Trap | Xét mỗi lần bấm an toàn với xác suất `lose_hand_chance`; trúng thì mất 1 mạng và Trap mất ngay (tối đa một lần mỗi lượt). Bấm trúng mìn thì Trap không xét | |
| Số mạng | 2 = số tay (`lives` = `hands`): mất cả hai tay là bị loại, nhân vật gục xuống bàn. Phòng chỉ chọn được 1 hoặc 2 mạng | Chủ dự án chốt, khác GS 2.4 (3 mạng) |
| Mất mạng | `lives -1`, `hands_lost +1`, phát `LifeLost {player, lives, hands_left, reason}`; hết mạng thì thành ghost và phát `PlayerEliminated` | `hands_left = hands - hands_lost` |
| Hết hiệu ứng | Hết lượt: `on_turn_end` (chạy Sabotage đã hoãn). Hết vòng: `on_round_end`; Sabotage chưa kịp chạy thì bỏ | |
| Chọn người kế | `forced_next` (Reset) nếu người đó còn sống; nếu không thì người sống kế theo chiều hiện tại. `forced_next` luôn bị xóa sau khi dùng | |
| Người bị loại giữa lượt | Đang có lượt: lượt kết thúc ngay, không bấm, Sabotage hủy. Người khác bị loại: lượt hiện tại không đổi | Ví dụ: Gunman, Trap giết người |
| Hết trận | Còn ≤ 1 người sống thì phát `MatchEnded` ngay (kể cả giữa vòng). Hòa (0 người) về lý thuyết không xảy ra vì mỗi hành động chỉ loại một người; `winner = -1` nếu gặp | GS 2.3 luật hòa chưa dùng tới |
| Hết giờ lượt | `timeout_policy = random_press`: tự bấm ngẫu nhiên cho đủ số lần (có thể dính mìn). `lose_life`: mất 1 mạng rồi qua lượt, không bấm. `turn_seconds <= 0`: không giới hạn. Máy có `time_limit_s` (Wire 20 giây) thì lấy số nhỏ hơn | Phát `TurnTimeout` |
| Event Infant | Gắn `infant_attack`; trong lúc chờ, mọi lệnh bấm/dùng thẻ bị chặn (`infant_pending`) và đồng hồ lượt dừng. Lệnh `infant_response {in_time}` hoặc quá `event.infant_seconds` (mặc định 3 giây) thì phân định sống/chết | `balance.json` mục `event` |
| Người chết | Mọi lệnh bị từ chối `dead`, trừ `ghost_whisper`, `ghost_bet`, `gesture` | T-401 |
| Ghost cược | Lệnh `ghost_bet {target}` vào người còn sống; đổi được, mỗi lần cách nhau `ghost.bet_cooldown_seconds` | Chỉ thống kê. Lỗi: `not_ghost`, `bad_bet_target`, `bet_cooldown` |
| Ghost thì thầm | Lệnh `ghost_whisper` trong lúc TURN; mỗi vòng `ghost.whispers_per_round` lần (mặc định 1), phát `GhostWhisper {player, target}` công khai | Chỉ hiệu ứng thẩm mỹ lên người đang giữ lượt, không đổi mìn/thẻ/kết quả. Lỗi: `not_ghost`, `no_whispers_left`, `wrong_phase` |

## Máy Jaw (T-102)

| Tình huống | Cách chốt | Ghi chú |
|---|---|---|
| Số nút, số mìn | Lưới `jaw.rows × jaw.cols` (mặc định 3×6), `jaw.mines` mìn | GS 12G: chưa đếm chính xác trong video |
| Độ khó | `jaw.extra_mines`: Khó +1 mìn, Cực khó +2 mìn; Thoải mái giống Bình thường (1 mìn là ít nhất) | Các máy khác vẫn dùng hệ số `difficulty` |
| Mìn thêm cuối trận | Còn ≤ `jaw.endgame_extra_mine_at` người sống thì +1 mìn lúc reset vòng | Mặc định 2: trận 2 người luôn 2 mìn |
| Số mìn tối đa | Luôn còn ít nhất 1 nút an toàn lúc reset | |
| Bấm mìn | `damage = 1`, vòng kết thúc, nút hiện là mìn | Rescue/Trap do RuleEngine xử lý trên `TurnResult` |
| Lệnh sai | `valid = false`, state máy không đổi | |
| Mix-Up | Hoán vị vai trò mìn/an toàn giữa các nút **chưa bấm**; nút đã bấm giữ nguyên; xóa Scan/Hint đã có | GS 12G mô tả "xáo vị trí mọi nút" nên có thể khác; đổi ở `_mix_up()` |
| Sabotage | Thêm 1 mìn vào nút chưa bấm và chưa là mìn; hết chỗ thì không làm gì; mất khi reset vòng | Thời điểm "sau lượt bạn" do RuleEngine quyết |
| Removal | Gỡ 1 mìn chưa nổ ngẫu nhiên, chỉ khi còn ≥ 2 mìn; ai đang biết nút đó là mìn thì thấy nó thành an toàn | |
| Scan | Chọn ngẫu nhiên một nút **chưa bấm** (có thể là mìn), ưu tiên nút người dùng chưa biết (Hint cũng vậy); chỉ người dùng thấy | |
| Hint | Chọn ngẫu nhiên một mìn chưa nổ; chỉ người dùng thấy | |
| Hết hạn Scan/Hint | Xóa ở `begin_turn` của lượt kế tiếp và khi Mix-Up | |
| Reverse | Máy chỉ phát `DirectionChanged` với chiều mới (đảo chiều lượt quanh bàn); RuleEngine ghi vào `RoundState.direction` | |
| Thẻ nào do máy xử lý | `supports_card` chỉ liệt kê thẻ máy tự áp; thẻ cấp luật (Silence, Pass...) do RuleEngine | Thẻ nào chia cho máy nào do `cards.json` (T-103) |

## Máy Wire

| Tình huống | Cách chốt | Ghi chú |
|---|---|---|
| Đi tắt sang nhánh dây bên cạnh | Vòng chỉ bám đoạn dây trong ±`wire.max_skip` quanh tiến độ hiện tại; băng ngang góc nhọn sang nhánh kia là chạm dây | Cắt góc nhỏ khi đi dọc dây vẫn được |
