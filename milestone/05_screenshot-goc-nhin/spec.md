# Spec: screenshot tự chọn góc nhìn (từ intent.md 033449a)

Status: accepted (2026-12-02). Reviewed by: vthunh. Skills in force: claude-sdlc-by-anthropic.

## Requirements

1. **R1 Góc nhìn chuẩn.** `screenshot` nhận `goc` tuỳ chọn: `top`, `bottom`, `front`, `back`,
   `left`, `right`, `iso`. Sáu góc chính diện dùng **chiếu song song**; `iso` dùng phối cảnh,
   nhìn từ phía trước-trái-trên. Quy ước theo SketchUp: `front` đứng phía −Y nhìn về +Y
   (trục xanh lá), `left` đứng phía −X nhìn về +X.
2. **R2 Zoom.** `zoom` tuỳ chọn: `"model"` (vừa toàn model), một `persistent_id`, hoặc một
   đường dẫn id `"<id cha>.<id con>…"`. Có `goc` mà không có `zoom` → `"model"`. Có `zoom` mà
   không có `goc` → giữ hướng nhìn và phép chiếu hiện tại, chỉ đưa đối tượng vào giữa khung.
3. **R3 Đồ lồng.** Đối tượng nằm trong group / component được zoom theo **vị trí thật**
   (khung bao nhân biến đổi của mọi group cha). Một id lồng mà definition chứa nó được đặt
   **nhiều chỗ** (ví dụ cánh tủ trong 3 cái tủ giống nhau) → lỗi `AMBIGUOUS` liệt kê tối đa
   10 đường dẫn id, Claude gọi lại bằng đường dẫn.
4. **R4 Trả lại góc nhìn.** Chụp xong — kể cả khi lỗi giữa chừng — camera trở lại đúng như
   trước: eye, target, up, phối cảnh / song song, fov hoặc chiều cao khung.
5. **R5 Không sửa model, không hỏi quyền.** Không đụng entity, style, scene; không để lại gì
   trong lịch sử Ctrl+Z (đã đo: đổi camera không vào undo). `screenshot` giữ trong `allow`.
6. **R6 Tương thích.** Không truyền `goc` / `zoom` → y như hôm nay. Tham số thêm, tuỳ chọn:
   giữ `PROTOCOL_VERSION = 1` như C03 (xem concern #4).
7. **R7 Lỗi rõ ràng.** `goc` lạ → `BAD_ARG` liệt kê 7 góc; id không có → `NOT_FOUND`; id
   không phải đối tượng có khung bao (ví dụ tag) → `BAD_ARG`.
8. **R8 Kiểm chứng.** TestUp cho R1–R5, R7 (chụp thật, đo tỉ lệ pixel khác nền như spike);
   pytest cho MCP chuyển tham số; nghiệm thu tay mục C05.

## Design

```
screenshot(width, goc?, zoom?) ─> extension:
  luu = chép camera hiện tại (view.camera là camera SỐNG — đã đo, phải chép từng thuộc tính)
  begin
    hướng = goc ? bảng hướng[goc] : hướng hiện tại
    khung = zoom == "model" ? model.bounds : khung thật của đối tượng (InstancePath.transformation)
    đặt camera: target = tâm khung; eye = target − hướng × khoảng cách vừa khung
                (song song: height = đường chéo × 1.1; phối cảnh: khoảng cách theo fov)
    view.write_image(...)            # đã đo: ảnh đúng góc mới ngay, không cần vẽ lại màn hình
  ensure
    view.camera = luu
  end
```

- Tự tính khung, **không dùng `view.zoom(entity)`**: đã đo nó lấy toạ độ cục bộ, đồ lồng bị
  zoom sai chỗ (tâm 50,48,46 thay vì 20050,50,50).
- Tìm đối tượng: số → `model.find_entity_by_persistent_id`; nằm cấp ngoài → khung của nó;
  lồng → đi ngược `parent.instances` dựng các đường dẫn, 1 đường → dùng, nhiều → `AMBIGUOUS`.
  Chuỗi có dấu chấm → `model.instance_path_from_pid_path`.
- MCP: `screenshot(width=1024, goc: str | None = None, zoom: str | int | None = None, pid=None)`;
  chỉ gửi khoá nào có giá trị. Mô tả tool nói khi nào dùng góc nào (song song để kiểm kích thước).

### Đã đo (2026-12-02, SketchUp 26.2.243, TestUp CI, `spike/`)

| Câu hỏi | Kết quả |
|---|---|
| Đổi `view.camera` / `zoom_extents` / `zoom(entity)` có vào lịch sử undo? | **Không** — undo bỏ op trước đó, camera giữ nguyên |
| Có bị observer C03 đếm như transaction? | **Không** (0) — chụp giữa hai lệnh vẽ không phá nối bước |
| `view.camera` trả bản sao hay camera sống? | **Sống**: đổi view thì biến cũ đổi theo |
| `write_image` ngay sau đổi camera có đúng góc mới? | **Có**: % pixel khác nền: nhìn ra xa 0, vào hộp 30.1, top song song 8.7, zoom_extents 69.1 |
| Đổi camera có tức thì (không chuyển cảnh)? | **Có**: đọc lại eye ngay sau khi đặt là giá trị mới |
| Trả camera song song (height 1234 mm) về | khớp eye, song song, height |
| `view.zoom(đồ lồng)` | **sai chỗ** (toạ độ cục bộ); khung qua `InstancePath.transformation` đúng tâm thật |

Mỗi ý một lượt (hành vi API). Chưa đo: cửa sổ SketchUp của chủ có **nháy** sang góc khác
trong lúc chụp không (concern #2).

## Areas of concern

| # | Điều lo ngại | Chính sách liên quan | Chủ sở hữu | Kết luận |
|---|---|---|---|---|
| 1 | Id lồng mơ hồ (definition đặt nhiều chỗ): báo lỗi bắt gọi lại, hay tự chọn chỗ đầu tiên | R3 | chủ | **đã quyết** (2026-12-02): báo lỗi `AMBIGUOUS` kèm đường dẫn |
| 2 | Màn hình có nháy sang góc khác trong lúc chụp | R4 | — | chưa đo được trong CI; nghiệm thu tay. Nếu nháy: chấp nhận (một khoảnh khắc) hay tìm cách khác |
| 3 | Đổi camera không Ctrl+Z được: nếu SketchUp crash giữa lúc chụp, góc nhìn của chủ mất (model không mất) | R4 | chủ | **chấp nhận** (2026-12-02) |
| 4 | Thêm tham số = đổi giao thức; giữ `PROTOCOL_VERSION = 1` | Convention «giao thức là hợp đồng» | chủ | **đã quyết** (2026-12-02): giữ 1 |
| 5 | Claude đổi camera **thật** qua `eval_ruby` (khi chủ nhờ «cho xem từ trên») — không hoàn tác được bằng Ctrl+Z, trái luật «mọi sửa đổi Ctrl+Z được» | Conventions | chủ | **đã quyết** (2026-12-02): ghi vào `CLAUDE.md` camera nằm ngoài luật Ctrl+Z; ngoài phạm vi tool |

## Open questions carried from intent.md

1. Camera có vào undo → **đã trả lời**: không (đo).
2. Chụp ngay sau đổi camera → **đã trả lời**: đúng góc mới, không cần vẽ lại (đo).
3. Mặt tiền model theo +Y? → **chuyển cho chủ**: tool theo quy ước SketchUp; model đặt mặt tiền
   hướng khác thì Claude dùng `back` / `left` / `right` tương ứng. **Chủ xác nhận đủ** (2026-12-02).
4. Zoom đồ lồng ngay bản đầu → **đã trả lời**: có (R3); `view.zoom` sai nên phải tự tính, chi
   phí nhỏ. Còn concern #1.
5. Chủ tự gọi đổi góc nhìn thật → **đề xuất ngoài phạm vi** (concern #5): tool luôn trả lại.

## Out of scope

Đổi góc nhìn thật không trả lại; ẩn đồ khác (isolate); mặt cắt; đổi style / X-ray khi chụp;
nhiều góc một lần gọi; scene.
