# Stimulus PC post-install setup (Ubuntu 24.04 / 26.04)

**UNTESTED.** Written from the two install guides (24.04 stream and 26.04 stream) on 4 Dec 2026. It has passed `bash -n` and `shellcheck`, nothing more. Run it with the guide open, read the log, and expect to fix things on the first machine.

## Getting it onto the stimulus PC
```bash
git clone https://github.com/dagmarfraser/stimpc-setup.git ~/stimpc-setup
```
The repo is public and holds no passwords or keys. To update later: `cd ~/stimpc-setup && git pull`.

The repo holds no binaries: the PTB zip and VPixx .deb are downloaded by the script and checked against `checksums.sha256` (empty at first: the first run prints each sha256 as a WARN; check it, add the line, commit). To work offline, fill an exFAT stick with `bash make-kit.sh /Volumes/STIMKIT` on a Mac or Linux machine (repo, PTB zip, VPixx .debs, a SHA256SUMS.txt; MATLAB is copied by hand into `matlab_install/`), then on the PC `cp -r /media/$USER/STIMKIT/{stimpc-setup,stimpc-setup-downloads,matlab_install} ~/`; the files are checksummed the same way. `guides/` holds Markdown exports of both install guides as of 4 Dec 2026, and `user-guide-24.04.md` for people running experiments. `tools/propixx-mode 120|480|1440` sets the PROPixx sequencer through vputil and checks it (`propixx-120hz` = `propixx-mode 120`; both installed to /usr/local/bin). `tests/` holds `stimpc_projector.m` (projector mode + console, from MATLAB) and the PTB timing checks: v003 `flipcheck`, `rift480check`, `rift1440check` set everything up and restore it themselves (v001/v002 kept for the 8-9 Dec logs).

## What it assumes
Ubuntu Server 24.04 or 26.04 already installed by hand on the two-SSD mdadm RAID1 (guide Steps 1 to 3a, plus on 26.04 the `rd.auto=1` fix in 3b so the machine boots at all). Ethernet plugged in. The script detects the release and refuses anything else.

## Use
```bash
cd ~/stimpc-setup
nano config.env            # licence server, RAID mail address, desktop (26.04), Claude Code on/off ...
./setup.sh                 # as your normal user, not sudo; re-run after every reboot or fix
./setup.sh --list          # stage state
./setup.sh --redo matlab   # repeat one stage and carry on from there
./setup.sh --only verify   # run one stage
./setup.sh --hold          # after the timing tests pass: record versions, apt-mark hold the kernel
```
Each stage ends with PASS/FAIL checks and writes a marker in `/var/lib/stimpc-setup/` only if they all pass, so a re-run resumes where it stopped. A stage that needs a reboot says so, and the next run offers to reboot. Everything is logged to `/var/log/stimpc-setup.log`; warnings and the manual to-do list are collected in `/var/lib/stimpc-setup/warnings` and `manual-todo` and printed by the verify stage.

## Stages
| Stage | Does | Where to run |
|---|---|---|
| preflight | release, UEFI, `/` on healthy md `[UU]`, network (every run) | console |
| claude | optional Claude Code CLI for remote troubleshooting (`INSTALL_CLAUDE_CODE=1`) | console |
| system | full upgrade, NetworkManager, tools; 26.04: makes `rd.auto=1` permanent | console |
| portable | `HOMEHOST <ignore>`, arrays by UUID, GRUB on **both** ESPs + fallback `BOOTX64.EFI` (you tick both in a dialog), NetworkManager netplan, fstab by UUID/LABEL | console |
| desktop | 24.04 GNOME on Xorg with Wayland off; 26.04 KDE Plasma X11 + sddm (or Xfce + lightdm), `linux-lowlatency`, suspend masked. **Reboot** | console |
| session | X11 session, low-latency active, WX7100 + direct rendering, no amdgpu-pro, screen lock off | terminal in the X11 desktop |
| hdd | optional HDD as `/data` (LABEL, `nofail`). Reuses an existing `stimdata` disk; otherwise lists disks and **asks you to type the device name** before erasing. Blank answer = no HDD | desktop |
| raidmail | smartmontools, `MAILADDR`, test alert (warns loudly if no address or no mail transport) | desktop |
| matlab | libraries, launches the R2019a GUI installer from `~/matlab_install`, moves bundled libs aside, `matlab2019a` launcher, network licence file, go/no-go test | desktop |
| ptb | PTB tag zip, finds and installs missing mex libraries, runs SetupPsychtoolbox + PsychLinuxConfiguration in the terminal, checks version and `Screen` mex | desktop |
| vpixx | version pinned per release (24.04: 1.10.3; 26.04: 1.13.0, fallback 1.12.1; 1.13.1 refused). **Reads device firmware before and after and stops if it changed; never updates firmware.** Lists the .deb contents and stops if there is no vputil, libusb-0.1 + libgsl-dev, installs, fixes libi1d3/libi1Pro if needed. PROPixx Controller must be on USB | desktop |
| display | XOrgConfCreator/Selector (re-login), BusID vs GPU slot, 1920×1080 @ 120 Hz on the PROPixx output, reapplied at login | desktop |
| verify | runs every check without stopping, writes `~/stimpc-verify-<date>.txt`, fails if anything fails | desktop |

## Still manual
- **BIOS** (AHCI, CSM off, Secure Boot, boot order, new password), on every machine the SSDs go into.
- **Ubuntu Server install** with the RAID1 layout, and on 26.04 the `rd.auto=1` step before the first reboot.
- **Choosing the X11 session** at the login screen on 26.04 (Plasma (X11) or Xfce).
- **Ticking both EFI partitions** in the GRUB dialog (portable stage).
- **MATLAB GUI installer** and licence activation (the script launches them; you click). The go/no-go decision if R2019a fails: R2024b on 24.04, R2026b + PTB 3.0.22.4 on 26.04.
- **Answering SetupPsychtoolbox, PsychLinuxConfiguration and XOrgConfCreator** prompts in the terminal.
- **VPixx hardware checks**: `vputil` → `rr` on the controller, `devsel ppx` + `rr` on the PROPixx (line 180: 1920x1080 ~120 Hz dual-link), booster setting, no unprompted firmware updates.
- **Timing baseline**: PerceptualVBLSyncTest and VBLSyncTest with the PROPixx connected (the verify report prints the MATLAB lines).
- **Pull-a-disk test** once before real data.
- KDE/Xfce power-management settings; confirming the RAID test e-mail arrived.

## MATLAB toolboxes
**Tested 8 Dec 2026:** the headless route works. `mpm install --release=R2019a` (guide 4b) installed everything below except Data Acquisition Toolbox, which mpm refuses for R2019a on Linux. mpm wants current names (`Computer_Vision_Toolbox`, not "Computer Vision System Toolbox"). The matlab stage skips the GUI installer when MATLAB is already in `MATLAB_ROOT`, and stops at activation until it is run from the desktop.

Tick these in the installer (Dagmar's list, 4 Dec 2026). Names and availability in R2019a are from memory of MathWorks release history; confirm in the installer, which lists only what the site licence covers.

| Toolbox | In R2019a? |
|---|---|
| Curve Fitting, DSP System, Database, Image Processing, Optimization, Parallel Computing, Signal Processing, Statistics and Machine Learning, System Identification, Wavelet, Bioinformatics | Yes |
| Audio Toolbox | Yes (renamed from Audio System Toolbox in R2019a) |
| Communications Toolbox | Yes (renamed from Communications System Toolbox) |
| Computer Vision Toolbox | Yes, but called **Computer Vision System Toolbox** in R2019a |
| Deep Learning Toolbox | Yes (renamed from Neural Network Toolbox in R2018a); far fewer features than R2026a |
| Predictive Maintenance Toolbox | Yes (new in R2018a) |
| Sensor Fusion and Tracking Toolbox | Yes (new in R2018b) |
| Data Acquisition Toolbox | **Not installable on Linux for R2019a** (mpm: "not supported on the specified platforms", 8 Dec 2026) |
| MATLAB MCP Server Toolbox | **No**: an R2026b add-on, not available for R2019a |
| Instrument Control Toolbox | Was in the 2020 build; not on the new list. Add it if old scripts use serial/GPIB/`instrfind` |

If R2019a fails the go/no-go test and you fall back to R2024b/R2026b, all of these exist there (MCP Server needs R2026b).

## Claude Code (optional, for troubleshooting during the build)
Set `INSTALL_CLAUDE_CODE=1` before the first run. The stage uses the official native installer (`https://claude.ai/install.sh`, binary in `~/.local/bin/claude`), turns off its background auto-updater, and installs tmux. No credentials are stored by the script. Then:
```bash
claude auth login            # prints a sign-in link
tmux new -s rc               # so it survives a dropped terminal
claude remote-control        # Ctrl+C stops it
```
**Signing out and removing it:** `./claude-remove.sh`. It runs `claude auth logout`, stops any `claude` process (including Remote Control), deletes `~/.local/bin/claude`, `~/.local/share/claude`, `~/.claude` (credentials live in `~/.claude/.credentials.json` on Linux) and `~/.claude.json`, then checks nothing is left and exits non-zero if anything is. Run it **before collecting participant data**; the verify stage reports FAIL while Claude Code is still installed.

## Lessons from the first build (chbh-st-mri-l01, 8 Dec 2026)
- The log pipe used `sudo tee`, which swallowed keystrokes meant for dialogs (the GRUB whiptail froze). The log is now user-owned and piped through plain `tee`.
- GRUB: the installer's two-boot-device layout already preselects both ESPs, so the portable stage now reconfigures GRUB without a dialog when debconf lists two.
- Preflight's network check hit the archive root, which now returns 403; it checks `dists/<codename>/Release` instead.
- `netplan apply` restarts NetworkManager; the check now waits up to 30 s.
- PTB 3.0.19.16 on 24.04: the ptb stage installs GStreamer, links `libglut.so.3` to `libglut.so.3.12`, skips CUDA, and lists the EyeLink Developers Kit as a manual step. Guide 5b has the full table.
- Campus has no DHCP and blocks ping: static netplan (guide 3a-bis); test with apt.
- If you give the build account password-free sudo for remote work, also set `Defaults:<user> verifypw=any`, or `sudo -v` at the top of setup.sh still asks for the password. Remove the file afterwards.

## Where the script departs from the guides
- VPixx versions are pinned to suit the projector firmware (PROPixx Rev 41, Controller Lite Rev 49) rather than the guides' "newest": set in `config.env` as `VPIXX_DEB_2404` / `VPIXX_DEB_2604`.
- The `/data` fstab line uses the 26.04 guide's `x-systemd.device-timeout=10s` on both releases, so a missing HDD costs at most 10 s at boot.
- The mex dependency check runs `ldd` with MATLAB's library folders on the path, so MATLAB's own `libmx`/`libmex` do not show up as missing.
- On 24.04 the netplan file just sets the NetworkManager renderer (as in the guide); on 26.04 it also matches any `en*` port (as in that guide).

## If vputil is missing from the .deb
Suggested note to support@vpixx.com: *We are rebuilding a PROPixx stimulus PC (PROPixx Controller, PROPixx, AMD WX7100 at 1920×1080 @ 120 Hz) on Ubuntu 24.04/26.04 LTS in an Xorg session, with MATLAB R2019a and Psychtoolbox 3.0.19.16. (1) Which Software Tools release do you recommend for our firmware? (2) Does the Linux .deb still include vputil and libi1d3.so.0 / libi1Pro.so.0? (3) Does vputil still need libusb-0.1? (4) On 26.04, is 1.13.x tested on X11 or only Wayland?*
