# Appended to the installed releng profile by build.sh.
iso_name="femarch"
iso_label="FEMARCH_$(date -u +%Y%m)"
iso_publisher="FemArch Linux"
iso_application="FemArch Linux live desktop and installer"
airootfs_image_type="squashfs"
airootfs_image_tool_options=(-comp zstd -Xcompression-level 8 -b 1M)
bootmodes=(bios.syslinux uefi.grub)
for path in /usr/bin/fem{fetch,install,update,help,theme,settings,welcome,picker} /usr/lib/femarch/{desktop.py,live-setup,launch-installer}; do
    file_permissions["$path"]="0:0:755"
done
file_permissions["/etc/sudoers.d/femarch-live"]="0:0:440"
