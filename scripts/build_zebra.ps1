# ============================================================
#  build_zebra.ps1  —  Build & deploy ZABIAN to Zebra TC53
#  Run from: Zabian/ root
# ============================================================
param(
    [switch]$Release,
    [switch]$Deploy,
    [switch]$Clean,
    [string]$DeviceSerial = ""
)

$ErrorActionPreference = "Stop"
$MobileDir = Join-Path $PSScriptRoot ".." "zabian_mobile"

function Write-Step($msg) {
    Write-Host "`n[ZABIAN] $msg" -ForegroundColor Cyan
}

function Write-OK($msg) {
    Write-Host "[OK] $msg" -ForegroundColor Green
}

function Write-Fail($msg) {
    Write-Host "[FAIL] $msg" -ForegroundColor Red
    exit 1
}

# ── Check prerequisites ──────────────────────────────────────────────────────
Write-Step "Checking prerequisites..."

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Fail "Flutter not found. Install from https://flutter.dev"
}
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Fail "ADB not found. Install Android SDK platform-tools and add to PATH."
}

Write-OK "flutter + adb found"

# ── Navigate to mobile project ───────────────────────────────────────────────
Set-Location $MobileDir

# ── Clean if requested ───────────────────────────────────────────────────────
if ($Clean) {
    Write-Step "Cleaning previous build..."
    flutter clean
    Write-OK "Clean done"
}

# ── Get dependencies ─────────────────────────────────────────────────────────
Write-Step "Getting Flutter dependencies..."
flutter pub get
Write-OK "Dependencies resolved"

# ── Build APK ────────────────────────────────────────────────────────────────
if ($Release) {
    Write-Step "Building RELEASE APK (arm64-v8a optimized for TC53)..."
    flutter build apk `
        --release `
        --target-platform android-arm64 `
        --split-per-abi
    $ApkPath = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk"
} else {
    Write-Step "Building DEBUG APK..."
    flutter build apk --debug --target-platform android-arm64
    $ApkPath = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-debug.apk"
}

if (-not (Test-Path $ApkPath)) {
    Write-Fail "APK not found at $ApkPath"
}

$ApkSize = [math]::Round((Get-Item $ApkPath).Length / 1MB, 1)
Write-OK "APK built: $ApkPath ($ApkSize MB)"

# ── Deploy to device ─────────────────────────────────────────────────────────
if ($Deploy) {
    Write-Step "Deploying to Zebra TC53..."

    # Check device connection
    $devices = adb devices | Select-String "device$"
    if (-not $devices) {
        Write-Fail "No Android device detected. Connect TC53 via USB and enable ADB debugging."
    }

    $adbArgs = @()
    if ($DeviceSerial -ne "") {
        $adbArgs += @("-s", $DeviceSerial)
    }

    # Install APK
    Write-Step "Installing APK on device..."
    & adb @adbArgs install -r $ApkPath
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "APK installation failed."
    }
    Write-OK "APK installed"

    # Launch app
    Write-Step "Launching ZABIAN..."
    & adb @adbArgs shell am start -n "com.zabian.app/.MainActivity"
    Write-OK "ZABIAN launched on device"
}

# ── Summary ──────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "============================================" -ForegroundColor Magenta
Write-Host "  ZABIAN build complete" -ForegroundColor White
Write-Host "  APK: $ApkPath" -ForegroundColor Gray
Write-Host "============================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Start backend:  cd backend && python main.py" -ForegroundColor Gray
Write-Host "  2. On TC53:        Settings > ZABIAN > set laptop IP" -ForegroundColor Gray
Write-Host "  3. Speak 'Zabian' or tap mic to activate" -ForegroundColor Gray
Write-Host ""
