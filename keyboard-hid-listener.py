"""
Listens to Keychron K2 HE raw-HID reports and flips the monitor input.

Firmware emits a 32-byte report on the vendor-defined raw-HID interface
(VID 0x3434, PID 0x0E20, usage page 0xFF60, usage 0x61):

    byte 0 = 0x01  -> slide just flipped, leaving USB (switch monitor to Mac/HDMI1)
    byte 0 = 0x02  -> transport just settled on USB (switch monitor back to Windows/DP1)

Requires: `pip install hid` (or `pip install hidapi`).
Run on the Windows host — not WSL — since the HID device lives there.
"""

import subprocess
import sys
import time
from pathlib import Path

import hid  # type: ignore

VID = 0x3434
PID = 0x0E20
USAGE_PAGE = 0xFF60
USAGE = 0x61

SWITCH_SCRIPT = Path(__file__).with_name("switch.ps1")


def run_switch(target: str) -> None:
    print(f"[{time.strftime('%X')}] switch -> {target}", flush=True)
    try:
        subprocess.run(
            [
                "powershell.exe",
                "-ExecutionPolicy", "Bypass",
                "-File", str(SWITCH_SCRIPT),
                target,
            ],
            check=False,
            timeout=10,
        )
    except Exception as exc:
        print(f"  switch failed: {exc}", flush=True)


def find_device_path() -> str | None:
    for d in hid.enumerate(VID, PID):
        if d.get("usage_page") == USAGE_PAGE and d.get("usage") == USAGE:
            return d["path"]
    return None


def listen_once() -> None:
    path = find_device_path()
    if not path:
        raise RuntimeError("raw HID interface not found — is keyboard on cable?")

    dev = hid.device()
    dev.open_path(path)
    dev.set_nonblocking(False)
    print(f"listening on {path!r}", flush=True)
    try:
        while True:
            data = dev.read(32, timeout_ms=5000)
            if not data:
                continue
            tag = data[0]
            if tag == 0x01:
                run_switch("hdmi1")
            elif tag == 0x02:
                run_switch("dp1")
            else:
                print(f"unknown tag={tag:#x} data={bytes(data[:8]).hex()}", flush=True)
    finally:
        dev.close()


def main() -> None:
    backoff = 1
    while True:
        try:
            listen_once()
            backoff = 1
        except KeyboardInterrupt:
            print("bye", flush=True)
            return
        except Exception as exc:
            print(f"listener error ({exc!r}), retrying in {backoff}s", flush=True)
            time.sleep(backoff)
            backoff = min(backoff * 2, 30)


if __name__ == "__main__":
    main()
