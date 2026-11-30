# Ghi MỘT file loader vào thư mục Plugins của SketchUp, nạp extension thẳng từ repo
# (sửa code -> khởi động lại SketchUp là có). Chủ chạy; agent không chạy (C01 spec #5).
#   scripts\dev-install.ps1              cài cho SketchUp 2026
#   scripts\dev-install.ps1 -Uninstall   gỡ đúng file đó
param(
  [string]$Version = "2026",
  [switch]$Uninstall
)
$ErrorActionPreference = "Stop"

$plugins = Join-Path $env:APPDATA "SketchUp\SketchUp $Version\SketchUp\Plugins"
$file = Join-Path $plugins "su_connector_dev.rb"

if ($Uninstall) {
  if (Test-Path $file) { Remove-Item $file; Write-Host "Đã gỡ $file" } else { Write-Host "Không có $file" }
  exit 0
}
if (-not (Test-Path $plugins)) {
  Write-Host "Không thấy $plugins (SketchUp $Version đã mở lần nào chưa?)"
  exit 2
}

$ext = (Resolve-Path (Join-Path $PSScriptRoot "..\extension")).Path -replace '\\', '/'
$ruby = @"
# Loader phát triển của Sketchup-connector: nạp extension thẳng từ repo.
# Gỡ: scripts\dev-install.ps1 -Uninstall
`$LOAD_PATH.unshift('$ext') unless `$LOAD_PATH.include?('$ext')
require 'su_connector.rb'
"@
[IO.File]::WriteAllText($file, $ruby)
Write-Host "Đã ghi $file"
Write-Host "Trỏ tới $ext"
Write-Host "Khởi động lại SketchUp để nạp. Gỡ: scripts\dev-install.ps1 -Uninstall"
