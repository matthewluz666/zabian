# ============================================================
# ZABIAN Setup Script — Windows PowerShell
# "The constellation that watches over you."
# ============================================================

$ErrorActionPreference = "Stop"
$ZabianVersion = "0.1.0"

function Write-ZabianBanner {
    Write-Host ""
    Write-Host "  ███████╗ █████╗ ██████╗ ██╗ █████╗ ███╗   ██╗" -ForegroundColor Magenta
    Write-Host "     ███╔╝██╔══██╗██╔══██╗██║██╔══██╗████╗  ██║" -ForegroundColor Magenta
    Write-Host "    ███╔╝ ███████║██████╔╝██║███████║██╔██╗ ██║" -ForegroundColor Cyan
    Write-Host "   ███╔╝  ██╔══██║██╔══██╗██║██╔══██║██║╚██╗██║" -ForegroundColor Cyan
    Write-Host "  ███████╗██║  ██║██████╔╝██║██║  ██║██║ ╚████║" -ForegroundColor Magenta
    Write-Host "  ╚══════╝╚═╝  ╚═╝╚═════╝ ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝" -ForegroundColor Magenta
    Write-Host ""
    Write-Host "  The constellation that watches over you. — v$ZabianVersion" -ForegroundColor DarkGray
    Write-Host ""
}

function Write-Step { param($msg) Write-Host "[>>>] $msg" -ForegroundColor Cyan }
function Write-OK   { param($msg) Write-Host "[ OK] $msg" -ForegroundColor Green }
function Write-Warn { param($msg) Write-Host "[!!!] $msg" -ForegroundColor Yellow }
function Write-Fail { param($msg) Write-Host "[ERR] $msg" -ForegroundColor Red }

Write-ZabianBanner

# ---- Check prerequisites ----
Write-Step "Checking prerequisites..."

$missing = @()

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { $missing += "Node.js (https://nodejs.org)" }
if (-not (Get-Command python -ErrorAction SilentlyContinue)) { $missing += "Python 3.11+ (https://python.org)" }
if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) { $missing += "Rust (https://rustup.rs)" }

if ($missing.Count -gt 0) {
    Write-Fail "Missing prerequisites:"
    $missing | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-OK "All prerequisites found."

# ---- Python virtual environment ----
Write-Step "Setting up Python virtual environment..."
$venvPath = ".\backend\.venv"
if (-not (Test-Path $venvPath)) {
    python -m venv $venvPath
    Write-OK "Virtual environment created."
} else {
    Write-OK "Virtual environment already exists."
}

Write-Step "Installing Python dependencies..."
$pip = "$venvPath\Scripts\pip.exe"
& $pip install --upgrade pip -q
& $pip install -r .\backend\requirements.txt
Write-OK "Python dependencies installed."

# ---- Node.js dependencies ----
Write-Step "Installing Node.js dependencies..."
npm install
Write-OK "Node dependencies installed."

# ---- Create .env from example ----
if (-not (Test-Path ".\backend\.env")) {
    if (Test-Path ".\.env.example") {
        Copy-Item ".\.env.example" ".\backend\.env"
        Write-OK "Created backend/.env from .env.example"
        Write-Warn "Edit backend/.env to add your API keys!"
    } else {
        Write-Warn "backend/.env not found. Create it manually from .env.example"
    }
}

# ---- Ollama check (optional) ----
Write-Step "Checking for Ollama..."
if (Get-Command ollama -ErrorAction SilentlyContinue) {
    Write-OK "Ollama found."
    Write-Step "Pulling default model (llama3.1:8b)... This may take a while."
    ollama pull llama3.1:8b
    Write-OK "Ollama model ready."
} else {
    Write-Warn "Ollama not found. Install from https://ollama.ai for local AI."
    Write-Warn "You can still use cloud providers (OpenAI, Anthropic, etc.)"
}

# ---- Data directories ----
Write-Step "Creating data directories..."
$dirs = @(
    "$env:USERPROFILE\.zabian\data",
    "$env:USERPROFILE\.zabian\memory",
    "$env:USERPROFILE\.zabian\models",
    "$env:USERPROFILE\.zabian\chroma"
)
$dirs | ForEach-Object {
    if (-not (Test-Path $_)) {
        New-Item -ItemType Directory -Path $_ -Force | Out-Null
    }
}
Write-OK "Data directories ready at ~\.zabian\"

Write-Host ""
Write-Host "  ============================================" -ForegroundColor Magenta
Write-Host "   ZABIAN is ready to launch." -ForegroundColor White
Write-Host "  ============================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  To start:  .\scripts\start.ps1" -ForegroundColor Cyan
Write-Host "  Or:        npm run start:dev" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Optional setup:" -ForegroundColor DarkGray
Write-Host "  - Add API keys to backend/.env" -ForegroundColor DarkGray
Write-Host "  - Install Piper TTS for voice: https://github.com/rhasspy/piper" -ForegroundColor DarkGray
Write-Host ""
