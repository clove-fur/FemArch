#!/usr/bin/env python3
from pathlib import Path
import re
import sys

profile = Path(sys.argv[1])
grub = profile / "grub" / "grub.cfg"
text = grub.read_text()
pattern = r"(?m)^menuentry [^\n]*--id 'archlinux' \{\n.*?^\}"
match = re.search(pattern, text, re.S)
if match is None or "vmlinuz-linux" not in match[0]:
    sys.exit("Could not identify releng's x86_64 GRUB entry.")
stock = match[0].replace("FemArch Linux live", "FemArch Linux live (standard kernel)")
zen = match[0].replace("vmlinuz-linux", "vmlinuz-linux-zen").replace(
    "initramfs-linux.img", "initramfs-linux-zen.img").replace(
    "FemArch Linux live", "FemArch Linux live (Zen)").replace("'archlinux'", "'femarch-zen'")
grub.write_text(text.replace(match[0], zen + "\n\n" + stock).replace(
    "default=archlinux", "default=femarch-zen"))

for conf in (profile / "syslinux").glob("*.cfg"):
    text = conf.read_text()
    conf.write_text(text.replace("Arch Linux install medium", "FemArch Linux live"))
