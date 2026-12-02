MediaTek Genio 1200 (Adlink LEC-MTK-i1200 / I-Pi SMARC 1200)
======

This describes how to build Common Torizon OS for the Adlink LEC-MTK-i1200 SoM
(MediaTek Genio 1200 / MT8395 SoC) on the I-Pi SMARC 1200 carrier board.

The MediaTek and Adlink dependency layers come from MediaTek's IoT Yocto
**v25.0** release, which is the **scarthgap** line (kernel 6.6) and matches
the scarthgap Torizon base.

Setup
======
1. Set up the default git user and e-mail:
```
$ git config --global user.email "you@example.com"
$ git config --global user.name "Your Name"
```
2. Install the repo utility to the development host:
```
$ mkdir ~/bin
$ PATH=~/bin:$PATH
$ curl https://commondatastorage.googleapis.com/git-repo-downloads/repo > ~/bin/repo
$ chmod a+x ~/bin/repo
```
3. Create a working directory for the Yocto build, go into that directory:
```
$ cd ~
$ mkdir ~/yocto-workdir
$ cd ~/yocto-workdir
```
4. Initialize the Torizon repository:
```
$ repo init -u https://git.toradex.com/toradex-manifest.git -b scarthgap-7.x.y -m common-torizon/mediatek/integration.xml
```
5. Sync the repositories:
```
$ repo sync
```
6. Only for the encrypted data file (see _Encrypted Data File_):
   add the security layers, which the manifest does not include:
```
$ git clone -b scarthgap https://git.yoctoproject.org/meta-security layers/meta-security
$ git clone -b scarthgap-7.x.y https://github.com/toradex/meta-toradex-security layers/meta-toradex-security
```
   `setup-environment` adds them to `conf/bblayers.conf` when they are
   present. An existing build directory needs them added by hand.
7. Only for the NPU runtime (see _NPU_): add MediaTek's machine-learning
   layer, which the manifest does not include, at its `rity-scarthgap-v25.0`
   release tag:
```
$ git clone -b rity-scarthgap-v25.0 https://gitlab.com/mediatek/aiot/rity/meta-nn layers/meta-nn
```
   `setup-environment` adds it to `conf/bblayers.conf` when it is present. An
   existing build directory needs it added by hand.

Build
======
1. Use the Docker container provided by Toradex to set up the build environment
   in the work directory `~/yocto-workdir` prepared in the previous steps:
```
$ docker run --rm -it --name=crops -v ~/yocto-workdir:/workdir --workdir=/workdir torizon/crops:scarthgap-7.x.y /bin/bash
```
2. Repeat the step of configuring the Git user name and e-mail:
```
$$ git config --global user.email "you@example.com"
$$ git config --global user.name "Your Name"
```
3. In the Docker console set up the environment for the target board:
   `MACHINE=<MACHINE> source setup-environment [BUILDDIR]`, where `MACHINE` is:
 * `lec-mtk-i1200-ufs` - LEC-MTK-i1200 booting from UFS

`BUILDDIR` is the directory where you would like to store the build files.
`EULA=1` accepts the commercial license of the proprietary Mali DDK, which the
BSP selects by default. For example:
```
$$ EULA=1 MACHINE=lec-mtk-i1200-ufs source setup-environment build-lec-mtk-i1200
```

4. Build the Torizon images:
```
$$ bitbake torizon-docker
```

Flash the Device
======
The Genio 1200 is flashed over USB in download mode using MediaTek's
[genio-tools](https://gitlab.com/mediatek/aiot/bsp/genio-tools). The build
leaves the bootloader (BL2/FIP), GPT layout, the Ostree-based Torizon image and
the `rity.json` flash descriptor in the deploy directory, and also packs the
same set into a portable genio-flash tarball,
`torizon-docker-lec-mtk-i1200-ufs.aiotflash.tar`. Flash from the deploy
directory when the build host is also the flash host; use the tarball to carry
the image to a separate flash host without copying the whole deploy directory.

Prerequisites
------
Install `genio-tools` on the development host:
```
$ pip3 install genio-tools
```

1. Set the 4-position boot DIP switch to `1001` (positions 1-4, where `1` = ON
   and `0` = OFF, i.e. ON-OFF-OFF-ON) to boot from UFS. This same setting is
   kept for flashing - the board re-enters USB download mode briefly on each
   reset - so it is not changed for the Boot step below. Confirm the switch
   labelling/orientation against the I-Pi SMARC 1200 documentation:
   https://docs.ipi.wiki/smarc/ipi-smarc-1200/
2. Connect the board's micro-USB (OTG) port to the host, then run `genio-flash`.
   On the build host, run it directly from the deploy directory — all partition
   images and `rity.json` are already unpacked there:
```
$ cd ~/yocto-workdir/build-lec-mtk-i1200/deploy/images/lec-mtk-i1200-ufs/
$ genio-flash
```
   To flash from a separate host instead, copy just the tarball across, unpack
   it, and run `genio-flash` from the version-stamped directory it creates:
```
$ tar -xf torizon-docker-lec-mtk-i1200-ufs.aiotflash.tar
$ cd torizon-docker-lec-mtk-i1200-ufs-*/
$ genio-flash
```
`genio-flash` waits for the board's SoC to appear on USB; press the carrier
reset button (or power-cycle) while it waits, so the board re-enters its brief
USB download window. The tool's automatic reset is not available on this
carrier, so this reset is manual. `genio-flash` then writes the bootloader and
root filesystem to the on-board storage.

Boot
======
1. Leave the boot DIP switch at `1001` (the UFS boot-device setting used for
   flashing above) and power-cycle the board; no switch change is needed.
2. Connect the serial console (refer to the carrier board documentation for the
   debug UART header) at `921600` baud.
3. Power the target board on and monitor the boot sequence from the serial
   console:
```
...
Common Torizon OS 7.x.y-devel-<timestamp> torizon-lec-mtk-i1200-ufs ttyS0

torizon-lec-mtk-i1200-ufs login:

```
4. Login to the board using the `torizon/torizon` credentials.

Wi-Fi and Bluetooth
======
The `BW` variants of the LEC-MTK-i1200 carry an NXP 88W8997 radio: Wi-Fi on
PCIe, Bluetooth on a UART. The image supports both. On a module without the
radio there is no Wi-Fi interface, and the Bluetooth service is not started.

Both radios need the module's antennas. The Wi-Fi radio is 2x2 and sends on
both chains, so fit both Wi-Fi antennas.

Wi-Fi
------
The mainline `mwifiex_pcie` driver loads at boot, with the firmware from
`linux-firmware-pcie8997`. The interface is `wlp1s0`; `nmcli device` lists it.
NetworkManager manages it:
```
# sudo nmcli device wifi list
# sudo nmcli device wifi connect <SSID> password <PASSPHRASE> ifname wlp1s0
```
NetworkManager saves the connection and joins the network again after a reboot.

The driver does not support WPA3-Personal (SAE). Use a WPA2 network, or one
in WPA2/WPA3 transition mode.

The vendor kernel patch also builds NXP's `mlan`/`moal` driver. It is not
loaded.

Bluetooth
------
`lec-mtk1200-bluetooth.service` attaches the controller once the Wi-Fi driver
has loaded the radio firmware, and BlueZ handles it from there. Power the
controller on, then scan and pair with `bluetoothctl`:
```
# bluetoothctl power on
# bluetoothctl
[bluetooth]# scan bredr
[bluetooth]# pair <ADDRESS>
```
`scan bredr` and `scan le` limit a scan to Bluetooth Classic or Low Energy.

The controller's UART runs at 115200 baud, which limits Bluetooth throughput
to about 11 kB/s.

The UART reaches the SoC through an on-module USB-to-UART bridge, which also
appears as a `/dev/ttyUSB*` port, linked as `/dev/ttyBTmodule`. Do not open
it. The carrier's SER2 port is a bridge of the same kind, so address either one
by its path under `/dev/serial/by-path/` or by this link, not by its
`ttyUSB` number.

Customizing with TorizonCore Builder
======
The Genio target ships as an `aiotflash.tar` wrapping an Android-sparse WIC,
which TorizonCore Builder's (TCB's) raw-image path can't read directly:
`genio2img` unwraps and unsparses the tarball so a released
`torizoncore-builder` can run against the system image directly, and
`img2genio` re-sparses and repacks the result — only the rootfs changed,
partition layout preserved. Rootfs-level customizations (filesystem overlays,
preloaded containers) and kernel arguments are supported. Device trees and
device-tree overlays need a TCB release that writes FIT hash values for the
images it adds (torizon/torizoncore-builder#181); U-Boot skips an added image
without one. U-Boot-env and splash
edits are not supported. The Genio
system image is 4Kn, so it needs a `torizoncore-builder` release that can open
4096-byte-sector raw images, and `android-sdk-libsparse-utils` on the host.

Host prerequisites
------
`simg2img`/`img2simg` (`android-sdk-libsparse-utils`) for `genio2img`/
`img2genio` themselves, and a `torizoncore-builder` release that can open
4096-byte-sector raw images to customize between them — requested by the
`sector-size` and `base-sector-size` keys in the tcbuild configuration, or by
`--raw-sector-size` when driving the command line directly.

Customization classes
------
`torizoncore-builder`, run against `genio2img`'s staged `input.wic`, delivers
rootfs-level content into the OSTree rootfs:

* File and directory overlays — a `changes/` tree staged by `genio2img -c`
  (default `./changes`), applied per `tcbuild-genio.yaml`'s
  `customization.filesystem`.
* Yocto packages delivered as installed files (e.g. `usr/bin/`, `usr/lib/`),
  through the same overlay mechanism.
* Prebuilt kernel modules dropped in as `.ko` files.
* Preloaded containers, from a `docker-compose` bundle staged by
  `genio2img -b` (default `./docker-compose.yml`; see below).

Command-line reference
------
Kept in sync with `genio2img -h`/`img2genio -h`; update both together when a
flag changes.

```
$ ./genio2img [-d WORKDIR] [-f TCBUILD_YAML] [-c CHANGES_DIR] [-b COMPOSE_FILE] INPUT_TAR
```

* `INPUT_TAR` — the `aiotflash.tar` produced by the Yocto build.
* `-d WORKDIR` — working directory to create (default: `INPUT_TAR`'s
  basename, `.aiotflash.tar`/`.tar` stripped). Must not already exist.
* `-f TCBUILD_YAML` — the tcbuild config to stage (default: `tcbuild-genio.yaml`
  beside the script).
* `-c CHANGES_DIR` — a directory of files to stage as the rootfs overlay
  (default: `./changes` if present).
* `-b COMPOSE_FILE` — the `docker-compose` file for a container-preload bundle
  (default: `./docker-compose.yml` if present). Its basename must match the
  tcbuild config's `bundle.compose-file`.

```
$ ./img2genio [-o OUTPUT_TAR] WORKDIR
```

* `WORKDIR` — the directory `genio2img` created (must still hold `unpack/`
  and a customised `output.wic` — `torizoncore-builder`'s
  `output.raw-image.local`, run from `WORKDIR`).
* `-o OUTPUT_TAR` — repacked tarball (default: `WORKDIR-custom.tar`).

Performing image customization
------
Prepare your customization — a `changes/` overlay, a container bundle, or both
(see Customization classes above).

The image build deploys the tools beside the flashing artifacts; unpack them
there:
```
$ cd ~/yocto-workdir/build-lec-mtk-i1200/deploy/images/lec-mtk-i1200-ufs/
$ tar xf genio2img-tools.tar
$ cp genio2img-tools/genio2img genio2img-tools/img2genio genio2img-tools/tcbuild-genio.yaml .
```

1. **Convert** the tarball to a raw WIC and stage a customization run:
```
$ ./genio2img -d work torizon-docker-lec-mtk-i1200-ufs.aiotflash.tar
$ cd work
```
   Drop overlay files into `changes/` and/or add a `bundle:` block to
   `tcbuild-genio.yaml` (staged from the copy beside the scripts).

2. **Customize** with `torizoncore-builder`, from inside `work/`:
```
$ torizoncore-builder build --file tcbuild-genio.yaml
```

3. **Convert back** and flash:
```
$ cd ..
$ ./img2genio work
$ tar xf work-custom.tar
$ cd torizon-docker-lec-mtk-i1200-ufs-*/
$ genio-flash system
```

`work/` can be reused for more than one customization from the same base
image — rerun steps 2–3 with different overlay/compose content without
re-running `genio2img`. A preloaded container bundle larger than the base
rootfs partition's free space (about 0.8 GB on the default image) is handled
by `torizoncore-builder` growing the output image itself, so it is not a
limit on the bundle — but the grow makes the run's disk appetite scale with
the bundle.

Signed images
------
On an image built with `torizon-signed`, the OSTree commit a customization
produces has to be signed again with the composefs key the image was built
with, while the kernel FIT image stays as built. `torizoncore-builder build`
refuses a `secboot` section on a raw image, so customize a signed image with
the individual commands in place of step 2. Copy `cfs-dev.sec` and
`cfs-dev.pub` into `work/keys/`, then, from inside `work/`:

```
$ torizoncore-builder images unpack input.wic --raw-sector-size 4096
$ torizoncore-builder union --changes-directory changes \
      --ostree-key-dir keys --ostree-key "name=cfs-dev" custom
$ torizoncore-builder deploy custom --base-raw input.wic \
      --raw-sector-size 4096 --output-raw output.wic
```

and continue with step 3. This applies the files in `changes/`, including
files in `/etc`, which a signed image restores from the image at every boot.
Kernel arguments and device-tree overlays are part of the signed FIT image,
so on a signed image they are set in the image build.

The keys, the chain of trust and the build configuration of a signed image
are described in [README-secure-boot-mtk.md](README-secure-boot-mtk.md).

Host free space
------

Each `genio2img` `WORKDIR` holds the unpacked tarball, the unsparsed input
image, `torizoncore-builder`'s output image, the re-sparsed image and
`img2genio`'s output tarball at the same time. Budget

    10 x <tarball> + 2 x <unpacked bundle>

on that filesystem. Without a bundle that is the familiar ten-times-the-tarball
figure; with one the bundle term dominates — measure the bundle's unpacked
size rather than estimating it (it is roughly three times the pull), e.g. with
`docker create`/`docker export | wc -c` per image. A 0.70 GiB tarball with an
8.13 GiB bundle peaked at 18.9 GiB in measurement — against the 7.0 GiB the
tarball alone would suggest — for which this rule budgets 23.2 GiB.

To work on a different disk, pass `genio2img -d` a `WORKDIR` path there — if
running `torizoncore-builder` as a container, it must be one the Docker daemon
can also reach, so with snap-installed Docker keep it under your home.

The container images themselves are fetched into Docker's own storage, which is
usually on a different filesystem (`docker info` reports `Docker Root Dir`);
allow for the bundle there as well.

Bootloader Update
======
The firmware image package (`fip.bin`: TF-A BL31, OP-TEE and U-Boot) is held in
two copies, on the partitions `bootloaders` (slot A) and `bootloaders_b`
(slot B). BL2 boots the slot that the boot-control record in the partition
`misc` names, and U-Boot marks that slot good just before it starts the kernel.
A slot that has not been marked good is booted eight times, after which BL2
boots the other slot. BL2 itself, on `mmc0boot0`, has a single copy and is not
updated in the field.

Publishing an update
------
Upload the `fip.bin` of the new build to Torizon Cloud as a package for the
hardware ID `lec-mtk-i1200-ufs-bootloader`, and deploy it to the device's
bootloader. `/usr/bin/bl_actions.sh` writes it to the slot the device is not
running, reads it back, points the record at that slot and reboots. It refuses
while the running slot is not yet marked good. The update
succeeds once the new slot has booted Linux. If the new package does not load
or fails authentication, BL2 falls back to the previous slot and the update is
reported as failed. On a signed image the package must be signed with the
`rot_key.pem` the image was built with.

Reading the record
------
```
# sudo od -An -t u4 -N 4 /dev/disk/by-partlabel/misc
# sudo od -An -t u1 -j 9 -N 2 /dev/disk/by-partlabel/misc
```

The first prints the slot booted (0 for A, 1 for B), the second the tries of
slot A and slot B (0 marks a slot good).

Limitations
------
* A device gets the two slots only from a factory flash; one flashed with an
  earlier image has a single slot and cannot take this update.
* A package that BL2 loads but that then hangs in BL31, OP-TEE or U-Boot is
  retried once per power cycle, and after eight boots BL2 boots the other slot.
* Only a slot that has not been marked good falls back. If the running slot,
  already marked good, later stops loading, BL2 keeps booting it and the board
  restarts in a loop. Recover it with `genio-flash`.
* If neither slot loads, the board restarts in a loop. Recover it with
  `genio-flash`.
* The package version is not checked, so an older package can be installed.

Encrypted Data File
======
The LEC-MTK-i1200 carries a TPM 2.0. With the `tdx-encrypted` class of
`meta-toradex-security`, the image keeps a data file on the root filesystem,
encrypted with a key sealed by the TPM. Docker's storage and a configurable list
of paths in `/etc` and `/var` live in it. The root filesystem itself stays
unencrypted, because U-Boot loads the kernel from it.

Configuration
------
This needs the security layers of step 6 of _Setup_. Add these lines to
`conf/local.conf` before building `torizon-docker`:
```
INHERIT += "tdx-encrypted"
TDX_ENC_KEY_BACKEND = "tpm"
TDX_ENC_CIPHER = "aes-xts"
TDX_ENC_KEY_LOCATION = "filesystem"
TDX_ENC_STORAGE_TYPE = "file"
TDX_ENC_STORAGE_LOCATION = "/var/local/private/encdata.img"
```
Optional settings:
* `TDX_ENC_STORAGE_SIZE`: size of the file in MiB, default `4096`. It applies
  when the file is created; changing it later does not resize an existing file.
* `ENCDATA_PATHS`: the paths kept in the file, absolute and under `/etc` or
  `/var`. A trailing `/` marks a directory. Default `/var/lib/docker/`. For
  example:
```
ENCDATA_PATHS = "/var/lib/docker/ /etc/NetworkManager/system-connections/ /var/lib/myapp/"
```
Flash the result as described in _Flash the Device_.

First boot
------
1. `resize-helper.service` grows the root filesystem to the end of the UFS.
2. The encryption handler creates the file, refusing if less than 1 GiB of the
   root filesystem would stay free, creates a trusted key sealed by the TPM,
   formats the file with dm-crypt (AES-XTS) and ext4 through a loop device, and
   mounts it on `/run/encdata`. The sealed key blob is stored in
   `/var/local/private/.keys/`.
3. `encdata-paths.service` copies each path of `ENCDATA_PATHS` into
   `/run/encdata/paths`, including containers preloaded with TorizonCore
   Builder, and then puts the original path back to what the image ships: an
   `/etc` path to its default in `/usr/etc`, a `/var` path to empty. On every
   boot it bind-mounts the encrypted copy over the path.

Docker and containerd do not start unless the file is unlocked and mounted.
This also fails the boot check, so an OTA update that cannot unlock the file is
rolled back. OTA updates keep the file, the key blob and the listed paths:
they live in `/var`, which updates do not replace.

Applications keep data in the file through Docker volumes, which are under
`/var/lib/docker`, or through a path in `ENCDATA_PATHS`.

To check a running device:
```
torizon@torizon-lec-mtk-i1200-ufs:~$ sudo losetup -j /var/local/private/encdata.img
/dev/loop1: [2084]:520964 (/var/local/private/encdata.img)
torizon@torizon-lec-mtk-i1200-ufs:~$ sudo dmsetup table --showkey encdata
0 8388608 crypt capi:xts(aes)-plain64 :64:trusted:tdxenc 0 7:1 0
torizon@torizon-lec-mtk-i1200-ufs:~$ findmnt -n -o TARGET,SOURCE --mountpoint /var/lib/docker
/var/lib/docker /dev/mapper/encdata[/paths/var/lib/docker]
```

Limitations
------
* **The file has a fixed size.** Container storage, including bundles
  preloaded with TorizonCore Builder and later pulls, and the listed paths share
  `TDX_ENC_STORAGE_SIZE`.
* **Content shipped in the image stays in plain text.** A listed `/etc` path's
  default from the image stays readable in `/usr/etc`; only what the device
  writes is protected. Once a path is in the file, the file's copy wins: a later
  image's changed default for that path, including one added with TorizonCore
  Builder, does not reach the device.
* **A listed single file must be changed in place.** A program that replaces a
  file by renaming another over it fails with `EBUSY` on a bind-mounted file;
  list its directory instead.
* **Writes while the file is locked are dropped.** If the file cannot be
  unlocked, listed paths show the image's content (for example NetworkManager
  without connections made on the device), and what is written to them is
  discarded at the next boot that unlocks the file.
* **Changing `ENCDATA_PATHS` by an OTA update.** A `/var` path added by an
  update is moved into the file and emptied on the root filesystem; if the
  update is rolled back, the previous image finds it empty. A path removed from
  the list keeps its data only in the file.
* **Re-flashing erases the file.** `genio-flash` writes a new root filesystem,
  and the next boot creates and formats a new file.
* **Losing the key loses the data.** If the sealed key blob is lost, the
  handler creates a new key and formats the file. Clearing the TPM destroys the
  key: the file can no longer be decrypted.
* **What stays in plain text:** the root filesystem outside the listed paths,
  including `/var/sota` (docker-compose files and device credentials),
  `/var/lib/containerd`, and any host path that a container bind-mounts outside
  the listed paths.
* `DOCKER_ON_EXTERNAL_STORAGE=1` is not supported together with encryption: it
  mounts plain-text external storage over `/var/lib/docker`.
* TorizonCore Builder `build` and `isolate` work on encrypted images: `isolate`
  sees each listed `/etc` path at the image's default, so it captures nothing
  from the file. Images they produce create the file on first boot.

NPU
======
The image supports the neural network accelerator (MDLA) of the Genio 1200 APU,
with MediaTek's NeuroPilot 6 runtime. It contains:

* the APU kernel driver, firmware and middleware from `meta-mediatek-bsp`;
* `ncc-tflite`, which compiles a TensorFlow Lite model for the NPU, `neuronrt`,
  which runs a compiled model, and the runtime libraries, from the
  `neuropilot-bin` package of MediaTek's `meta-nn` layer (step 7 of _Setup_).
  They are under the MediaTek AIoT Software License Agreement. The headers are
  in `neuropilot-bin-dev`, which the image does not install. Without the
  layer the image has the driver but no NeuroPilot runtime. The layer also adds
  `tflite-prebuilt` to `DISTRO_FEATURES`, and its `flatbuffers` recipe takes
  precedence over that of `meta-oe`;
* a demo model, picture and label list in `/usr/share/demo_dla`, and benchmark
  models in `/usr/share/benchmark_dla`.

The device tree overlay `apusys.dtbo`, which describes the NPU, is applied at
boot. It is listed in `overlays.txt`; set
`TEZI_EXTERNAL_KERNEL_DEVICETREE_BOOT` to change the default list.

Both the compiler and the runtime open `/dev/apusys`. Members of the `video`
group can use it; the `torizon` user is one. A container needs the device
`/dev/apusys`, and does not need `--privileged`. For using the tools, see
MediaTek's Neuron SDK guide (_References_).

References
======
* MediaTek IoT Yocto developer guide: https://mediatek.gitlab.io/aiot/doc/aiot-dev-guide/master/
* IoT Yocto v25.0 release notes: https://mediatek.gitlab.io/aiot/doc/aiot-dev-guide/master/sw/yocto/release-notes/iot-yocto-v25.0-release-note.html
* MediaTek Neuron SDK (compiler and runtime): https://genio.mediatek.com/doc/iot-aihub/ai_hub/ai-workflow/neuron-sdk.html
* Adlink meta-adlink-mtk: https://github.com/ADLINK/meta-adlink-mtk
* I-Pi SMARC 1200 documentation: https://docs.ipi.wiki/smarc/ipi-smarc-1200/
