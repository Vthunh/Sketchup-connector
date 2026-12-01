# Intent: duyệt plan vẽ một lần, Claude vẽ liền không hỏi từng lệnh

Author: vthunh (chủ repo). Status: accepted (2026-12-01).

## Problem

Muốn Claude dựng hình trong SketchUp (ví dụ «dựng căn hộ chung cư này: tường bao trước,
rồi các loại cửa»), mỗi lệnh vẽ là một lần `eval_ruby`, và mỗi lần chủ phải bấm đồng ý.
Một căn hộ cần hàng chục lệnh → bấm hàng chục lần, không đọc kỹ được lần nào, nên việc hỏi
quyền mất ý nghĩa. Hoàn tác cũng khó: mỗi lệnh một Ctrl+Z, 40 lệnh là 40 lần.

## Proposed outcome

1. Chủ nói việc cần dựng. Claude đọc model (tool chỉ đọc, không hỏi), rồi viết **plan vẽ**
   chia bước (tường bao → cửa → …), và **dừng chờ**.
2. Chủ đọc plan, gõ câu duyệt (`ok vẽ`). Từ đó tới **hết lượt trả lời đó**, `eval_ruby`
   chạy không hỏi; Claude tự chụp `screenshot` kiểm tra kết quả.
3. Dừng khi: Claude vẽ xong, chủ bấm Esc, hoặc chạm **giới hạn số lệnh** mỗi lần duyệt (Claude
   báo đã tới đâu, chờ duyệt tiếp). Lượt sau muốn vẽ tiếp phải duyệt lại.
4. Trước khi vẽ, Claude **lưu một bản sao** file (hỏng thì mở lại bản sao).
5. Hoàn tác **theo bước plan**: một Ctrl+Z bỏ trọn một bước (ví dụ cả «tường bao»), không
   phải từng lệnh.

Thành công: dựng một căn hộ mẫu chỉ với 1–2 lần duyệt; bỏ một bước sai bằng một Ctrl+Z.

## Affected users and systems

- Chủ repo, trên máy cá nhân.
- Claude Code: hook trong `.claude/settings.json` (repo hiện chưa có hook nào), luật quyền
  của `eval_ruby`.
- Extension: lệnh `eval_ruby` (nếu làm hoàn tác theo bước, cần thêm tham số → đổi giao thức).

## Constraints

- **Chỉ tin nhắn chủ gõ mới mở được quyền vẽ.** Claude không tự mở được.
- Ngoài cửa sổ duyệt, `eval_ruby` **vẫn phải hỏi**, kể cả khi phiên chạy auto mode.
- Không lưu đè file `.skp` đang mở; bản sao ghi ra file khác.
- Không vẽ vào file dự án thật khi thử nghiệm: dùng file trống hoặc bản sao.

**Ngoài phạm vi:** tool vẽ chuyên dụng (tường, cửa…); skill dựng hình nội thất (viết sau
khi đã vẽ thật vài món); kết nối AutoCAD (repo riêng nếu làm).

## Đã đo (2026-12-01, Claude Code 2.1.325, `claude -p` trong thư mục tạm, lệnh `echo` vô hại)

| Thiết lập | Chế độ | Kết quả |
|---|---|---|
| luật `ask`, không hook | default | bị chặn |
| luật `ask` + hook PreToolUse trả `allow` | default | **bị chặn**: luật `ask` thắng hook |
| hook trả `allow`, không luật | default | chạy |
| không luật, không hook | auto | **chạy, không hỏi** |
| hook trả `ask`, không luật | auto, default | bị chặn: hook ép hỏi được |

Hệ quả: phải **bỏ `eval_ruby` khỏi `ask`** để hook mở được quyền, và khi đó hook phải tự trả
`ask` lúc không có cờ duyệt, nếu không auto mode sẽ cho chạy không hỏi. Đo bằng Bash, chưa
đo với tool MCP; `-p` không hiện hộp hỏi nên «bị chặn» mới là suy ra «sẽ hỏi» ở phiên thường.

## Open questions

1. **Hoàn tác theo bước** bằng cờ `transparent` của `model.start_operation` (operation nối vào
   operation trước): có chạy như tài liệu không, và thao tác tay của chủ xen giữa có bị gộp
   chung không? Cần đo trong SketchUp riêng (TestUp), chưa đo vì SketchUp đang mở file dự án.
2. Hook lỗi (Python không chạy, file cờ hỏng) thì sao? Mong muốn: rơi về «hỏi», không về
   «cho chạy». Cần đo.
3. ~~Câu duyệt, giới hạn số lệnh~~ — chủ chốt (2026-12-01): câu duyệt `ok vẽ`, tối đa **30**
   lệnh `eval_ruby` mỗi lần duyệt. Còn mở: đếm ở đâu (hook giữ bộ đếm trong file cờ?).
4. Bấm Esc giữa chừng có kích hoạt hook `Stop` (xoá cờ) không? Nếu không, cờ phải có hạn giờ.
5. Bản sao lưu ở đâu, tên gì, có dọn không?
6. Repo đang public: hook là code chạy trên máy chủ mỗi tool call. Duyệt như `snippets/`.
