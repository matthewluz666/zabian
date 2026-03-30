import asyncio
import logging
import json
import re
import base64
import time
from typing import Optional, Any
from pathlib import Path

from .adb_bridge import ADBBridge

log = logging.getLogger("zabian.android")

# Common package names
APP_ALIASES: dict[str, str] = {
    "spotify": "com.spotify.music",
    "youtube": "com.google.android.youtube",
    "netflix": "com.netflix.mediaclient",
    "instagram": "com.instagram.android",
    "twitter": "com.twitter.android",
    "x": "com.twitter.android",
    "tiktok": "com.zhiliaoapp.musically",
    "snapchat": "com.snapchat.android",
    "whatsapp": "com.whatsapp",
    "telegram": "org.telegram.messenger",
    "discord": "com.discord",
    "reddit": "com.reddit.frontpage",
    "chrome": "com.android.chrome",
    "firefox": "org.mozilla.firefox",
    "maps": "com.google.android.apps.maps",
    "google maps": "com.google.android.apps.maps",
    "uber": "com.ubercab",
    "lyft": "com.lyft.android",
    "doordash": "com.dd.doordash",
    "camera": "com.android.camera2",
    "photos": "com.google.android.apps.photos",
    "gmail": "com.google.android.gm",
    "calendar": "com.google.android.calendar",
    "clock": "com.google.android.deskclock",
    "calculator": "com.google.android.calculator",
    "settings": "com.android.settings",
    "phone": "com.android.dialer",
    "messages": "com.google.android.apps.messaging",
    "contacts": "com.google.android.contacts",
    "files": "com.google.android.apps.nbu.files",
    "play store": "com.android.vending",
    "amazon": "com.amazon.mShop.android.shopping",
}

KEYCODE = {
    "home": 3, "back": 4, "call": 5, "endcall": 6,
    "volume_up": 24, "volume_down": 25, "power": 26,
    "camera": 27, "media_play_pause": 85, "media_stop": 86,
    "media_next": 87, "media_previous": 88, "media_rewind": 89,
    "media_fast_forward": 90, "mute": 91, "page_up": 92,
    "page_down": 93, "brightness_down": 220, "brightness_up": 221,
    "sleep": 223, "wakeup": 224, "app_switch": 187,
    "notification": 83,
}


class AndroidAgent:
    """
    Full Android device control via ADB.
    Everything from app launch to SMS to settings to screen control.
    """

    def __init__(self):
        self.adb = ADBBridge()
        self._initialized = False
        self._device_info_cache: dict = {}

    async def initialize(self) -> bool:
        self._initialized = await self.adb.initialize()
        if self._initialized and self.adb.connected:
            asyncio.create_task(self._cache_device_info())
        return self._initialized

    # ================================================================
    # DEVICE STATUS
    # ================================================================

    async def get_device_status(self) -> dict:
        """Full device snapshot — battery, model, Android version, storage, network."""
        if not self.adb.connected:
            await self.adb.refresh_devices()
        if not self.adb.connected:
            return {"connected": False, "error": "No device connected"}

        results = await asyncio.gather(
            self._get_battery(),
            self._get_device_model(),
            self._get_android_version(),
            self._get_storage(),
            self._get_wifi_info(),
            self._get_screen_state(),
            self._get_volume_levels(),
            return_exceptions=True,
        )

        battery, model, android, storage, wifi, screen, volumes = [
            r if not isinstance(r, Exception) else {} for r in results
        ]

        return {
            "connected": True,
            "serial": self.adb.device_serial,
            "model": model,
            "android_version": android,
            "battery": battery,
            "storage": storage,
            "wifi": wifi,
            "screen_on": screen,
            "volumes": volumes,
        }

    async def _get_battery(self) -> dict:
        _, out, _ = await self.adb.shell("dumpsys battery | grep -E 'level|status|temperature|plugged|health'")
        info = {}
        for line in out.splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                info[k.strip()] = v.strip()
        level = int(info.get("level", -1))
        status_code = int(info.get("status", 0))
        status_map = {1: "unknown", 2: "charging", 3: "discharging", 4: "not charging", 5: "full"}
        temp_raw = int(info.get("temperature", 0))
        return {
            "level": level,
            "status": status_map.get(status_code, "unknown"),
            "charging": status_code == 2,
            "temperature_c": round(temp_raw / 10, 1),
            "health": info.get("health", ""),
        }

    async def _get_device_model(self) -> str:
        _, out, _ = await self.adb.shell("getprop ro.product.model")
        return out.strip()

    async def _get_android_version(self) -> str:
        _, out, _ = await self.adb.shell("getprop ro.build.version.release")
        return out.strip()

    async def _get_storage(self) -> dict:
        _, out, _ = await self.adb.shell("df /data | tail -1")
        parts = out.split()
        if len(parts) >= 4:
            try:
                total_kb = int(parts[1])
                used_kb = int(parts[2])
                free_kb = int(parts[3])
                return {
                    "total_gb": round(total_kb / 1048576, 1),
                    "used_gb": round(used_kb / 1048576, 1),
                    "free_gb": round(free_kb / 1048576, 1),
                    "percent_used": round(used_kb / total_kb * 100, 1) if total_kb > 0 else 0,
                }
            except (ValueError, ZeroDivisionError):
                pass
        return {}

    async def _get_wifi_info(self) -> dict:
        _, out, _ = await self.adb.shell("dumpsys wifi | grep -E 'mNetworkInfo|SSID|signalLevel|linkSpeed'")
        ssid_match = re.search(r'SSID: ([^,]+)', out)
        signal_match = re.search(r'signalLevel=(\d+)', out)
        speed_match = re.search(r'linkSpeed=(\d+)', out)
        return {
            "ssid": ssid_match.group(1).strip() if ssid_match else "Unknown",
            "signal": int(signal_match.group(1)) if signal_match else -1,
            "speed_mbps": int(speed_match.group(1)) if speed_match else -1,
        }

    async def _get_screen_state(self) -> bool:
        _, out, _ = await self.adb.shell("dumpsys power | grep 'mHoldingDisplaySuspendBlocker'")
        return "true" in out.lower()

    async def _get_volume_levels(self) -> dict:
        _, out, _ = await self.adb.shell("dumpsys audio | grep -E 'STREAM_MUSIC|STREAM_RING|STREAM_NOTIFICATION|STREAM_ALARM' | grep 'Current:'")
        volumes = {}
        for line in out.splitlines():
            for stream in ["MUSIC", "RING", "NOTIFICATION", "ALARM"]:
                if stream in line:
                    m = re.search(r'Current: (\d+)', line)
                    if m:
                        volumes[stream.lower()] = int(m.group(1))
        return volumes

    async def _cache_device_info(self):
        self._device_info_cache = await self.get_device_status()

    # ================================================================
    # SCREEN CONTROL
    # ================================================================

    async def screen_on(self) -> str:
        state = await self._get_screen_state()
        if not state:
            await self.adb.shell("input keyevent 224")  # WAKEUP
        return "Screen turned on." if not state else "Screen was already on."

    async def screen_off(self) -> str:
        await self.adb.shell("input keyevent 223")  # SLEEP
        return "Screen turned off."

    async def screenshot(self, save_path: Optional[str] = None) -> tuple[bool, str, Optional[bytes]]:
        """Take a screenshot. Returns (success, message, png_bytes)."""
        remote = "/sdcard/zabian_screenshot.png"
        code, _, err = await self.adb.shell(f"screencap -p {remote}")
        if code != 0:
            return False, f"Screenshot failed: {err}", None

        local = save_path or "/tmp/zabian_screenshot.png"
        code2, _, err2 = await self.adb.pull(remote, local)
        if code2 != 0:
            return False, f"Pull failed: {err2}", None

        await self.adb.shell(f"rm {remote}")

        try:
            data = Path(local).read_bytes()
            return True, "Screenshot captured.", data
        except Exception as e:
            return False, str(e), None

    async def screen_record(self, duration_s: int = 10) -> tuple[bool, str]:
        """Record screen for N seconds."""
        remote = f"/sdcard/zabian_record_{int(time.time())}.mp4"
        code, _, err = await self.adb.shell(
            f"screenrecord --time-limit {duration_s} {remote}",
            timeout=duration_s + 10,
        )
        return code == 0, remote if code == 0 else err

    # ================================================================
    # INPUT CONTROL (TAP, SWIPE, TYPE, KEYS)
    # ================================================================

    async def tap(self, x: int, y: int) -> str:
        await self.adb.shell(f"input tap {x} {y}")
        return f"Tapped ({x}, {y})."

    async def swipe(self, x1: int, y1: int, x2: int, y2: int, duration_ms: int = 300) -> str:
        await self.adb.shell(f"input swipe {x1} {y1} {x2} {y2} {duration_ms}")
        return f"Swiped from ({x1},{y1}) to ({x2},{y2})."

    async def type_text(self, text: str) -> str:
        escaped = text.replace(" ", "%s").replace("'", "\\'").replace('"', '\\"')
        await self.adb.shell(f"input text '{escaped}'")
        return f"Typed: {text}"

    async def press_key(self, key: str) -> str:
        keycode = KEYCODE.get(key.lower())
        if keycode is None:
            return f"Unknown key: {key}"
        await self.adb.shell(f"input keyevent {keycode}")
        return f"Key pressed: {key}"

    async def scroll_down(self, amount: int = 500) -> str:
        _, out, _ = await self.adb.shell("wm size")
        m = re.search(r'(\d+)x(\d+)', out)
        if m:
            cx = int(m.group(1)) // 2
            cy = int(m.group(2)) // 2
            await self.adb.shell(f"input swipe {cx} {cy + amount // 2} {cx} {cy - amount // 2} 400")
            return "Scrolled down."
        return "Could not determine screen size."

    async def swipe_up_unlock(self) -> str:
        """Swipe up to unlock screen."""
        _, out, _ = await self.adb.shell("wm size")
        m = re.search(r'(\d+)x(\d+)', out)
        if m:
            w, h = int(m.group(1)), int(m.group(2))
            await self.adb.shell(f"input swipe {w//2} {int(h*0.8)} {w//2} {int(h*0.2)} 500")
            return "Swiped up to unlock."
        return "Swipe failed."

    # ================================================================
    # APP CONTROL
    # ================================================================

    async def launch_app(self, app_name: str) -> str:
        pkg = self._resolve_package(app_name)
        code, out, err = await self.adb.shell(
            f"monkey -p {pkg} -c android.intent.category.LAUNCHER 1"
        )
        if code == 0 and "Events injected: 1" in out:
            return f"Launched {app_name.title()}."
        # Fallback: am start with main activity
        code2, _, err2 = await self.adb.shell(
            f"am start -n $(cmd package resolve-activity --brief {pkg} | tail -1)"
        )
        return f"Launched {app_name.title()}." if code2 == 0 else f"Could not launch {app_name}: {err or err2}"

    async def kill_app(self, app_name: str) -> str:
        pkg = self._resolve_package(app_name)
        code, _, _ = await self.adb.shell(f"am force-stop {pkg}")
        return f"Killed {app_name.title()}." if code == 0 else f"Could not kill {app_name}."

    async def list_installed_apps(self, include_system: bool = False) -> list[str]:
        flag = "" if include_system else "-3"
        _, out, _ = await self.adb.shell(f"pm list packages {flag}")
        pkgs = [line.replace("package:", "").strip() for line in out.splitlines() if line.startswith("package:")]
        return sorted(pkgs)

    async def get_current_app(self) -> str:
        _, out, _ = await self.adb.shell(
            "dumpsys activity activities | grep 'mCurrentFocus' | head -1"
        )
        m = re.search(r'[\w.]+/[\w.]+', out)
        return m.group(0) if m else "Unknown"

    async def get_running_apps(self) -> list[str]:
        _, out, _ = await self.adb.shell("ps -A | grep -v 'ps -A'")
        apps = set()
        for line in out.splitlines():
            parts = line.split()
            if parts and "/" in parts[-1]:
                pkg = parts[-1].split(":")[0]
                if "." in pkg and not pkg.startswith("com.android.system"):
                    apps.add(pkg)
        return list(apps)

    async def open_url(self, url: str) -> str:
        if not url.startswith("http"):
            url = "https://" + url
        code, _, _ = await self.adb.shell(f"am start -a android.intent.action.VIEW -d '{url}'")
        return f"Opened {url}." if code == 0 else f"Failed to open {url}."

    async def install_apk(self, apk_path: str) -> str:
        code, out, err = await self.adb.adb(["install", "-r", apk_path], timeout=60)
        return "APK installed successfully." if "Success" in out else f"Install failed: {err}"

    # ================================================================
    # NOTIFICATIONS
    # ================================================================

    async def get_notifications(self) -> list[dict]:
        _, out, _ = await self.adb.shell("dumpsys notification --noredact 2>/dev/null | head -300")
        notifications = []
        current: dict = {}
        for line in out.splitlines():
            line = line.strip()
            if line.startswith("NotificationRecord"):
                if current:
                    notifications.append(current)
                current = {}
            elif "pkg=" in line:
                m = re.search(r"pkg=([\w.]+)", line)
                if m:
                    current["pkg"] = m.group(1)
            elif line.startswith("title="):
                current["title"] = line[6:].strip()
            elif line.startswith("text="):
                current["text"] = line[5:].strip()
        if current:
            notifications.append(current)
        return [n for n in notifications if "title" in n or "pkg" in n][:20]

    async def clear_notifications(self) -> str:
        await self.adb.shell("service call notification 1")
        return "Notifications cleared."

    async def pull_down_notification_shade(self) -> str:
        await self.adb.shell("cmd statusbar expand-notifications")
        return "Notification shade opened."

    # ================================================================
    # MESSAGING / SMS
    # ================================================================

    async def get_sms(self, count: int = 5) -> list[dict]:
        """Read recent SMS messages via content provider."""
        _, out, _ = await self.adb.shell(
            f"content query --uri content://sms/inbox --projection address:body:date:read "
            f"--sort 'date DESC' | head -n {count * 5}"
        )
        messages = []
        current: dict = {}
        for line in out.splitlines():
            line = line.strip()
            if line.startswith("Row:"):
                if current:
                    messages.append(current)
                current = {}
            for field in ["address", "body", "date"]:
                if f"{field}=" in line:
                    m = re.search(f"{field}=([^,]+)", line)
                    if m:
                        current[field] = m.group(1).strip()
        if current:
            messages.append(current)
        # Convert epoch ms to readable
        for msg in messages:
            if "date" in msg:
                try:
                    from datetime import datetime
                    msg["date"] = datetime.fromtimestamp(int(msg["date"]) / 1000).strftime("%b %d %H:%M")
                except Exception:
                    pass
        return messages[:count]

    async def send_sms(self, number: str, message: str) -> str:
        """Send SMS via intent."""
        escaped = message.replace(" ", "%s").replace("'", "")
        code, _, err = await self.adb.shell(
            f"am start -a android.intent.action.SENDTO -d sms:{number} "
            f"--es sms_body '{escaped}' --ez exit_on_sent true"
        )
        if code != 0:
            return f"Failed to open SMS intent: {err}"
        await asyncio.sleep(1.5)
        # Auto-send by pressing the send button (key event)
        await self.adb.shell("input keyevent 66")  # ENTER
        return f"SMS sent to {number}: {message}"

    # ================================================================
    # CALLS
    # ================================================================

    async def make_call(self, number: str) -> str:
        code, _, err = await self.adb.shell(
            f"am start -a android.intent.action.CALL -d tel:{number}"
        )
        return f"Calling {number}..." if code == 0 else f"Call failed: {err}"

    async def end_call(self) -> str:
        await self.adb.shell("input keyevent 6")  # ENDCALL
        return "Call ended."

    async def answer_call(self) -> str:
        await self.adb.shell("input keyevent 5")  # CALL (answer)
        return "Call answered."

    # ================================================================
    # MEDIA CONTROL
    # ================================================================

    async def media_play_pause(self) -> str:
        await self.adb.shell("input keyevent 85")
        return "Media play/pause toggled."

    async def media_next(self) -> str:
        await self.adb.shell("input keyevent 87")
        return "Skipped to next track."

    async def media_previous(self) -> str:
        await self.adb.shell("input keyevent 88")
        return "Went to previous track."

    async def media_stop(self) -> str:
        await self.adb.shell("input keyevent 86")
        return "Media stopped."

    async def volume_up(self, steps: int = 1) -> str:
        for _ in range(steps):
            await self.adb.shell("input keyevent 24")
        return f"Volume raised by {steps} step(s)."

    async def volume_down(self, steps: int = 1) -> str:
        for _ in range(steps):
            await self.adb.shell("input keyevent 25")
        return f"Volume lowered by {steps} step(s)."

    async def set_media_volume(self, level: int) -> str:
        """Set absolute media volume (0–15 typical)."""
        # First mute then raise to target
        await self.adb.shell("media volume --stream 3 --set 0")
        await self.adb.shell(f"media volume --stream 3 --set {level}")
        return f"Media volume set to {level}."

    async def mute(self) -> str:
        await self.adb.shell("input keyevent 91")
        return "Muted."

    async def get_now_playing(self) -> str:
        _, out, _ = await self.adb.shell(
            "dumpsys media_session | grep -A 10 'state=PlaybackState' | head -20"
        )
        title_m = re.search(r"description=([^\n,]+)", out)
        return title_m.group(1).strip() if title_m else "Nothing playing or media info unavailable."

    # ================================================================
    # SETTINGS CONTROL
    # ================================================================

    async def set_wifi(self, enabled: bool) -> str:
        state = "enable" if enabled else "disable"
        await self.adb.shell(f"svc wifi {state}")
        return f"WiFi {'enabled' if enabled else 'disabled'}."

    async def set_bluetooth(self, enabled: bool) -> str:
        state = "enable" if enabled else "disable"
        await self.adb.shell(f"svc bluetooth {state}")
        return f"Bluetooth {'enabled' if enabled else 'disabled'}."

    async def set_mobile_data(self, enabled: bool) -> str:
        state = "enable" if enabled else "disable"
        await self.adb.shell(f"svc data {state}")
        return f"Mobile data {'enabled' if enabled else 'disabled'}."

    async def set_airplane_mode(self, enabled: bool) -> str:
        val = 1 if enabled else 0
        await self.adb.shell(f"settings put global airplane_mode_on {val}")
        await self.adb.shell(
            f"am broadcast -a android.intent.action.AIRPLANE_MODE --ez state {'true' if enabled else 'false'}"
        )
        return f"Airplane mode {'ON' if enabled else 'OFF'}."

    async def set_brightness(self, level: int) -> str:
        """Set brightness 0-255."""
        level = max(0, min(255, level))
        await self.adb.shell("settings put system screen_brightness_mode 0")  # manual mode
        await self.adb.shell(f"settings put system screen_brightness {level}")
        pct = round(level / 255 * 100)
        return f"Brightness set to {pct}%."

    async def set_do_not_disturb(self, enabled: bool) -> str:
        # DND via notification manager
        val = 1 if enabled else 0
        await self.adb.shell(f"cmd notification set_dnd {val}")
        return f"Do Not Disturb {'ON' if enabled else 'OFF'}."

    async def set_auto_rotate(self, enabled: bool) -> str:
        val = 1 if enabled else 0
        await self.adb.shell(f"settings put system accelerometer_rotation {val}")
        return f"Auto-rotate {'enabled' if enabled else 'disabled'}."

    async def set_font_size(self, scale: float = 1.0) -> str:
        await self.adb.shell(f"settings put system font_scale {scale}")
        return f"Font scale set to {scale}."

    async def open_settings_page(self, page: str = "main") -> str:
        settings_map = {
            "wifi": "android.settings.WIFI_SETTINGS",
            "bluetooth": "android.settings.BLUETOOTH_SETTINGS",
            "display": "android.settings.DISPLAY_SETTINGS",
            "sound": "android.settings.SOUND_SETTINGS",
            "location": "android.settings.LOCATION_SOURCE_SETTINGS",
            "security": "android.settings.SECURITY_SETTINGS",
            "battery": "android.intent.action.POWER_USAGE_SUMMARY",
            "apps": "android.settings.APPLICATION_SETTINGS",
            "storage": "android.settings.INTERNAL_STORAGE_SETTINGS",
            "accessibility": "android.settings.ACCESSIBILITY_SETTINGS",
            "developer": "android.settings.APPLICATION_DEVELOPMENT_SETTINGS",
        }
        action = settings_map.get(page.lower(), "android.settings.SETTINGS")
        code, _, _ = await self.adb.shell(f"am start -a {action}")
        return f"Opened {page} settings." if code == 0 else f"Failed to open {page} settings."

    # ================================================================
    # FILE SYSTEM
    # ================================================================

    async def list_files(self, path: str = "/sdcard/") -> list[str]:
        _, out, _ = await self.adb.shell(f"ls -la {path}")
        return out.splitlines()

    async def push_file(self, local_path: str, remote_path: str = "/sdcard/") -> str:
        code, out, err = await self.adb.push(local_path, remote_path)
        return out if code == 0 else f"Push failed: {err}"

    async def pull_file(self, remote_path: str, local_path: str = ".") -> str:
        code, out, err = await self.adb.pull(remote_path, local_path)
        return out if code == 0 else f"Pull failed: {err}"

    async def delete_file(self, remote_path: str) -> str:
        code, _, err = await self.adb.shell(f"rm -rf '{remote_path}'")
        return f"Deleted {remote_path}." if code == 0 else f"Delete failed: {err}"

    # ================================================================
    # SYSTEM INFO & POWER
    # ================================================================

    async def get_cpu_usage(self) -> str:
        _, out, _ = await self.adb.shell("top -n 1 -b | head -20")
        return out

    async def get_memory_info(self) -> dict:
        _, out, _ = await self.adb.shell("cat /proc/meminfo | head -5")
        info = {}
        for line in out.splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                val_m = re.search(r"(\d+)", v)
                if val_m:
                    info[k.strip()] = round(int(val_m.group(1)) / 1024, 1)
        return info

    async def reboot(self, mode: str = "normal") -> str:
        modes = {
            "normal": "reboot",
            "recovery": "reboot recovery",
            "bootloader": "reboot bootloader",
            "fastboot": "reboot fastboot",
        }
        cmd = modes.get(mode, "reboot")
        await self.adb.shell(cmd)
        return f"Device rebooting ({mode})..."

    async def shutdown(self) -> str:
        await self.adb.shell("reboot -p")
        return "Device shutting down."

    async def get_ip_address(self) -> str:
        _, out, _ = await self.adb.shell(
            "ip addr show wlan0 | grep 'inet ' | awk '{print $2}' | cut -d/ -f1"
        )
        ip = out.strip()
        if not ip:
            _, out2, _ = await self.adb.shell("ifconfig wlan0 2>/dev/null | grep 'inet addr'")
            m = re.search(r"inet addr:(\S+)", out2)
            ip = m.group(1) if m else "Unknown"
        return ip

    async def get_clipboard(self) -> str:
        _, out, _ = await self.adb.shell(
            "am broadcast -a clipper.get 2>/dev/null || echo 'Clipboard access requires Clipper app'"
        )
        return out.strip()

    async def set_clipboard(self, text: str) -> str:
        escaped = text.replace("'", "")
        code, _, _ = await self.adb.shell(f"am broadcast -a clipper.set -e text '{escaped}'")
        return f"Clipboard set to: {text}" if code == 0 else "Set clipboard failed (requires Clipper app)."

    async def enable_wifi_adb(self) -> tuple[bool, str]:
        return await self.adb.enable_wifi_adb()

    # ================================================================
    # CONTACTS
    # ================================================================

    async def get_contacts(self, search: str = "", limit: int = 10) -> list[dict]:
        where = f"--where \"display_name LIKE '%{search}%'\" " if search else ""
        _, out, _ = await self.adb.shell(
            f"content query --uri content://contacts/phones "
            f"--projection display_name:number {where}| head -n {limit * 4}"
        )
        contacts = []
        current: dict = {}
        for line in out.splitlines():
            if line.startswith("Row:"):
                if current:
                    contacts.append(current)
                current = {}
            m_name = re.search(r"display_name=([^,]+)", line)
            m_num = re.search(r"number=([^,]+)", line)
            if m_name:
                current["name"] = m_name.group(1).strip()
            if m_num:
                current["number"] = m_num.group(1).strip()
        if current:
            contacts.append(current)
        return contacts[:limit]

    async def find_contact_number(self, name: str) -> Optional[str]:
        contacts = await self.get_contacts(search=name, limit=3)
        return contacts[0]["number"] if contacts else None

    # ================================================================
    # CAMERA
    # ================================================================

    async def take_photo(self) -> tuple[bool, str, Optional[bytes]]:
        remote = f"/sdcard/DCIM/zabian_{int(time.time())}.jpg"
        code, _, err = await self.adb.shell(
            f"am start -a android.media.action.STILL_IMAGE_CAMERA"
        )
        if code != 0:
            return False, f"Could not open camera: {err}", None
        await asyncio.sleep(2)
        await self.adb.shell("input keyevent 27")  # CAMERA key
        await asyncio.sleep(1.5)
        # Pull latest photo
        _, latest, _ = await self.adb.shell("ls -t /sdcard/DCIM/Camera/*.jpg 2>/dev/null | head -1")
        if not latest.strip():
            return False, "Photo taken but could not find file.", None
        return await self.screenshot(save_path="/tmp/zabian_photo.jpg")

    # ================================================================
    # NLP INTENT DISPATCHER
    # ================================================================

    async def handle_intent(self, intent: str, params: dict) -> str:
        """
        Dispatch natural language intent to the right action.
        Called by the orchestrator when Android-related query is detected.
        """
        intent = intent.lower()
        handlers = {
            "launch_app": lambda: self.launch_app(params.get("app", "")),
            "kill_app": lambda: self.kill_app(params.get("app", "")),
            "screenshot": lambda: self._screenshot_message(),
            "screen_on": lambda: self.screen_on(),
            "screen_off": lambda: self.screen_off(),
            "volume_up": lambda: self.volume_up(params.get("steps", 1)),
            "volume_down": lambda: self.volume_down(params.get("steps", 1)),
            "mute": lambda: self.mute(),
            "media_play_pause": lambda: self.media_play_pause(),
            "media_next": lambda: self.media_next(),
            "media_previous": lambda: self.media_previous(),
            "get_battery": lambda: self._battery_message(),
            "get_status": lambda: self._status_message(),
            "get_notifications": lambda: self._notifications_message(),
            "clear_notifications": lambda: self.clear_notifications(),
            "get_sms": lambda: self._sms_message(params.get("count", 5)),
            "send_sms": lambda: self._send_sms_smart(params),
            "make_call": lambda: self._call_smart(params),
            "end_call": lambda: self.end_call(),
            "wifi_on": lambda: self.set_wifi(True),
            "wifi_off": lambda: self.set_wifi(False),
            "bluetooth_on": lambda: self.set_bluetooth(True),
            "bluetooth_off": lambda: self.set_bluetooth(False),
            "airplane_on": lambda: self.set_airplane_mode(True),
            "airplane_off": lambda: self.set_airplane_mode(False),
            "dnd_on": lambda: self.set_do_not_disturb(True),
            "dnd_off": lambda: self.set_do_not_disturb(False),
            "brightness": lambda: self.set_brightness(params.get("level", 128)),
            "open_settings": lambda: self.open_settings_page(params.get("page", "main")),
            "open_url": lambda: self.open_url(params.get("url", "")),
            "get_contacts": lambda: self._contacts_message(params.get("search", "")),
            "wifi_adb": lambda: self._wifi_adb_message(),
            "reboot": lambda: self.reboot(params.get("mode", "normal")),
            "now_playing": lambda: self.get_now_playing(),
        }
        handler = handlers.get(intent)
        if handler:
            result = await handler()
            if isinstance(result, tuple):
                return result[1]
            return str(result)
        return f"Unknown Android intent: {intent}"

    async def _screenshot_message(self) -> str:
        ok, msg, _ = await self.screenshot()
        return msg

    async def _battery_message(self) -> str:
        info = await self._get_battery()
        charging_str = " (charging)" if info.get("charging") else ""
        return f"Battery: {info['level']}%{charging_str}, {info['temperature_c']}°C, status: {info['status']}."

    async def _status_message(self) -> str:
        status = await self.get_device_status()
        if not status.get("connected"):
            return "No Android device connected."
        b = status.get("battery", {})
        w = status.get("wifi", {})
        return (
            f"{status.get('model', 'Android')} — Android {status.get('android_version', '?')} | "
            f"Battery: {b.get('level', '?')}%{' ⚡' if b.get('charging') else ''} | "
            f"WiFi: {w.get('ssid', 'Unknown')} | "
            f"Storage free: {status.get('storage', {}).get('free_gb', '?')} GB"
        )

    async def _notifications_message(self, count: int = 10) -> str:
        notifs = await self.get_notifications()
        if not notifs:
            return "No active notifications."
        lines = []
        for n in notifs[:count]:
            pkg = n.get("pkg", "").split(".")[-1]
            title = n.get("title", "")
            text = n.get("text", "")
            lines.append(f"• **{pkg}**: {title} — {text}")
        return "\n".join(lines)

    async def _sms_message(self, count: int = 5) -> str:
        msgs = await self.get_sms(count=count)
        if not msgs:
            return "No SMS messages found."
        lines = []
        for m in msgs:
            sender = m.get("address", "Unknown")
            body = m.get("body", "")[:100]
            date = m.get("date", "")
            lines.append(f"• **{sender}** ({date}): {body}")
        return "\n".join(lines)

    async def _send_sms_smart(self, params: dict) -> str:
        number = params.get("number") or params.get("to", "")
        message = params.get("message", "")
        name = params.get("name", "")
        if name and not number:
            number = await self.find_contact_number(name)
            if not number:
                return f"Could not find contact: {name}"
        if not number:
            return "No number provided for SMS."
        return await self.send_sms(number, message)

    async def _call_smart(self, params: dict) -> str:
        number = params.get("number") or params.get("to", "")
        name = params.get("name", "")
        if name and not number:
            number = await self.find_contact_number(name)
            if not number:
                return f"Could not find contact: {name}"
        if not number:
            return "No number provided for call."
        return await self.make_call(number)

    async def _contacts_message(self, search: str = "") -> str:
        contacts = await self.get_contacts(search=search, limit=8)
        if not contacts:
            return "No contacts found."
        return "\n".join(f"• **{c.get('name', 'Unknown')}**: {c.get('number', '')}" for c in contacts)

    async def _wifi_adb_message(self) -> str:
        ok, ip = await self.enable_wifi_adb()
        if ok:
            return f"WiFi ADB enabled. Connect wirelessly with: `adb connect {ip}:5555`"
        return "Could not enable WiFi ADB. Make sure device is connected via USB first."

    def _resolve_package(self, app_name: str) -> str:
        lower = app_name.lower().strip()
        if "." in lower:
            return lower
        return APP_ALIASES.get(lower, f"com.{lower.replace(' ', '.')}")
