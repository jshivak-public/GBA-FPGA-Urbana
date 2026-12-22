#!/usr/bin/env python3
"""Audit the source-only repository structure; does not compile or simulate HDL."""
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
required = (
    "rtl/core/gba_top.vhd",
    "rtl/core/gba_memorymux.vhd",
    "rtl/core/SyncRamDualByteEnable.vhd",
    "rtl/core/SyncRamDual.vhd",
    "rtl/platform/gba_urbana_top.sv",
    "rtl/platform/ddram.sv",
    "rtl/platform/ddram_cdc.sv",
    "rtl/platform/ddram_to_mig.sv",
    "rtl/platform/gba_framebuffer.sv",
    "rtl/platform/gba_video.sv",
    "rtl/platform/sdcard_init.sv",
    "firmware/src/lw_usb_main.c",
    "firmware/src/lw_usb/MAX3421E.c",
    "firmware/src/lw_usb/transfer.c",
)
errors = [f"Missing required source: {p}" for p in required if not (root / p).is_file()]
hdl = sorted((root / "rtl").rglob("*.vhd")) + sorted((root / "rtl").rglob("*.sv"))
definitions = {}
for path in hdl:
    content = path.read_text(encoding="utf-8", errors="replace")
    pattern = r"^\s*entity\s+(\w+)\s+is\b" if path.suffix == ".vhd" else r"^\s*module\s+(\w+)\b"
    for name in re.findall(pattern, content, flags=re.MULTILINE | re.IGNORECASE):
        key = name.lower()
        if key in definitions:
            errors.append(f"Duplicate HDL definition {name}: {path} and {definitions[key]}")
        definitions[key] = path.relative_to(root)
for target in re.finditer(r"\]\(([^)]+)\)", (root / "README.md").read_text()):
    link = target.group(1)
    if not link.startswith(("https://", "http://", "#")) and not (root / link).exists():
        errors.append(f"Broken README source link: {link}")
if errors:
    print("\n".join(errors))
    sys.exit(1)
print(f"PASS: {len(hdl)} HDL sources, {len(definitions)} unique module/entity definitions, required files and README links.")
if not (root / "rtl/core/gba_bios.vhd").is_file():
    print("NOTE: local BIOS source intentionally absent; see docs/build.md.")
print("Structural check only; no HDL was compiled or simulated.")
