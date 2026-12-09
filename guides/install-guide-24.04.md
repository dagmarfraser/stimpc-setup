# Stimulus PC install guide: Ubuntu 24.04 LTS, MATLAB R2019a, PTB 3.0.19.16, VPixx

Dec 4, 2026 · @Dagmar Scott Fraser · updated 8 Dec 2026 after the first build (chbh-st-mri-l01): lines marked **\[8 Dec\]** are what that build taught us.

## Read this first: the chosen stack and its risks

Chosen on 4 Dec 2026: **Ubuntu 24.04 LTS, MATLAB R2019a, PTB 3.0.19.16, current VPixx suite.** On 24.04 the operating system, RAID, desktop, PTB and VPixx parts are all on supported ground. The one unsupported part is MATLAB R2019a, which predates 24.04; every workaround for it is marked **\[WORKAROUND\]**.

| Part | Status on 24.04 | What this guide does |
| --- | --- | --- |
| Ubuntu 24.04 LTS | Standard support to April 2029. Still ships the GNOME "Ubuntu on Xorg" session and `linux-lowlatency`. | GNOME on Xorg with Wayland disabled; low-latency kernel |
| RAID1 | The Server installer builds mdadm RAID1 and boots normally (the dracut boot bug is 26.04 only). The Desktop installer cannot build RAID. | Install from the Server ISO, then add the desktop |
| **MATLAB R2019a** | Not supported on 24.04. Closest published report: R2018a on 24.04, working after moving bundled libraries aside. | Move bundled libraries aside, `LD_PRELOAD` launcher, go/no-go test in 4e |
| PTB 3.0.19.16 | Tested on Ubuntu 24.04.1 (with R2024b). R2019a is not in any 3.0.19 test note. apt and NeuroDebian now give 3.0.22.x. | Install from the GitHub tag; `Screen('Version')` check in 5c |
| VPixx suite | Lists Ubuntu 22.04 and 24.04 | Install the current .deb |

**Fallback if R2019a fails** the go/no-go test in Step 4e or the mex check in Step 5c: install MATLAB R2024b from the site licence instead. PTB 3.0.19.16 was extensively tested with R2024b on 24.04, so nothing else in this guide changes.

**Containers are not a good fix here.** PTB needs direct access to the GPU, the X server and page-flip timing; a Docker or Apptainer layer gets in the way of exactly what a stimulus PC exists to do. The one reasonable use is a last resort: run MATLAB R2019a inside a Distrobox 20.04 container sharing the host X server, if the library workarounds in Step 4 fail. Validate timing with the tests in Step 7 if you go that way.

**Hardware carried over from 2019 (confirmed by your VPixx emails):** AMD Radeon Pro WX7100 (Polaris, PTB's best-tested AMD family) → Accell VPX-ACC-1300 active DP-to-dual-link-DVI → StarTech SV431DVIUA DVI KVM → PROPixx Controller (Lite) → long DVI → booster → short DVI → PROPixx. Console monitor AOC G2460PF. Target 1920×1080 @ 120 Hz dual-link.

**Post-install script.** Steps 3b to 7 are also scripted in the `stimpc-setup` bundle in the project files (`setup.sh`, staged, resumable, logs to `/var/log/stimpc-setup.log`, untested on hardware). It includes the optional Claude Code install for remote troubleshooting and `claude-remove.sh`, which signs out and removes it before data collection. Steps 1 to 3a (USB, BIOS, RAID install) stay manual. Put the bundle on the install USB stick with the PTB zip and the VPixx .deb.

## Open questions before you wipe the disks

- [ ] **Answered: no dual boot.** The 2020 build dual-booted Windows 10 (now out of support). mdadm RAID1 cannot be shared with Windows, so dual boot means Windows on its own separate disk. The guide is **Linux only**.
- [ ] **Answered: two SSDs in RAID1 for the system, an optional 1 TB HDD for data (may be absent), and the SSD pair must move between identical machines. Original question, disks:** how many, what type (NVMe/SATA SSD/HDD) and what sizes? RAID1 needs two of the same size; the 2020 notes mention an Intel Optane module and a 1 TB data disk.
- [ ] **Which 3.0.19.x?** If reproducibility with past data matters, check `PsychtoolboxVersion` on the old machine and install that tag instead of 3.0.19.16.
- [ ] **Network share:** should the CHBH data share be mounted at boot again (needs `cifs-utils` and a credentials file)?
- [x] Answered: Ubuntu 24.04 LTS, MATLAB R2019a (site licence, R2024b and R2026b also available), GPU still the WX7100.

**Do not reuse the passwords written in the 2020 guide** (BIOS, Secure Boot and user accounts). They are in a shared document and are trivially guessable; choose new ones and store them in your team password manager.

## Step 1: Make the install USB with Rufus (on Windows)

Use the **Server** ISO, not the Desktop one: only the Server installer can build software RAID1. You add the desktop afterwards in Step 3.

1. Download the latest `ubuntu-24.04.x-live-server-amd64.iso` and the `SHA256SUMS` file from [releases.ubuntu.com/24.04](https://releases.ubuntu.com/24.04/). Save them somewhere short like `D:\ISO\`, not under your OneDrive/Dropbox user folders (the 2020 note "or you will be sad" still applies).
2. Check the download in PowerShell and compare the hash with the matching line in `SHA256SUMS`. If they differ, download again; do not use the ISO.

```
Get-FileHash D:\ISO\ubuntu-24.04*-live-server-amd64.iso -Algorithm SHA256
```

3. Download Rufus from [rufus.ie](https://rufus.ie/) (portable version is fine) and insert a USB stick of 8 GB or more. Everything on it will be erased.
4. In Rufus set:
   - **Device:** the USB stick (double-check the size so you do not wipe another drive).
   - **Boot selection:** the verified ISO.
   - **Partition scheme:** GPT.
   - **Target system:** UEFI (non CSM).
   - **File system:** FAT32 (default).
5. Click **Start**. When Rufus asks how to write an ISOHybrid image, choose **Write in ISO Image mode (Recommended)**. If the PC later will not boot the stick, rewrite it choosing **DD Image mode**, which copies the ISO byte for byte.
6. Accept any prompt to download extra files, wait for **READY**, then eject.

## Step 2: BIOS settings

**\[8 Dec\] If the PC still has its Windows disks** (the CHBH machines use an Intel RST Premium array): before changing anything, **photograph every BIOS page**, label which SATA port each Windows disk is on, then power off and pull those disks. Do **not** use Load Optimised Defaults on such a machine; change only the settings below, so Windows keeps its own. To go back to Windows later: set the storage mode back to **RST Premium** and refit the disks to their original ports.

1. Enter the BIOS (Del/F2) and switch to Advanced Mode. On a machine with no Windows to preserve, **Load Optimised Defaults** first; then make the changes below.
2. **Storage mode: AHCI.** Not Intel RST, "RAID" or Optane memory mode; Linux cannot see disks behind Intel RST, and the RAID here is done by Linux (mdadm), not by the motherboard. If the old Optane module was paired with a disk, unpair it in the BIOS first.
3. **SATA hot plug:** enable for all ports, as in 2020 (Advanced > PCH Storage Configuration).
4. **CSM: disabled** (pure UEFI boot).
5. **Secure Boot: leave it on, or restore it.** Unlike 2020, you do not need to delete the Platform Key: Ubuntu's signed boot loader works with Secure Boot, and the AMD driver is in the kernel. If the PK was deleted in 2020, use Key Management > **Install default Secure Boot keys**. Turn it off only if the USB will not boot, and note that you did.
6. **Boot order:** USB first for the install. Save and exit.
7. Set a new BIOS password at the very end (see the warning about old passwords above).

## Step 3: Install Ubuntu 24.04 Server on RAID1, then add the desktop

Plug in Ethernet before booting the USB so the installer can fetch updates.

### 3a. Disk layout in the installer (two SSDs mirrored, HDD left alone)

1. Boot the USB, pick language and keyboard, choose **Ubuntu Server** (not minimized).
2. At **Guided storage configuration**, choose **Custom storage layout**.
3. Select disk 1 > **Use As Boot Device**. Select disk 2 > **Add As Another Boot Device**. This puts an EFI partition on both disks, so either disk can boot alone.
4. On each disk, **Add GPT Partition** using all free space, format **Leave unformatted**.
5. **Create software RAID (md)**: name `md0`, level **1 (mirrored)**, tick the two unformatted partitions.
6. Select `md0` > **Add GPT Partition**, format **ext4**, mount **/**. Leave swap to the default swap file.
7. Keep any separate data disk out of the array for now; you can add it in 3e.
8. Create your user (new password), tick **Install OpenSSH server** if you want remote admin, leave **third-party drivers unticked** \[8 Dec\], skip snaps, let it install.

**\[8 Dec\] What correct looks like** on the summary screen, before you confirm: each SSD has a ~1 GB ESP (`/boot/efi` on one, the other unmounted) plus one large unformatted partition; `md0` (RAID1) is made of those two partitions; `md0` holds one ext4 partition mounted at `/`. There is **no** separate `/boot` and nothing is mounted directly on an SSD partition. On the first build the installer put `/` straight onto SSD1 and a 222 GB `/boot` on SSD2. Fix: delete partition 2 on each SSD (keep both ESPs), add a **Leave unformatted** partition in the freed space on each, create md0 from them, then add the ext4 `/` partition on md0. After the first boot `lsblk` should show `md0 → md0p1 → /` under both SSDs.

### 3a-bis. First boot \[8 Dec\]

- `systemd-networkd-wait-online` can stall the boot for about **2 minutes** when no network is configured; wait it out.
- cloud-init messages print over the login prompt. Press **Enter** to get a clean prompt.
- **The campus network gives no DHCP lease**, so an install done offline leaves netplan empty and the PC with no network. Set a static address. Use a file you write yourself rather than `netplan set`: on the first build `netplan set` typos created bogus `emp0s31f6` and `enp0s31` entries. Check names with `ip -br link` first:

```
sudo tee /etc/netplan/70-netplan-set.yaml >/dev/null <<'EOF'
network:
  version: 2
  ethernets:
    enp0s31f6:                 # on-board port: campus network
      dhcp4: false
      addresses: ["172.20.224.134/25"]
      routes: [{to: default, via: 172.20.224.129}]
      nameservers: {addresses: [147.188.8.39, 147.188.88.106]}
    enp3s0:                    # PCIe card: EyeLink host link, no gateway
      dhcp4: false
      addresses: ["100.1.1.2/24"]
EOF
sudo chmod 600 /etc/netplan/70-netplan-set.yaml
sudo netplan generate && sudo netplan apply && ip -br a
```

  The address and gateway above are for chbh-st-mri-l01; each PC has its own (ask IT). The EyeLink link is the same on every PC.
- **Campus blocks ping**, so `ping` failing proves nothing. Test with `sudo apt update`, or `curl -I http://archive.ubuntu.com/ubuntu/dists/noble/Release` (the archive's top-level URL itself returns 403 now).
- **Remote admin from a Mac:** `ssh-copy-id chbh-stim@<ip>` once (types the password), then SSH by key. If you install Claude Code, do its sign-in over SSH from the Mac: the sign-in URL is too long to type at the console. After the installer finishes, run `exec bash -l` so `~/.local/bin` is on `PATH`.

### 3b. Check the mirror after the first boot

On 24.04 the RAID root boots without extra steps. Confirm both disks are in the array:

```
cat /proc/mdstat           # md0 : active raid1 ... [UU]
sudo mdadm --detail /dev/md0
```

The first sync runs in the background for a while; that is normal.

### 3c. Make both disks bootable and update

```
sudo apt update && sudo apt full-upgrade -y
sudo dpkg-reconfigure grub-efi-amd64   # tick BOTH EFI partitions when asked
```

**\[8 Dec\]** Pull the install USB stick first: it has its own EFI partition and would be offered too. With the "Add As Another Boot Device" layout from 3a the installer already selects both ESPs; check with `sudo debconf-show grub-efi-amd64 | grep install_devices` (two `/dev/disk/by-id/...` entries, one per SSD). If both are there you can run the reconfigure non-interactively: `sudo DEBIAN_FRONTEND=noninteractive dpkg-reconfigure grub-efi-amd64`. The output must say "Installing grub to /boot/efi" and "Installing grub to /var/lib/grub/esp" (the second SSD).

### 3d. Add the GNOME desktop and force X11

GNOME on 24.04 defaults to Wayland, but PTB and VPixx LabMaestro need a real X11 session. 24.04 still ships the "Ubuntu on Xorg" session, so turn Wayland off in the login manager and it is always used.

```
sudo apt install -y ubuntu-desktop-minimal mesa-utils x11-xserver-utils
sudo sed -i 's/^#\?WaylandEnable=.*/WaylandEnable=false/' /etc/gdm3/custom.conf
grep WaylandEnable /etc/gdm3/custom.conf    # must print WaylandEnable=false
sudo systemctl enable --now NetworkManager
sudo reboot
```

Log in; the session menu should now offer only Xorg sessions. Then check:

```
echo $XDG_SESSION_TYPE     # must print x11; if it prints wayland, stop and fix the session
```

In Settings turn off screen blanking, screen lock and automatic suspend. GNOME's Xorg session lets fullscreen PTB windows bypass the compositor; Step 7 checks that page-flipping works.

### 3e. Optional: the 1 TB HDD as a data disk

Skip this on a machine without the HDD; nothing else in the guide depends on it. The HDD is not mirrored and stays with its machine when the SSDs move, so treat it as a working area and copy data to the network share after each session. Identify it by size first so you do not format an SSD:

```
lsblk -o NAME,SIZE,ROTA,MODEL      # ROTA=1 and ~931G is the HDD; note its name, e.g. sdc
sudo wipefs -a /dev/sdX            # replace sdX with the HDD only
sudo parted -s /dev/sdX mklabel gpt mkpart data ext4 0% 100%
sudo mkfs.ext4 -L stimdata /dev/sdX1
sudo mkdir /data && echo 'LABEL=stimdata /data ext4 defaults,nofail,x-systemd.device-timeout=10s 0 2' | sudo tee -a /etc/fstab
sudo mount -a && df -h /data
sudo chown $USER: /data
```

The fstab line uses the filesystem label, so the SSDs boot fine in a machine without this HDD (`nofail`), and an HDD prepared the same way on another machine mounts automatically. The catch: if the HDD is missing, `/data` is just an empty folder on the SSD and experiments would silently write there. Make your experiment code fail loudly instead:

```matlab
[st,~] = system('mountpoint -q /data');
assert(st==0, 'STIM:noData', '/data is not mounted: HDD missing or failed. Not saving to the SSD.');
```

RAID1 on the SSDs has no measurable cost to frame timing, and Ubuntu's weekly `fstrim` timer trims both SSDs through the mirror. Still preload stimuli into memory before a trial loop and write logs at block ends.

### 3f. Low-latency kernel

PTB recommends the low-latency kernel for timing, and 24.04 still provides it:

```
sudo apt install -y linux-lowlatency
sudo reboot
uname -r        # must end in -lowlatency
```

If `uname -r` still ends in `-generic`, GRUB picked the generic kernel of the same version. Choose the lowlatency entry under **Advanced options for Ubuntu** at boot, then make it the default with `GRUB_DEFAULT=saved` in `/etc/default/grub`, `sudo grub-set-default "<exact menu entry>"` and `sudo update-grub`.

### 3g. GPU: AMD WX7100

The open-source `amdgpu` driver in the kernel and Mesa supports this card; install nothing extra. Never install AMD's `amdgpu-pro` driver (PTB advises against it).

```
glxinfo -B | grep -E 'renderer|direct rendering'
# expect: direct rendering: Yes  and  AMD Radeon Pro WX 7100 (polaris10 ...)
```

If the card is now NVIDIA: `sudo ubuntu-drivers install --recommended`, reboot, and expect weaker PTB timing guarantees.

### 3h. Keep the system stable during studies

Unattended upgrades can change the kernel or Mesa mid-study. Once everything in Step 7 passes, record versions and hold them:

```
uname -r; glxinfo -B | grep 'OpenGL version'
sudo apt-mark hold linux-lowlatency linux-image-lowlatency linux-headers-lowlatency
```

Unhold, update and rerun Step 7 between studies.

### 3i. Make the SSD pair portable between identical machines

The goal is that both SSDs, moved together into an identical PC, boot with no edits. Four things tie an install to one machine by default; fix each once, right after Step 3h.

**1. RAID array name (homehost).** mdadm stamps the array with this PC's hostname; on another host it can come up as a "foreign" `md127`. Tell mdadm to accept any host, and keep the array identified by UUID only:

```
echo 'HOMEHOST <ignore>' | sudo tee -a /etc/mdadm/mdadm.conf
grep ARRAY /etc/mdadm/mdadm.conf        # must name md0 by UUID=..., no hostname-only match
sudo update-initramfs -u
```

**2. Boot entries.** The UEFI boot entry lives in the motherboard, not on the disk, so a new machine has none. Install GRUB to the removable fallback path (`EFI/BOOT/BOOTX64.EFI`) on both SSDs, which every UEFI board boots without an entry:

```
echo 'grub-efi-amd64 grub2/force_efi_extra_removable boolean true' | sudo debconf-set-selections
sudo dpkg-reconfigure grub-efi-amd64     # tick BOTH EFI partitions again
for p in $(lsblk -rno PATH,PARTTYPE | awk '$2=="c12a7328-f81f-11d2-ba4b-00a0c93ec93b"{print $1}'); do
  sudo mount $p /mnt && ls /mnt/EFI/BOOT/ && sudo umount /mnt; done   # each must list BOOTX64.EFI
```

**3. Network.** The Server installer writes a netplan file naming this PC's network interface, and cloud-init may rewrite it. Hand all networking to NetworkManager instead, which configures whatever Ethernet port it finds:

```
ls /etc/netplan/ && cat /etc/netplan/*.yaml        # look before removing
echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
sudo mkdir -p /root/netplan-installer && sudo mv /etc/netplan/50-cloud-init.yaml /root/netplan-installer/
printf 'network:\n  version: 2\n  renderer: NetworkManager\n' | sudo tee /etc/netplan/01-network-manager-all.yaml
sudo chmod 600 /etc/netplan/01-network-manager-all.yaml && sudo netplan apply
```

**\[8 Dec\]** On campus the static file from 3a-bis stays in place and NetworkManager applies it, so the addresses survive this step. But a static IP belongs to one machine: after moving the pair, edit the address in `/etc/netplan/70-netplan-set.yaml` for the new PC (the interface names are the same on identical hardware). `netplan apply` restarts NetworkManager, which is briefly "activating"; wait a few seconds before checking `systemctl is-active NetworkManager`. Once NetworkManager owns the links, `systemd-networkd-wait-online` has nothing to wait for and stalls every boot for 2 minutes ("Job systemd-networkd-wait-online.service/start running"); mask it: `sudo systemctl mask systemd-networkd-wait-online.service`.

**4. Mounts.** The installer already writes `/etc/fstab` by UUID, and `/data` uses a label. Check there are no `/dev/sdX` names:

```
grep -v '^#' /etc/fstab        # only UUID= or LABEL= entries
```

Things that stay machine-specific, which is fine on truly identical PCs: the X11 config from XOrgConfCreator refers to the GPU's PCI slot (keep the WX7100 in the same slot on every machine), and BIOS settings (repeat Step 2 on each PC). If your MATLAB activation is tied to a host ID rather than a site licence server, it will need re-activating on the new machine.

### 3j. Moving the pair to another machine

1. Shut down. Move **both** SSDs together; keep them labelled as a pair.
2. On the target PC, check Step 2 BIOS settings match (AHCI, UEFI, Secure Boot keys).
3. Boot and check:

```
cat /proc/mdstat                 # md0 active raid1 [UU], not md127, not degraded
findmnt / /data                  # / on md0; /data present only if that PC has the HDD
ip -br a                         # Ethernet up with an address
glxinfo -B | grep renderer       # WX7100 on amdgpu
```

4. Rerun the Step 7 timing tests: the GPU, cables and projector are different physical units.

**Never split the pair** (one SSD booted in each machine). Both halves would diverge and mdadm cannot merge them; one side's changes will be lost when they are rejoined. If one SSD fails, replace it and resync as in Step 7c.

## Step 4: Install MATLAB R2019a \[WORKAROUND throughout\]

MATLAB R2019a predates Ubuntu 24.04 and is not supported on it. The closest published report is R2018a on 24.04, which ran after the library moves in 4c. Treat 4e as the go/no-go test for the whole build: if MATLAB will not start and exit cleanly, switch to R2024b from the site licence (install it normally, skip 4c and 4d) rather than stacking more workarounds.

### 4a. Libraries MATLAB expects

```
sudo apt install -y libasound2t64 libgtk-3-0t64 libgtk2.0-0t64 libnss3 libxt6t64 \
  libxss1 libxtst6 libxft2 libxmu6 libxpm4 libxrandr2 libgbm1 libcrypt1 \
  libpam0g libsndfile1 locales-all unzip
```

If apt says a package name does not exist, look it up with `apt search` (24.04 renamed many libraries with a `t64` suffix) rather than skipping it.

### 4b. Run the installer

**\[8 Dec\] Preferred: MATLAB Package Manager (mpm), no GUI.** mpm still installs R2019a (it supports products from R2017b), works over SSH, and needs no MathWorks login to download. This is how chbh-st-mri-l01 was installed:

```
wget https://www.mathworks.com/mpm/glnxa64/mpm -O ~/mpm && chmod +x ~/mpm
sudo ~/mpm install --release=R2019a --destination=/usr/local/MATLAB/R2019a --products MATLAB \
  Curve_Fitting_Toolbox DSP_System_Toolbox Database_Toolbox Image_Processing_Toolbox \
  Optimization_Toolbox Parallel_Computing_Toolbox Signal_Processing_Toolbox \
  Statistics_and_Machine_Learning_Toolbox System_Identification_Toolbox Wavelet_Toolbox \
  Bioinformatics_Toolbox Audio_Toolbox Communications_Toolbox Computer_Vision_Toolbox \
  Deep_Learning_Toolbox Predictive_Maintenance_Toolbox Sensor_Fusion_and_Tracking_Toolbox
```

mpm uses **current** product names: `Computer_Vision_Toolbox`, not R2019a's "Computer Vision System Toolbox". **Data_Acquisition_Toolbox is refused** ("not supported on the specified platforms") for R2019a on Linux. mpm installs without a licence; activate on first start at the desktop (4d). mpm does not make the `/usr/local/bin` symlinks; the `matlab2019a` launcher in 4d is what you use. Then continue with 4c.

**Alternative: the GUI installer.** Copy the R2019a installer (ISO or zip) into `~/matlab_install` and unpack it, then:

```
cd ~/matlab_install
xhost +SI:localuser:root
sudo -H env LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libstdc++.so.6 ./install
xhost -SI:localuser:root
```

The `LD_PRELOAD` makes the installer use the system C++ library instead of its own old copy, which otherwise fails with `GLIBCXX_3.4.xx not found`. In the installer:

- Install folder: `/usr/local/MATLAB/R2019a`.
- Tick **create symbolic links** to `/usr/local/bin`.
- Toolboxes as in 2020: Curve Fitting, Image Processing, Instrument Control, Optimization, Signal Processing.
- If mouse clicks do nothing on the login pane, use Tab and Enter.

### 4c. Move MATLAB's bundled old libraries aside

These bundled copies clash with 24.04's libraries and with PTB's mex files. Moving (not deleting) keeps the change reversible. List first, so you can see what is actually there:

```
M=/usr/local/MATLAB/R2019a
ls $M/sys/os/glnxa64/libstdc++* $M/bin/glnxa64/libfreetype* \
   $M/cefclient/sys/os/glnxa64/lib{gio,gmodule,glib}-2* 2>&1

for d in sys/os/glnxa64 bin/glnxa64 cefclient/sys/os/glnxa64; do sudo mkdir -p $M/$d/exclude; done
sudo mv $M/sys/os/glnxa64/libstdc++.so.6* $M/sys/os/glnxa64/exclude/
sudo mv $M/bin/glnxa64/libfreetype.so.6*  $M/bin/glnxa64/exclude/
sudo mv $M/cefclient/sys/os/glnxa64/lib{gio,gmodule,glib}-2* $M/cefclient/sys/os/glnxa64/exclude/
```

Any `No such file` line means R2019a lays out that file differently; note it and carry on with the rest. **\[8 Dec\]** On the mpm-installed R2019a all five patterns were present and moved. Also move `$M/sys/os/glnxa64/libgcc_s.so.1` aside: otherwise GStreamer's libav plugin fails inside MATLAB (`libgcc_s.so.1: version 'GCC_12.0.0' not found (required by libhwy.so.1)`), and H.264 movies such as SimpleMovieDemo's do not play. This list comes from an R2018a-on-24.04 report on MATLAB Answers, the closest published match to R2019a.

Do **not** install the `matlab-support` package that the 2020 guide used; current MathWorks staff advise against it.

### 4d. A launcher

```
sudo tee /usr/local/bin/matlab2019a >/dev/null <<'EOF'
#!/bin/bash
# R2019a on Ubuntu 24.04: force the system C++ runtime [WORKAROUND]
export LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libstdc++.so.6
exec /usr/local/MATLAB/R2019a/bin/matlab "$@"
EOF
sudo chmod +x /usr/local/bin/matlab2019a
```

Activate the licence on first start (individual activation, or point it at the campus licence server).

### 4e. Go/no-go test

```
matlab2019a -nodesktop -nosplash -r "version, opengl info, exit"
matlab2019a      # desktop: run  plot(1:10), close all, exit
```

Pass = version prints, `opengl info` shows the AMD renderer (or software, which is acceptable for MATLAB's own figures), and both runs exit with no crash dump.

If it fails:

- **`GLIBCXX ... not found` or a crash on start:** check 4c really moved `libstdc++.so.6*` and that you started MATLAB with `matlab2019a`, not `matlab`.
- **Java/OpenGL errors on figures** (the 2020 "GLException"): start with `matlab2019a -softwareopengl`. PTB does its own OpenGL, so this does not affect stimulus rendering.
- **Anything else:** copy the crash log from `~/matlab_crash_dump.*` before retrying, then decide whether to switch to R2024b. Do not paper over it.

## Step 5: Install Psychtoolbox 3.0.19.16

Install PTB from its GitHub release tag, not from apt. On 24.04, NeuroDebian ships PTB 3.0.22.x, which is a different version under the newer licence model, and `apt install matlab-psychtoolbox-3` would silently give you that. 3.0.19.16 ("Last free dessert", 20 Nov 2024) is the final free 3.0.19 release and was tested on Ubuntu 24.04.1. Swap in another 3.0.19.x tag if you need to match older data.

### 5a. Download and unpack

```
PTB=3.0.19.16
sudo mkdir -p /opt/ptb && cd /opt/ptb
sudo wget https://github.com/Psychtoolbox-3/Psychtoolbox-3/archive/refs/tags/$PTB.zip
sudo unzip -q $PTB.zip && sudo chown -R $USER: /opt/ptb
ls /opt/ptb/Psychtoolbox-3-$PTB/Psychtoolbox/PsychBasic/Screen.mexa64   # must exist
```

### 5b. Make sure every mex library is present

Rather than trusting a package list written for an older Ubuntu, ask the mex files what they are missing:

```
cd /opt/ptb/Psychtoolbox-3-$PTB/Psychtoolbox
for f in $(find . -name '*.mexa64'); do ldd $f | grep 'not found' | sed "s|^|$f: |"; done
```

For each missing library, find the package with `apt-file search <libname>` (`sudo apt install apt-file && sudo apt-file update` first) and install it. Typical ones are GStreamer 1.0 (base, good, libav plugins), libdc1394, libusb-1.0, freeglut, OpenAL and libXxf86vm. Run the loop again until it prints nothing. A `GLIBCXX ... not found` line here means Step 4c did not take effect.

**\[8 Dec\] What 3.0.19.16 actually needed on 24.04** (run `ldd` with MATLAB's library folders on `LD_LIBRARY_PATH`, as `setup.sh` does, so MATLAB's own libs don't show up):

| Missing | mex file | Fix |
| --- | --- | --- |
| `libapriltag.so.3`, `libapriltag-utils.so.3` | PsychCV | `libapriltag3t64` |
| `libfreenect.so.0.5` | PsychKinectCore | `libfreenect0.5t64` |
| `libopenhmd.so.0` | PsychOpenHMDVRCore | `libopenhmd0` |
| `libopenxr_loader.so.1` | PsychOpenXRCore | `libopenxr-loader1` |
| `libglut.so.3` | moglcore | `libglut3.12`, which ships only `libglut.so.3.12`: add the old name with `sudo ln -s libglut.so.3.12 /usr/lib/x86_64-linux-gnu/libglut.so.3` |
| `libeyelink_core-2.0.so.0` | Eyelink | Not in Ubuntu: SR Research's **EyeLink Developers Kit** |
| `libcudart.so.5.0` | memcpyCudaOpenGL | NVIDIA CUDA only; ignore on the AMD WX7100 |

**GStreamer** (movie playback in `Screen`): install it explicitly, `sudo apt install gstreamer1.0-tools gstreamer1.0-plugins-{base,good,bad,ugly} gstreamer1.0-libav`. On Linux PTB uses Ubuntu's GStreamer (1.24.2 on 24.04); the `gstreamer-1.0-msvc-x86_64-1.18.6.msi` used with 3.0.19 is the **Windows** runtime and has no Linux counterpart. GStreamer keeps the 1.x ABI stable, and `ldd -v` on `Screen.mexa64` shows all seven `libgst*-1.0.so.0` resolved with no missing versions. Confirm with `PlayMoviesDemo` after 5c.

### 5c. Set up inside MATLAB

```
matlab2019a -nodesktop -nosplash
```

```matlab
cd /opt/ptb/Psychtoolbox-3-3.0.19.16/Psychtoolbox
SetupPsychtoolbox          % adds PTB to the path and saves it
PsychtoolboxVersion        % must report 3.0.19 - Flavor ... Corresponding Git Commit ...
Screen('Version')          % first mex load: the real R2019a compatibility test
PsychLinuxConfiguration    % udev rules (incl. VPixx USB), realtime limits, psychtoolbox group
```

If `PsychLinuxConfiguration` offers to install `linux-lowlatency`, you already have it from Step 3f, so either answer is fine. Accept the rest, then log out and **reboot**.

**If `Screen('Version')` fails with `Invalid MEX-file` or `undefined symbol`:** PTB 3.0.19's mex files were built against MATLAB R2022b and later, and none of its notes mention R2019a. Do not try to rebuild PTB. Switch to MATLAB R2024b (the release PTB 3.0.19.16 was tested with), or, if R2019a is essential, try an older PTB 3.0.18.x tag. Record which you choose.

### 5d. Display configuration

With the console monitor and the PROPixx path connected, generate an X11 config so each display is its own X screen and PTB owns the stimulus one:

```matlab
XOrgConfCreator      % answer the questions; separate X screens for console and PROPixx
XOrgConfSelector     % install the config, then log out and back in
```

Then set the PROPixx output to 1920×1080 at 120 Hz:

```
xrandr --listmonitors
xrandr --output <DisplayPort-n> --mode 1920x1080 --rate 120
```

If 120 Hz is not offered, the EDID is not getting through the Accell adapter and KVM; see the troubleshooting in Step 7.

## Step 6: Install the VPixx software

You need two separate things, and only the second is installed here:

- **MATLAB control of the PROPixx/DATAPixx** (`Datapixx(...)`, `PsychDataPixx`) is built into PTB and talks to the device over USB through libusb. No kernel driver is involved, so the 7.0 kernel is not a concern. The udev rule from `PsychLinuxConfiguration` gives your user access.
- **VPixx Software Tools** (vputil, LabMaestro, PyPixx) for device setup, diagnostics and firmware.

### 6a. Current VPixx suite (try first)

VPixx lists Ubuntu 22.04 and 24.04 as supported, and LabMaestro runs on Xorg, which Step 3d set up. Every Linux release is a public .deb with no login, listed on the [LabMaestro download page](https://scientist.vpixx.com/labmaestro) (checked 4 Dec 2026):

| Version | Released | Use |
| --- | --- | --- |
| 1.13.x | Sep–Dec 2026 | Newest; skip (moves toward Wayland/26.04) |
| **1.10.3** | 2025 (see portal) | **Recommended:** oldest series that lists Ubuntu 24.04 ("we now support Ubuntu 22.04 and 24.04 on X-Server", 1.10.0 notes); last patch of that series |
| 1.6.0 to 1.9.x | Oct 2023 to 2025 | Target Ubuntu 18.04/20.04; not for 24.04 |
| 3.x (2019 era, up to 3.12) | before Oct 2023 | Not on the portal; would need VPixx support, and was never built for 24.04 |

**Firmware.** Your devices reported **PROPixx Rev=41** and **PROPixx Controller Lite Rev=49** in the December 2019 vputil `rr` output (line 000). The [revision log](https://docs.vpixx.com/download/software-revision-log) states no minimum PROPixx or Controller firmware for any version; the only firmware minimums it gives are for VIEWPixx3, DATAPixx3 and TRACKPixx features, and firmware updates are user-initiated in LabMaestro. So a newer suite is not known to need newer firmware, but nothing confirms it either. Do not accept any firmware update the software offers, and confirm with VPixx before relying on it (request below).

The files follow one pattern, e.g. `https://dqpig6o87oure.cloudfront.net/software/vpixx-setup-1-10-3.deb`. I could not open the package from here, so whether it still contains vputil and the `libi1d3`/`libi1Pro` libraries is unconfirmed; 6b covers that.

```
cd ~/Downloads
wget https://dqpig6o87oure.cloudfront.net/software/vpixx-setup-1-10-3.deb
dpkg-deb -c vpixx-setup-1-10-3.deb | grep -i -E 'vputil|libi1|pypixx'   # what is inside, before installing
sudo apt install -y ./vpixx-setup-1-10-3.deb
ls "/usr/local/share/VPixx Software Tools/Software Tools"
```

Right after installing, and before opening LabMaestro, check the firmware has not changed since 2019: run `vputil`, then `rr` (Controller) and `devsel ppx` + `rr` (PROPixx), and read `Rev=` on line 000. Record both numbers.

If the `dpkg-deb -c` line shows no vputil, ask VPixx support for it before relying on the 6b fallback. Suggested request to support@vpixx.com:

> We are rebuilding a PROPixx stimulus PC on Ubuntu 24.04 LTS (X11 session) with MATLAB R2019a and Psychtoolbox 3.0.19.16. Our devices are a PROPixx (firmware Rev 41) and a PROPixx Controller Lite (firmware Rev 49), and we do not want to update firmware. Please confirm: (1) the newest VPixx Software Tools / LabMaestro version that fully supports these firmware revisions on Ubuntu 24.04 (we plan 1.10.3); (2) whether the Linux .deb includes the vputil command-line tool and libi1d3.so.0 / libi1Pro.so.0, or where to get them; (3) whether vputil still needs libusb-0.1 on Ubuntu 24.04; (4) whether PTB 3.0.19's built-in Datapixx mex is still the right MATLAB interface for this firmware.

"Appropriate vintage" matters less than it sounds: the VPixx tools read the device's own firmware revision, and VPixx generally keeps older devices supported in current tools (confirm for your PROPixx with VPixx support). Check the [revision log](https://docs.vpixx.com/download/software-revision-log) before updating device firmware, and do not update firmware just because the tool offers it.

### 6b. If vputil will not start: the 2019 fixes

In 2019 vputil on Linux needed the legacy libusb-0.1 API, GSL, and two vendor libraries copied by hand. Find what is missing first:

```
V="/usr/local/share/VPixx Software Tools/Software Tools"
find "$V" -type f -name 'vputil*' -exec ldd {} \; | grep 'not found'
```

Then, for what it reports:

```
sudo apt install -y libusb-0.1-4 libgsl-dev
# vendor libs shipped in the VPixx bundle, copied into the library path:
sudo cp "$(find "$V" -name 'libi1d3.so.0' | head -1)"  /usr/local/lib/
sudo cp "$(find "$V" -name 'libi1Pro.so.0' | head -1)" /usr/local/lib/
sudo ldconfig
```

In 2019 these went to `/usr/lib`; `/usr/local/lib` is the cleaner place and works the same after `ldconfig`. If `libusb-0.1-4` is not in 24.04, `libusb-compat-0.1` provides the same library; ask VPixx support for a current build rather than copying in a .so from an old release.

### 6c. Check the device is seen

```
lsusb                                # a VPixx device should be listed
vputil                               # then at the prompt: rr
```

## Step 7: Verify timing, the PROPixx link and the RAID

### 7a. PTB timing checks (with the PROPixx connected)

```matlab
PsychtoolboxVersion
Screen('Preference','Verbosity',4);
PerceptualVBLSyncTest     % no tearing; flicker should be smooth
VBLSyncTest               % flip intervals should cluster at 8.33 ms for 120 Hz
Datapixx('Open'); Datapixx('RegWrRd'); disp(Datapixx('GetFirmwareRev')); Datapixx('Close');
```

Read the PTB startup output and note any line starting `PTB-WARNING` or `PTB-ERROR`, especially about sync, page-flipping or the compositor. On the GNOME Xorg session with the XOrgConfCreator setup there should be none. Do not add `Screen('Preference','SkipSyncTests',1)` to get past a failure: that hides exactly what this machine is for. Save the output of these tests with the install date as the baseline for later checks.

### 7b. PROPixx troubleshooting (from the 2019 VPixx support exchange)

In vputil, `rr` reads the registers of the currently selected device. The video the device receives is on **line 180**, `VID:[...]`.

```
rr                 # PROPixx Controller: line 180 should read 1920x1080x119.98Hz ... dual-link
devsel ppx         # switch to the projector itself
rr                 # line 180 on the PROPixx: same resolution, refresh and dual-link
tp 12              # test pattern, to check the projector independently of the PC
```

- **Controller shows 1920×1080 @ 120 Hz but the PROPixx shows nothing:** the fault is in the last five elements: controller DVI out, long DVI, booster, short DVI, PROPixx. Check every DVI screw.
- **PROPixx line 180 reads `960x1080 ... single-link`:** only one link is getting through, which is a cable or booster problem. In 2019 this was fixed by setting the **booster to 0** (it had been on 6–7) and rebooting the PROPixx; try the lowest setting that works rather than the maximum.
- **No 120 Hz mode on the PC side:** the EDID is not passing through the Accell VPX-ACC-1300 adapter or the KVM. Check the adapter has USB power, try without the KVM, and check `xrandr` again.
- Useful vputil commands from 2019: `ppx a` (wake), `led on`, `pm r` (rear projection mode).

### 7c. RAID health monitoring

mdadm only helps if someone hears when a disk fails. Set an alert address and test it:

```
sudo sed -i 's/^#\?MAILADDR.*/MAILADDR you@example.org/' /etc/mdadm/mdadm.conf
sudo apt install -y smartmontools
sudo mdadm --monitor --scan --test --oneshot    # sends a test alert
cat /proc/mdstat                                 # [UU] = healthy, [U_] = degraded
```

Mail needs a working mail relay (ask IT for the campus SMTP host); without it, add `cat /proc/mdstat` to your pre-session checklist. **\[8 Dec\]** A Server install has no `sendmail` at all, so the test alert goes nowhere until a mail transport (e.g. `msmtp-mta` pointed at the campus relay) is installed. Ubuntu runs a monthly array check automatically. Do a pull-a-disk test once before real data goes on the machine: power off, unplug one disk, confirm it boots degraded, plug it back and `sudo mdadm --manage /dev/md0 --add /dev/sdX2` to resync.

## Desiderata before handover \[8 Dec\]

Not done yet; decide at the end of the build.

- **End users log in as the admin account `chbh-stim`** (decided 9 Dec, not a to-do): no separate non-admin account. Timeshift and the Clonezilla image below are the safety net instead.
- [x] **Timeshift** (done 9 Dec: rsync mode on md0p1, **no schedule** by decision: all `schedule_*` false in /etc/timeshift/timeshift.json and /etc/cron.d/timeshift-hourly removed, so nothing runs at boot before an experiment; note `timeshift --create` re-adds that cron file, harmless while all schedules are false; golden snapshot `2026-12-09_09-53-55`, 22 GB in 611 s; restore steps in `user-guide-24.04.md`) (rsync mode, like macOS Time Machine but for the system only: home folders and data excluded by default). One manual "golden" snapshot once Step 7 passes, plus a few weekly ones. Restores a broken install in minutes; lives on the mirror, so it covers mistakes, not loss of both disks.
- [ ] **Full image of both SSDs** (Clonezilla, offline) to an external drive or the CHBH share, after the build: the restore-to-new-disks copy.
- [x] **Page-flipping** (resolved 9 Dec): a known Ubuntu 24.04 GNOME bug ([PTB forum 5459](https://psychtoolbox.discourse.group/t/no-pageflipping-on-ubuntu-24-04-lts-with-ubuntu-gnome-desktop-gui/5459), [5588](https://psychtoolbox.discourse.group/t/ptb-warning-flip-for-window-10-didnt-use-pageflipping-for-flip-visual-presentation-timing-and-timestamps-are-likely-unreliable/5588)). Fix: click the top-right panel once per login **and** have the console output off. With both, page-flipping is used on every flip, sync passes, 0/1200 missed. Click with the 60 Hz console still mirrored makes PTB fail its sync test (flips wait on both CRTCs). Without the click, nothing helps (mirrored, console off, TearFree off all tested 8 Dec). Logs `~/stimpc-tests/logs/flipcheck_v001_20261209-*` on chbh-st-mri-l01. Open: whether to do the click automatically at login (`xdotool`, installed) or by hand; see `user-guide-24.04.md`.
- [x] **RIFT 1440 Hz** (9 Dec): sequencer set in vputil (`seq`, `5`), `PsychProPixx` rate 12 flipmethod 2, device server left on: 1200/1200 composites, sd 0.0015 ms (`tests/rift1440check_v001.m`). Optical check still to do.
- **Projector mode and console from MATLAB (9 Dec):** `tests/stimpc_projector.m` sets the PROPixx sequencer via `tools/propixx-mode` (vputil, device server stays on) and switches the console output off, and `stimpc_projector('done')` puts both back. Test scripts v003 use it, with try/catch so a crash or Escape still restores the projector and console. (A separate "experiment" MATLAB icon was tried the same morning and dropped in favour of this.)
- [ ] **Mail transport for RAID alerts**: campus SMTP relay from IT, then e.g. `msmtp-mta` (7c).
- [ ] **EyeLink Developers Kit** from SR Research, if the Eyelink mex is needed (5b).
- [ ] **setup.sh `display` and `verify` stages**: not yet run end to end (display was set by hand on 8 Dec: mirrored, PROPixx DisplayPort-3 primary at 120 Hz, console DisplayPort-0 at 60 Hz, set at login by `~/.config/autostart/stimpc-propixx.desktop`). The `hdd` stage stays unrun (leave the 1 TB disk alone).
- **VPixx device server (decided 8 Dec, not a to-do):** VPixx 1.10.3 installs `vpixx-device-server`, which holds the PROPixx USB link. vputil is the primary path, so it stays **on** and is **not** to be automated. PTB's `Datapixx('Open')` fails while it runs ("Could not set configuration [-16]"); a script that needs Datapixx must `sudo systemctl stop vpixx-device-server` first.
- [ ] **Remove build-time access**: `./claude-remove.sh`, and any temporary `/etc/sudoers.d/` file added for remote work.

## Done by hand on chbh-st-mri-l01, 8-9 Dec (not in setup.sh)

`setup.sh` stages up to `vpixx` ran; the working display setup and the hand-off pieces were done by hand. To repeat them on another build:

1. **Displays (instead of the `display` stage, which still assumes separate X screens):** one X screen, PROPixx primary, console mirroring at 60 Hz, re-applied at login by `~/.config/autostart/stimpc-propixx.desktop`:
   `Exec=sh -c "sleep 3; xrandr --output DisplayPort-3 --primary --mode 1920x1080 --rate 120 --pos 0x0; xrandr --output DisplayPort-0 --mode 1920x1080 --rate 60 --same-as DisplayPort-3 || true"`
   No `/etc/X11/xorg.conf.d` config. PTB needs the console off while it runs; `stimpc_projector` does that (item 3).
2. **Projector tools:** `sudo install -m 755 tools/propixx-mode tools/propixx-120hz /usr/local/bin/`
3. **Test scripts:** `mkdir -p ~/stimpc-tests/logs && cp tests/stimpc_projector.m tests/*_v003.m ~/stimpc-tests/`
4. **Desktop and dock:** `~/.local/share/applications/matlab2019a.desktop` (`Exec=/usr/local/bin/matlab2019a -desktop`, `Icon=$MATLAB_ROOT/toolbox/shared/dastudio/resources/MatlabIcon.png`) copied to `~/Desktop`, plus `/usr/share/applications/vputil.desktop`; each marked `gio set <file> metadata::trusted true`; both added to `gsettings org.gnome.shell favorite-apps`. Calibration wallpaper set with `gsettings set org.gnome.desktop.background picture-uri` (image not in the repo).
5. **Timeshift (manual only):** `sudo apt install timeshift`; in `/etc/timeshift/timeshift.json` set `backup_device_uuid` to the UUID of `/dev/md0p1` and every `schedule_*` to `"false"`; `sudo rm /etc/cron.d/timeshift-hourly` (also after each `timeshift --create`, which re-adds it). Golden snapshot: `sudo timeshift --create --comments "golden <date>"` (611 s for 22 GB).
6. **Extras installed while testing:** `xdotool` (panel-click workaround test), `v4l-utils` and `ffmpeg` (frame-grabber capture test; the DFG/USB2pro input had no signal).
7. **Per login, by hand:** click the top-right panel once (page-flip bug; see Desiderata).

## What changed since the 2020 guide

| Area | 2020 (18.04, NeuroDebian) | 2026 rebuild (24.04) |
| --- | --- | --- |
| Install media | Desktop ISO, dual boot with Windows 10 | Server ISO via Rufus, Linux only, RAID1 |
| Secure Boot | Disabled by deleting the PK | Left on; restore default keys if PK was deleted |
| Storage | Single disks, Intel/Optane SATA settings | AHCI, mdadm RAID1 |
| Desktop | GNOME on Xorg | GNOME on Xorg, Wayland disabled in GDM |
| MATLAB | `matlab-support` package, JOGL fix script | Bundled libs moved aside, `LD_PRELOAD` launcher, R2024b as fallback |
| PTB | `apt install matlab-psychtoolbox-3` from NeuroDebian | GitHub tag 3.0.19.16 (apt now gives 3.0.22.x) |
| NeuroDebian repo | Added with `apt-key` | Not needed |
| Low-latency | `linux-lowlatency` kernel | Same, check it is the booted kernel |
| VPixx | vputil + libusb-0.1, libgsl, hand-copied libs | VPixx .deb first, 2019 fixes as fallback |

## Sources

- [Ubuntu 26.04 LTS release notes for LTS users](https://documentation.ubuntu.com/release-notes/26.04/summary-for-lts-users/) and [OMG! Ubuntu: changes since 24.04](https://www.omgubuntu.co.uk/2026/04/ubuntu-26-04-lts-changes-since-24-04) (Wayland-only GNOME, Xorg for other desktops, kernel 7.0, glibc 2.43, GCC 15, linux-lowlatency retired, dracut)
- Launchpad bugs [2147295](https://lists.snapcraft.io/archives/foundations-bugs/2026-April/547487.html) and [2146165](https://lists.snapcraft.io/archives/foundations-bugs/2026-March/546879.html) (RAID root fails to boot under dracut)
- [Ubuntu Discourse: custom disk layouts on Desktop 26.04](https://discourse.ubuntu.com/t/how-are-people-doing-clean-install-on-custom-disk-layout-with-ubuntu-desktop-26-04/89264) (install Server, then add the desktop)
- [PTB system requirements](https://psychtoolbox.org/requirements.html), [PTB on Linux](https://psychtoolbox.org/linux), [3.0.19.1 release](https://github.com/Psychtoolbox-3/Psychtoolbox-3/releases/tag/3.0.19.1), [3.0.19.15 "Last free lunch"](https://psychtoolbox.discourse.group/t/psychtoolbox-3-0-19-15-release-last-free-lunch/5535), [3.0.19.16](https://psychtoolbox.org/PTB-3.0.19-Released.html)
- [NeuroDebian matlab-psychtoolbox-3](https://neuro.debian.net/pkgs/matlab-psychtoolbox-3.html) (resolute ships 3.0.22.3)
- MATLAB Answers: [installing on Ubuntu 24.04](https://it.mathworks.com/matlabcentral/answers/2150489-why-am-i-getting-an-error-installing-matlab-on-ubuntu-24-04) (incl. the R2018a library list), [MATLABWindow fails to launch](https://uk.mathworks.com/matlabcentral/answers/2146754-how-to-fix-matlabwindow-application-failed-to-launch), [crash on Ubuntu 26.04](https://www.mathworks.com/matlabcentral/discussions/general/887876-matlab-crash-on-ubuntu-26-04-free-chunks-in-smallbin-corrupted)
- [VPixx software downloads](https://docs.vpixx.com/download)
- The 2020 CHBH install notes and the December 2019 VPixx support emails (PROPixx line-180 diagnosis, booster setting)
