# Local checks: project validation, Selene lint, and standalone Luau smoke tests.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "== validate_project.py =="
python scripts/validate_project.py

Write-Host "== verify_betta_kit.py =="
python scripts/verify_betta_kit.py

if (Get-Command selene -ErrorAction SilentlyContinue) {
    Write-Host "== selene =="
    selene src --allow-warnings
} else {
    Write-Warning "selene not installed (cargo install selene, or aftman/rokit)"
}

if (Get-Command lune -ErrorAction SilentlyContinue) {
    Write-Host "== standalone Luau smoke tests =="
    lune run tests/run_lune.luau
} else {
    Write-Warning "lune not installed; skipping standalone Luau smoke tests"
}
