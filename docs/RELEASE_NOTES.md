# Table of Hands v0.1: bản chơi thử cho bạn bè

Bản dựng đầu tiên của game party kinh dị 2-5 người, làm bằng Godot (clone lấy cảm hứng từ HANDS OVER, không dùng tài nguyên của game gốc).

**Tải:** `TableOfHands.exe` (khoảng 145 MB, chạy độc lập, không cần cài, chỉ dành cho Windows 64-bit).

## Có gì trong bản này
- **5 máy chơi:** Jaw (hàm răng, tránh nút mìn), Simon (nhớ chuỗi đèn màu, sai là mất mạng), Box (quay tay để tăng áp suất, găng đấm bật ra), Buzz Wire (dẫn vòng dọc dây điện, chạm là mất mạng), Doll (búp bê đèn xanh đèn đỏ, cử động lúc đỏ là bị bắt). Có chế độ **Xoay vòng**: mỗi vòng một máy. Phòng chờ chỉnh được số mạng, giờ lượt, bật/tắt thẻ Trap và Event.
- **Chơi nhiều người:** 2-5 người qua mạng (mã phòng 6 ký tự), hoặc chơi một mình với bot.
- **Luật chung:** 2 mạng là 2 bàn tay (mất cả hai tay là thua), 26 thẻ bài (bẫy, câm lặng, trộm bài, Event như đứa trẻ, nhện, xạ thủ...), người bị loại thành ma và có thể thì thầm.
- **Cuối trận:** bảng thống kê (thẻ đã dùng, mạng đã mất, cược của ma đúng hay trật) và đếm ngược 9 giây rồi host kéo cả bàn về phòng chờ.
- **Độ khó:** 4 mức (thoải mái, bình thường, khó, cực khó).
- **Ngôn ngữ:** Tiếng Anh và Tiếng Việt (phím L để đổi).
- **Điều khiển:** chuột trái bấm nút/thẻ. Box: bấm tay quay (chuột phải hoặc Space = quay nhanh). Wire: giữ chuột trái trên vòng rồi kéo theo dây. Doll: bấm nút lớn hoặc Space khi búp bê quay lưng. Simon: xem đèn nháy rồi bấm ô màu (hoặc phím mũi tên) theo đúng chuỗi. F phản ứng với đứa trẻ, 1-5 cử chỉ (5 = 67), W thì thầm, B cược người sẽ thắng (khi là ma).

## Cách chơi nhanh
1. Chạy `TableOfHands.exe`. Nếu Windows báo "Windows protected your PC": bấm **More info**, rồi **Run anyway** (file chưa ký số).
2. **Chơi với bot:** chọn máy và độ khó, bấm "Chơi với bot".
3. **Chơi mạng:** một người bấm "Mở phòng" và gửi mã phòng cho mọi người. Người khác nhập IP của host và mã, bấm "Vào phòng". Host chọn máy trong phòng chờ, mọi người bấm Sẵn sàng, host bấm Bắt đầu.
4. Cùng mạng LAN thì chơi được ngay. Qua Internet, host cần mở cổng **UDP 24680** (hoặc dùng VPN kiểu Radmin/ZeroTier/Tailscale).

## Đã biết / chưa có
- Đây là bản chơi thử: độ khó và số liệu cân bằng mới chỉnh bằng bot, chưa qua người chơi thật. Rất cần phản hồi về cảm giác tay quay, kéo vòng dây, nút Doll và độ dài mỗi vòng.
- Mô hình máy dựng bằng khối cơ bản; một số âm thanh (nhịp tim, thì thầm) là âm tổng hợp.
- Chưa có icon, chưa ký số, chưa có chọn độ khó trong phòng chờ.
- Có thể còn lỗi: nếu gặp, ghi lại máy đang chơi, số người, và bước nào gây lỗi.
- File được xuất bằng Godot 4.7 từ dự án viết trên Godot 4.5.1.

## Tài nguyên bên ngoài (CC0)
Âm thanh va chạm: Kenney Impact Sounds. Bàn, đèn lồng, ghế: Poly Haven. Nhân vật: Quaternius Universal Base Characters. Chi tiết ở `CREDITS.md`.

Mã nguồn: https://github.com/hieutrungg/hand-over-clone
