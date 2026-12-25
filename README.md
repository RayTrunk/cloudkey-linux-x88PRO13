# Debian 13 with Linux 7.3 for the X88 Pro 13 TV box

Plain Debian 13 "trixie" (arm64) with a mainline based Linux 7.3 kernel for the X88 Pro 13
(Rockchip RK3528A). It starts from a microSD card and can then be installed on the internal eMMC.

Unofficial project, not affiliated with or endorsed by the makers of the box, Rockchip or Seekwave.
**Use at your own risk.**

Tested on one box with 4 GB RAM, 32 GB eMMC and the Seekwave SV6160 (EA6521QF) WiFi chip. Boxes
sold under the same name with another WiFi chip (e.g. AIC8800) are not supported.

![fastfetch on the X88 Pro 13: Debian 13, Linux 7.3.6, RK3528 with 4 cores, 3.82 GiB RAM](docs/images/fastfetch.png)

## Status

| Feature | Status |
|---|---|
| CPU frequency scaling | works, 1.2-2.016 GHz |
| eMMC | works, HS200 at 150 MHz (about 135 MB/s) or 200 MHz (about 175 MB/s), see [Settings](#settings) |
| microSD card, Ethernet (100 Mbit/s, about 89 Mbit/s) | works |
| HDMI picture and sound, S/PDIF device | works (S/PDIF output untested) |
| 3.5 mm audio jack | works, alone or together with HDMI, see [Sound output](#sound-output); stereo not verified |
| WiFi | works, 2.4 GHz, about 60 Mbit/s down and 40 Mbit/s up; 5 GHz untested |
| Bluetooth | works, device search tested, pairing untested |
| USB | works, both ports run at USB 2.0 speed only |
| Hardware watchdog | works |
| Power off | the box halts, then unplug it, see [Switching off](#switching-off) |
| Video decoder (`rockchip_vdec`) | works, H.264 up to 1080p with mpv on a display plane, see [TV interface](#tv-interface-optional) |
| GPU (Mali-450, `lima`) | works, but too slow for a browser in 1080p; 720p is smooth |
| Front display, power LED | works: time, network symbols, brightness |
| IR remote | works with the [TV interface](#tv-interface-optional): NEC, RC-5, RC-6, JVC, Sony, Sanyo and Sharp; new remotes are taught in its settings |
| eMMC installer, kernel updates and rollback | tested on one device |

## Installation

You need a microSD card of at least 4 GB and either an HDMI screen with a USB keyboard or a serial
console (1500000 baud).

1. Download `cloudkey-linux-x88pro13-*.img.xz` from the [latest release](../../releases/latest) and
   write it to the card, e.g. with balenaEtcher or Raspberry Pi Imager. On Linux:

   ```sh
   xzcat cloudkey-linux-x88pro13-*.img.xz | sudo dd of=/dev/sdX bs=4M conv=fsync
   ```

2. Insert the card and connect power. With a card inserted the box starts from the card; the system on
   the eMMC is not changed. The first start grows the filesystem to the size of the card.
3. Log in on the screen or the serial console as `root`, **without a password**. This works only on the
   first login and only on the console, not over SSH. A dialog asks for your user name and password,
   then `root` is locked.
4. Log in with your user (also `ssh USERNAME@IP`, the address is shown after the login) and run
   `sudo cloudkey-config` to set the time zone, WiFi and more, see [Settings](#settings).

After every login an overview shows the kernel, temperature, memory, storage and network addresses.

### TV interface (optional)

[cloudkey-media](https://github.com/RayTrunk/cloudkey-media) turns the box into a TV box with live TV, YouTube, radio,
news and weather. The image already knows the
[package repository](https://github.com/RayTrunk/cloudkey-apt) it comes from:

```sh
sudo apt update
sudo apt install cloudkey-media cloudkey-mpv
sudo apt install --no-install-recommends cog gstreamer1.0-alsa gstreamer1.0-gl \
    gstreamer1.0-plugins-bad gstreamer1.0-plugins-good   # only for YouTube
sudo systemctl enable --now cloudkey-media@$USER   # starts it on the TV, now and at every boot
```

### Installing on the eMMC

> **This erases everything on the eMMC, including the Android system of the box.**

Start Debian from the card, then:

```sh
sudo cloudkey-install-emmc --check   # only checks, writes nothing
sudo cloudkey-install-emmc           # asks you to type ERASE, then copies the running system
```

The installer keeps the boot code of the box (the factory idbloader from sector 64), writes U-Boot of
the card to sector 16384, creates one partition and copies Debian with all users and settings.
Before writing it saves the first 16 MiB of the eMMC to `/root` on the card. Then switch off, remove
the card and start again. A card that is inserted always has priority, so a card with this image is
also your emergency system.

Going back to Android needs the stock firmware and the Rockchip flashing tools; this is not covered here.

## Settings

```sh
sudo cloudkey-config
```

A menu for the device name, password, time zone, time servers and language, a fixed address for the
network cable, WiFi, Bluetooth, the eMMC installer, kernel updates and the eMMC speed. A new fixed
address must be confirmed: without an answer within 3 minutes the previous setting returns.

**eMMC speed:** 150 MHz is the default. 200 MHz reads about 30 % faster; both ran without a single
error in long read tests on the tested box. HS400 is not offered, it is not stable on this board.

## Front display and power LED

The front display shows the time and whether the network cable or WiFi is connected.

```sh
sudo cloudkey-display --led off          # power LED: on, off or blink
sudo cloudkey-display --brightness 2     # front display: 0 (off) to 8
```

The settings are kept after a restart. Without an option the command shows them.

## Sound output

HDMI and the audio jack (AUX) are separate sound cards. The TV interface cloudkey-media plays on both by default:

```sh
sudo cloudkey-audio aux    # or hdmi, both; without an argument: show the choice
```

The TV interface starts again when this is changed. Other programs choose the sound card themselves
(`HDMI` or `Analog`).

## Updates

`sudo apt update && sudo apt full-upgrade` updates Debian, but **not the kernel**. The kernel is
part of the releases of this project:

```sh
sudo cloudkey-update --check      # is there a newer kernel?
sudo cloudkey-update              # install it, then: sudo reboot
sudo cloudkey-update --rollback   # back to the previous kernel
```

The download is checked against `SHA256SUMS`. The new kernel, device tree and modules are installed
next to the old ones: `/boot/Image.old` stays as the way back, also selectable as `previous` in the
U-Boot menu on the serial console. `--file DIR` installs `Image`, `rk3528-x88pro13.dtb` and
`modules.tar.gz` from a local directory.

The `cloudkey-*` commands are updated with `apt`. A box set up with an image from before 2026-12-25 needs the
[package repository](https://github.com/RayTrunk/cloudkey-apt#use-on-a-box) for this.

## WiFi and Bluetooth

The driver and the firmware are included.

```sh
sudo cloudkey-wifi   # search for networks and connect
sudo cloudkey-blue   # install bluez, search, pair, connect and remove devices
```

`cloudkey-wifi --status` shows the connection, `--off` deletes it. The network cable has priority as
long as it is plugged in. The WiFi MAC address changes with every start, so the box may get a new
address from your router after a restart; use the network cable or a reserved name if that matters.

## Switching off

The box has no power management chip and cannot switch itself off: the firmware answers "power off"
with a reset a few seconds later. `poweroff` therefore halts the system. When the console shows
`System halted`, unplug the power.

## Fixes compared to other images

- CPU frequency scaling: the PWM pin of `vdd_cpu` is configured and the voltage of the PWM regulators
  is no longer inverted twice.
- eMMC in HS200 mode with a working clock limit instead of 52 MHz.
- Analog audio: the driver of the RK3528 codec is built.
- Video: the decoder writes each picture to one piece of memory. The display controller has no IOMMU here
  and showed no picture otherwise.
- IR receiver: the pin is read as GPIO, because the driver for the PWM receiver exists only in the vendor
  kernel.
- Serial console: magic SysRq is off, so the BREAK that terminal programs send when they connect does
  not garble the login.
- Watchdog with its reset line, so it can be stopped at shutdown.

## Building

Requires Debian 13 (WSL works) with `gcc-aarch64-linux-gnu`, `mmdebstrap`, `qemu-user-static`,
`device-tree-compiler` and the usual kernel build packages. All sources are listed in
[kernel/SOURCES](kernel/SOURCES).

1. **Kernel tree:** check out Linux `v7.3.6`, then
   `tools/apply-armbian-patches.sh LINUX_TREE ARMBIAN_PATCH_DIR JOILG_USERPATCH_DIR`
2. **Kernel:** `tools/build-kernel.sh LINUX_TREE BUILD_DIR OUT_DIR` (configuration: `kernel/config`
   plus `kernel/x88pro13.config`, device tree: `dts/rk3528-x88pro13.dts`). It also applies
   `patches/linux/*.patch`
3. **WiFi driver:** `tools/fetch-seekwave.sh SEEKWAVE_DIR`, then
   `tools/build-ea6621q.sh SEEKWAVE_DIR/src BUILD_DIR OUT_DIR`
4. **Root filesystem:** `rootfs/build.sh OUT_DIR OUT_DIR/ea6621q-KERNEL.tgz SEEKWAVE_DIR/firmware`
   (optionally with your own `authorized_keys` file). The released images use the shared root filesystem
   of [cloudkey-rootfs](https://github.com/RayTrunk/cloudkey-rootfs) instead, with boot logo and package repository.
5. **SD card image:** `tools/build-image.sh rootfs/rootfs.tar BOOTLOADER.bin IMAGE.img`. The boot
   loader area is sectors 64-32767 of a released image:
   `dd if=RELEASE.img of=BOOTLOADER.bin bs=512 skip=64 count=32704`
6. **Release files:** `tools/build-release.sh OUT_DIR OUT_DIR/ea6621q-KERNEL.tgz IMAGE.img RELEASE_DIR`

## Credits and licenses

Built on [Linux](https://kernel.org), the Rockchip patches of [Armbian](https://github.com/armbian/build),
the X88 Pro work of [joilg/x88pro](https://github.com/joilg/x88pro) (device tree, kernel patches,
Seekwave driver port) and [Debian](https://www.debian.org). The `cloudkey-*` programs come from
[UCKG2PLUS](https://github.com/RayTrunk/UCKG2PLUS).

The scripts and documentation in this repository are under the [MIT license](LICENSE). This does not
cover `dts/` (GPL-2.0+ OR MIT, as marked) and the kernel and driver patches in `patches/` (GPL-2.0).
The kernel, the Seekwave driver (GPL-2.0), U-Boot (GPL-2.0+) and the Debian packages in the released
images keep their own licenses; their sources are the upstream versions in
[kernel/SOURCES](kernel/SOURCES) plus the files in this repository. The DDR initialisation and BL31
in the boot loader area are binaries of Rockchip ([rkbin](https://github.com/rockchip-linux/rkbin)),
redistributed under the Rockchip license.

The firmware of the Seekwave WiFi and Bluetooth chip (`EA6521QF_SEEKWAVE_R00005.bin`,
`RAM_RW_KERNEL_DRAM.bin`, `ROM_EXEC_KERNEL_IRAM.bin`, `sv6160.nvbin`, `sv6160lite.nvbin`,
`sv6316.nvbin`) is included in the images as it is distributed by joilg/x88pro. It is not part of
this repository, no license for it is known and its copyright stays with Seekwave Technology. If you
hold rights to it and object to its distribution, please open an issue.
