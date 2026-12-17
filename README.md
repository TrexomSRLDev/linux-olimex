# Olimex's Linux Kernel Fork for Trexom Cosmo
This repository is a fork from Olimex's Linux kernel repository, and contains patches to adapt it on Trexom's Cosmo.
This repo may not be updated to latest LTS mainline version since we can only rely on latest Olimex's kernel branches, otherwise SoM's warranty will be broken.


# Structure
Olimex doesn't use tags to mark their version and create a new branch instead.
To adapt easily our changes to this pattern we have to break git best pactices in the following way:
* Every Olimex Branch will be kept as the original
* Every default Olimex branch will have a "*-trexom" branch with Trexom's Cosmo patch applied
This way is also possibile to try to load an original Olimex branch on your Cosmo (voiding Trexom warranty, of course) to check if issues are still present.
Using an original Olimex branch will, of course, make your Cosmo not suitable for selling, since will lack some of the basic features


# Trexom Changes
* Linux 5.10.180: based on Olimex branch `release-20230725-v5.10.180`.
* CVE-2026-98432: backport of upstream stable commit [b3b027ef0cd322bfa839b9aaf5b27551eea54cf6](https://github.com/gregkh/linux/commit/b3b027ef0cd322bfa839b9aaf5b27551eea54cf6), deferring IPv4 socket option freeing until after an RCU grace period.

Trexom applies to Olimex's branches following changes:
* Disabling Temperature Shutdown: SoM's temperature registers lives in RTP's regiter area. Laying your touch panel on an anti-static surface, will make temperature values unreliable, causing random system shutdown, if thermal dts trips are still present.
* Adding Wiegand reader driver
* Realtime audio
* Adding Cosmo Tr3 display support
* Setting Backlight GPIO
* Freeing used GPIOs
* Disabling unused OTG
* Unsetting unused usb power control pins
* Rotating touchscreen coordinates


# New Version Release Policies
Every new Olimex's version release the owner of this repo will:
* Fork locally a new untouched branch. This branch will be an exact mirror of Olimex's branch (ex: release-20230725-v5.10.180).
* Push the freshly created branch (ex: release-20230725-v5.10.180) to this repo.
* Fork locally a new branch, starting from newest olimex's branch (ex: release-20230725-v5.10.180) and naming it appending "-trexom" suffix to the original name (ex: release-20230725-v5.10.180-trexom)
* Push new "*-trexom" branch to this repo.
* Set new "*-trexom" as default

## Cosmo ARM build with Podman

Build the toolchain image from the kernel repository:

```sh
podman build -t localhost/cosmo-kernel-build:ubuntu20.04 .
```

Set `COSMO_CONFIG` to the absolute path of the production 5.10.180 kernel configuration
(decompress `/proc/config.gz` first if using it). Export the committed source into
a fresh directory so local edits, file modes, and symlink changes stay out of the
build:

```sh
build_dir=$(mktemp -d "$PWD/../cosmo-kernel-build.XXXXXX")
mkdir "$build_dir/src" "$build_dir/out"
git archive HEAD | tar -x -C "$build_dir/src"
cp "$COSMO_CONFIG" "$build_dir/out/.config"

podman run --rm --userns=keep-id \
    -v "$build_dir/src:/src:ro,Z" -v "$build_dir/out:/out:Z" \
    localhost/cosmo-kernel-build:ubuntu20.04 \
    sh -ec 'make -C /src O=/out LOCALVERSION=-trexom olddefconfig
            make -C /src O=/out LOCALVERSION=-trexom -j"$(nproc)" zImage modules dtbs'
```

The kernel image is in `out/arch/arm/boot/zImage` and the DTBs are under
`out/arch/arm/boot/dts`. Compare `arm-linux-gnueabihf-gcc --version` in the
container with the compiler recorded in `/proc/version` on the production Cosmo.

### A13-SOM-512 kernel update for Ubuntu 20.04

The package builder checks for `5.10.180-trexom`. Use `LOCALVERSION=-trexom` for
the kernel build and `make modules_install INSTALL_MOD_PATH=/pkg INSTALL_MOD_STRIP=1`.
From the toolchain container, with this repository mounted at `/recipe` and the
output directories mounted at `/out`, `/pkg` and `/dist`, run:

```sh
bash /recipe/tools/cosmo-update/package.sh /out /pkg /dist
```

Upload `cosmoupgrade.upg` through the Cosmo updater. The terminal needs
`dumpimage`, `mkimage`, `dtc`, `mkinitramfs`, `depmod` and `systemd-run`.
The installer reuses the DTBs in the active FIT and saves that FIT as
`/boot/kernel.itb.pre-cve98432`. After the updater completes, the scheduled
reboot loads the new FIT. Check `uname -r` and `/tmp/trx_update_package.log`
when diagnosing an installation failure before reboot.
