# Một lệnh kiểm toàn bộ: lint (rubocop-sketchup) -> pytest (mcp/) -> test trong SketchUp.
# Dừng ở bước đỏ đầu tiên, thoát khác 0. Chi tiết từng tầng: docs/testing.md
param([string]$Version = "2026")
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

$ruby = (Get-Command ruby -ErrorAction SilentlyContinue).Source
if (-not $ruby) {
  $ruby = Get-ChildItem "C:\Ruby3*-x64\bin\ruby.exe" -ErrorAction SilentlyContinue |
    Select-Object -Last 1 -ExpandProperty FullName
}
if (-not $ruby) { Write-Host "Không thấy Ruby (RubyInstaller 3.4, xem docs/testing.md)"; exit 2 }
$env:PATH = "$(Split-Path $ruby);$env:PATH"

Push-Location $root
try {
  Write-Host "== 1/3 lint (rubocop-sketchup)"
  bundle config set --local path vendor/bundle | Out-Null
  bundle install --quiet
  if ($LASTEXITCODE) { exit 1 }
  bundle exec rubocop --only SketchupRequirements,SketchupDeprecations,SketchupBugs extension
  if ($LASTEXITCODE) { exit 1 }

  Write-Host "== 2/3 pytest (mcp/)"
  uv run --directory mcp pytest -q
  if ($LASTEXITCODE) { exit 1 }

  Write-Host "== 3/3 test trong SketchUp $Version"
  & (Join-Path $PSScriptRoot "run-su-tests.ps1") -Version $Version
  exit $LASTEXITCODE
}
finally {
  Pop-Location
}
