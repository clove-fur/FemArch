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

bios = profile / "syslinux"
entries = bios / "archiso_sys-linux.cfg"
text = entries.read_text().replace("Arch Linux install medium", "FemArch Linux live")
standard = re.search(r"(?m)^LABEL arch\n.*?(?=\n\n|\Z)", text, re.S)
if standard is None or "vmlinuz-linux" not in standard[0]:
    sys.exit("Could not identify releng's x86_64 Syslinux entry.")
stock = standard[0].replace("FemArch Linux live", "FemArch Linux live (standard kernel)")
zen = standard[0].replace("LABEL arch\n", "LABEL femarch-zen\n").replace(
    "vmlinuz-linux", "vmlinuz-linux-zen").replace("initramfs-linux.img", "initramfs-linux-zen.img").replace(
    "FemArch Linux live", "FemArch Linux live (Zen)")
entries.write_text(text.replace(standard[0], zen + "\n\n" + stock))
config = bios / "archiso_sys.cfg"
config.write_text(config.read_text().replace("DEFAULT arch\n", "DEFAULT femarch-zen\n"))
header = bios / "archiso_head.cfg"
header.write_text(header.read_text().replace("MENU TITLE Arch Linux", "MENU TITLE FemArch Linux").replace(
    "#9033ccff", "#90eeeae5"))
