# Stimulus PC install guide: Ubuntu 26.04 LTS stream

Dec 4, 2026 · @Dagmar Scott Fraser

This is the Ubuntu 26.04 LTS stream, built in parallel with the 24.04 stream guide. It keeps **MATLAB R2019a + Psychtoolbox 3.0.19.16** as the main path, for parity with the 24.04 build and with past data. **MATLAB R2026b + PTB 3.0.22.4** is the alternative at the end: it is the only pairing both vendors have tested on 26.04.

## Scope and how to read this

The main path is untested end to end: R2019a predates 26.04 by seven years and nobody has published a working report. Treat Step 6 (MATLAB) and Step 7 (first PTB mex load) as go/no-go gates. If either fails, switch to the alternative stream rather than stacking more workarounds. Every departure from a supported setup is marked **\[WORKAROUND\]**.

| 26.04 change | Effect on this build | What this guide does |
| --- | --- | --- |
| GNOME is Wayland-only | PTB timing and LabMaestro need X11 | Xfce or KDE Plasma on Xorg |
| Initramfs is dracut | mdadm RAID root drops to an emergency shell | Server ISO, add `rd.auto=1` before first reboot |
| glibc 2.43, GCC 15, t64 library names | R2019a's bundled libstdc++/freetype/GLib clash | Move bundled libs aside, `LD_PRELOAD` launcher |
| apt ships PTB 3.0.22.x (paid licence) | `apt install matlab-psychtoolbox-3` gives the wrong PTB | Install 3.0.19.16 from the GitHub tag |
| VPixx 26.04 support starts at 1.13.0 and targets Wayland; earlier releases target X11 on 22.04/24.04. Newer tools may expect newer projector firmware | vputil may miss libraries | Read firmware first, let VPixx pick the release, check the .deb contents, never update firmware, fall back to the 2019 manual fixes |
| `linux-lowlatency` is now a metapackage (generic kernel + `lowlatency-kernel` boot settings) | No separate lowlatency kernel build | Install it; check the boot parameters took |

**Hardware (carried over from 2019):** AMD Radeon Pro WX7100 → Accell VPX-ACC-1300 active DP-to-dual-link-DVI → StarTech SV431DVIUA DVI KVM → PROPixx Controller → long DVI → booster → short DVI → PROPixx. Console monitor AOC G2460PF. Target 1920×1080 @ 120 Hz dual-link.

### Open questions before you wipe the disks

- [ ] **Disks:** answered 4 Dec 2026: two SSDs in RAID1 for the system. A 1 TB HDD may or may not be fitted, so the system never depends on it (Step 3d). The SSD pair must move between identical machines (Steps 3f and 11). Check the two SSDs are the same size.
- [ ] **Windows dual boot:** answered 4 Dec 2026: no dual boot, Linux only. Every disk can go to Linux.
- [ ] **Exact PTB version:** if parity with past data matters, run `PsychtoolboxVersion` on the old machine and install that 3.0.19.x tag instead of 3.0.19.16.
- [ ] **Licence route for R2019a:** individual activation or the campus licence server?
- [ ] **Data share and mail relay:** remount the CHBH share at boot, and which SMTP host for RAID alerts?

Do not reuse any password from the 2020 guide (BIOS, Secure Boot, accounts). Choose new ones and keep them in the team password manager.

## Step 1: Before you start (downloads and BIOS)

Have these ready on a Windows PC or a USB data stick before touching the stimulus PC:

- `ubuntu-26.04.x-live-server-amd64.iso` and `SHA256SUMS` from releases.ubuntu.com/26.04 (latest point release).
- MATLAB R2019a installer (ISO or zip) and your licence details. For the alternative stream, R2026b instead.
- The VPixx Software Tools Linux .deb: the release VPixx recommends for your firmware (Step 8a), not simply the newest.
- Rufus (portable) from rufus.ie.

BIOS: enter with Del/F2, switch to Advanced Mode, **Load Optimised Defaults**, then:

1. **Storage mode: AHCI.** Not Intel RST, motherboard "RAID" or Optane mode. Linux does the mirroring (mdadm). If the old Optane module was paired with a disk, unpair it first.
2. **SATA hot plug:** enabled on all ports (Advanced > PCH Storage Configuration), as in 2020.
3. **CSM: disabled** (pure UEFI).
4. **Secure Boot: on.** Ubuntu's signed loader and the in-kernel amdgpu driver need no changes. If the 2020 build deleted the Platform Key, use Key Management > Install default Secure Boot keys. Turn it off only if the USB will not boot, and write down that you did.
5. **Boot order:** USB first for the install. Save and exit.
6. Set a new BIOS password once everything works.

## Step 2: Make the install USB with Rufus (on Windows)

Use the **Server** ISO: only the Server installer can build software RAID1. The desktop is added in Step 4.

1. Save the ISO somewhere short such as `D:\ISO\`, not under OneDrive or Dropbox folders.
2. Verify it in PowerShell and compare with the matching line in `SHA256SUMS`. If the hash differs, download again. Do not use the ISO.

```powershell
Get-FileHash D:\ISO\ubuntu-26.04*-live-server-amd64.iso -Algorithm SHA256
```

3. Insert a USB stick of 8 GB or more (it will be erased) and start Rufus.
4. Set **Device** = the stick (check the size so you do not wipe another drive), **Boot selection** = the verified ISO, **Partition scheme** = GPT, **Target system** = UEFI (non CSM), **File system** = FAT32.
5. Click Start. When asked about the ISOHybrid image, choose **Write in ISO Image mode (Recommended)**. If the PC will not boot the stick later, rewrite it in **DD Image mode**.
6. Accept any prompt to download extra files, wait for READY, eject.

## Step 3: Install Ubuntu Server 26.04 on RAID1

Plug in Ethernet before booting the USB so the installer can fetch updates.

### 3a. Disk layout (two equal disks)

1. Boot the USB, pick language and keyboard, choose **Ubuntu Server** (not minimized).
2. At Guided storage configuration choose **Custom storage layout**.
3. Disk 1 > **Use As Boot Device**. Disk 2 > **Add As Another Boot Device**. This puts an EFI partition on both disks so either can boot alone.
4. On each disk, **Add GPT Partition** using all free space, format **Leave unformatted**.
5. **Create software RAID (md)**: name `md0`, level 1, tick both unformatted partitions.
6. On `md0`, **Add GPT Partition**, ext4, mount `/`. Keep the default swap file.
7. If an HDD is fitted, leave it untouched in the installer. Only the two SSDs go in the layout.
8. Create your user with a new password, tick **Install OpenSSH server** if you want remote admin, skip snaps, install.

### 3b. Add rd.auto=1 before the first reboot \[WORKAROUND\]

26.04 builds its initramfs with dracut, which only assembles md arrays named on the kernel command line, and the installer does not add them (Launchpad bugs 2146165 and 2147295; no fixed installer confirmed as of this date). Without this the machine stops at a dracut emergency shell.

When the installer says **Installation complete**, open **Help > Enter shell** and run:

```bash
echo 'GRUB_CMDLINE_LINUX="$GRUB_CMDLINE_LINUX rd.auto=1"' > /target/etc/default/grub.d/50-md.cfg
for d in dev proc sys sys/firmware/efi/efivars; do mount --bind /$d /target/$d; done
chroot /target update-grub
exit
```

Then **Reboot Now** and remove the USB. If you missed it, either press `e` at the GRUB menu, add `rd.auto=1` to the end of the `linux` line and press Ctrl+X, or at the emergency shell run `mdadm --assemble --scan` then `exit`. Once booted, write the `50-md.cfg` line without `/target` and run `sudo update-grub`.

Check it is permanent and the mirror is healthy. **Stop here if either check fails.**

```bash
cat /proc/cmdline | grep -q rd.auto=1 && echo OK-rdauto || echo FAIL-rdauto
cat /proc/mdstat           # md0 : active raid1 ... [UU]
sudo mdadm --detail /dev/md0 | grep -E 'State|Active Devices'
```

### 3c. Both disks bootable, system updated

```bash
sudo apt update && sudo apt full-upgrade -y
sudo dpkg-reconfigure grub-efi-amd64   # tick BOTH EFI partitions
```

### 3d. Optional HDD as /data (skip if none is fitted)

The system must boot and run identically with or without an HDD, because the SSD pair may move to a machine that has none. So nothing in MATLAB paths, PTB config or experiment code may point at `/data`; keep code and stimuli on the SSDs, and use `/data` only as overflow for logs and raw data. A single HDD has no redundancy: back it up to the network share.

Find it by size and model so you do not format an SSD:

```bash
lsblk -o NAME,SIZE,ROTA,MODEL     # ROTA=1 is the HDD; note its name, e.g. sdc
D=/dev/sdc                        # CHANGE to the HDD shown above
sudo parted -s $D mklabel gpt mkpart data ext4 0% 100%
sudo mkfs.ext4 -L stimdata ${D}1
sudo mkdir -p /data
echo 'LABEL=stimdata /data ext4 defaults,nofail,x-systemd.device-timeout=10s 0 2' | sudo tee -a /etc/fstab
sudo mount -a && findmnt /data || echo FAIL-data-mount
sudo chown $USER: /data
```

`nofail` plus the 10 s timeout means a missing HDD costs at most 10 s at boot instead of an emergency shell. Because it is mounted by label, any HDD formatted with label `stimdata` in any machine mounts at `/data`. When no HDD is present `/data` is just an empty folder on the SSDs, so scripts that write there must check it first and fail loud:

```matlab
[s,~] = system('findmnt -n /data'); assert(s==0, 'No HDD mounted at /data on this machine');
```

### 3e. RAID alerts

```bash
sudo sed -i 's/^#\?MAILADDR.*/MAILADDR you@example.org/' /etc/mdadm/mdadm.conf
sudo apt install -y smartmontools
sudo mdadm --monitor --scan --test --oneshot    # sends a test alert
```

Mail needs a campus SMTP relay (ask IT). Without one, add `cat /proc/mdstat` to the pre-session checklist. Before real data goes on, do one pull-a-disk test: power off, unplug a disk, confirm it boots degraded (`[U_]`), reconnect and `sudo mdadm --manage /dev/md0 --add /dev/sdX2`.

### 3f. Make the SSD pair portable between identical machines

The goal: pull both SSDs, put them in an identical machine, and it boots and runs with no edits. Do this once, before Step 4.

**1. Boot without NVRAM entries.** A new machine's firmware has no "ubuntu" boot entry, so also install the boot loader to the removable-media fallback path (`\EFI\BOOT\BOOTX64.EFI`) on both ESPs:

```bash
echo 'grub-efi-amd64 grub2/force_efi_extra_removable boolean true' | sudo debconf-set-selections
sudo dpkg-reconfigure -f noninteractive grub-efi-amd64
for m in $(lsblk -nro MOUNTPOINT | grep -E '^/boot/efi'); do ls $m/EFI/BOOT/BOOTX64.EFI || echo FAIL-no-fallback-$m; done
```

**2. Array not tied to this hostname.** mdadm stamps a homehost in the array name; on a machine with another hostname the array can come up as `md127`. Identify arrays by UUID only and ignore homehost:

```bash
sudo sed -i 's/^HOMEHOST.*//' /etc/mdadm/mdadm.conf
echo 'HOMEHOST <ignore>' | sudo tee -a /etc/mdadm/mdadm.conf
grep '^ARRAY' /etc/mdadm/mdadm.conf    # each line must carry UUID=, no devices= list
sudo dracut -f --regenerate-all
```

`rd.auto=1` (3b) already assembles any array it finds, so boot does not depend on this file; it keeps the name `/dev/md0` stable for your checks.

**3. Filesystems by UUID or label only.** The installer uses UUIDs; confirm nothing uses `/dev/sdX` or `/dev/nvme...` names:

```bash
grep -vE '^\s*#|^\s*$' /etc/fstab | grep -E '^/dev/(sd|nvme)' && echo FAIL-device-name-in-fstab || echo OK-fstab
```

**4. Network by name pattern, not MAC.** Hand networking to NetworkManager (installed in Step 4) with a netplan file that matches any wired port:

```bash
sudo grep -rl macaddress /etc/netplan && echo 'FAIL: MAC match found, remove it'
sudo tee /etc/netplan/01-portable.yaml >/dev/null <<'EOF'
network:
  version: 2
  renderer: NetworkManager
  ethernets:
    wired:
      match: {name: "en*"}
      dhcp4: true
EOF
sudo chmod 600 /etc/netplan/01-portable.yaml
sudo rm -f /etc/netplan/50-cloud-init.yaml && sudo netplan apply
```

**5. Licences that bind to hardware.** MATLAB individual and designated-computer activations are tied to the network card's MAC address, so they break on another machine. Ask IT for the site **network licence server** (the PC then only needs network access), or plan to reactivate after each move. PTB 3.0.22 licences (alternative stream) are node-locked too; 3.0.19.16 has none.

**6. Same BIOS on every machine.** Each target needs the Step 1 settings (AHCI, CSM off, Secure Boot keys). Keep a printed copy of the Step 1 list with the machines.

## Step 4: Add a desktop on Xorg \[WORKAROUND\]

GNOME on 26.04 runs only on Wayland, and both PTB and VPixx LabMaestro need a real X11 session. PTB 3.0.22.4 was validated on 26.04.1 with **KDE Plasma (X11) + SDDM**, so that is the default here. Xfce on Xorg (`xubuntu-core lightdm`) is lighter and expected to work, but nobody has tested it with PTB on 26.04.

```bash
sudo apt install -y kde-plasma-desktop plasma-session-x11 sddm mesa-utils x11-xserver-utils
sudo apt install -y network-manager && sudo systemctl enable --now NetworkManager
sudo reboot
```

Choose `sddm` if asked. At the login screen pick **Plasma (X11)**, then check. **Stop if it prints anything but x11.**

```bash
echo $XDG_SESSION_TYPE     # must print x11
```

In System Settings turn off screen locking, display power management and automatic suspend, and allow fullscreen windows to block compositing.

## Step 5: GPU, low-latency tuning and version hold

### 5a. AMD WX7100

The in-kernel amdgpu driver and Mesa support this Polaris card; install nothing extra. Never install AMD's amdgpu-pro driver (PTB advises against it). **Stop if the renderer is llvmpipe or direct rendering is No.**

```bash
glxinfo -B | grep -E 'renderer|direct rendering'
# expect: direct rendering: Yes  and  AMD Radeon Pro WX 7100 (polaris10 ...)
```

### 5b. Low-latency boot settings

On 26.04 `linux-lowlatency` is a metapackage: the generic kernel plus the `lowlatency-kernel` boot settings. There is no separate lowlatency kernel build any more.

```bash
sudo apt install -y linux-lowlatency
sudo reboot
cat /proc/cmdline       # the extra preempt/latency parameters must now be present
```

### 5c. Freeze versions during a study

An unattended upgrade can change the kernel or Mesa mid-study. Once Step 9 passes, record versions and hold them; unhold, update and rerun Step 9 between studies.

```bash
{ uname -r; glxinfo -B | grep 'OpenGL version'; } | tee ~/baseline-versions.txt
sudo apt-mark hold linux-lowlatency linux-generic linux-image-generic linux-headers-generic
```

The 1920×1080 @ 120 Hz output is set in Step 7d, after PTB is installed, because PTB's own tools write the X configuration.

## Step 6: Install MATLAB R2019a \[WORKAROUND throughout\]

R2019a was released for Ubuntu 16.04/18.04 and has no published report on 26.04. **This step is the first go/no-go gate.** If 6e fails after the listed fixes, stop and use the alternative stream at the end.

### 6a. Libraries MATLAB expects

```bash
sudo apt install -y libasound2t64 libgtk-3-0t64 libgtk2.0-0t64 libnss3 libxt6t64 \
  libxss1 libxtst6 libxft2 libxmu6 libxpm4 libxrandr2 libgbm1 libcrypt1 \
  libpam0g libsndfile1 locales-all unzip
```

If apt says a name does not exist, find the renamed one with `apt search` (26.04 added many `t64` suffixes). Do not skip it.

### 6b. Run the installer

Unpack the R2019a installer into `~/matlab_install`, then:

```bash
cd ~/matlab_install
xhost +SI:localuser:root
sudo -H env LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libstdc++.so.6 ./install
xhost -SI:localuser:root
```

The `LD_PRELOAD` stops the `GLIBCXX_3.4.xx not found` failure from the installer's own old C++ library. Install to `/usr/local/MATLAB/R2019a`, tick **create symbolic links**, and pick the 2020 toolboxes: Curve Fitting, Image Processing, Instrument Control, Optimization, Signal Processing. If mouse clicks do nothing on the login pane, use Tab and Enter.

### 6c. Move bundled old libraries aside

These clash with 26.04's libraries and with PTB mex files. Moving them keeps the change reversible. List first:

```bash
M=/usr/local/MATLAB/R2019a
ls $M/sys/os/glnxa64/libstdc++* $M/bin/glnxa64/libfreetype* \
   $M/cefclient/sys/os/glnxa64/lib{gio,gmodule,glib}-2* 2>&1

for d in sys/os/glnxa64 bin/glnxa64 cefclient/sys/os/glnxa64; do sudo mkdir -p $M/$d/exclude; done
sudo mv $M/sys/os/glnxa64/libstdc++.so.6* $M/sys/os/glnxa64/exclude/
sudo mv $M/bin/glnxa64/libfreetype.so.6*  $M/bin/glnxa64/exclude/
sudo mv $M/cefclient/sys/os/glnxa64/lib{gio,gmodule,glib}-2* $M/cefclient/sys/os/glnxa64/exclude/
```

A `No such file` line means R2019a lays that file out differently; write it down and continue. Do not install the old `matlab-support` package.

### 6d. Launcher

```bash
sudo tee /usr/local/bin/matlab2019a >/dev/null <<'EOF'
#!/bin/bash
# R2019a on Ubuntu 26.04: force the system C++ runtime [WORKAROUND]
export LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libstdc++.so.6
exec /usr/local/MATLAB/R2019a/bin/matlab "$@"
EOF
sudo chmod +x /usr/local/bin/matlab2019a
```

Activate the licence on first start.

### 6e. Go/no-go test

```bash
matlab2019a -nodesktop -nosplash -r "version, opengl info, exit"; echo "exit code $?"
matlab2019a      # desktop: plot(1:10), close all, exit
ls ~/matlab_crash_dump.* 2>/dev/null && echo FAIL-crashdump
```

**Pass** = version prints, exit code 0, both runs close with no crash dump. If it fails:

- `free(): chunks in smallbin corrupted` on exit: a known 26.04 crash with newer MATLAB too. `sudo apt install libtcmalloc-minimal4t64` and add `/usr/lib/x86_64-linux-gnu/libtcmalloc_minimal.so.4` to `LD_PRELOAD` in the launcher. Unsupported by MathWorks; record it if used.
- Java/OpenGL errors on figures: start with `matlab2019a -softwareopengl`. PTB does its own OpenGL, so stimulus rendering is unaffected.
- Anything else: keep the crash log before retrying, and switch to the alternative stream rather than patch further.

## Step 7: Install Psychtoolbox 3.0.19.16

Install from the GitHub tag, **never** `apt install matlab-psychtoolbox-3`: on 26.04 both Ubuntu and NeuroDebian ship 3.0.22.x, a different version under the paid licence model. 3.0.19.16 ("Last free dessert", 20 Nov 2024) is the final free release. Swap in another 3.0.19.x tag if you must match older data.

### 7a. Download and unpack

```bash
PTB=3.0.19.16
sudo mkdir -p /opt/ptb && cd /opt/ptb
sudo wget https://github.com/Psychtoolbox-3/Psychtoolbox-3/archive/refs/tags/$PTB.zip
sudo unzip -q $PTB.zip && sudo chown -R $USER: /opt/ptb
test -f /opt/ptb/Psychtoolbox-3-$PTB/Psychtoolbox/PsychBasic/Screen.mexa64 && echo OK || echo FAIL-no-Screen-mex
```

### 7b. Make sure every mex library is present

Ask the mex files what they miss instead of trusting an old package list:

```bash
cd /opt/ptb/Psychtoolbox-3-$PTB/Psychtoolbox
for f in $(find . -name '*.mexa64'); do ldd $f | grep 'not found' | sed "s|^|$f: |"; done
```

For each missing library, `sudo apt install apt-file && sudo apt-file update`, then `apt-file search <libname>` and install the package. Typical ones: GStreamer 1.0 (base, good, libav plugins), libdc1394, libusb-1.0, freeglut, OpenAL, libXxf86vm. Repeat until the loop prints nothing. A `GLIBCXX ... not found` line means 6c did not take effect.

### 7c. Set up inside MATLAB (second go/no-go gate)

```matlab
cd /opt/ptb/Psychtoolbox-3-3.0.19.16/Psychtoolbox
SetupPsychtoolbox          % adds PTB to the path and saves it
PsychtoolboxVersion        % must report 3.0.19
Screen('Version')          % first mex load: the real R2019a test
PsychLinuxConfiguration    % udev rules (incl. VPixx USB), realtime limits, psychtoolbox group
```

If it offers to install `linux-lowlatency`, it is already there from 5b. Accept the rest, log out and reboot.

If `Screen('Version')` fails with **Invalid MEX-file** or **undefined symbol**: 3.0.19's mex files were built against R2022b and later and no release note mentions R2019a. Do not rebuild PTB. Choose one and record it: an older 3.0.18.x/3.0.17.x tag whose mex files predate R2019a, or the alternative stream.

### 7d. Display configuration, 1920×1080 @ 120 Hz

With the console monitor and PROPixx path both connected, give each display its own X screen so PTB owns the stimulus one:

```matlab
XOrgConfCreator      % separate X screens for console and PROPixx
XOrgConfSelector     % install the config, then log out and back in
```

```bash
xrandr --listmonitors
xrandr --output <DisplayPort-n> --mode 1920x1080 --rate 120
xrandr | grep -A1 '<DisplayPort-n>' | grep -q '120.0\*' && echo OK-120Hz || echo FAIL-not-120Hz
```

If 120 Hz is not offered, the EDID is not getting through the Accell adapter and KVM (Step 10).

## Step 8: Install the VPixx software

MATLAB control of the PROPixx (`Datapixx(...)`, `PsychDataPixx`) is built into PTB and uses libusb with the udev rule from 7c; no kernel driver is involved. This step adds the VPixx Software Tools (vputil, LabMaestro) for setup, diagnostics and firmware.

### 8a. Pick the release by the projector's firmware

Choose the release to match the projector's firmware, not the newest. The PROPixx is 2019-era (2019 `rr`: PROPixx Rev=41, PROPixx Controller Lite Rev=49), and newer tools may expect or offer newer firmware.

What the [revision log](https://docs.vpixx.com/download/software-revision-log) says (read 4 Dec 2026):

| Version (date) | Linux support | Note for this build |
| --- | --- | --- |
| 1.10.0 (Apr 2025) | 22.04 and 24.04 on X-Server | First formal 22.04/24.04 release; last with 20.04 |
| 1.11.0 (Nov 2025) | Mainly 22.04 on X-Server, also 24 |  |
| 1.11.3 (Mar 2026) | X-Server | Fixed a crash on firmware update on Linux |
| 1.11.4 |  | Withdrawn; do not use |
| 1.12.0 / 1.12.1 (May / Jul 2026) | X-Server | Last releases before the 26.04 change |
| 1.13.0 (Sep 2026) | Adds 26.04, **Wayland** | "since it no longer supports X11"; fixed a PROPixx firmware update crash on Linux |
| 1.13.1 (2 Dec 2026) |  | Not in the log; changes unknown |

No release says it drops older PROPixx or Controller Lite units, and none flashes firmware on install: every update is a manual "Firmware Update" click in LabMaestro. The installers do bundle the latest firmware files. The 1.13 line targets 26.04 under Wayland, while this build runs Plasma on X11, the setup 1.10–1.12 were built for. Let VPixx decide. If they have not answered, start with 1.13.0, the first release that names 26.04. If it will not run on the X11 session, fall back to 1.12.1, which was built for X11. Do not use 1.13.1 until its changes are logged.

**1. Read the firmware revisions before installing anything VPixx.** PTB talks to the device on its own, so this works now:

```matlab
Datapixx('Open'); Datapixx('RegWrRd');
fprintf('Firmware rev: %d\n', Datapixx('GetFirmwareRev'));
Datapixx('Close');
```

If it errors, fix USB access first (7c udev rules, `lsusb`). Do not continue on a guess.

**2. Ask VPixx which release matches.** Send this and wait for the answer:

> We are rebuilding the stimulus PC for a 2019 PROPixx (firmware Rev=41) with PROPixx Controller Lite (Rev=49), driven by an AMD Radeon Pro WX7100 at 1920×1080 @ 120 Hz, dual-link via an Accell DP-to-DVI adapter. The new PC runs Ubuntu 26.04 LTS with an X11 session (KDE Plasma X11), because Psychtoolbox needs X11. We do not want to change the projector's firmware. (1) Which VPixx Software Tools release do you recommend for these firmware revisions? (2) Is 1.13.x on 26.04 tested on X11 or only on Wayland, or should we use 1.12.x? (3) Does that .deb still include vputil and libi1d3 / libi1Pro? (4) Will the tools work fully without a firmware update?

**3. Download that release and check its contents before installing.** Every Linux release is a public .deb at [scientist.vpixx.com/labmaestro](https://scientist.vpixx.com/labmaestro). The file name follows the version, for example `vpixx-setup-1-13-0.deb`:

```bash
cd ~/Downloads
V=1-13-0    # CHANGE to the version VPixx recommends (fallback 1-12-1)
wget https://dqpig6o87oure.cloudfront.net/software/vpixx-setup-$V.deb
dpkg-deb -c vpixx-setup-$V.deb | grep -iE 'vputil|libi1|pypixx' || echo FAIL-no-vputil-in-deb
sudo apt install -y ./vpixx-setup-$V.deb
sudo apt-mark hold $(dpkg-deb -f vpixx-setup-$V.deb Package)   # stop it updating itself
```

**4. Never press Firmware Update.** If LabMaestro shows "update available", ignore it. Before changing firmware, ask VPixx and write down the old revision. After installing, read the revision again with the MATLAB snippet above. **It must be unchanged.**

### 8b. If vputil will not start: the 2019 fixes \[WORKAROUND\]

```bash
V="/usr/local/share/VPixx Software Tools/Software Tools"
find "$V" -type f -name 'vputil*' -exec ldd {} \; | grep 'not found'
```

For what it reports:

```bash
sudo apt install -y libusb-0.1-4 libgsl-dev
sudo cp "$(find "$V" -name 'libi1d3.so.0' | head -1)"  /usr/local/lib/
sudo cp "$(find "$V" -name 'libi1Pro.so.0' | head -1)" /usr/local/lib/
sudo ldconfig
```

In 2019 the two vendor libraries went to `/usr/lib`; `/usr/local/lib` works the same after `ldconfig`. If `libusb-0.1-4` is gone from 26.04, `libusb-compat-0.1` provides the same library. Ask VPixx for a 26.04 build rather than copying a .so from an old release.

### 8c. Check the device is seen

```bash
lsusb > /tmp/a; echo 'unplug the VPixx USB, press Enter'; read; lsusb | diff /tmp/a - || echo FAIL-no-VPixx-USB-seen
vputil             # then at the prompt: rr
```

## Step 9: Fail-loud verification

Run all of this with the PROPixx connected, and save the output with the date as the baseline. Any FAIL, PTB-WARNING or PTB-ERROR line means the machine is not ready for participants. Never add `Screen('Preference','SkipSyncTests',1)` to get past a failure: it hides exactly what this machine exists to do.

```matlab
diary(sprintf('%s/ptb-baseline-%s.txt', getenv('HOME'), datestr(now,'yyyymmdd')))
PsychtoolboxVersion
Screen('Preference','Verbosity',4);
PerceptualVBLSyncTest     % no tearing; flicker smooth
VBLSyncTest               % flip intervals cluster at 8.33 ms for 120 Hz
Datapixx('Open'); Datapixx('RegWrRd'); disp(Datapixx('GetFirmwareRev')); Datapixx('Close');
diary off
```

- [ ] `echo $XDG_SESSION_TYPE` prints `x11`
- [ ] `cat /proc/mdstat` shows `[UU]`; `cat /proc/cmdline` contains `rd.auto=1`
- [ ] `findmnt /data` shows the HDD if one is fitted (otherwise skip)
- [ ] `glxinfo -B` shows the WX7100, direct rendering Yes
- [ ] `xrandr` shows 1920x1080 at 120 Hz on the PROPixx output
- [ ] `matlab2019a` starts and exits with no crash dump
- [ ] `PsychtoolboxVersion` reports 3.0.19.x
- [ ] VBLSyncTest intervals at 8.33 ms, no PTB-WARNING about sync, page-flipping or compositor
- [ ] `Datapixx('GetFirmwareRev')` returns a number
- [ ] vputil `rr` line 180 reads 1920x1080 at \~120 Hz, dual-link, on the controller and on the PROPixx
- [ ] Pull-a-disk test done once (3e)

## Step 10: PROPixx troubleshooting (from the 2019 VPixx support exchange)

In vputil, `rr` reads the registers of the selected device. What it receives is on **line 180**, `VID:[...]`.

```
rr                 # PROPixx Controller: line 180 should read 1920x1080x119.98Hz ... dual-link
devsel ppx         # switch to the projector itself
rr                 # line 180 on the PROPixx: same resolution, refresh and dual-link
tp 12              # test pattern, checks the projector independently of the PC
```

| Symptom | Where the fault is | Fix |
| --- | --- | --- |
| Controller reads 1920x1080 @ 120 Hz, PROPixx shows nothing | Controller DVI out, long DVI, booster, short DVI, PROPixx | Check every DVI screw and cable |
| PROPixx line 180 reads `960x1080 ... single-link` | Only one link gets through: cable or booster | Set the booster to the lowest setting that works (0 fixed it in 2019, it had been 6–7), reboot the PROPixx |
| No 120 Hz mode on the PC | EDID not passing the Accell VPX-ACC-1300 or the KVM | Check the adapter's USB power, try without the KVM, rerun `xrandr` |

Other 2019 vputil commands: `ppx a` (wake), `led on`, `pm r` (rear projection mode).

## Step 11: Move the SSD pair to another identical machine

1. Shut down cleanly (`sudo poweroff`). Pull **both** SSDs and label them A and B. Moving one SSD alone gives a degraded mirror on both machines.
2. In the target machine, check the BIOS matches Step 1, fit both SSDs, and boot. If the firmware does not find them, pick the SSD under the one-time boot menu (F8/F11/F12); the fallback loader from 3f handles the rest.
3. Run the portability checks. **Any FAIL means the move is not done:**

```bash
cat /proc/mdstat | grep -q '\[UU\]' && echo OK-mirror || echo FAIL-mirror-degraded
cat /proc/cmdline | grep -q rd.auto=1 && echo OK-rdauto || echo FAIL-rdauto
ip -4 addr show | grep -q 'inet .*en' && echo OK-network || echo FAIL-no-network
glxinfo -B | grep -q 'WX 7100' && echo OK-gpu || echo FAIL-gpu
findmnt /data >/dev/null && echo 'INFO: HDD present at /data' || echo 'INFO: no HDD on this machine'
ls /etc/X11/xorg.conf.d/ && grep -h BusID /etc/X11/xorg.conf.d/*.conf; lspci | grep -i vga
```

4. The `BusID` in the PTB X config must match the GPU's `lspci` address. If the card sits in another slot, rerun `XOrgConfCreator` and `XOrgConfSelector` (7d).
5. Start MATLAB. If it reports a licence or host ID error, reactivate (3f point 5).
6. Rerun the whole Step 9 checklist and save a new baseline named with this machine's asset tag. Timing on one machine does not prove timing on another.

If both machines will run at the same time from cloned pairs rather than one moved pair, also give each clone its own hostname (`sudo hostnamectl set-hostname`) and machine ID (`sudo rm /etc/machine-id && sudo systemd-machine-id-setup`), or DHCP may hand both the same address.

## Alternative stream: MATLAB R2026b + PTB 3.0.22.4

Use this if either go/no-go gate (6e or 7c) fails, or if parity with R2019a is not required. R2026b is the first MATLAB whose requirements list Ubuntu 26.04, and PTB 3.0.22.4 (2 Dec 2026) was built against R2026b and validated on 26.04.1 under KDE Plasma X11. MATLAB is site licensed, so the upgrade costs nothing. Steps 1–5, 8 and 10 are unchanged.

| Step | Change for this stream |
| --- | --- |
| 6 MATLAB | Install R2026b normally to `/usr/local/MATLAB/R2026b` (6a, then 6b without `LD_PRELOAD`). Skip 6c and 6d. Run 6e with `matlab`. Only apply 6c-style fixes if 6e fails, and record them. |
| 7 PTB | Use `PTB=3.0.22.4` in 7a. Do not use an earlier 3.0.22.x: 3.0.22.4 fixes R2026b's changed bundled libvulkan. If you prefer apt, `apt policy matlab-psychtoolbox-3` must show 3.0.22.4 or later, otherwise use the tag. The Invalid MEX-file fallback in 7c does not apply. |
| 9 Verify | `PsychtoolboxVersion` reports 3.0.22.4; use `matlab` instead of `matlab2019a`. |

Caveats:

- **Licence.** PTB from 3.0.20 on is paid. In April 2025 the PTB team said Linux would not be licensed for now, but the 3.0.22.4 notes say the NeuroDebian MATLAB packages include licence activation. Licences are node-locked, need internet activation and allow 30–120 days offline. If PTB asks for activation on first use, stop and confirm the Linux terms with the PTB team before buying.
- **Keyboard.** PTB warns that R2025a and later can spill keystrokes into the command window with `ListenChar`. Test response collection before running participants.
- **Old scripts** usually run unchanged on R2026b, but rerun Step 9 and a pilot session before collecting data.

## Sources

- Ubuntu 26.04 LTS release notes and OMG! Ubuntu summary of changes since 24.04 (Wayland-only GNOME, kernel 7.0, glibc 2.43, GCC 15, dracut)
- Launchpad bugs 2146165 and 2147295 (dracut does not assemble md RAID root; `rd.auto=1`), via the [foundations-bugs list](https://lists.snapcraft.io/archives/foundations-bugs/2026-March/546879.html)
- [linux-lowlatency in resolute](https://packages.ubuntu.com/ja/resolute/linux-lowlatency): "Complete Generic Linux kernel and headers with lowlatency boot configuration", depends on linux-image-generic and lowlatency-kernel
- Psychtoolbox system requirements, Linux notes, and release notes for 3.0.19.15, 3.0.19.16 and 3.0.22.4
- NeuroDebian matlab-psychtoolbox-3 package page (resolute ships 3.0.22.x)
- MATLAB Answers: MATLAB on Ubuntu 24.04 (R2018a library list) and crashes on Ubuntu 26.04
- [VPixx LabMaestro / Software Tools releases](https://scientist.vpixx.com/labmaestro) and [software revision log](https://docs.vpixx.com/download/software-revision-log) (1.13.0 adds Ubuntu 26.04)
- The 2020 CHBH install notes and the December 2019 VPixx support emails (line-180 diagnosis, booster setting)

This guide is adapted from the earlier combined guide; the 24.04 stream is maintained separately.
