# HANDS OVER — Đặc tả gameplay để làm bản clone (v2)

Game gốc: **HANDS OVER** của ArtDock. Steam Early Access (phát hành 13/11/2026), PC Windows, co-op/PvP kinh dị kiểu party, 2–5 người.
Tài liệu này để Claude dựng code; CLI (Antigravity) chỉ được gọi để tạo ảnh.

Thay đổi so với v1: đã có thêm kết quả tra cứu của Codex CLI (có web search). Phát hiện lớn nhất: **game không chỉ có một thiết bị**. Nó có nhiều "máy" khác nhau (Jaw, Box/Glove, Doll, Buzz Wire...) và mỗi vòng/trận chơi trên một máy. v1 chỉ mô tả máy hàm răng, nên phần cấu trúc đã được viết lại.

---

## 0. Cách đọc (QUAN TRỌNG)

| Nhãn | Ý nghĩa |
|---|---|
| **[XÁC NHẬN]** | Có nguồn công khai (Steam store/API, patch notes, guide Steam, guide demo, bài báo). Nguồn ghi ở mục 14 |
| **[SUY LUẬN]** | Suy từ các chi tiết đã xác nhận |
| **[ĐỀ XUẤT]** | Không ai công bố. Là thiết kế bù do tài liệu này đề xuất để game chạy được. Người làm game được tự chỉnh |

Giới hạn trung thực:
- Mọi **[XÁC NHẬN]** của v2 đến từ báo cáo của Codex kèm link. **Claude chưa tự mở lại từng link**. Riêng 26 thẻ đã đối chiếu với guide Kosgames mà Claude tự đọc ở v1; hai nguồn khớp nhau.
- Chưa ai chạy game thật. Các con số cân bằng (số vòng, thời gian lượt, số nút, số mìn, số thẻ) **không được công khai**, đều là [ĐỀ XUẤT].
- Cần mua hoặc chơi thử demo để chốt các số này. Xem mục 13.

Bản quyền: chỉ clone **cơ chế**. Dùng **tên game, tên nhân vật, hình, âm thanh, chữ riêng**. Không sao chép asset hay văn bản của bản gốc. Tên thẻ và tên máy dưới đây là tên chức năng; khi làm thật nên đặt tên riêng.

---

## 1. Tổng quan

- **Thể loại [XÁC NHẬN]:** party horror, góc nhìn thứ nhất, nhiều người, chuột + bàn phím. Steam ghi cả online PvP và online co-op.
- **Bối cảnh [XÁC NHẬN]:** cả nhóm ngồi quanh **một cái bàn** trong căn phòng kiểu nhà kho/chuồng trại (rơm, gỗ thô) do một nhân vật dẫn trò mặc tạp dề chủ trì. Có thêm khu vực lấy cảm hứng từ phim *Signs* (cập nhật 25/11).
- **Ý tưởng cốt lõi [XÁC NHẬN]:** các trò chơi "vô hại" bị bóp méo thành tàn nhẫn (cá sấu nha sĩ, đồ chơi vặn dây, đèn đỏ đèn xanh...). Ai thua mất **tay** hoặc **mạng**.
- **Mục tiêu [XÁC NHẬN]:** là người **cuối cùng còn ở lại bàn**. Dù gọi co-op, thực chất là đấu với nhau: lừa, phá ngầm, liên minh tạm.
- **Số người [XÁC NHẬN]:** 2–5. Đủ 5 người trong phòng là một thành tựu.
- **Thoại [XÁC NHẬN]:** có voice chat trong game (SDK Vivox, có biểu tượng micro trên đầu nhân vật). Voice được xem là "một nửa trò chơi" vì bluff bằng lời. Clone có thể dùng Discord ở MVP.
- **Tính bền [XÁC NHẬN]:** chấn thương được giữ đến hết trận. Mất một tay **vẫn chơi tiếp được**.
- **Người bị loại [XÁC NHẬN một phần]:** thành **"ghost"** (bóng ma), ở lại xem. Ghost chưa có hoạt động thật sự (xem mục 8).

## 2. Cấu trúc trận

### 2.1 Phòng chờ **[XÁC NHẬN]**
Khách vào hoặc được mời, bấm **READY**, host bắt đầu khi tất cả sẵn sàng. Có Host/Client. Phòng riêng và mời bạn bè qua Steam. Fan wiki nói có mã phòng 6 ký tự và hàng đợi công khai **[CHƯA KIỂM CHỨNG]**.

### 2.2 Vòng lặp một vòng (round)
**[XÁC NHẬN]** ba nhịp: (1) chia bài và chuẩn bị, (2) pha máy, (3) phá ngầm và kết toán.

Chi tiết **[XÁC NHẬN từ guide demo]**:
- Đầu vòng mỗi người được chia một bộ thẻ.
- Lựa chọn **KEEP**: giữ thẻ còn lại và bù thêm cho đủ. **REPLACE**: bỏ thẻ còn lại và chia bộ mới.
- Máy chọn **người đi đầu ngẫu nhiên**.
- Thẻ chỉ chơi được **trong lượt của mình, trước khi bấm nút**.
- Bấm an toàn: lượt chuyển sang người kế. Bấm sai: mất một mạng hoặc một tay.

### 2.3 Sơ đồ trạng thái **[ĐỀ XUẤT]**

```
LOBBY -> MATCH_START -> [ROUND_START]
ROUND_START:
   host reset máy, chia/ bù thẻ (KEEP/REPLACE), chọn người đi đầu
   -> TURN loop:
        CARD_PHASE   (người đến lượt dùng thẻ, trừ khi bị Silence)
        ACTION_PHASE (thao tác với máy theo luật của máy đó)
        RESOLVE      (trừ mạng/tay, kích sự kiện, kiểm tra loại người)
        -> hết vòng? -> ROUND_END
ROUND_END: ai bị loại thành ghost; còn >=2 người -> ROUND_START mới
MATCH_END: còn 1 người -> thắng. Hiện kết quả, chơi lại
```

Các số **[ĐỀ XUẤT]** (chưa ai công bố): mỗi người **3 mạng**, thời gian lượt **15 giây**, thẻ chia mỗi vòng **3**, tay tối đa **6**. Hòa (hai người chết cùng lúc): người **có nhiều mạng còn lại hơn trước lượt đó** thắng; bằng nhau thì người ngồi trước theo chiều lượt thắng.

### 2.4 Mạng sống và tay
- **[XÁC NHẬN]** Doll Machine mặc định **3 mạng** (cập nhật 25/11, có tùy chọn máu).
- **[XÁC NHẬN]** Máy Jaw: bấm sai thì hàm đóng lên **tay**; mất một tay vẫn chơi tiếp.
- **[CHƯA RÕ]** quan hệ giữa số tay nhìn thấy và số mạng.
- **[ĐỀ XUẤT] hợp nhất:** dùng **một biến `lives` (mặc định 3)** cho mọi máy. Hiển thị nhân vật: mất mạng thứ 1 và 2 thì mất lần lượt hai bàn tay (băng gạc, tay trống), mạng thứ 3 thì bị loại. Cách này khớp với "mất một tay vẫn chơi tiếp" và dùng lại được cho Doll/Buzz Wire.

## 3. Các máy (machine) — thay đổi quan trọng nhất so với v1

Mỗi máy là một module độc lập có chung giao diện (mục 3.6). Thẻ tác động lên máy qua giao diện đó.

| Máy | Trạng thái | Mô tả |
|---|---|---|
| **Jaw Machine** (hàm răng) | [XÁC NHẬN] | Lần lượt bấm răng/nút. Bản cơ bản có **một răng xấu**. Bấm sai thì hàm đóng lên tay người bấm. Có thể có nhiều nút mìn |
| **Box Machine / Glove Mode** (tay quay + găng) | [XÁC NHẬN] | Máy tay quay tích áp suất; nhắc tới găng đấm lò xo. Có thẻ Heal. Chuột phải làm tay quay quay nhanh hơn |
| **Doll Machine** (búp bê) | [XÁC NHẬN] | Trò phản xạ có tín hiệu đỏ/xanh. Có "coyote time" (khoảng nhân nhượng) ở các vòng đầu. 3 mạng mặc định |
| **Buzz Wire** (vòng dây) | [XÁC NHẬN] | Dẫn vòng dọc dây không chạm. Thêm ngày 25/11, nhiều màn puzzle và mức độ khó |
| **Thử thách ghi nhớ chuỗi** | [CHƯA KIỂM CHỨNG] | Chỉ ArtDock mô tả với báo chí: vài giây nhớ chuỗi, rồi kiểm lỗi. Chưa rõ đã phát hành |
| **Thiết bị "đặt mặt vào"** | [CHƯA KIỂM CHỨNG] | Chỉ có mô tả xem trước: đặt mặt trước một thiết bị có thể sập |

Mức độ khó **[XÁC NHẬN]**: từ "thoải mái" (relaxed) đến "cực đoan" (extreme); có "health modifiers".

### 3.1 Jaw Machine — thiết kế cài đặt **[ĐỀ XUẤT]**
- **N = 8 răng** (nút), **M = 1 mìn** ban đầu (`buttons[i] ∈ {UNPRESSED, PRESSED_SAFE, MINED}`).
- Mìn đặt ngẫu nhiên khi reset vòng, do host giữ, **không gửi cho client**.
- Người đến lượt chọn răng, bấm: an toàn thì răng lún và qua lượt; mìn thì hàm đóng, trừ mạng, **vòng kết thúc** (khớp Rescue: nếu mìn thì "vòng kết thúc").
- Sau vòng: reset hàm, mìn mới. Ghi `mines_this_round` để thẻ Sabotage/Removal chỉnh.
- Mẹo của người chơi (guide): sau lần bấm an toàn thứ hai xác suất dính tăng nhanh. Mô hình trên cho đúng hiệu ứng đó.
- Leo thang: còn 2 người thì tăng M lên 2 hoặc giảm giờ lượt còn 10 giây.
- "Hướng chạy" **[XÁC NHẬN]** của thẻ Reverse: nguồn chỉ nói "đảo chiều di chuyển của cơ cấu". **[ĐỀ XUẤT] chốt một cách hiểu để code không mơ hồ:** hướng chạy = **chiều thứ tự lượt quanh bàn** (xuôi hoặc ngược kim đồng hồ). Reverse đảo chiều này sau lượt người chơi thẻ, nên người vừa ngồi sau bạn có thể phải đi tiếp trước bạn.

### 3.2 Box Machine / Glove Mode **[XÁC NHẬN lõi, ĐỀ XUẤT con số]**
- Người đến lượt phải **quay tay quay đủ số click** để kết thúc lượt. **Mặc định thường là 6 click [XÁC NHẬN]**.
- Áp suất tăng theo từng click; khi vượt ngưỡng, găng bật ra và đấm người đang quay. Weaken/Strengthen đổi **độ căng và rủi ro nổ**.
- Chuột phải quay nhanh hơn **[XÁC NHẬN]**. Cân bằng 25/11: dễ thì áp suất lên nhanh hơn, khó thì chậm hơn (nghĩa là thang khó đảo so với trực giác; ghi lại, đừng đảo ngược khi làm).
- Nếu số click còn lại về 0 thì lượt tự qua **[XÁC NHẬN]**.

**[ĐỀ XUẤT] mô hình số:**
```
tension: float 0..100, bắt đầu 0 mỗi vòng
mỗi click: tension += base_gain * tension_multiplier
nổ: P(nổ) = clamp((tension - threshold) / 100, 0, 1) tại mỗi click
nổ -> găng đấm -> trừ 1 mạng, lượt kết thúc, tension về mức nền
clicks_required = 6 (Pressure +3, Relief -3, Transfer cộng clicks đã làm vào người kế)
```
Chỉnh qua `balance.json`: `threshold=40`, `base_gain=7`, mức Easy/Hard nhân 1.2/0.8.
Heal chỉ phát ra khi người chơi chưa đầy máu **[XÁC NHẬN]** và "ít rơi hơn Event" **[XÁC NHẬN]**.

### 3.3 Doll Machine **[XÁC NHẬN lõi, ĐỀ XUẤT chi tiết]**
- Phản xạ theo tín hiệu **đỏ/xanh**; vòng đầu có thời gian nhân nhượng (coyote time).
- **[ĐỀ XUẤT]** luật kiểu "đèn đỏ đèn xanh": búp bê quay lưng (xanh) thì được bấm/giữ nút tiến; búp bê quay mặt (đỏ) mà còn thao tác thì mất 1 mạng. Mỗi lượt có vài chu kỳ xanh-đỏ, thời lượng đỏ-xanh ngẫu nhiên do host.
- Coyote time: `grace_ms = 400` ở vòng 1–2, giảm 100 ms mỗi vòng, tối thiểu 0.
- Khó: rút ngắn chu kỳ, thêm tín hiệu giả.

### 3.4 Buzz Wire **[XÁC NHẬN lõi, ĐỀ XUẤT chi tiết]**
- Điều khiển vòng bằng chuột dọc đường dây cong, chạm dây thì mất 1 mạng và hiện hoạt ảnh giật điện.
- Nhiều "puzzle" (đường dây khác nhau), mỗi puzzle có độ khó.
- **[ĐỀ XUẤT]** mỗi lượt một người chạy một đoạn dây giới hạn thời gian; mạch ngắt thì chuyển người sau. Dây đặt trước bằng dữ liệu (danh sách điểm), thêm puzzle không sửa code.

### 3.5 Thử thách ghi nhớ chuỗi **[ĐỀ XUẤT, tuỳ chọn]**
SIMON bốn màu: chuỗi dài dần 3, 4, 5...; sai hoặc quá 8 giây thì mất 1 mạng. Người khác có thể "gây nhiễu" (đèn nháy, tiếng ồn) bằng thẻ hoặc Event. Làm sau cùng.

### 3.6 Giao diện chung của máy **[ĐỀ XUẤT]**
```
abstract Machine:
  reset_round(rng, round_index, player_count)
  begin_turn(player)            # chuẩn bị cho người đến lượt
  handle_input(player, input)   # trả về TurnResult {safe, damage, ended_round, events[]}
  apply_card_effect(card, ctx)  # máy tự biết thẻ nào áp dụng cho nó
  supports_card(card) -> bool
  public_view() / private_view(player)   # private chứa Scan/Hint
  serialize()
```
Mỗi thẻ khai báo `machines: [JAW, BOX, DOLL, WIRE]` để biết dùng được ở máy nào. Thẻ không áp dụng được thì **không chia** cho máy đó.

## 4. Chọn máy cho trận **[ĐỀ XUẤT]**
Nguồn không nói máy được chọn thế nào. Đề xuất: host chọn chế độ ở phòng chờ **hoặc** "xoay vòng": vòng 1 là máy A, vòng 2 máy B... theo danh sách. Mặc định cho MVP: **chỉ Jaw Machine**, thêm Box, Doll, Buzz Wire sau.

## 5. Thẻ Ảnh Hưởng (Influence Cards)

Danh mục demo có **20 thẻ**, bản Early Access có **26 thẻ** (6 thẻ Glove) **[XÁC NHẬN]**. Tên trong ngoặc là tên cũ của thẻ trong demo **[XÁC NHẬN]**. Khi làm bản clone, nên đặt tên thẻ riêng thay vì dùng lại cả hai bộ tên.

### 5.1 Chia và giữ thẻ
- **[XÁC NHẬN]** KEEP / REPLACE đầu vòng (xem 2.2). Thẻ chơi trong lượt của mình, trước khi thao tác máy.
- **[CHƯA RÕ]** số thẻ mỗi lần chia, giới hạn tay, số bản mỗi thẻ, độ hiếm.
- **[ĐỀ XUẤT]** chia sao cho tay đạt **3 thẻ**; KEEP thì bù cho đủ 3, REPLACE thì bỏ hết và rút 3; tay tối đa **6**; mỗi lượt dùng tối đa **2 thẻ** (`max_cards_per_turn`). Rút theo **trọng số** (xem 5.5).

### 5.2 Bảng thẻ (hiệu ứng [XÁC NHẬN])

**Tấn công / phá ngầm**
| Thẻ | Hiệu ứng |
|---|---|
| **Event** | Tung một sự kiện ngẫu nhiên, vô hại hoặc chết người, có thể trúng chính bạn: (a) người cuồng bắn chết một người ngẫu nhiên; (b) nhện bò khắp mọi người, vô hại; (c) một đứa trẻ tấn công người ngẫu nhiên, người đó phải bấm **F** nhanh để sống. Danh sách còn đang mở rộng |
| **Double Turn** (Double) | Người kế bấm **hai** nút trong lượt. Không cộng dồn |
| **Sabotage** | Thêm một nút mìn sau lượt của bạn. Mìn thêm hết hạn khi hết vòng |
| **Trap** | Người kế có thể mất một tay khi bấm nút an toàn. Một lượt, không cộng dồn. Demo: 20%. EA: "cộng 20% vào tỉ lệ gốc" (tỉ lệ gốc chưa rõ) |
| **Silence** | Người kế không dùng được thẻ trong lượt; vẫn dùng được Cleanse |
| **Bound** (Leashed) | Người kế không thể bỏ lượt, và thẻ bỏ lượt của họ vô hiệu |
| **Steal** | Lấy một thẻ ngẫu nhiên của một đối thủ ngẫu nhiên. Không có thẻ để lấy thì không làm gì |
| **Shuffle** (Redraw) | Mọi đối thủ đổi thẻ trong tay thành thẻ ngẫu nhiên, giữ nguyên số lượng |

**Phòng thủ / thông tin**
| Thẻ | Hiệu ứng |
|---|---|
| **Scan** | Chỉ bạn thấy trạng thái một nút ngẫu nhiên, đến hết lượt |
| **Hint** | Chỉ bạn thấy một nút mìn, đến hết lượt |
| **Rescue** (Save) | Bảo vệ lần bấm kế tiếp một lượt. Nếu nút đó là mìn, cơ cấu trục trặc **nhưng vòng vẫn kết thúc**. *[CHƯA RÕ]* nguồn không nói người bấm có mất mạng không. **[ĐỀ XUẤT]** hiểu là: **không mất mạng**, nhưng vòng kết thúc và mìn bị lộ. Rescue chỉ hao khi nút bấm là mìn, nút an toàn thì thẻ vẫn còn hiệu lực đến hết lượt |
| **Cleanse** | Gỡ mọi hiệu ứng xấu; mìn không bị gỡ |
| **Pass** | Kết thúc lượt ngay |
| **Removal** (Purify) | Gỡ một mìn nếu còn ít nhất hai |
| **Heal** *(Glove)* | Hồi một mạng. Đầy máu thì không được chia |

**Kiểm soát bàn**
| Thẻ | Hiệu ứng |
|---|---|
| **Mimic** | Sao chép thẻ vừa được người khác chơi. Không có thẻ trước đó thì mất không công. Không chép được Mimic |
| **Reset** | Đặt lại thứ tự, chọn ngẫu nhiên người kế (có thể là bạn) |
| **Mix-Up** (Shuffle ở demo) | Xáo vị trí các nút nhưng giữ nguyên trạng thái từng nút. Nút chưa bấm giữ chỗ |
| **Reverse** | Đảo hướng chạy của cơ cấu sau lượt bạn |
| **Return** | Thẻ kế tiếp bạn chơi quay về tay. Không dùng với chính nó và Event |
| **Replacement** (Swap) | Đổi mọi thẻ còn lại của bạn thành thẻ ngẫu nhiên (thẻ này đã bị dùng) |

**Glove Mode**
| Thẻ | Hiệu ứng |
|---|---|
| **Pressure** | +3 click cần để xong lượt (thường 6→9). Một lượt, không cộng dồn |
| **Relief** | −3 click (6→3). Về 0 thì lượt tự qua |
| **Weaken** | Giảm độ căng và rủi ro ngay; giảm kéo dài sau khi chuyển lượt |
| **Strengthen** | Tăng độ căng sau khi chuyển lượt, kéo dài đến hết vòng |
| **Transfer** | Cộng số click bạn đã làm trong lượt vào số click người kế phải làm |

Ghi chú **[CHƯA RÕ]**: mô tả Mix-Up ("xáo vị trí" nhưng "nút chưa bấm giữ nguyên chỗ") tự mâu thuẫn. **[ĐỀ XUẤT]**: hoán vị **vai trò** của các nút **chưa bấm** (nút nào là mìn, nút nào an toàn), còn nút đã lún giữ nguyên. Tác dụng: làm vô hiệu mọi thứ người chơi đã biết từ Scan/Hint, và thẻ này là đối trọng của hai thẻ thông tin. Nếu nhìn video thấy khác, sửa lại mục này.

### 5.3 Quy tắc giải quyết (thứ tự) **[ĐỀ XUẤT]**
1. Thẻ chơi ở CARD_PHASE của người đang có lượt, tối đa `max_cards_per_turn`.
2. Bị Silence thì không chơi thẻ, trừ Cleanse.
3. Hiệu ứng gắn "người kế tiếp" ghi vào `effects` của họ, hết hạn khi **lượt của họ kết thúc**.
4. Hiệu ứng cùng loại **không cộng dồn**: kích lần hai thì bỏ qua.
5. Mimic đọc `last_played_card`; Return bật cờ `return_next_card`.
6. Khi thao tác máy: Rescue, rồi Trap, rồi hậu quả của mìn/áp suất.
7. Event: **host** tung kiểu sự kiện và mục tiêu, phát kết quả cho mọi máy.
8. Tình huống nguồn không nói (Bound + Pass, người chết giữa lúc Double Turn, Rescue có tiêu hao khi nút an toàn không): chốt trong `RULES.md` và ghi chú.

### 5.4 Người chơi bị loại giữa lúc có hiệu ứng **[ĐỀ XUẤT]**
Hiệu ứng nhắm người kế tiếp tìm **người sống kế tiếp** theo chiều hiện tại; người chết bị bỏ qua và hiệu ứng chuyển cho người sống kế đó.

### 5.5 Trọng số rút thẻ **[ĐỀ XUẤT]**
| Nhóm | Thẻ | Trọng số |
|---|---|---|
| Thông tin | Scan, Hint | 8 |
| Phòng thủ | Pass, Cleanse, Rescue | 6 |
| Kiểm soát | Reverse, Mix-Up, Reset, Return, Mimic, Bound, Silence, Double Turn | 5 |
| Mạnh | Steal, Shuffle, Replacement, Removal, Sabotage, Trap | 3 |
| Rất mạnh | **Event** | 2 (Heal còn **ít hơn Event** theo patch 25/11) |
Thẻ chỉ chia khi `supports_card(card)` đúng với máy hiện tại.

## 6. Dữ liệu cần có **[ĐỀ XUẤT]**

```
PlayerState: id, name, seat, lives, hands_lost, cards[], alive, ghost,
             effects[] (Silence, Bound, DoubleTurn, Trap, RescueShield, ...)
RoundState:  round_index, machine_id, direction, active_player,
             last_played_card, extra_mines, turn_timer
MatchState:  settings{machine, difficulty, lives, timer}, players[], rng_seed
```
Quy tắc đã xác nhận: Sabotage không mang sang vòng sau; Cleanse không gỡ mìn; hiệu ứng "một lượt" không cộng dồn.

## 7. Độ khó và tùy chọn phòng **[XÁC NHẬN + ĐỀ XUẤT]**
- **[XÁC NHẬN]** có modifier độ khó từ relaxed đến extreme và tùy chọn máu (Doll mặc định 3 mạng).
- **[ĐỀ XUẤT]** phòng chờ có: máy, mạng ban đầu (1–5), độ khó (4 mức), giờ lượt (10/15/20/không giới hạn), bật/tắt Event, bật/tắt Trap.

## 8. Ghost (người bị loại)
- **[XÁC NHẬN]** gọi là ghost; ở lại xem. Dev nói đang chuẩn bị hoạt động cho họ.
- **[CHƯA KIỂM CHỨNG]** fan wiki nói ghost ngồi trong suốt và có emote; người chơi gợi ý cược.
- **[ĐỀ XUẤT]** mỗi vòng, mỗi ghost được **một "lời thì thầm"**: hiệu ứng thẩm mỹ lên người đang giữ lượt (đèn nháy, tiếng thì thầm, bàn tay lạnh), **không trực tiếp** đổi mìn/thẻ/kết quả. Ghost có thể **cược** nhẹ vào ai sống tiếp để vẫn có việc, chỉ tính điểm thống kê, không ảnh hưởng thắng thua.
- Ghost chat riêng, không nghe người sống nếu tắt tùy chọn.

## 9. Nhân vật, bối cảnh, kinh dị **[XÁC NHẬN + ĐỀ XUẤT]**
- **[XÁC NHẬN]** căn phòng như nhà kho/chuồng trại, một người dẫn trò mặc tạp dề, một con mèo xuất hiện (cập nhật 26/11), skin mới cho ba nhân vật (Lucas, Garb, Lisa), khu mới lấy cảm hứng từ *Signs*.
- **[ĐỀ XUẤT]** làm **một phòng + một nhân vật dẫn trò** cho MVP. Đặt tên và tạo hình riêng. Thêm phòng cánh đồng bằng ánh sáng và vật cố định.
- Tín hiệu kinh dị cần làm: ánh sáng treo trên bàn, vùng ngoài ánh sáng gần như đen; nhịp tim tăng khi còn ít lựa chọn an toàn; tiếng kim loại khi máy hoạt động; im lặng ngắt trước khi bẫy nổ; băng gạc và tay trống trên avatar; ghế người chết còn vệt tối.

## 10. Mạng nhiều người **[ĐỀ XUẤT, vì nguồn không công bố]**
Nguồn chỉ nói có Host/Client, Steam lobby, mời bạn bè, READY, và voice Vivox. Không công bố chống gian lận hay cơ chế quyền sở hữu trạng thái. Đề xuất:

- **Host là nguồn sự thật** cho: vị trí mìn, bộ bài, thứ tự lượt, kết quả bẫy/áp suất, Event, mạng.
- **Client chỉ gửi yêu cầu** ("bấm nút #k", "dùng thẻ X", "quay tay quay"). Host kiểm tra (đúng lượt, có thẻ, không bị Silence, chưa hết giờ), rồi phát kết quả.
- **Thông tin riêng** (thẻ trong tay, Scan, Hint) chỉ gửi riêng cho người có quyền biết. Không bao giờ gửi vị trí mìn cho client.
- Mọi ngẫu nhiên (chia bài, Shuffle, Steal, Reset, Event, mìn) do **host** tung với seed riêng.
- Sự kiện quan trọng dùng kênh tin cậy; đồng bộ tư thế đầu/tay ở tần số thấp.
- Phòng chờ với mã phòng 6 ký tự; `GAME_VERSION` để từ chối client lệch phiên bản.
- Chuyển host/kết nối lại: nguồn nói client bị đá khi host rời. MVP làm giống vậy (host rời thì trận kết thúc).
- Voice: MVP dùng Discord ngoài game.

## 11. Giao diện và điều khiển
- **[XÁC NHẬN]** chuột + bàn phím; chuột phải trong Box Machine; phím **F** cho sự kiện đứa trẻ.
- **[ĐỀ XUẤT]** chuột nhìn quanh trong giới hạn ghế; click nút/thẻ; phím `1–6` chọn thẻ; `Space` kết thúc lượt; `Tab` xem danh sách người chơi.
- HUD: mạng và tay của mọi người, số thẻ trong tay từng người (không lộ loại), đồng hồ lượt, hướng chạy, thẻ vừa chơi ở giữa bàn (để Mimic/Return có nghĩa), biểu tượng micro khi ai nói.

## 12. Lộ trình dựng (làm tuần tự, mỗi bước chạy thử được)

Gợi ý: Godot 4 + GDScript có kiểu (có multiplayer cấp cao, dễ dựng cảnh hộp khối). Chọn engine và **không đổi giữa chừng**.

| GĐ | Việc | Xong khi |
|---|---|---|
| 1 | **Logic thuần, không đồ họa:** `Machine` (chỉ Jaw trước), bộ bài, KEEP/REPLACE, vòng lặp lượt, 20 thẻ nền, kiểm tra thắng | Test tự động + mô phỏng 1000 ván bot, không kẹt, không hòa vô hạn |
| 2 | Cảnh bàn 3D hộp khối: ghế, hàm răng, thẻ, camera ngồi | Chơi một mình thấy trọn vòng |
| 3 | Mạng 2–5 người, host quyết định, thông tin riêng | 2 và 5 instance thấy cùng trạng thái, mìn không lộ |
| 4 | Mạng sống/tay, ghost, kết thúc trận, chơi lại | Chơi trọn trận |
| 5 | Event (ba kiểu) và phím F, Silence/Bound/Trap đầy đủ | Đủ 20 thẻ chạy |
| 6 | Máy thứ hai: **Box Machine** + 6 thẻ Glove | Thẻ Glove chỉ chia khi ở Box |
| 7 | Máy **Doll** và **Buzz Wire**, độ khó | Chọn máy ở phòng chờ |
| 8 | Không khí, âm thanh, hoạt ảnh bẫy/mất tay, cân bằng, build | Bạn bè chạy được |

### Phân vai AI
**Claude** viết code; CLI **Antigravity** chỉ tạo ảnh. Chi tiết phân vai và quy trình ở `HANDOVER_DEV_SPEC.md`.

### Quy tắc làm việc đặt từ đầu
- Số cân bằng đặt trong `balance.json`, không viết cứng.
- Mỗi thẻ = dữ liệu + hàm hiệu ứng; thêm thẻ không sửa vòng lặp chính.
- Mô phỏng bot chạy được **trước** khi làm đồ họa; bot dùng để bắt luật hở (ví dụ vòng lặp thẻ vô hạn).
- Chữ hiển thị qua khóa dịch (en/vi) ngay từ đầu.

## 12A. Ví dụ một vòng Jaw Machine, từng bước **[ĐỀ XUẤT, dùng làm test mẫu]**

Bàn 3 người An, Bình, Chi, ghế theo chiều kim đồng hồ. Mỗi người 3 mạng, 3 thẻ. Jaw: 8 răng, 1 mìn ở răng số 5 (host biết, không ai khác biết).

1. Chia bài: An [Hint, Pass, Trap], Bình [Scan, Double Turn, Mimic], Chi [Silence, Rescue, Steal]. Mọi người chọn KEEP. Máy chọn An đi đầu.
2. Lượt An. CARD_PHASE: An dùng **Hint** (chỉ An thấy răng 5 là mìn). An dùng **Trap** lên Bình (Bình bị Trap một lượt). An bấm răng 2 (an toàn). Lượt chuyển cho Bình.
3. Lượt Bình, đang bị Trap. Bình dùng **Scan** (thấy răng 7 an toàn). Bình bấm răng 7 (an toàn), nhưng Trap kích hoạt với xác suất: Bình **mất một tay** (mất 1 mạng, còn 2). Vòng không kết thúc vì không bấm trúng mìn. Lượt chuyển cho Chi.
4. Lượt Chi. Chi dùng **Silence** lên An (lượt kế của An không dùng được thẻ). Chi bấm răng 1 (an toàn). Lượt về An.
5. An bị Silence nên không chơi được **Pass**. An bấm răng 8 (an toàn). Qua Bình.
6. Bình dùng **Double Turn** lên Chi (Chi phải bấm hai răng). Bình bấm răng 3 (an toàn).
7. Chi bấm hai răng. Răng 4 an toàn; răng 5 là mìn. Chi đã giữ **Rescue** nhưng chưa dùng trong lượt này nên **không** được bảo vệ. Hàm đóng, Chi mất 1 mạng (còn 2), **vòng kết thúc**.
8. ROUND_END. Không ai bị loại. Vòng mới: reset hàm, mìn mới, KEEP/REPLACE lại.

Test này kiểm các điểm dễ sai: hiệu ứng "người kế tiếp" ghi đúng người, Silence hết hạn sau lượt của họ, Trap không giết khi không bấm mìn, Double Turn buộc bấm hai răng, mìn kết thúc vòng, thẻ Rescue chưa dùng thì không có tác dụng.

## 12B. Bot để mô phỏng và chơi một mình **[ĐỀ XUẤT]**

Bot chạy ở host, dùng cùng đường nhập như người chơi (không "ăn gian" bằng quyền truy cập trạng thái nội bộ).

- **Bot ngẫu nhiên:** chọn thẻ hợp lệ ngẫu nhiên, bấm nút ngẫu nhiên chưa bấm. Dùng để chạy hàng nghìn ván tìm lỗi kẹt vòng và trạng thái không hợp lệ.
- **Bot cơ bản:** biết đếm xác suất `mìn còn lại / nút chưa bấm`; dùng thẻ thông tin khi có; dùng thẻ tấn công lên người ít mạng nhất; giữ Rescue khi xác suất dính ≥ 33%.
- **Bot bluff (tuỳ chọn):** gọi hàm "nói" ra một dòng chữ ngẫu nhiên để mô phỏng không khí; không ảnh hưởng luật.
- Chống kẹt: nếu một lượt quá giờ, bot tự bấm ngẫu nhiên. Mọi vòng phải kết thúc trong tối đa `2 * số_nút` lượt, nếu không là lỗi.

## 12C. Tiêu chí nghiệm thu từng phần **[ĐỀ XUẤT]**

| Phần | Pass khi |
|---|---|
| Vòng lặp lượt | 1000 ván bot, không ván nào kẹt, mỗi ván có đúng một người thắng |
| Thẻ | Mỗi thẻ có một test đơn vị theo bảng mục 5.2, cộng test tương tác (Mimic chép Steal, Return với Event, Cleanse qua Silence) |
| Thông tin riêng | Bắt gói tin của client: không có vị trí mìn, không có thẻ người khác |
| Mạng | 2 và 5 instance, host rời thì trận kết thúc gọn, client thứ 6 bị từ chối |
| Độ khó | Relaxed đến Extreme đổi đúng thông số trong `balance.json` |
| Ghost | Người chết không bấm được nút, không dùng thẻ, vẫn xem và nghe đúng quy tắc |

## 12D. Danh sách asset tối thiểu **[ĐỀ XUẤT]** (ảnh 2D do CLI tạo; còn lại dựng bằng khối hộp trong code hoặc lấy nguồn giấy phép rõ)
- Phòng: bàn tròn 5 ghế, đèn treo, tường và sàn gỗ/rơm (khối hộp là đủ cho MVP).
- Máy Jaw: đế, hàm trên/dưới, 8 răng có hoạt ảnh lún, hoạt ảnh hàm đóng.
- Thẻ: 26 mặt thẻ (icon + tên + mô tả ngắn), một mặt sau chung.
- Nhân vật: 5 avatar đơn giản có thay tay bị băng/tay trống, một nhân vật dẫn trò.
- Âm thanh: nhịp tim, kim loại đóng, nhấn nút, lật thẻ, tiếng thì thầm ghost, im lặng căng thẳng, hai tiếng nổ (súng, đứa trẻ) cho Event.
- UI: HUD mạng/tay, đồng hồ lượt, danh sách phòng chờ, bảng kết quả.
Mọi asset phải nguyên bản hoặc giấy phép rõ ràng, ghi `CREDITS.md`. Không dùng lại hình/âm của bản gốc.

## 12E. Video YouTube liên quan (đầu mối để chốt các số còn thiếu)

Đã tìm được các video thật về game (Restricted Mode của trình duyệt có thể ẩn bớt video khác):

| Video | Kênh | Độ dài | Ghi chú |
|---|---|---|---|
| [HANDS OVER Demo \| Review \| Tutorial](https://www.youtube.com/watch?v=8qEVvvWfqjg) | Mom's Secret Obsession | 30:30 | Chơi thử demo lần đầu, có tutorial; nên xem để chốt luật vòng đầu |
| [HANDS OVER (QZ5XPWoN0KI)](https://www.youtube.com/watch?v=QZ5XPWoN0KI) | Obit | 28:14 | Bộ ba chơi demo/bản đầu |
| [Реально ли выжить в Hands Over](https://www.youtube.com/watch?v=AcSnFjoj17A) | Game | 26:00 | Bản tiếng Nga, có phụ đề tự động tiếng Anh |
| [เกมดวงพี่ไม่ชอบเลย \| HANDS OVER](https://www.youtube.com/watch?v=Ug9yzgSCdrA) | LowGrade | 25:05 | Bản tiếng Thái |
| [Playing The Usual, Please - HANDS OVER](https://www.youtube.com/watch?v=rEhyqi7u7jo) | YanSlays | 3:14:10 (stream) | Dài, tìm đoạn HANDS OVER |
| [Fart Together & Hands Over, Demo Gameplay](https://www.youtube.com/watch?v=MfTmhvIvejg) | TamilboyGamers | 2:48:57 (stream) | Dài, tìm đoạn HANDS OVER |
| [HANDS OVER - Official Update Teaser Trailer](https://www.youtube.com/watch?v=fbM_X0nz9C8) | GAME PLUS | 0:25 | Teaser cập nhật |

**Trạng thái:** transcript không lấy được (API phụ đề trả rỗng, nút transcript không mở được; Codex CLI cũng không chạy được vì tài khoản không hỗ trợ model đã cấu hình). Thay vào đó đã **xem khung hình** video tutorial của Mom's Secret Obsession (8qEVvvWfqjg) ở khoảng 30 mốc thời gian. Kết quả ở mục 12F. Các video còn lại chưa xem khung hình.

## 12F. Quan sát từ khung hình video tutorial demo (Mom's Secret Obsession, 30:30)

Nhãn **[THẤY TRONG VIDEO]**: đọc trực tiếp từ hình/phụ đề trên màn hình. Video là bản **demo (tháng 10/2026)**, người quay chơi với 3 người khác qua mạng, chất lượng hình thấp nên nhiều con số nhỏ không đọc rõ. Mốc thời gian là giây trong video.

| Mốc | Thấy gì | Ý nghĩa cho clone |
|---|---|---|
| ~0:46 | Menu chính: **PLAY / SETTINGS / EXIT TO DESKTOP**, lời chào nói game còn đang phát triển, mời góp ý trên Steam/Discord | Menu giống mục 11 |
| ~2:10 | Settings có 4 tab: **GAME / AUDIO / VIDEO / LANGUAGE**. VIDEO: độ phân giải, tốc độ khung hình, VSync, toàn màn hình. AUDIO: thiết bị vào/ra (mic) | Cần tab ngôn ngữ ngay từ đầu; voice trong game dùng thiết bị mic |
| ~2:40 | **Phòng chờ:** bốn nhân vật bị **treo bằng dây** làm ô người chơi, mỗi ô có tên và dấu tick sẵn sàng; nút **READY**, **INVITE FRIEND**, **SETTINGS**, **LEAVE**; góc trên phải có **một mã 6 ký tự** (đọc khoảng "BF60F7", chưa chắc từng ký tự) | Xác nhận mã phòng 6 ký tự. Phòng chờ là cảnh, không phải menu phẳng |
| ~3:20 và ~3:50 | **Màn "CHOOSE CARDS 0/3":** hiện **5 thẻ** (Scan, Steal, Silence, Leashed, Mimic) kèm mô tả ngắn; người chơi **chọn 3** rồi bấm **CONFIRM**; sau đó hiện "waiting for other players" | **Đây là bước chia bài thật của demo: chọn 3 trong 5 thẻ được đưa.** Khác với đề xuất cũ "chia ngẫu nhiên" |
| ~4:20 | Ở đầu vòng thấy khung chat/log ghi **"<tên> used card <thẻ>"** và dòng "Welcome to the game" | Cần log sự kiện công khai khi dùng thẻ |
| ~4:20 đến 20:00 | HUD dưới trái: nhãn **"Do turn: SPACE"** kèm ô nhỏ có dạng "1-4"; dưới phải: **ba biểu tượng bàn tay có số** (nhìn như phím cử chỉ/emote 1 đến 3) | Phím SPACE gắn với lượt; có cử chỉ bàn tay nhanh |
| ~8:20 | Banner **"YOUR TURN"** kèm dòng nhỏ **"your turn ends in <số>"** (đồng hồ lượt đếm ngược, số không đọc rõ) | Xác nhận có **giờ lượt đếm ngược**, hiển thị cho người đến lượt |
| ~8:50 | Khi đến lượt, **hàm mở ra, lộ một lưới ô nút tối** (khoảng 4 cột, nhiều hàng) phía trong; người chơi thấy **bàn tay mình (dính máu)** đưa vào để bấm; răng ở viền | Jaw: lưới nút bên trong hàm, không phải răng đơn lẻ. **Số nút chưa đếm được** |
| ~11:40 | Một **lá thẻ nằm giữa mặt bàn** sau khi được dùng | Thẻ đã dùng đặt lên bàn (khớp đề xuất hiển thị thẻ vừa chơi) |
| ~12:00 | Có **vòng quay đang tải** trên bàn (đợi người chơi khác) | Có trạng thái chờ đồng bộ |
| ~26:40 | Phụ đề: người quay nói một người **"lost her second"** (đoán là **bàn tay thứ hai**), rồi hàm đóng và máy lộ ra các răng đỏ | Gợi ý **mỗi người có hai tay** và mất cả hai là bị loại, khớp đề xuất "mạng = tay" ở mục 2.4. *Mới là bằng chứng yếu* |
| suốt video | Ba người chơi hiện tên trên đầu (kèm biểu tượng mic), ngồi quanh bàn tròn gỗ có **vành kim loại**, hàm đặt giữa bàn | Bàn tròn, 4 ghế trong demo |

### Điều chỉnh spec sau khi xem video
1. **Chia bài (mục 2.2, 5.1): đổi từ "chia ngẫu nhiên" sang "chọn 3 trong 5".** Mỗi người nhận 5 thẻ gợi ý, chọn 3, bấm CONFIRM; chờ mọi người xong mới bắt đầu. Nguồn cũ nói KEEP/REPLACE có thể là bước **sau**, giữa các vòng (thẻ còn lại giữ hay đổi). **[ĐỀ XUẤT]** ghép: vòng đầu chọn 3/5; từ vòng sau, KEEP thì bù cho đủ 3 từ 5 thẻ mới, REPLACE thì bỏ hết và chọn lại 3/5.
2. **Giờ lượt:** có đồng hồ "your turn ends in N" ở banner YOUR TURN. Giữ `turn_timer` trong `balance.json`, hiển thị dưới banner.
3. **Jaw:** thiết kế lại theo **lưới nút** (ví dụ 4×N) nằm trong hàm mở ra, thay vì "8 răng thẳng hàng" ở mục 3.1. Răng chỉ là viền trang trí và là thứ cắn xuống khi trúng mìn. **[ĐỀ XUẤT]** lưới 4×3 = 12 nút, 1 mìn đầu, vì chưa đếm được số thật.
4. **Phòng chờ dạng cảnh:** bốn ô treo dây, mã phòng 6 ký tự, READY, INVITE FRIEND.
5. **Log công khai** khi dùng thẻ: "<tên> used card <thẻ>".
6. **Điều khiển:** phím SPACE gắn với hành động của lượt; hai tay là biểu tượng sinh mạng. **[CHƯA RÕ]** chính xác SPACE là bấm nút, chốt lượt hay mở hàm.

## 12G. Quan sát thêm từ ba video khác và teaser (xem khung hình)

Nguồn: Obit (bản Indonesia, QZ5XPWoN0KI), "Game" (bản Nga, AcSnFjoj17A), LowGrade (bản Thái, Ug9yzgSCdrA), teaser cập nhật (fbM_X0nz9C8). Tất cả là bản chơi Jaw Machine; **không** video nào có Box/Doll/Buzz Wire ngoài teaser.

| Phát hiện | Chi tiết | Độ chắc |
|---|---|---|
| **Phím điều khiển** | Không cầm thẻ: **SPACE** = bắt đầu/thực hiện lượt, **TAB** = lấy thẻ ra xem, **1–4** = làm cử chỉ. Đang cầm thẻ: **A/D** = đổi thẻ, **LMB** = dùng thẻ, **TAB** = cất thẻ | [THẤY TRONG VIDEO], rõ ở bản Nga và Indonesia |
| **Số thẻ chọn đầu vòng thay đổi** | Màn chọn thẻ hiện **3/3** (Indonesia) và **2/2** (Nga). Luôn đưa **5 thẻ** để chọn, và **có thể trùng** (Indonesia có hai thẻ Cleanse trong 5 thẻ) | [THẤY]. Số thẻ phải chọn có thể đổi theo vòng, cài đặt phòng, hoặc số thẻ còn trong tay. Cho `cards_to_pick` là tham số |
| **Mix-Up đã đọc được mô tả** | "Xáo vị trí của **tất cả** các nút mà **không đổi trạng thái** của chúng" (bản Nga) | [THẤY]. Quy tắc nền là xáo vị trí; phần "nút chưa bấm giữ chỗ" của guide Kosgames chưa khớp. Đề xuất của mục 5.2 vẫn là một cách hiểu, đừng coi là chắc |
| **Trap 20% ở bản demo** | Mô tả thẻ Trap trong bản Nga: người kế bấm nút an toàn thì **mất tay với xác suất 20%**, hiệu ứng **chỉ một lượt, không cộng dồn** | [THẤY], khớp catalog demo |
| **Removal** | "Gỡ **một** nút mìn" (bản Nga) | [THẤY] |
| **Reverse** | "Đổi chiều chạy của cơ cấu" (bản Nga), "Balik arah: membalik arah gerak mekanisme" (bản Indonesia) | [THẤY] |
| **Steal** | "Bạn sẽ lấy một thẻ ngẫu nhiên từ một đối thủ ngẫu nhiên" | [THẤY] |
| **Thông báo khi lấy trộm** | Dòng thông báo kiểu "Bạn đã lấy cắp <tên thẻ>" cho **người bị lấy** thấy tên thẻ bị mất (Indonesia: "Kamu mencuri ...") | [THẤY]. Cần log riêng tư cho người ăn trộm |
| **Log sự kiện** | Khung nhỏ góc trên trái liệt kê "<tên> dùng thẻ <tên thẻ>", tên thẻ **tô màu** theo loại. Có cả trong bản Thái | [THẤY] |
| **Banner lượt** | "GILIRANMU" / "ВАШ ХОД" / "ตาของคุณ" kèm đồng hồ đếm ngược nhỏ bên dưới (số khoảng hai chữ số, không đọc chắc; có vẻ **30 đến 50 giây**) | [THẤY], con số CHƯA CHẮC |
| **Lưới nút của Jaw** | Khi hàm mở, lưới nút tối nằm trên đường ray, khoảng **6 đến 7 cột × 3 đến 4 hàng** (≈18 đến 28 nút) | [THẤY] nhưng **chưa đếm chính xác** |
| **Nút mìn có màu** | Một người hỏi "Có nút nào màu đỏ không?" khi dùng thẻ thông tin: nút bị lộ **hiện đỏ** | [THẤY] (qua phụ đề) |
| **Kết thúc trận** | Màn "**<TÊN> menang!**" ("<TÊN> thắng!") với nhân vật thắng giơ nắm đấm ở giữa; đoạn chữ nhỏ về việc host điều khiển; hai nút **"KE LOBI" (về phòng chờ)** và **"MENU UTAMA" (menu chính)**; góc trên phải có **đếm ngược tự về phòng chờ (khoảng 9 giây)** | [THẤY] |
| **Cử chỉ** | Bốn biểu tượng bàn tay ở góc dưới phải, phím 1 đến 4 (ngón tay, bàn tay mở...). Người khác thấy cử chỉ trên nhân vật | [THẤY] |
| **Biểu tượng micro** | Tên người chơi trên đầu kèm biểu tượng micro khi họ đang nói | [THẤY] |
| **Teaser: cánh đồng ngô ban đêm** | Bàn gỗ tròn ngoài đồng ngô, đèn lồng gắn cột, bầu trời đêm sương | [THẤY], khớp bản cập nhật "Signs" |
| **Teaser: Buzz Wire** | Một sợi dây **phát sáng đỏ** uốn lượn nối hai trụ trên hộp thiết bị, người chơi cầm vòng đi dọc dây; có dây điện rối xung quanh | [THẤY] |

### Điều chỉnh thêm vào spec
- **Phím:** dùng đúng bộ phím trên (SPACE, TAB, A/D, LMB, 1–4) cho bản clone.
- **Chọn thẻ:** màn chọn có `offered = 5`, `pick = cards_to_pick (2 hoặc 3)`. Cho phép trùng thẻ trong 5 thẻ.
- **Kết thúc trận:** màn thắng, nút về phòng chờ/menu, tự về phòng chờ sau khoảng 9 giây.
- **Log:** log sự kiện công khai màu theo loại thẻ, cộng log riêng cho Steal.
- **Lưới Jaw:** dùng lưới 6×3 = 18 nút làm mặc định tạm; cấu hình `rows`, `cols`.

### Vẫn chưa đọc được từ video
Số nút và số mìn chính xác; số giây của giờ lượt; số vòng mỗi trận; hình phạt cụ thể khi hết giờ; màn kết thúc trận; luật của các thẻ ngoài mô tả ngắn. Muốn chốt phải xem **video dài hơn ở độ phân giải cao**, hoặc người dùng tự chơi demo (Steam app 5224010) và ghi lại.

**Cách xem nhanh để chốt số (mỗi video nên ghi lại):** số nút và số mìn ở vòng đầu; có giới hạn tay không; thời gian lượt; sau mỗi vòng điều gì thay đổi; ghost làm được gì; người dẫn trò nói gì; kết thúc trận hiện gì. Chép vào mục 13 rồi đổi nhãn.

## 13. Việc cần xác minh khi chơi thử hoặc có thêm nguồn
Nguồn công khai **không** nói:
1. Số vòng mỗi trận, thời gian lượt và hình phạt hết giờ theo từng máy, luật hòa.
2. Số răng/nút và số mìn mặc định của Jaw; mìn tăng theo vòng hay theo số người ra sao.
3. Số thẻ mỗi lần chia, giới hạn tay, số bản mỗi thẻ, độ hiếm, trọng số rút.
4. Tỉ lệ gốc của Trap ở Early Access; chi tiết Mix-Up.
5. Ngưỡng áp suất, mức tăng mỗi click, luật reset của Box Machine.
6. Luật chi tiết Doll (chu kỳ, điểm) và Buzz Wire (tính điểm, thất bại).
7. Khả năng thật của ghost.
8. Danh sách Event đầy đủ, xác suất; danh sách phòng và nhân vật.
9. Chọn máy: host chọn hay xoay vòng.
10. Mã phòng, matchmaking công khai, quyền sở hữu trạng thái, chống gian lận.

Khi có dữ liệu thật, sửa mục tương ứng và đổi nhãn [ĐỀ XUẤT] thành [XÁC NHẬN].

## 14. Nguồn (qua tra cứu Codex, Claude chưa mở lại từng link; chỉ ghi để tra khi cần)
- Steam game: store.steampowered.com/app/4661070 (id chính). 4787260 là playtest đóng, chuyển hướng về game chính. 5224010 là demo.
- Steam Store API (cc=us) của 4661070: online PvP/co-op.
- Patch 25/11 (build 26922896): Buzz Wire, Box Machine, Doll Machine, khu *Signs*, skin Lucas/Garb/Lisa, Heal ít rơi hơn Event, 3 mạng mặc định ở Doll. SteamDB: steamdb.info/patchnotes/26922896
- Steam card guide: steamcommunity.com/sharedfiles/filedetails/?id=3840583674 (26 thẻ, theo file game)
- Guide hướng dẫn demo và danh mục demo 20 thẻ: indietome.com/games/hands-over/guide và /cards
- Steam Early Access guide: steamcommunity.com/sharedfiles/filedetails/?id=3840864783
- Bài báo/xem trước: tech.yahoo.com (IGN, mô tả thử thách ghi nhớ và thiết bị đặt mặt); gamebrief.net; AggroGamer (27/05/2026)
- Kosgames: "Survival and Strategy Guide" và "All Card Effects Guide" (16/11/2026), do Claude tự đọc ở v1
- Fan wiki: hands-over.wiki (CHƯA KIỂM CHỨNG: mã phòng 6 ký tự, ghost trong suốt, emote)
- Báo cáo thô của Codex: `D:\DuAnLinhTinh\HandOver\research\codex_research.md`
