#!/bin/bash
set -eEuo pipefail
trap 'printf "FemArch build failed at line %d. See the preceding error.\n" "$LINENO" >&2' ERR
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
project=$PWD
die() { printf '%s\n' "$*" >&2; exit 1; }
[[ $(uname -m) == x86_64 && $EUID != 0 ]] || die 'Run as a regular sudo-capable user on x86_64 Arch Linux.'
. /etc/os-release
[[ $ID == arch ]] || die 'Build on a current x86_64 Arch Linux host.'
for command in sudo mkarchiso pacstrap arch-chroot makepkg repo-add mksquashfs python3 systemctl flock; do
    command -v "$command" >/dev/null || die "Missing $command. See README.md."
done
[[ -r /usr/share/archiso/configs/releng/profiledef.sh ]] || die 'The archiso releng profile is missing.'
case "${1:-}" in
    '') ;;
    --help) echo 'Usage: ./build.sh (build ISO and checksum under out/)'; exit;;
    *) die 'Usage: ./build.sh';;
esac
./test.sh
sudo -v
mkdir -p .build out
exec 9>.build/lock
flock -n 9 || die 'Another FemArch build is running.'
work=$(mktemp -d "$project/.build/build.XXXXXXXX")
repo=$work/repo
profile=$work/profile
target=$work/target
mkdir "$repo" "$target"
cp -a /usr/share/archiso/configs/releng "$profile"
cp -a packaging "$work/packaging"
# Build in the regular user account and use the current Arch repositories for dependencies.
for recipe in calamares yay-bin paru-bin; do
    (cd "$work/packaging/$recipe" && PKGDEST="$repo" makepkg --syncdeps --noconfirm)
done
calamares_packages=("$repo"/calamares-[0-9]*.pkg.tar.zst)
(( ${#calamares_packages[@]} == 1 )) || die 'Expected one Calamares package.'
bsdtar -tf "${calamares_packages[0]}" > "$work/calamares-files"
for module in welcome locale keyboard partition users summary mount unpackfs machineid localecfg fstab shellprocess hwclock bootloader umount finished; do
    grep -Eq "/$module/module[.]desc$" "$work/calamares-files" ||
        die "Calamares build skipped the $module module."
done
repo-add "$repo/femarch-build.db.tar.gz" "$repo"/{calamares,yay-bin,paru-bin}-[0-9]*.pkg.tar.zst
cp pacman.conf "$profile/pacman.conf"
# Escape spaces in the file URI.
repo_uri=$(python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).as_uri())' "$repo")
printf '\n[femarch-build]\nSigLevel = Optional TrustAll\nServer = %s\n' "$repo_uri" >> "$profile/pacman.conf"

mapfile -t desktop < packages.x86_64
mapfile -t live_packages < <(cat "$profile/packages.x86_64" packages.x86_64; printf '%s\n' calamares sddm xorg-server xorg-setxkbmap breeze)
printf '%s\n' "${live_packages[@]}" | awk 'NF && $1 !~ /^#/' | sort -u > "$profile/packages.x86_64"
mapfile -t live_packages < "$profile/packages.x86_64"
mkdir "$work/pacman-db"
sudo pacman --dbpath "$work/pacman-db" --config "$profile/pacman.conf" -Sy --noconfirm
for package in "${live_packages[@]}"; do
    pacman --dbpath "$work/pacman-db" --config "$profile/pacman.conf" -Si "$package" >/dev/null ||
        die "Package unavailable: $package"
done

sudo pacstrap -K -C "$profile/pacman.conf" "$target" "${desktop[@]}"
sudo rm -f "$target/etc/os-release"
sudo cp -a airootfs/. "$target/"
sudo install -m644 pacman.conf "$target/etc/pacman.conf"
# Preserve the regular mkinitcpio configuration and add Plymouth following KMS.
sudo sed -E -i '/^[[:space:]]*HOOKS=/{s/\bautodetect[[:space:]]+//;s/\bkms\b/kms plymouth/;}' "$target/etc/mkinitcpio.conf"
grep -Eq '^HOOKS=.*plymouth' "$target/etc/mkinitcpio.conf" || die 'Could not add Plymouth to mkinitcpio HOOKS.'
sudo install -d "$target/etc/default" "$target/etc/sudoers.d"
sudo install -m644 scripts/grub-default "$target/etc/default/grub"
printf '%%wheel ALL=(ALL:ALL) ALL\n' | sudo tee "$target/etc/sudoers.d/10-wheel" >/dev/null
sudo chmod 440 "$target/etc/sudoers.d/10-wheel"
sudo arch-chroot "$target" visudo -c
sudo systemctl --root="$target" enable NetworkManager.service bluetooth.service ly@tty1.service ufw.service
sudo systemctl --root="$target" mask getty@tty1.service
sudo arch-chroot "$target" usermod -L root
sudo arch-chroot "$target" ufw default deny incoming
sudo arch-chroot "$target" ufw default allow outgoing
# Enable UFW for the installed system without touching host firewall rules.
sudo sed -i 's/^ENABLED=.*/ENABLED=yes/' "$target/etc/ufw/ufw.conf"
sudo arch-chroot "$target" flatpak remote-add --system --if-not-exists \
    --from flathub https://flathub.org/repo/flathub.flatpakrepo
sudo arch-chroot "$target" yay --version
sudo arch-chroot "$target" paru --version
python3 scripts/artwork.py "$project/airootfs/usr/share/femarch/mascot.png" "$work/artwork"
sudo install -m644 "$work/artwork/"{midnight,pearl}.png "$target/usr/share/femarch/"
sudo install -m644 "$work/artwork/mascot.png" "$target/usr/share/plymouth/themes/femarch/"
sudo arch-chroot "$target" mkinitcpio -P
for kernel in linux-zen linux; do
    sudo test -s "$target/boot/vmlinuz-$kernel"
    sudo test -s "$target/boot/initramfs-$kernel.img"
done
# Never ship a build-time machine ID, package keyring private keys or cache.
sudo truncate -s0 "$target/etc/machine-id"
sudo rm -rf "$target/etc/pacman.d/gnupg" "$target/var/cache/pacman/pkg"
sudo install -d "$target/var/cache/pacman/pkg"
cat > "$work/target-firstboot.service" <<'SERVICE'
[Unit]
Description=Initialize the local pacman keyring
ConditionPathExists=!/var/lib/femarch/keyring-ready
After=systemd-random-seed.service
Before=ly@tty1.service
[Service]
Type=oneshot
ExecStart=/usr/bin/pacman-key --init
ExecStart=/usr/bin/pacman-key --populate archlinux
StateDirectory=femarch
ExecStart=/usr/bin/touch /var/lib/femarch/keyring-ready
[Install]
WantedBy=multi-user.target
SERVICE
sudo install -m644 "$work/target-firstboot.service" "$target/etc/systemd/system/femarch-keyring.service"
sudo systemctl --root="$target" enable femarch-keyring.service

cp -a airootfs/. "$profile/airootfs/"
cp -a live/. "$profile/airootfs/"
sudo visudo -cf "$profile/airootfs/etc/sudoers.d/femarch-live"
branding_dir="$profile/airootfs/etc/calamares/branding/femarch"
[[ -s "$branding_dir/show.qml" ]] || die 'FemArch Calamares slideshow is missing.'
grep -Eq '^slideshow:[[:space:]]*"show[.]qml"cp "$work/artwork/"{midnight,pearl}.png "$profile/airootfs/usr/share/femarch/"
cp "$work/artwork/mascot.png" "$profile/airootfs/usr/share/plymouth/themes/femarch/"
cp airootfs/usr/share/femarch/mascot.png "$profile/airootfs/etc/calamares/branding/femarch/"
sudo mksquashfs "$target" "$profile/airootfs/usr/share/femarch/install.sfs" -noappend -comp zstd
sudo rm -rf --one-file-system -- "$target"
cp pacman.conf "$profile/airootfs/etc/pacman.conf"
cat profiledef.sh >> "$profile/profiledef.sh"
printf '%s\n' 'FemArch live session' > "$profile/airootfs/etc/motd"
printf '%s\n' femarch-live > "$profile/airootfs/etc/hostname"
# Remove releng network/authentication defaults that conflict with a desktop session.
system=$profile/airootfs/etc/systemd/system
rm -f "$system"/multi-user.target.wants/{iwd,sshd,choose-mirror,systemd-networkd,systemd-resolved}.service \
      "$system"/network-online.target.wants/systemd-networkd-wait-online.service \
      "$system"/sockets.target.wants/systemd-networkd.socket \
      "$system"/{dbus-org.freedesktop.network1,dbus-org.freedesktop.resolve1}.service \
      "$system"/getty@tty1.service.d/autologin.conf "$profile"/airootfs/etc/resolv.conf
rm -rf "$system/cloud-init.target.wants"
sed -i 's/^root:[^:]*/root:!/' "$profile/airootfs/etc/shadow"
install -d "$system"/{multi-user.target.wants,graphical.target.wants}
for service in NetworkManager bluetooth; do
    ln -sf "/usr/lib/systemd/system/$service.service" "$system/multi-user.target.wants/$service.service"
done
ln -sf /usr/lib/systemd/system/graphical.target "$system/default.target"
ln -sf /usr/lib/systemd/system/sddm.service "$system/display-manager.service"
ln -sf /etc/systemd/system/femarch-live.service "$system/graphical.target.wants/femarch-live.service"
sed -i 's/Arch Linux install medium/FemArch Linux live/g' "$profile/grub/grub.cfg"
python3 scripts/boot-menu.py "$profile"
mkdir "$work/iso"
sudo mkarchiso -v -w "$work/archiso" -o "$work/iso" "$profile"
shopt -s nullglob
isos=("$work/iso/"*.iso)
(( ${#isos[@]} == 1 )) || die 'mkarchiso did not produce exactly one ISO.'
name=${isos[0]##*/}
cp -- "${isos[0]}" "out/$name"
(cd out && sha256sum "$name" > "$name.sha256" && sha256sum -c "$name.sha256")
printf 'Build workspace: %s\n' "$work"
 "$branding_dir/branding.desc" ||
    die 'FemArch branding.desc does not configure show.qml.'
grep -Eq '^slideshowAPI:[[:space:]]*2cp "$work/artwork/"{midnight,pearl}.png "$profile/airootfs/usr/share/femarch/"
cp "$work/artwork/mascot.png" "$profile/airootfs/usr/share/plymouth/themes/femarch/"
cp airootfs/usr/share/femarch/mascot.png "$profile/airootfs/etc/calamares/branding/femarch/"
sudo mksquashfs "$target" "$profile/airootfs/usr/share/femarch/install.sfs" -noappend -comp zstd
sudo rm -rf --one-file-system -- "$target"
cp pacman.conf "$profile/airootfs/etc/pacman.conf"
cat profiledef.sh >> "$profile/profiledef.sh"
printf '%s\n' 'FemArch live session' > "$profile/airootfs/etc/motd"
printf '%s\n' femarch-live > "$profile/airootfs/etc/hostname"
# Remove releng network/authentication defaults that conflict with a desktop session.
system=$profile/airootfs/etc/systemd/system
rm -f "$system"/multi-user.target.wants/{iwd,sshd,choose-mirror,systemd-networkd,systemd-resolved}.service \
      "$system"/network-online.target.wants/systemd-networkd-wait-online.service \
      "$system"/sockets.target.wants/systemd-networkd.socket \
      "$system"/{dbus-org.freedesktop.network1,dbus-org.freedesktop.resolve1}.service \
      "$system"/getty@tty1.service.d/autologin.conf "$profile"/airootfs/etc/resolv.conf
rm -rf "$system/cloud-init.target.wants"
sed -i 's/^root:[^:]*/root:!/' "$profile/airootfs/etc/shadow"
install -d "$system"/{multi-user.target.wants,graphical.target.wants}
for service in NetworkManager bluetooth; do
    ln -sf "/usr/lib/systemd/system/$service.service" "$system/multi-user.target.wants/$service.service"
done
ln -sf /usr/lib/systemd/system/graphical.target "$system/default.target"
ln -sf /usr/lib/systemd/system/sddm.service "$system/display-manager.service"
ln -sf /etc/systemd/system/femarch-live.service "$system/graphical.target.wants/femarch-live.service"
sed -i 's/Arch Linux install medium/FemArch Linux live/g' "$profile/grub/grub.cfg"
python3 scripts/boot-menu.py "$profile"
mkdir "$work/iso"
sudo mkarchiso -v -w "$work/archiso" -o "$work/iso" "$profile"
shopt -s nullglob
isos=("$work/iso/"*.iso)
(( ${#isos[@]} == 1 )) || die 'mkarchiso did not produce exactly one ISO.'
name=${isos[0]##*/}
cp -- "${isos[0]}" "out/$name"
(cd out && sha256sum "$name" > "$name.sha256" && sha256sum -c "$name.sha256")
printf 'Build workspace: %s\n' "$work"
 "$branding_dir/branding.desc" ||
    die 'FemArch Calamares slideshow API must be 2.'
cp "$work/artwork/"{midnight,pearl}.png "$profile/airootfs/usr/share/femarch/"
cp "$work/artwork/mascot.png" "$profile/airootfs/usr/share/plymouth/themes/femarch/"
cp airootfs/usr/share/femarch/mascot.png "$profile/airootfs/etc/calamares/branding/femarch/"
sudo mksquashfs "$target" "$profile/airootfs/usr/share/femarch/install.sfs" -noappend -comp zstd
sudo rm -rf --one-file-system -- "$target"
cp pacman.conf "$profile/airootfs/etc/pacman.conf"
cat profiledef.sh >> "$profile/profiledef.sh"
printf '%s\n' 'FemArch live session' > "$profile/airootfs/etc/motd"
printf '%s\n' femarch-live > "$profile/airootfs/etc/hostname"
# Remove releng network/authentication defaults that conflict with a desktop session.
system=$profile/airootfs/etc/systemd/system
rm -f "$system"/multi-user.target.wants/{iwd,sshd,choose-mirror,systemd-networkd,systemd-resolved}.service \
      "$system"/network-online.target.wants/systemd-networkd-wait-online.service \
      "$system"/sockets.target.wants/systemd-networkd.socket \
      "$system"/{dbus-org.freedesktop.network1,dbus-org.freedesktop.resolve1}.service \
      "$system"/getty@tty1.service.d/autologin.conf "$profile"/airootfs/etc/resolv.conf
rm -rf "$system/cloud-init.target.wants"
sed -i 's/^root:[^:]*/root:!/' "$profile/airootfs/etc/shadow"
install -d "$system"/{multi-user.target.wants,graphical.target.wants}
for service in NetworkManager bluetooth; do
    ln -sf "/usr/lib/systemd/system/$service.service" "$system/multi-user.target.wants/$service.service"
done
ln -sf /usr/lib/systemd/system/graphical.target "$system/default.target"
ln -sf /usr/lib/systemd/system/sddm.service "$system/display-manager.service"
ln -sf /etc/systemd/system/femarch-live.service "$system/graphical.target.wants/femarch-live.service"
sed -i 's/Arch Linux install medium/FemArch Linux live/g' "$profile/grub/grub.cfg"
python3 scripts/boot-menu.py "$profile"
mkdir "$work/iso"
sudo mkarchiso -v -w "$work/archiso" -o "$work/iso" "$profile"
shopt -s nullglob
isos=("$work/iso/"*.iso)
(( ${#isos[@]} == 1 )) || die 'mkarchiso did not produce exactly one ISO.'
name=${isos[0]##*/}
cp -- "${isos[0]}" "out/$name"
(cd out && sha256sum "$name" > "$name.sha256" && sha256sum -c "$name.sha256")
printf 'Build workspace: %s\n' "$work"
