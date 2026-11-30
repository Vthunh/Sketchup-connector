# Plan: C00 spike TestUp 2 chế độ CI trên SketchUp 2026 (2026-11-30)

Mục tiêu: biết chắc tầng test thứ 3 (chạy trong SketchUp thật) tự động hoá được tới đâu,
trước khi C01 viết `scripts/check.ps1`. Đây là spike: kết quả chính là **số đo** ghi vào
`docs/testing.md`, code chỉ giữ phần dùng lại được.

Dữ kiện đã kiểm:
- SketchUp 2026 = 26.2.243, exe ở `C:\Program Files\SketchUp\SketchUp 2026\SketchUp\SketchUp.exe`,
  Ruby đi kèm `x64-ucrt-ruby320.dll` (3.2).
- TestUp 2.5.4 (bản mới nhất) có C extension cho Ruby 3.2. README không nhắc SketchUp 2024+.
- Lệnh CI: `SketchUp.exe -RubyStartupArg "TestUp:CI:Config: <đường dẫn yml>"`. Khoá yml: `Path`
  (bắt buộc), `Output`, `KeepOpen`, `Tests`, `Seed`, `LogPath`, `ErrorLogPath`; `%CONFIG_DIR%`.
- Định dạng JSON kết quả và mã thoát của SketchUp: **README không ghi**, phải đo.

## Files that change

- `tests/su/TC_Smoke.rb` (mới) — 2 test: model đang mở không nil; ghi `Sketchup.version`
  và `RUBY_VERSION`. Giữ lại sau spike.
- `tests/su/TC_SpikeFail.rb` (mới, **xoá ở cuối spike**) — một test fail, một test ném lỗi,
  để xem JSON báo hai loại này ra sao.
- `tests/su/ci.yml` (mới) — `Path: %CONFIG_DIR%`, `Output` ra `tests/su/out/results.json`,
  `KeepOpen: false`.
- `scripts/run-su-tests.ps1` (mới) — mở SketchUp với tham số CI, chờ thoát (timeout 180 s,
  quá thì kill và báo), đọc JSON, in tóm tắt, thoát 0 / khác 0. C01 gọi lại script này.
- `.gitignore` — thêm `tests/su/out/`.
- `docs/testing.md` (mới) — số đo của spike + quy trình khi đổi phiên bản SketchUp.
- `milestone/ROADMAP.md` — thêm dòng trạng thái C00.

## Order of work

1. Tôi tải `.rbz` TestUp 2.5.4 vào scratchpad; **chủ cài** qua Extension Manager (agent
   không cài vào SketchUp của chủ).
2. Tôi viết các file test, `ci.yml`, `run-su-tests.ps1`.
3. Chạy **3 lượt, bỏ lượt đầu** (luật đo của workspace). Mỗi lượt ghi: thời gian từ lúc
   mở tới lúc thoát, SketchUp có tự thoát không, mã thoát, JSON có được ghi không.
4. Đo bốn rủi ro, mỗi cái một phép thử riêng:
   - **Welcome / license**: chạy với cài đặt hiện tại; nếu hộp Welcome chặn thì chủ tắt nó,
     ghi lại là điều kiện bắt buộc.
   - **Focus cửa sổ**: một lượt chủ không chạm chuột, để cửa sổ khác ở trên cùng.
   - **stdout**: thử thêm `> results.json` (SketchUp là app GUI, rất có thể không có stdout
     trên Windows) để biết có bỏ hẳn cách này được không.
   - **KeepOpen / Output**: xác nhận file chỉ xuất hiện sau khi SketchUp đóng.
5. Chạy cả `TC_SpikeFail` để ghi lại hình dạng JSON khi fail và khi lỗi; `run-su-tests.ps1`
   phải thoát khác 0 trong trường hợp này.
6. Xoá `TC_SpikeFail.rb`, viết `docs/testing.md`, cập nhật ROADMAP, commit.

## Risks

- **TestUp không nạp được trên 2026** (chưa ai ghi là hỗ trợ). Phương án dự phòng, thử
  ngay trong spike: tự viết runner nhỏ chạy bằng `-RubyStartup tests/su/run.rb`, dùng
  minitest rồi ghi JSON và gọi `Sketchup.quit`. Chưa kiểm SketchUp 2026 có sẵn gem
  minitest không.
- **Cửa sổ phải được focus thì mới chạy** (có báo cáo trên forum). Nếu đúng: tầng 3 không
  chạy được khi chủ đang làm việc khác. Khi đó tầng 3 chỉ chạy trước khi phát hành, không
  nằm trong `check.ps1` hằng ngày.
- **Không ra mã thoát tin được**: script dựa vào JSON chứ không dựa vào mã thoát của SketchUp.
- Spike chạy SketchUp nhiều lần trên máy chủ, sẽ **bật cửa sổ lên** trong lúc chạy.
- Phương án đã loại: self-hosted GitHub runner (máy phải mở + đăng nhập SketchUp suốt,
  không thêm gì so với chạy tay một lệnh).

## Proof

- `scripts/run-su-tests.ps1` thoát 0 với `TC_Smoke`, thoát khác 0 khi có `TC_SpikeFail`;
  dán output của cả hai.
- `docs/testing.md` có bảng 3 lượt (bỏ lượt đầu, báo trung vị + biên độ) và kết luận có/không
  cho từng rủi ro, mục nào chưa đo được thì ghi «chưa có bằng chứng».
