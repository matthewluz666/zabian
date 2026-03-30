#!/usr/bin/env bash
# ============================================================
#  build_zebra.sh  —  Build & deploy ZABIAN to Zebra TC53
#  Run from: Zabian/ root  (macOS / Linux)
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="$SCRIPT_DIR/../zabian_mobile"

RELEASE=false
DEPLOY=false
CLEAN=false
DEVICE_SERIAL=""

for arg in "$@"; do
    case $arg in
        --release) RELEASE=true ;;
        --deploy)  DEPLOY=true ;;
        --clean)   CLEAN=true ;;
        --serial=*) DEVICE_SERIAL="${arg#*=}" ;;
    esac
done

step() { echo -e "\n\033[36m[ZABIAN] $1\033[0m"; }
ok()   { echo -e "\033[32m[OK] $1\033[0m"; }
fail() { echo -e "\033[31m[FAIL] $1\033[0m"; exit 1; }

# ── Prerequisites ─────────────────────────────────────────────────────────────
step "Checking prerequisites..."
command -v flutter >/dev/null 2>&1 || fail "flutter not found"
command -v adb     >/dev/null 2>&1 || fail "adb not found"
ok "flutter + adb found"

cd "$MOBILE_DIR"

# ── Clean ─────────────────────────────────────────────────────────────────────
if $CLEAN; then
    step "Cleaning..."
    flutter clean
    ok "Clean done"
fi

# ── Dependencies ──────────────────────────────────────────────────────────────
step "Getting Flutter dependencies..."
flutter pub get
ok "Dependencies resolved"

# ── Build ─────────────────────────────────────────────────────────────────────
if $RELEASE; then
    step "Building RELEASE APK (arm64)..."
    flutter build apk --release --target-platform android-arm64 --split-per-abi
    APK="$MOBILE_DIR/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
else
    step "Building DEBUG APK..."
    flutter build apk --debug --target-platform android-arm64
    APK="$MOBILE_DIR/build/app/outputs/flutter-apk/app-debug.apk"
fi

[[ -f "$APK" ]] || fail "APK not found at $APK"
SIZE=$(du -h "$APK" | cut -f1)
ok "APK built: $APK ($SIZE)"

# ── Deploy ────────────────────────────────────────────────────────────────────
if $DEPLOY; then
    step "Deploying to Zebra TC53..."
    ADB_ARGS=()
    [[ -n "$DEVICE_SERIAL" ]] && ADB_ARGS+=("-s" "$DEVICE_SERIAL")

    DEVICES=$(adb devices | grep -c "device$" || true)
    [[ "$DEVICES" -gt 0 ]] || fail "No Android device detected. Connect TC53 via USB."

    step "Installing APK..."
    adb "${ADB_ARGS[@]}" install -r "$APK"
    ok "APK installed"

    step "Launching ZABIAN..."
    adb "${ADB_ARGS[@]}" shell am start -n "com.zabian.app/.MainActivity"
    ok "ZABIAN launched on device"
fi

echo ""
echo "============================================"
echo "  ZABIAN build complete"
echo "  APK: $APK"
echo "============================================"
echo ""
echo "Next steps:"
echo "  1. Start backend:  cd backend && python main.py"
echo "  2. On TC53:        Settings > ZABIAN > set laptop IP"
echo "  3. Speak 'Zabian' or tap mic"
echo ""
