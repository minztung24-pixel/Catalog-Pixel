# Anime Pixel Legends Preview

Script riêng cho Anime Pixel Legends, gameId `10774764208`. Bản 1.0.1.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/main/load.lua"))()
```

Chạy sau khi game tải xong HUD. Bản này dùng `decompile`, `debug.getupvalues`, `loadstring` và `setfenv` của client đang thử nghiệm để tạo một bản riêng của TradeUI gốc. Module Trade gốc nhận dữ liệu preview qua bộ điều phối riêng, các thao tác preview không gửi giao dịch lên server.

- Units: lấy danh sách, sprite, độ hiếm từ client; tìm/lọc, chỉnh grade/level, Evo/Skin/Team, Spawn, thêm từng unit/hàng loạt, dupes, medals và yêu thích.
- Items: Pet/Gear/Item từ dữ liệu gốc; thêm vào túi preview, cấp gear, chất lượng stat và khóa; xem bằng cell gốc của game.
- Trade: dùng nguyên giao diện TradeUI của phiên game hiện tại, hai bên offer, xem stat, Ready/Cancel/X và bộ chọn Gear/Pet/Item. Có bảng điều khiển thu nhỏ và chọn tên từ danh sách người chơi. Fighter không được trade theo luật trong UI gốc.
- More: chỉnh hiển thị level, unit level, hai loại gem, wave, XP và Best; Apply từng ô, Apply All, Reset HUD.
- Shop để trống.

Đây là thay đổi và trình diễn trên client. Unit spawn hiển thị trong lớp preview riêng. Túi preview không cấp vật phẩm hoặc sát thương thật trên server. Bật Team lưu unit vào lựa chọn team preview; không đổi đội server. Danh sách người chơi đọc từ server đang tham gia; các offer của đối tác là dữ liệu preview do bạn chọn.

Thiết lập/túi preview lưu tại `APLPreview-v1-<UserId>.json`. Loader lưu cache theo phiên bản. Nút X dọn preview và khôi phục các label HUD đã thay đổi.

Kiểm chứng phiên game hiện tại: danh sách 97 unit; mở TradeUI gốc, Ready đối tác, thêm gear vào offer, túi Gear/Pet/Unit và cả 7 trường HUD. [Kết quả](validation.json).

Các thay đổi của game về module hoặc schema có thể cần cập nhật adapter. Skin chỉ có ảnh đúng khi game cung cấp sprite của unit đó; bản này không tạo sprite thay thế.
