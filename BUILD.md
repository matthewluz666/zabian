# ZABIAN — Final Build & Deploy Guide
## Zebra TC53 (Android 14) + Laptop Bridge

---

## Prerequisites

### On your laptop (Windows)
```powershell
# 1. Python 3.11+
python --version

# 2. Flutter 3.24+ with Android SDK
flutter --version
flutter doctor    # all green except maybe Xcode (not needed)

# 3. ADB in PATH
adb version

# 4. Android SDK Build Tools 34+ (set in Android Studio or via sdkmanager)
```

### On your Zebra TC53
- **USB Debugging** enabled: `Settings → Developer Options → USB Debugging: ON`
- **Install via USB** enabled: `Settings → Developer Options → Install via USB: ON`
- Connected via USB cable — accept RSA fingerprint prompt when it appears

---

## Step 1 — Install Backend Dependencies

```powershell
cd "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian\backend"

# Create venv
python -m venv venv
.\venv\Scripts\Activate.ps1

# Install dependencies
pip install -r requirements.txt

# Optional: install qrcode for pairing QR
pip install qrcode[pil]
```

**`requirements.txt` must include:**
```
fastapi>=0.115
uvicorn[standard]>=0.30
websockets>=12
python-dotenv>=1.0
chromadb>=0.5
ollama>=0.3
langchain>=0.3
anthropic>=0.30
openai>=1.45
qrcode[pil]>=7.4
psutil>=5.9
```

---

## Step 2 — Configure Environment

```powershell
# Copy example env (if not done yet)
Copy-Item "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian\env.example" `
          "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian\backend\.env"

# Edit .env — minimum required:
notepad "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian\backend\.env"
```

Minimum `.env`:
```
OLLAMA_HOST=http://localhost:11434
OLLAMA_MODEL=llama3.1:8b
DEFAULT_AI_PROVIDER=ollama
ZABIAN_SECRET_KEY=change-me-to-random-string
```

---

## Step 3 — Start the Backend

```powershell
# Option A: Use the start script
.\scripts\start.ps1

# Option B: Manual
cd backend
.\venv\Scripts\Activate.ps1
python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

Verify it's running:
```powershell
# Should return {"status":"ok",...}
Invoke-RestMethod http://localhost:8000/health
```

Get your laptop's local IP (you'll need this on the TC53):
```powershell
(Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Wi-Fi).IPAddress
# Example: 192.168.1.47
```

---

## Step 4 — Install Ollama (local AI, recommended)

```powershell
# Download from https://ollama.ai
# Then pull a model:
ollama pull llama3.1:8b        # 4.7 GB — fast, great quality
ollama pull mistral:7b         # alternative
ollama serve                   # starts on port 11434
```

---

## Step 5 — Build the Flutter APK

```powershell
cd "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian\zabian_mobile"

# Get dependencies
flutter pub get

# Build RELEASE APK (arm64-v8a — optimized for TC53)
flutter build apk --release --target-platform android-arm64 --split-per-abi

# APK location:
# build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

Or use the script:
```powershell
cd "C:\Users\Matty Lutes\.verdent\verdent-projects\Jarvis-d9acae09\Zabian"
.\scripts\build_zebra.ps1 -Release
```

---

## Step 6 — Install APK on Zebra TC53

```powershell
# Verify device is connected
adb devices
# Should show: <serial>    device

# Install APK
adb install -r "zabian_mobile\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk"

# Launch app
adb shell am start -n "com.zabian.app/.MainActivity"
```

Or build + deploy in one command:
```powershell
.\scripts\build_zebra.ps1 -Release -Deploy
```

---

## Step 7 — Connect TC53 to Backend

### Option A: QR Code Pairing (easiest)
1. Open ZABIAN on TC53
2. Tap **Settings** (bottom nav) → **Pair with Laptop**
3. On your laptop browser, open: `http://LAPTOP_IP:8000/api/pair`
4. A QR code will appear — scan it with TC53
5. Tap **CONNECT NOW** — orb turns green

### Option B: Manual IP Entry
1. ZABIAN → Settings
2. Set **Laptop IP** to your laptop's IP (e.g., `192.168.1.47`)
3. Port: `8000`
4. Tap **SAVE & RECONNECT**

---

## Step 8 — Enable Wake Word (Optional)

In ZABIAN Settings → Voice → toggle **Wake Word Detection: ON**

Now say **"Zabian"** — the orb will activate and start listening.

---

## Step 9 — Enable DataWedge Barcode Integration

On TC53, DataWedge is auto-configured on first app launch.
The ZABIAN DataWedge profile is created automatically.

To verify:
1. Open **DataWedge** app on TC53
2. Look for a profile named **ZABIAN**
3. Ensure it's enabled with barcode output → Intent

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| Orb shows OFFLINE | Check laptop IP, backend running, same Wi-Fi |
| `adb devices` empty | Re-plug USB, accept fingerprint on TC53 |
| Build fails: SDK not found | Run `flutter doctor`, install missing components |
| Wake word not working | Microphone permission must be granted on TC53 |
| Barcode not triggering | Check DataWedge profile is active for ZABIAN package |
| Guardian dialog not showing | Ensure backend WebSocket is connected (orb shows green) |

---

## Architecture Quick Reference

```
Zebra TC53 (Flutter)
   └── ConstellationOrb (live painting)
   └── GuardianPermissionDialog (YES/NO overlay)
   └── WakeWordService (foreground, always listening)
   └── DataWedge → barcode → Zabian query
          │ WebSocket ws://LAPTOP_IP:8000/ws/mobile
          ▼
Laptop (FastAPI Backend)
   └── AgentOrchestrator (routes intent)
   └── GuardianAgent (15s permission gate)
   └── AndroidAgent (ADB control via USB/wifi-ADB)
   └── LaptopAgent (OS control)
   └── Ollama (local LLM: llama3.1:8b)
   └── ChromaDB (vector memory)
```

---

**ZABIAN is now complete and feels like real sci-fi.**
