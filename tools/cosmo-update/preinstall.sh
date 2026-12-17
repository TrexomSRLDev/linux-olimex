#!/bin/sh
set -eu
exec >> /tmp/trx_update_package.log 2>&1
old=5.10.105-trexom
new=5.10.180-trexom
. /etc/os-release
[ "$ID:$VERSION_ID:$(dpkg --print-architecture)" = ubuntu:20.04:armhf ]
tr '\000' '\n' </proc/device-tree/compatible | grep -Fxq olimex,a13-som-512
case "$(uname -r)" in "$old"|"$old-cve98432"|"$new") ;; *) exit 1 ;; esac
for tool in dumpimage mkimage dtc mkinitramfs depmod systemd-run; do
    command -v "$tool"
done

stage=$(mktemp -d /boot/.cosmo-kernel.XXXXXX)
trap 'rm -rf "$stage"' EXIT
tar -xzf /cosmoupgrade.tar.gz -C "$stage" --strip-components=1 payload
cd "$stage"
sha256sum -c SHA256SUMS

active=/boot/kernel.itb
backup=/boot/kernel.itb.pre-cve98432
dumpimage -l "$active" > current.list
grep -Fq 'Image 2 (fdt-1)' current.list
grep -Fq 'Image 3 (fdt-2)' current.list
grep -Fq 'Image 4 (fdt-3)' current.list
grep -Fq "Default Configuration: 'config-4432'" current.list
dumpimage -T flat_dt -p 2 -o fdt-1.dtb "$active"
dumpimage -T flat_dt -p 3 -o fdt-2.dtb "$active"
dumpimage -T flat_dt -p 4 -o fdt-3.dtb "$active"

dpkg -i kernel.deb
depmod "$new"
mkinitramfs -o initrd.img "$new"
ln -s "/boot/vmlinuz-$new" zImage
mkimage -f kernel.its kernel.itb
mkimage -l kernel.itb > new.list
grep -Fq 'Configuration 2 (config-4788)' new.list
grep -Fq "$new" new.list
chmod 0644 kernel.itb initrd.img
mv -f initrd.img "/boot/initrd.img-$new"
if [ ! -e "$backup" ]; then
    cp -p "$active" kernel.itb.backup
    mv kernel.itb.backup "$backup"
fi
sync
mv -f kernel.itb "$active"
sync

# Reboot after the updater has removed the archive and recorded success.
systemd-run --on-active=15s /bin/sh -ec \
    'test ! -e /cosmoupgrade.tar.gz && test -e /tmp/upg-trx-postinstall_done && exec /sbin/reboot'
