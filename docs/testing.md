# Test

Ba tầng. `scripts/check.ps1` (C01) sẽ gọi cả ba; hiện mới có tầng 3.

| Tầng | Kiểm gì | Chạy bằng | Trạng thái |
|---|---|---|---|
| 1. Logic Ruby thuần | entity → JSON, bộ lọc, giao thức | Ruby + minitest, không cần SketchUp | chưa có (C01) |
| 2. MCP server | tool gọi đúng lệnh, lỗi, lệch phiên bản | pytest + socket server giả | chưa có (C01) |
| 3. Trong SketchUp thật | Ruby API thật trên file mẫu | TestUp 2 chế độ CI, `scripts/run-su-tests.ps1` | **chạy được** (C00) |

## Tầng 3: `scripts/run-su-tests.ps1`

```
scripts\run-su-tests.ps1                         # suite tests\su, SketchUp 2026
scripts\run-su-tests.ps1 -Version 2027           # cùng bộ test trên bản khác
scripts\run-su-tests.ps1 -Suite <thư mục> -Model <file .skp> -TimeoutSec 180
```

Output khoẻ mạnh (≈ 10 s):

```
SketchUp 26.2.243 | Ruby 3.2.2 | 9.9 s | mã thoát 0
Success: 2 test, 2 pass, 0 fail, 0 lỗi, 0 skip
```

Mã thoát của script: 0 xanh · 1 có fail / lỗi / skip · 2 không thấy SketchUp · 3 quá
thời gian (đã kill) · 4 không có file kết quả · 5 không tìm thấy test nào · 6 đang có
SketchUp mở.

**Điều kiện máy:**
- TestUp **2.5.4** cài trong SketchUp (Extension Manager → Install Extension, file `.rbz`
  ở Releases của `SketchUp/testup-2`). Nó **chưa ký** (Unsigned): chính sách nạp extension
  của SketchUp phải cho phép extension chưa ký — máy hiện tại cho phép.
- **Đóng mọi SketchUp** trước khi chạy. Script tự chặn (mã 6) vì TestUp thoát bằng
  `active_model.close(true)` (bỏ thay đổi chưa lưu) và chưa đo SketchUp có chuyển lệnh
  sang instance đang mở không.
- Màn hình phải mở (SketchUp là app GUI, không có headless). Cửa sổ sẽ bật lên rồi tự tắt.

**Viết test:** mỗi file `tests/su/TC_<Tên>.rb` một class `TC_<Tên> < TestUp::TestCase`, tên
file trùng tên class, mỗi test là `test_*`. Thứ tự chạy ngẫu nhiên — test không được
phụ thuộc nhau. Thư mục = một suite.

## Số đo C00 (2026-11-30, SketchUp 26.2.243, Ruby 3.2.2, TestUp 2.5.4)

| Lượt | Điều kiện | Thời gian | Kết quả |
|---|---|---|---|
| 0 | mở SketchUp trống (không truyền file) | — | **quá 180 s**: hộp Welcome chờ chọn template, test không chạy |
| 1 | mở kèm `tests/fixtures/empty.skp` | 15,9 s | xanh — lượt khởi động, **bỏ** |
| 2–4 | như trên | 10,0 · 9,9 · 9,9 s | xanh — **trung vị 9,9 s, biên độ 9,9–10,0 s** |
| 5 | chủ bấm sang cửa sổ khác ngay khi SketchUp hiện | 11,5 s | xanh (chủ xác nhận đã bấm ra ngoài) |
| 6 | suite cố tình fail (1 fail + 1 lỗi, đã xoá) | 9,9 s | đỏ đúng, script thoát 1 |
| 7 | gọi script khi SketchUp đang mở | — | script từ chối, thoát 6 |

Kết luận từng rủi ro của plan C00:

- **Welcome / license**: Welcome **chặn** khi mở trống → luôn mở kèm file mẫu (mặc định
  của script). Không gặp hộp license (máy đã đăng nhập).
- **Focus cửa sổ**: **không cần** — SketchUp mất focus ngay khi hiện vẫn chạy xong và xanh
  (lượt 5, một lượt nên chỉ là bằng chứng có/không, không phải số đo thời gian).
- **KeepOpen / Output**: `KeepOpen: false` → SketchUp tự thoát, file kết quả ghi đủ. File
  chỉ được ghi khi tiến trình thoát (TestUp không đóng file), nên script coi file rỗng là
  hỏng.
- **Mã thoát của SketchUp luôn 0, kể cả khi test fail** (lượt 6). Chỉ tin JSON.
- **stdout** (`> results.json`): không thử — `Output` đã đủ.

## Định dạng `results.json` (đọc từ `testup/json_ci_reporter.rb`, khớp lượt 6)

```
status.code      "Success" | "Failed" | "Passed with skipped tests"
statistics       total, assertions, failures, errors, skips, passes
metadata         ruby_version, time, seed, ...
fails[]          type ("failed" | "error"), class, name, message, location, backtrace (khi error)
```

`total = 0` vẫn ra `"Success"` → script coi là hỏng (mã 5).

## Chưa có bằng chứng

- Chạy khi **màn hình khoá** hoặc phiên Windows chưa đăng nhập.
- Lần chạy đầu tiên sau khi cài TestUp có tự cài gem `minitest-reporters` qua mạng không
  (đọc trong mã; lượt 1 không thấy hộp thoại nào, nhưng không kiểm log cài gem).
- Mở cùng lúc với SketchUp của chủ (đang bị chặn, không đo).

## Đổi phiên bản SketchUp

Lên bản mới (ví dụ 2027) là một change lớn riêng (intent → spec → plan). Kiểm theo thứ tự:

1. **Ruby đi kèm** (`x64-*-ruby*.dll` trong thư mục cài) — đổi bản Ruby thì TestUp cần
   bản dựng C extension mới (gói có `lib/ruby<ver>/`); kiểm trước khi làm gì khác.
2. Cài TestUp vào bản mới, chạy lại **toàn bộ phép đo C00** (`-Version <năm>`): Welcome, tự
   thoát, thời gian, suite fail. Hành vi khởi động có thể đổi giữa các bản.
3. Chạy tầng 3 trên **cả bản cũ và bản mới** trong giai đoạn chuyển.
4. Nghiệm thu tay đầy đủ trên bản mới.
5. `tests/fixtures/*.skp` giữ định dạng của **bản cũ nhất còn hỗ trợ** — đừng lưu đè bằng
   bản mới.
6. Sửa dòng «Hỗ trợ SketchUp 2026 trở lên» trong `CLAUDE.md` nếu bỏ bản cũ.
