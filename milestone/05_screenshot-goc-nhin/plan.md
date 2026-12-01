# Plan: C05 screenshot tự chọn góc nhìn (from intent.md 033449a / spec.md df84fdf)

Change **lớn** (thêm tham số lệnh `screenshot` = đổi giao thức, kiểu tuỳ chọn; giữ
`PROTOCOL_VERSION = 1`). R1–R8 trỏ về `spec.md`.

## Files that change

- `extension/su_connector/commands.rb` — `screenshot(args)` nhận `goc`, `zoom`:
  - `GOC` (hằng): hướng từ target ra eye + vector up cho 7 góc — `top` (0,0,1)/up Y,
    `bottom` (0,0,−1)/up Y, `front` (0,−1,0)/up Z, `back` (0,1,0)/up Z, `left` (−1,0,0)/up Z,
    `right` (1,0,0)/up Z, `iso` (−1,−1,1)/up Z; `iso` phối cảnh, còn lại song song.
  - `self.khung(model, zoom)` → `Geom::BoundingBox` theo toạ độ thật:
    `"model"` → `model.bounds`; chuỗi có dấu chấm → `model.instance_path_from_pid_path`;
    số / chuỗi số → `find_entity_by_persistent_id`, cấp ngoài → `bounds`, lồng → dựng các đường
    dẫn bằng `parent.instances` (dừng ở 11), 1 → dùng, nhiều → `AMBIGUOUS` liệt kê 10 đường dẫn
    id. Khung lồng = góc của `leaf.bounds` nhân tích `transformation` các instance **cha** (tự
    nhân, không dựa vào `InstancePath#transformation`: spike chưa phân biệt được nó có gồm
    biến đổi của chính leaf không). Không tìm thấy → `NOT_FOUND`; không có `bounds` → `BAD_ARG`.
  - `self.camera_cho(view, goc, khung)` → `Sketchup::Camera` mới: target = tâm khung; d =
    đường chéo (0 → 1 m); song song: `height = d × 1.1 / min(1, vpwidth / vpheight)` (ảnh dọc
    không bị cắt ngang); phối cảnh: fov giữ của camera hiện tại (35° nếu đang song song),
    khoảng cách = `d/2 × 1.1 / tan(fov/2)`. Không `goc` → hướng, up, phép chiếu lấy từ camera
    hiện tại.
  - `self.chep_camera(cam)` → bản sao (eye, target, up, perspective, fov / height) — `view.camera`
    là camera sống (đã đo).
  - `screenshot`: không `goc` và không `zoom` → y như hôm nay. Có → `luu = chep_camera`, đặt
    camera mới, `write_image`, **`ensure view.camera = luu`**.
- `mcp/server.py` — `screenshot(width=1024, goc: str | None = None, zoom: str | int | None = None, pid=None)`;
  chỉ gửi khoá có giá trị. Mô tả tool: 7 góc, song song để kiểm kích thước / căn hàng, `zoom`
  nhận id từ `get_selection` hoặc đường dẫn khi gặp `AMBIGUOUS`; góc nhìn của chủ luôn trả lại.
- `mcp/tests/test_su_client.py` — `screenshot` gửi / không gửi `goc`, `zoom`.
- `tests/su/TC_Commands.rb` — test C05 (xem Proof).
- `CLAUDE.md` — Conventions: «đổi camera (góc nhìn) không vào lịch sử Ctrl+Z: không đổi góc
  nhìn thật của chủ trừ khi được nhờ; tự kiểm bằng `screenshot(goc, zoom)`»; mục vẽ C03 bước 3:
  chụp `screenshot(goc="top"/"front", zoom=<id>)` sau mỗi bước.
- `docs/nghiem-thu.md` — mục C05. `milestone/ROADMAP.md`.

**Không đổi:** `su_client.py`, `server.rb`, `registry.rb`, `.claude/settings.json` (`screenshot`
đã trong `allow`), `PROTOCOL_VERSION`.

*Lệch khi làm (2026-12-02):* 3 test SketchUp viết ở `test(C05)` đo sai, code đúng (kiểm bằng
ảnh chụp ra file): hộp không màu có mặt trắng trùng nền trắng → % pixel chỉ đếm cạnh; zoom
`"model"` bị kéo xa bởi ghế của fixture cách ~25 m; «Hộp 1» của fixture (≈2.5 m ở gốc) trùm
hộp 100 mm. Sửa **cách đo** trong test (tô đỏ hộp, `entities.clear!` ở 2 test), không sửa ngưỡng.

## Order of work

1. **Test fail trước** (`TC_Commands.rb`, `test_su_client.py`), xác nhận fail đúng lý do
   (chưa nhận `goc` / `zoom`, chưa có `khung` / `camera_cho`) — `test(C05)`.
2. `commands.rb` + `server.py` → `scripts/check.ps1` xanh — `feat(C05)` cùng `CLAUDE.md`, `docs/`.
3. Chủ mở phiên Claude Code mới (MCP server mới), nghiệm thu tay — `docs(C05)`.

## Risks

- **Màn hình nháy** sang góc chụp rồi về (spec concern #2): đổi camera và trả lại trong cùng
  một lần gọi Ruby trên luồng chính, nhiều khả năng SketchUp không kịp vẽ lại cửa sổ, nhưng
  chưa đo. Nghiệm thu mục 4. Nháy thì ghi lại, chủ quyết.
- **Camera đặc biệt không chép đủ**: phối cảnh hai điểm (two-point), `aspect_ratio` cố định,
  `image_width` (match photo). Chỉ chép eye / target / up / perspective / fov / height → các
  thuộc tính kia có thể mất sau khi chụp. Chép thêm thuộc tính nào `respond_to?` có
  (`aspect_ratio`); two-point: ghi vào nghiệm thu nếu gặp, chưa xử lý.
- **Dựng đường dẫn đồ lồng bùng nổ** (definition lồng nhiều tầng, mỗi tầng nhiều instance):
  dừng ở 11 đường dẫn là đủ để biết «mơ hồ».
- **`find_entity_by_persistent_id` trên model lớn** chậm? Đo khi nghiệm thu (model mục 10 C01).
- **Ảnh top của model rỗng / khung 0**: d = 1 m quanh tâm, không chia cho 0.
- *Đã cân nhắc, loại:* `Sketchup.send_action("viewTop:")` — bất đồng bộ, chưa đổi camera khi
  `write_image` chạy; `view.zoom(entity)` — sai với đồ lồng (đã đo).

## Proof

`scripts/check.ps1` xanh: `no offenses detected`; pytest +1; SketchUp `Success`, 0 fail / 0 lỗi / 0 skip.

`TC_Commands.rb` (đo ảnh bằng `Sketchup::ImageRep`: % pixel khác màu nền, như spike):
- **7 góc**: `camera_cho` trả `perspective?` false cho 6 góc chính diện, true cho `iso`; hướng
  eye→target đúng bảng.
- **Chụp được đồ**: hộp 1 m cách xa gốc, camera ban đầu nhìn ra chỗ trống (ảnh ~0 %) →
  `screenshot(goc: "top")` ảnh > 5 % khác nền.
- **Trả lại camera**: sau mỗi lần chụp có `goc` / `zoom`, eye / target / up / perspective / fov
  hoặc height bằng trước khi chụp; **kể cả khi lỗi** (`zoom` id không có → `NOT_FOUND`, camera
  vẫn như trước).
- **Đồ lồng**: group cha dời 20 m, con là hộp → `khung(zoom: id con)` tâm ≈ (20050, 50, 50) mm;
  `screenshot(zoom: id con)` ảnh > 5 % khác nền.
- **Mơ hồ**: component đặt 2 chỗ, chứa group con → `zoom: id con` lỗi `AMBIGUOUS`, thông điệp có
  2 đường dẫn; gọi lại bằng một đường dẫn → chụp được.
- **Lỗi**: `goc: "xien"` → `BAD_ARG` nêu 7 góc; id của tag → `BAD_ARG`.
- **Không vào undo**: op thêm cpoint → `screenshot(goc: "top")` → `Sketchup.undo` bỏ cpoint.
- **Không tham số**: test `screenshot` cũ vẫn xanh.

`test_su_client.py`: `screenshot(goc="top", zoom=123)` gửi `{"width", "goc", "zoom"}`; không truyền
thì chỉ `{"width"}`.

Nghiệm thu tay (`docs/nghiem-thu.md` mục C05, phiên Claude Code mới, model thật):
1. «Cho xem model từ trên xuống» → ảnh top song song vừa toàn model; góc nhìn của chủ không đổi.
2. Chọn một đồ, «chụp chính diện cái này» → ảnh front zoom vào đúng đồ đó.
3. Đồ nằm trong group (ví dụ cánh tủ C03) → zoom đúng chỗ; đồ trong component đặt nhiều chỗ →
   Claude nhận `AMBIGUOUS` rồi gọi lại đúng đường dẫn.
4. Trong lúc Claude chụp, chủ nhìn cửa sổ SketchUp: có nháy sang góc khác không.
5. Chụp `top` trên model lớn mục 10 C01: ghi thời gian (3 lượt, bỏ lượt đầu).
