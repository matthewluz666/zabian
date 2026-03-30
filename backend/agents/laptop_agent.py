"""
Laptop Agent — OS-level control of the machine running the ZABIAN backend.
Works on Windows, macOS, and Linux. Commands arrive via the orchestrator.
"""
from __future__ import annotations

import asyncio
import logging
import platform
import subprocess
import sys
from pathlib import Path
from typing import Optional

log = logging.getLogger("zabian.laptop")

OS = platform.system()  # "Windows" | "Darwin" | "Linux"


class LaptopAgent:
    """Controls the laptop OS: open apps, screenshot, media, clipboard, etc."""

    # ── App aliases ──────────────────────────────────────────────────────────

    _WIN_APPS: dict[str, str] = {
        "spotify":   "spotify",
        "chrome":    "chrome",
        "firefox":   "firefox",
        "notepad":   "notepad",
        "explorer":  "explorer",
        "terminal":  "wt",
        "powershell":"powershell",
        "calculator":"calc",
        "settings":  "ms-settings:",
        "edge":      "msedge",
        "vscode":    "code",
        "discord":   "discord",
        "slack":     "slack",
        "teams":     "teams",
    }

    _MAC_APPS: dict[str, str] = {
        "spotify":  "Spotify",
        "chrome":   "Google Chrome",
        "firefox":  "Firefox",
        "safari":   "Safari",
        "terminal": "Terminal",
        "finder":   "Finder",
        "settings": "System Preferences",
        "vscode":   "Visual Studio Code",
        "discord":  "Discord",
    }

    # ── Public API ───────────────────────────────────────────────────────────

    async def open_app(self, name: str) -> str:
        name_lower = name.lower().strip()
        if OS == "Windows":
            exe = self._WIN_APPS.get(name_lower, name_lower)
            ok = await self._run(f'start "" "{exe}"', shell=True)
            return f"Opening {name} on laptop." if ok else f"Could not open {name}."
        elif OS == "Darwin":
            app = self._MAC_APPS.get(name_lower, name.title())
            ok = await self._run(["open", "-a", app])
            return f"Opening {app} on laptop." if ok else f"Could not open {name}."
        else:
            ok = await self._run([name_lower])
            return f"Launched {name}." if ok else f"Could not launch {name}."

    async def take_screenshot(self, save_path: Optional[str] = None) -> tuple[bool, str, Optional[bytes]]:
        path = save_path or str(Path.home() / "zabian_laptop_screenshot.png")
        if OS == "Windows":
            script = (
                "Add-Type -AssemblyName System.Windows.Forms; "
                "$bmp=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds; "
                "$img=New-Object System.Drawing.Bitmap($bmp.Width,$bmp.Height); "
                "$g=[System.Drawing.Graphics]::FromImage($img); "
                f"$g.CopyFromScreen($bmp.Location,[System.Drawing.Point]::Empty,$bmp.Size); "
                f"$img.Save('{path}'); "
                "$g.Dispose(); $img.Dispose()"
            )
            ok = await self._run(["powershell", "-Command", script])
        elif OS == "Darwin":
            ok = await self._run(["screencapture", "-x", path])
        else:
            ok = await self._run(["import", "-window", "root", path])

        if ok and Path(path).exists():
            data = Path(path).read_bytes()
            return True, f"Screenshot saved ({len(data)//1024} KB).", data
        return False, "Screenshot failed.", None

    async def get_system_info(self) -> dict:
        import psutil
        cpu = psutil.cpu_percent(interval=0.3)
        mem = psutil.virtual_memory()
        disk = psutil.disk_usage("/")
        return {
            "os": f"{OS} {platform.version()[:30]}",
            "cpu_percent": cpu,
            "ram_used_gb": round(mem.used / 1e9, 1),
            "ram_total_gb": round(mem.total / 1e9, 1),
            "disk_free_gb": round(disk.free / 1e9, 1),
            "disk_total_gb": round(disk.total / 1e9, 1),
        }

    async def media_key(self, action: str) -> str:
        if OS == "Windows":
            keycodes = {
                "play_pause": "0xB3", "next": "0xB0",
                "previous": "0xB1", "stop": "0xB2",
                "volume_up": "0xAF", "volume_down": "0xAE", "mute": "0xAD",
            }
            code = keycodes.get(action)
            if code:
                script = (
                    f"Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;"
                    f"public class K{{[DllImport(\"user32\")]public static extern void keybd_event(byte b,byte s,int f,int e);}}'; "
                    f"[K]::keybd_event({code}, 0, 1, 0); [K]::keybd_event({code}, 0, 2, 0)"
                )
                ok = await self._run(["powershell", "-Command", script])
                return f"Media key: {action}" if ok else "Media key failed."
        elif OS == "Darwin":
            apple_keys = {
                "play_pause": "play/pause",
                "next": "next track",
                "previous": "previous track",
            }
            key = apple_keys.get(action, action)
            script = f'tell application "System Events" to key code 0 using command down'
            ok = await self._run(["osascript", "-e", script])
            return f"Media: {action}"
        return f"Media control not supported on {OS}."

    async def type_text(self, text: str) -> str:
        if OS == "Windows":
            script = (
                "Add-Type -AssemblyName System.Windows.Forms; "
                f"[System.Windows.Forms.SendKeys]::SendWait('{text.replace(\"'\", \"''\")}');"
            )
            ok = await self._run(["powershell", "-Command", script])
            return f"Typed on laptop: {text}" if ok else "Type failed."
        elif OS == "Darwin":
            script = f'tell application "System Events" to keystroke "{text}"'
            ok = await self._run(["osascript", "-e", script])
            return f"Typed: {text}" if ok else "Type failed."
        else:
            ok = await self._run(["xdotool", "type", text])
            return f"Typed: {text}" if ok else "xdotool not available."

    async def run_command(self, cmd: str) -> str:
        """Run a shell command on laptop (requires explicit permission from Guardian)."""
        try:
            proc = await asyncio.create_subprocess_shell(
                cmd,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE,
            )
            stdout, stderr = await asyncio.wait_for(proc.communicate(), timeout=30)
            out = (stdout or b"").decode(errors="replace").strip()
            err = (stderr or b"").decode(errors="replace").strip()
            return out or err or "(no output)"
        except asyncio.TimeoutError:
            return "Command timed out."
        except Exception as e:
            return f"Error: {e}"

    async def get_clipboard(self) -> str:
        if OS == "Windows":
            code, out = await self._capture(["powershell", "-Command", "Get-Clipboard"])
            return out.strip()
        elif OS == "Darwin":
            code, out = await self._capture(["pbpaste"])
            return out.strip()
        else:
            code, out = await self._capture(["xclip", "-selection", "clipboard", "-o"])
            return out.strip()

    # ── Intent dispatcher ────────────────────────────────────────────────────

    async def handle_intent(self, intent: str, params: dict) -> str:
        handlers = {
            "laptop_open_app":       lambda: self.open_app(params.get("app", "")),
            "laptop_screenshot":     lambda: self._screenshot_msg(),
            "laptop_system_info":    lambda: self._sysinfo_msg(),
            "laptop_media_key":      lambda: self.media_key(params.get("action", "play_pause")),
            "laptop_type":           lambda: self.type_text(params.get("text", "")),
            "laptop_run_command":    lambda: self.run_command(params.get("command", "")),
            "laptop_clipboard_get":  lambda: self.get_clipboard(),
        }
        handler = handlers.get(intent)
        if handler:
            result = await handler()
            return str(result) if not isinstance(result, str) else result
        return f"Unknown laptop intent: {intent}"

    async def _screenshot_msg(self) -> str:
        ok, msg, _ = await self.take_screenshot()
        return msg

    async def _sysinfo_msg(self) -> str:
        info = await self.get_system_info()
        return (
            f"Laptop: {info['os']} | "
            f"CPU: {info['cpu_percent']}% | "
            f"RAM: {info['ram_used_gb']}/{info['ram_total_gb']} GB | "
            f"Disk free: {info['disk_free_gb']} GB"
        )

    # ── Helpers ──────────────────────────────────────────────────────────────

    async def _run(self, cmd, shell: bool = False) -> bool:
        try:
            proc = await asyncio.create_subprocess_exec(
                *([cmd] if isinstance(cmd, str) else cmd),
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.DEVNULL,
            ) if not shell else await asyncio.create_subprocess_shell(
                cmd,
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.DEVNULL,
            )
            await asyncio.wait_for(proc.wait(), timeout=20)
            return proc.returncode == 0
        except Exception as e:
            log.debug(f"LaptopAgent._run error: {e}")
            return False

    async def _capture(self, cmd: list[str]) -> tuple[int, str]:
        try:
            proc = await asyncio.create_subprocess_exec(
                *cmd,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.DEVNULL,
            )
            stdout, _ = await asyncio.wait_for(proc.communicate(), timeout=10)
            return proc.returncode or 0, (stdout or b"").decode(errors="replace")
        except Exception:
            return 1, ""
