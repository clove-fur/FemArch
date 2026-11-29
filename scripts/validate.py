import ast
import configparser
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from xml.etree import ElementTree
import yaml
from PIL import Image

root = Path.cwd()
shared = root / "airootfs"
live = root / "live"
cal = live / "etc/calamares"
for path in list(root.glob("scripts/*.py")) + list(shared.rglob("*.py")):
    ast.parse(path.read_text(), filename=str(path))
for path in list(cal.rglob("*.conf")) + list(cal.rglob("*.desc")):
    yaml.safe_load(path.read_text())
settings = yaml.safe_load((cal / "settings.conf").read_text())
branding_dir = cal / "branding/femarch"
branding = yaml.safe_load((branding_dir / "branding.desc").read_text())
assert branding.get("slideshow") == "show.qml"
assert branding.get("slideshowAPI") == 2
assert (branding_dir / "show.qml").is_file()
unpackfs = yaml.safe_load((cal / "modules/unpackfs.conf").read_text())
assert isinstance(unpackfs.get("unpack"), list) and len(unpackfs["unpack"]) == 1
assert unpackfs["unpack"][0] == {
    "source": "/usr/share/femarch/install.sfs",
    "sourcefs": "squashfs",
    "destination": "",
}
recipes = (root / "packaging/calamares/PKGBUILD").read_text()
modules = set(re.search(r"^ +([a-z|]+)\) ;;", recipes, re.M)[1].split("|"))
for phase in settings["sequence"]:
    for sequence in phase.values():
        assert set(sequence) <= modules, sequence
pkgs = (root / "packages.x86_64").read_text().split()
assert len(pkgs) == len(set(pkgs))
assert all(re.fullmatch(r"[a-z0-9@._+-]+", name) for name in pkgs)
assert {"linux", "linux-zen", "ly", "plasma-desktop"} <= set(pkgs)
assert not {"calamares", "sddm", "steam"} & set(pkgs)
assert {"firefox", "dolphin", "ark", "kitty"} <= set(pkgs)
sudoers = (live / "etc/sudoers.d/femarch-live").read_text()
assert "/usr/bin/sudoedit /etc/calamares/branding/femarch/branding.desc" in sudoers
assert "/usr/bin/sudoedit /etc/calamares/branding/femarch/show.qml" in sudoers
assert "nano" not in sudoers
build = (root / "build.sh").read_text()
assert build.count('sudo mkarchiso -v') == 1
assert build.count('sudo mksquashfs "$target"') == 1
assert build.count('midnight,pearl') == 2
assert not (shared / "usr/share/applications/org.femarch.install.desktop").exists()
assert (live / "usr/share/applications/org.femarch.install.desktop").is_file()
assert (cal / "modules/partition.conf").is_file()
assert (cal / "modules/users.conf").is_file()
assert (cal / "modules/bootloader.conf").is_file()
for layer in (shared, live):
    for desktop in layer.rglob("*.desktop"):
        config = configparser.ConfigParser(interpolation=None)
        config.read(desktop)
        command = config["Desktop Entry"]["Exec"].split()[0]
        assert (shared / (command.lstrip("/") if command.startswith("/") else f"usr/bin/{command}")).is_file(), desktop
for cmd in sorted((shared / "usr/bin").iterdir()):
    result = subprocess.check_output([cmd, "--help"], text=True)
    assert cmd.name in result, cmd
assert not (shared / "etc/hostname").exists()
assert not (shared / "etc/sudoers.d/femarch-live").exists()
json.loads((shared / "etc/skel/.config/fastfetch/config.jsonc").read_text())
ElementTree.parse(shared / "usr/share/icons/hicolor/scalable/apps/femarch.svg")
with tempfile.TemporaryDirectory() as temp:
    subprocess.run([sys.executable, "scripts/artwork.py",
                    str(shared / "usr/share/femarch/mascot.png"), temp], check=True)
    for name in ("midnight", "pearl", "mascot"):
        with Image.open(Path(temp) / f"{name}.png") as im:
            im.verify()
print("FemArch static checks passed.")
