# Quy trình làm việc (AI-native SDLC, bản rút gọn)

Lý thuyết ở skill `claude-sdlc-by-anthropic`. File này chỉ nói **ở repo này làm ra sao**.
Rút gọn so với himage-v1 vì đây là repo một người, hai thành phần, chạy trên máy cá nhân:
không có agent planner/reviewer/simplifier, không có GitHub CI. Hook duy nhất là
`.claude/hooks/duyet_ve.py` (quyền `eval_ruby`, C03) — duyệt như code.

## Đọc gì trước

1. `CLAUDE.md` ở root — lệnh, convention, kiến trúc.
2. `milestone/ROADMAP.md` — change nào đang mở, ở giai đoạn nào.

## Luật cứng

1. Không implement khi chưa có `plan.md` được chủ chấp nhận.
2. Mỗi giai đoạn kết thúc bằng artifact commit vào git.
3. Chạy `scripts/check.ps1` và **dán output thật** trước khi báo xong. Thứ chỉ kiểm được
   bằng tay trong SketchUp thì ghi vào bảng nghiệm thu ở `docs/`, mục nào chưa có bằng
   chứng ghi rõ «chưa có bằng chứng».
4. Sửa bug thì sửa code, không sửa test. Viết test fail trước, xác nhận fail đúng lý do.
5. Agent không tự duyệt code mình viết: chủ duyệt trước khi merge.
6. **Agent không phát hành**: không tăng `VERSION`, không tạo tag, không build `.rbz`
   phát hành, không cài đè extension của chủ. Chủ làm.
7. Implementation lệch plan → sửa `plan.md` trong cùng commit.

## Vòng đời một change

| Loại change | Artifact cần | Cổng người |
|---|---|---|
| **Lớn**: đổi giao thức JSON, thêm tool **sửa** model, đổi cách cài/phát hành | `intent.md` → `spec.md` → `plan.md` | duyệt intent, giải quyết «Areas of concern» trong spec, chấp nhận plan |
| **Nhỏ**: thêm tool chỉ đọc, sửa bug, đổi chữ | `plan.md` | chấp nhận plan |

Sau khi code: `scripts/check.ps1` xanh → nghiệm thu tay trong SketchUp nếu change chạm
Ruby API → chủ duyệt diff → merge. Báo cáo ở mỗi mắt xích, không im lặng chạy hết chuỗi.

## `milestone/`

```
milestone/
├── ROADMAP.md         # bảng tổng, append-only
├── _MAU/              # khuôn mẫu intent / spec / plan, chép từ skill
└── NN_ten-khong-dau/  # mỗi change một thư mục; đã cấp số thì không đổi
```

Commit message gắn số change: `feat(C01): ...`, `plan(C01): ...`, `docs(C01): ...`.
