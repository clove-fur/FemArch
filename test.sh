#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
case ${1:-} in
    --boot)
        [[ $# == 3 && -f $3 ]] || { echo 'Usage: ./test.sh --boot bios|uefi ISO' >&2; exit 2; }
        firmware=()
        case $2 in
            bios) ;;
            uefi)
                [[ -r ${OVMF_CODE:-/usr/share/edk2/x64/OVMF_CODE.4m.fd} ]] ||
                    { echo 'Set OVMF_CODE to a readable OVMF firmware file.' >&2; exit 2; }
                firmware=(-bios "${OVMF_CODE:-/usr/share/edk2/x64/OVMF_CODE.4m.fd}")
                ;;
            *) exit 2;;
        esac
        command -v qemu-system-x86_64 >/dev/null
        command -v qemu-img >/dev/null
        scratch=$(mktemp -d)
        trap 'rm -rf -- "$scratch"' EXIT
        qemu-img create -f qcow2 "$scratch/test.qcow2" 32G
        qemu-system-x86_64 "${firmware[@]}" -machine q35,accel=kvm:tcg -m 6144 -smp 4 \
            -device virtio-vga -nic none -boot menu=on,order=cd \
            -drive "file=$scratch/test.qcow2,if=virtio,format=qcow2" -cdrom "$3"
        ;;
    ''|--static)
        for script in build.sh clean.sh test.sh profiledef.sh packaging/*/PKGBUILD airootfs/usr/bin/* live/usr/lib/femarch/*; do
            bash -n "$script"
        done
        python3 scripts/validate.py
        ;;
    --help) echo 'Usage: ./test.sh [--static | --boot bios|uefi ISO]' ;;
    *) exit 2;;
esac
