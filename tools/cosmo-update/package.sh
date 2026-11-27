#!/bin/bash
set -euo pipefail

# Run inside the toolchain container. /pkg contains the result of modules_install.
out=$1
pkg=$2
dest=$3
here=$(cd "$(dirname "$0")" && pwd)
release=5.10.105-trexom-cve98432
test "$(cat "$out/include/config/kernel.release")" = "$release"
test -s "$pkg/lib/modules/$release/modules.order"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/DEBIAN" "$stage/boot"
cp -a "$pkg/lib" "$stage/"
rm -f "$stage/lib/modules/$release/build" "$stage/lib/modules/$release/source"
install -m 0644 "$out/arch/arm/boot/zImage" "$stage/boot/vmlinuz-$release"
install -m 0644 "$out/.config" "$stage/boot/config-$release"
install -m 0644 "$out/System.map" "$stage/boot/System.map-$release"
cat > "$stage/DEBIAN/control" <<CONTROL
Package: linux-image-$release
Version: 5.10.105-1
Architecture: armhf
Maintainer: Trexom
Description: Cosmo Linux kernel with CVE-2026-98432 backport
CONTROL

mkdir -p "$dest"
bundle=$(mktemp -d)
trap 'rm -rf "$stage" "$bundle"' EXIT
mkdir -p "$bundle/tmp" "$bundle/payload"
dpkg-deb --root-owner-group -Zgzip --build "$stage" "$bundle/payload/kernel.deb"
install -m 0755 "$here/preinstall.sh" "$bundle/tmp/preinstall.sh"
cat > "$bundle/descriptor.sh" <<'DESCRIPTOR'
TRX_UPG_APP_PRESENT=0
TRX_UPG_LIB_PRESENT=0
TRX_UPG_OS_PRESENT=0
DESCRIPTOR
sed -e 's@\./vmlinuz-5.10.105-trexom@zImage@' \
    -e 's@\./initrd.img-5.10.105-trexom@initrd.img@' \
    -e 's@/usr/lib/linux-image-5.10.105-trexom/sun5i-a13-olinuxino.dtb@fdt-1.dtb@' \
    -e 's@/usr/lib/linux-image-5.10.105-trexom/sun5i-a13-som-256.dtb@fdt-2.dtb@' \
    -e 's@/usr/lib/linux-image-5.10.105-trexom/sun5i-a13-som-512.dtb@fdt-3.dtb@' \
    -e "s@5.10.105-trexom@$release@g" \
    "$here/../../.cosmo_files/kernel.its" > "$bundle/payload/kernel.its"
(cd "$bundle/payload" && sha256sum kernel.deb kernel.its > SHA256SUMS)
tar -czf "$dest/cosmoupgrade.upg.tmp" -C "$bundle" descriptor.sh tmp/preinstall.sh payload
mv "$dest/cosmoupgrade.upg.tmp" "$dest/cosmoupgrade.upg"
