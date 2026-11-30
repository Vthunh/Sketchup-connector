# Chạy test tầng 3 (trong SketchUp thật) bằng TestUp 2 chế độ CI.
# Thoát 0 chỉ khi mọi test pass. Khác 0 khi: fail/lỗi/skip (1), thiếu SketchUp (2),
# quá thời gian (3), không có kết quả (4), không tìm thấy test nào (5), SketchUp đang mở (6),
# có file TC_*.rb không chạy (7).
param(
  [string]$Version = "2026",
  [string]$Suite = (Join-Path $PSScriptRoot "..\tests\su"),
  [int]$TimeoutSec = 180,
  # Mở sẵn một file để SketchUp bỏ qua hộp Welcome (hộp này chặn chế độ CI, đo ở C00).
  [string]$Model = (Join-Path $PSScriptRoot "..\tests\fixtures\empty.skp")
)
$ErrorActionPreference = "Stop"

$exe = "C:\Program Files\SketchUp\SketchUp $Version\SketchUp\SketchUp.exe"
if (-not (Test-Path $exe)) { Write-Host "Không thấy $exe"; exit 2 }
$suitePath = (Resolve-Path $Suite).Path

# TestUp thoát bằng active_model.close(true) (bỏ thay đổi chưa lưu). Chưa đo SketchUp có
# chuyển lệnh sang instance đang mở của chủ không, nên không chạy khi có SketchUp đang mở.
if (Get-Process SketchUp -ErrorAction SilentlyContinue) {
  Write-Host "Đang có SketchUp mở. Lưu và đóng nó trước khi chạy test."
  exit 6
}

$out = Join-Path $PSScriptRoot "..\tests\out"
New-Item -ItemType Directory -Force $out | Out-Null
$out = (Resolve-Path $out).Path
$results = Join-Path $out "results.json"
$errLog = Join-Path $out "testup-errors.log"
$cfg = Join-Path $out "ci.yml"
Remove-Item $results, $errLog -ErrorAction SilentlyContinue

# Sinh config mỗi lần: ErrorLogPath không hiểu %CONFIG_DIR%, nên dùng đường dẫn tuyệt đối.
# Nháy đơn để YAML không hiểu backslash là escape; ghi UTF-8 không BOM cho Psych.
$yaml = @"
Path: '$suitePath'
Output: '$results'
ErrorLogPath: '$errLog'
LogPath: '$out'
SavedRunsPath: '$out'
KeepOpen: false
"@
[IO.File]::WriteAllText($cfg, $yaml)

$sw = [Diagnostics.Stopwatch]::StartNew()
$modelPath = (Resolve-Path $Model).Path
$p = Start-Process -FilePath $exe -ArgumentList "`"$modelPath`"", "-RubyStartupArg", "`"TestUp:CI:Config: $cfg`"" -PassThru
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
  Stop-Process -Id $p.Id -Force
  Write-Host "QUÁ THỜI GIAN: SketchUp chưa tự thoát sau $TimeoutSec s, đã kill."
  exit 3
}
$sec = [math]::Round($sw.Elapsed.TotalSeconds, 1)
$suVer = (Get-Item $exe).VersionInfo.ProductVersion

# TestUp chỉ ghi file khi SketchUp thoát; crash lúc tắt có thể để lại file rỗng.
if (-not (Test-Path $results) -or (Get-Item $results).Length -eq 0) {
  Write-Host "KHÔNG CÓ KẾT QUẢ sau $sec s (SketchUp $suVer, mã thoát $($p.ExitCode))."
  if (Test-Path $errLog) { Get-Content -Encoding UTF8 $errLog }
  exit 4
}

$r = Get-Content -Raw -Encoding UTF8 $results | ConvertFrom-Json
$s = $r.statistics
Write-Host "SketchUp $suVer | Ruby $($r.metadata.ruby_version) | $sec s | mã thoát $($p.ExitCode)"
Write-Host "$($r.status.code): $($s.total) test, $($s.passes) pass, $($s.failures) fail, $($s.errors) lỗi, $($s.skips) skip"
foreach ($f in $r.fails) { Write-Host "  [$($f.type)] $($f.class)#$($f.name): $($f.message) ($($f.location))" }

# 0 test vẫn báo "Success": coi là hỏng để không xanh giả.
if ($s.total -eq 0) { Write-Host "KHÔNG TÌM THẤY TEST NÀO trong $suitePath"; exit 5 }

# TestUp bỏ qua im lặng file test nạp lỗi (C01: thiếu require vẫn ra "Success").
# Mọi TC_*.rb trong suite phải có class tương ứng trong kết quả.
$ran = @($r.passes) + @($r.fails) + @($r.skips) | ForEach-Object { $_.class }
$missing = Get-ChildItem $suitePath -Filter "TC_*.rb" | ForEach-Object { $_.BaseName } | Where-Object { $ran -notcontains $_ }
if ($missing) {
  Write-Host "FILE TEST KHÔNG CHẠY (nạp lỗi? xem Ruby Console): $($missing -join ', ')"
  exit 7
}
if ($r.status.code -ne "Success") { exit 1 }
exit 0
