# ============================================================
#  start.ps1  —  Start ZABIAN backend on Windows
#  Run from: Zabian/scripts/ or Zabian/backend/
# ============================================================

$ErrorActionPreference = "Stop"
$RootDir = Split-Path $PSScriptRoot -Parent
$BackendDir = Join-Path $RootDir "backend"

function Write-Step($msg) { Write-Host "`n[ZABIAN] $msg" -ForegroundColor Cyan }
function Write-OK($msg)   { Write-Host "[OK] $msg" -ForegroundColor Green }
function Write-Fail($msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; exit 1 }

Write-Step "Starting ZABIAN backend..."

# ── Python / venv check ───────────────────────────────────────────────────────
$venvPy = Join-Path $BackendDir "venv\Scripts\python.exe"
if (Test-Path $venvPy) {
    $py = $venvPy
    Write-OK "Using venv Python"
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $py = "python"
    Write-OK "Using system Python"
} else {
    Write-Fail "Python not found. Install Python 3.11+ and add to PATH."
}

# ── Create venv if missing ────────────────────────────────────────────────────
if (-not (Test-Path $venvPy)) {
    Write-Step "Creating virtual environment..."
    & python -m venv (Join-Path $BackendDir "venv")
    $py = $venvPy
    Write-OK "venv created"

    Write-Step "Installing dependencies..."
    $pip = Join-Path $BackendDir "venv\Scripts\pip.exe"
    & $pip install -r (Join-Path $BackendDir "requirements.txt")
    Write-OK "Dependencies installed"
}

# ── .env check ────────────────────────────────────────────────────────────────
$envFile = Join-Path $BackendDir ".env"
$envExample = Join-Path $RootDir "env.example"
if (-not (Test-Path $envFile)) {
    if (Test-Path $envExample) {
        Copy-Item $envExample $envFile
        Write-Host "[!] Created .env from env.example — edit $envFile to set your API keys" -ForegroundColor Yellow
    } else {
        Write-Host "[!] No .env file found. Backend will use defaults." -ForegroundColor Yellow
    }
}

# ── Start server ──────────────────────────────────────────────────────────────
Write-Step "Launching FastAPI server on http://0.0.0.0:8000 ..."
Write-Host ""
Write-Host "  WebSocket (desktop): ws://<your-ip>:8000/ws/zabian" -ForegroundColor Gray
Write-Host "  WebSocket (mobile):  ws://<your-ip>:8000/ws/mobile" -ForegroundColor Gray
Write-Host "  Health check:        http://<your-ip>:8000/health" -ForegroundColor Gray
Write-Host ""
Write-Host "  Press Ctrl+C to stop." -ForegroundColor DarkGray
Write-Host ""

Set-Location $BackendDir
& $py -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
