import asyncio
import logging
import json
import re
from typing import Optional
from dataclasses import dataclass, field

log = logging.getLogger("zabian.adb")

ADB_TIMEOUT = 15
LONG_TIMEOUT = 30


@dataclass
class ADBDevice:
    serial: str
    state: str
    model: str = ""
    android_version: str = ""
    battery: int = -1
    ip_address: str = ""


class ADBBridge:
    """
    Low-level ADB command executor.
    Handles device detection, selection, USB + WiFi modes,
    and raw shell execution with timeouts.
    """

    def __init__(self):
        self._device_serial: Optional[str] = None
        self._adb_available = False
        self._devices: list[ADBDevice] = []

    async def initialize(self) -> bool:
        """Check ADB is installed and detect devices."""
        try:
            code, out, _ = await self._run_adb(["version"], timeout=5)
            if code == 0:
                self._adb_available = True
                log.info(f"ADB found: {out.splitlines()[0]}")
                await self.refresh_devices()
                return True
        except FileNotFoundError:
            log.warning("ADB not found in PATH. Install Android Platform Tools.")
        except Exception as e:
            log.error(f"ADB init error: {e}")
        return False

    async def refresh_devices(self) -> list[ADBDevice]:
        """Refresh list of connected ADB devices."""
        code, out, _ = await self._run_adb(["devices", "-l"], timeout=8)
        self._devices = []
        if code != 0:
            return []

        for line in out.splitlines()[1:]:
            line = line.strip()
            if not line or "offline" in line or "unauthorized" in line:
                continue
            parts = line.split()
            if len(parts) >= 2 and parts[1] in ("device", "emulator"):
                serial = parts[0]
                model = ""
                for p in parts[2:]:
                    if p.startswith("model:"):
                        model = p.split(":", 1)[1].replace("_", " ")
                device = ADBDevice(serial=serial, state="connected", model=model)
                self._devices.append(device)

        if self._devices and not self._device_serial:
            self._device_serial = self._devices[0].serial
            log.info(f"Auto-selected device: {self._device_serial}")

        return self._devices

    @property
    def connected(self) -> bool:
        return self._adb_available and self._device_serial is not None

    @property
    def device_serial(self) -> Optional[str]:
        return self._device_serial

    @property
    def devices(self) -> list[ADBDevice]:
        return self._devices

    def set_device(self, serial: str):
        self._device_serial = serial

    async def shell(self, cmd: str, timeout: int = ADB_TIMEOUT) -> tuple[int, str, str]:
        """Run adb shell command. Returns (returncode, stdout, stderr)."""
        if not self._adb_available:
            return -1, "", "ADB not available"
        args = ["shell", cmd]
        if self._device_serial:
            args = ["-s", self._device_serial] + args
        return await self._run_adb(args, timeout=timeout)

    async def adb(self, args: list[str], timeout: int = ADB_TIMEOUT) -> tuple[int, str, str]:
        """Run raw adb command."""
        if self._device_serial and args[0] not in ("devices", "connect", "disconnect", "version"):
            args = ["-s", self._device_serial] + args
        return await self._run_adb(args, timeout=timeout)

    async def push(self, local: str, remote: str) -> tuple[int, str, str]:
        return await self.adb(["push", local, remote], timeout=LONG_TIMEOUT)

    async def pull(self, remote: str, local: str) -> tuple[int, str, str]:
        return await self.adb(["pull", remote, local], timeout=LONG_TIMEOUT)

    async def connect_wifi(self, ip: str, port: int = 5555) -> bool:
        """Connect to device over WiFi ADB."""
        code, out, _ = await self._run_adb(["connect", f"{ip}:{port}"], timeout=10)
        success = code == 0 and "connected" in out.lower()
        if success:
            self._device_serial = f"{ip}:{port}"
            log.info(f"Connected to {ip}:{port} via WiFi ADB")
        return success

    async def enable_wifi_adb(self) -> tuple[bool, str]:
        """Enable WiFi ADB on the currently connected USB device."""
        code, _, _ = await self.shell("setprop service.adb.tcp.port 5555", timeout=8)
        if code != 0:
            return False, "Failed to set TCP port"
        await self.adb(["tcpip", "5555"], timeout=8)
        code2, ip_out, _ = await self.shell(
            "ip addr show wlan0 | grep 'inet ' | cut -d' ' -f6 | cut -d/ -f1"
        )
        ip = ip_out.strip()
        if not ip:
            code2, ip_out, _ = await self.shell("ifconfig wlan0 | grep 'inet addr'")
            m = re.search(r"inet addr:(\d+\.\d+\.\d+\.\d+)", ip_out)
            ip = m.group(1) if m else ""
        return bool(ip), ip

    async def _run_adb(self, args: list[str], timeout: int = ADB_TIMEOUT) -> tuple[int, str, str]:
        try:
            proc = await asyncio.create_subprocess_exec(
                "adb", *args,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE,
            )
            stdout, stderr = await asyncio.wait_for(proc.communicate(), timeout=timeout)
            return proc.returncode or 0, stdout.decode(errors="replace").strip(), stderr.decode(errors="replace").strip()
        except asyncio.TimeoutError:
            try:
                proc.kill()
            except Exception:
                pass
            return -1, "", f"ADB timeout after {timeout}s"
        except Exception as e:
            return -1, "", str(e)
