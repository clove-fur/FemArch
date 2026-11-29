# FemArch Linux

FemArch is an x86_64 rolling-release Arch derivative with a KDE Plasma Wayland desktop and the supplied striped cat mascot. The ISO profile extends the official archiso releng profile installed on the build host. Calamares copies a separate SquashFS system image to disk, so installation itself works offline by design.

## Build

Use a fully updated x86_64 Arch Linux machine with sudo, working official package mirrors, internet access and at least 35 GiB of free disk space. Keep at least 8 GiB of RAM available for compression and compilation. The build uses privileged mounts and updates the host's build dependencies through makepkg.

```bash
sudo pacman -Syu --needed archiso arch-install-scripts base-devel git python-pillow python-yaml
./test.sh
./build.sh
```

The ISO and SHA-256 file appear under `out/`. `./clean.sh` discards build workspaces and keeps the outputs. The GitHub Actions workflow runs source checks and provides a manually dispatched ISO build. Package availability is checked against current Arch databases during the build. The three non-repository packages have checked-in PKGBUILDs. The temporary build-only repository stays off the installed machine.

## Boot and install

Boot the ISO in x86_64 UEFI or legacy BIOS mode. Secure Boot must be disabled for this unsigned build. The live desktop signs in automatically and offers **Install FemArch Linux**. In Calamares, choose the language, timezone, keyboard, target disk, and personal account. Erase Disk deletes the selected disk. Use Manual Partitioning for a custom ext4 layout. On UEFI, mount the FAT32 EFI System Partition at `/boot/efi`. BIOS on GPT requires a BIOS boot partition for GRUB. Disk encryption is outside the supported configuration for this build.

The installed system uses Ly and requires the account password. The live desktop uses SDDM to start Plasma Wayland automatically. Linux Zen is selected first in live UEFI and BIOS menus and in installed GRUB. The standard Arch kernel is available as a fallback. Intel, AMD and supported NVIDIA hardware use in-tree DRM drivers and Mesa. NVIDIA uses Nouveau/NVK where supported. Proprietary NVIDIA drivers are outside this image's coverage.

Plasma defaults to US International AltGr. Alt+Shift cycles through that layout, US QWERTY and Dutch QWERTY. Right Ctrl is Compose. Press Super+. for the clipboard character picker. Use `femhelp` for the available commands. `femupdate` updates official packages and Flatpaks. Yay and Paru are available for user-managed AUR packages.

Choose **UwU Stripes** in FemArch Settings or run `femtheme stripes` for the black-and-white striped wallpaper with pink accents. Use `femtheme dark` to return to the original wallpaper.

If Calamares stops, use **View installer log** in FemArch Welcome before rebooting. Use **Save full log** to keep a copy on another drive, or copy the error and the lines immediately above it. The live session also saves the full log to `~/.local/state/femarch/calamares.log`.

FemArch includes Discover for Flatpak apps, Kate for editing, Okular for PDFs, Gwenview for images, KCalc, Filelight, and KDE Connect. Open **Storage usage** in FemArch Settings to find large folders.

## Verify in a VM

```bash
./test.sh --boot bios out/your-iso.iso
OVMF_CODE=/path/to/OVMF_CODE.4m.fd ./test.sh --boot uefi out/your-iso.iso
```

The VM starts with networking disconnected and uses a temporary 32 GiB disk. In each firmware mode, install to that disk, reboot with the ISO ejected, and sign in through Ly. Confirm the GRUB menu, ext4 root, keyboard switching, character picker, audio, network panel, Bluetooth panel, firewall and both kernels. Check `journalctl -b -p err` and Calamares logs if anything fails. The static checks validate source syntax, installer module references, launcher targets and generated assets. A successful build and test installation are required before treating an ISO as a release.
