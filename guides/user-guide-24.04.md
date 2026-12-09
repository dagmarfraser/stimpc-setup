# Stim PC user guide: chbh-st-mri-l01 (Ubuntu 24.04, MATLAB R2019a, PTB 3.0.19.16, PROPixx)

For people running experiments. Tested 9 Dec 2026. Build details are in `install-guide-24.04.md`.

## Quick start (480 Hz colour)

1. Swap to the Linux SSDs and log in (next section).
2. Click the top-right panel once, press Escape.
3. VPUtil icon: `ppx a` (wake the projector).
4. MATLAB R2019a icon, then `cd ~/stimpc-tests` and run `rift480check_v003`.
   The script sets the projector to 480 Hz and switches the console monitor off by itself, and puts both back at the end (also on an error or Escape). The projector looks white for 10 s, then grey for 20 s; the Command Window should show `composites=1200`, `gaps>1.5ifi=0` and four `OK` quadrant lines.
5. For your own experiment, copy the `stimpc_projector` pattern below.

## Getting started: swap to the Linux SSDs and log in

The PC normally runs **Windows**. Linux lives on its own pair of SSDs (a RAID1 mirror), so you swap the disks and change one BIOS setting at the start of your booking, and change both back at the end.

### Switch to Linux

1. Shut Windows down fully (Start > Power > Shut down, not sleep) and switch off at the back.
2. The disks sit in **hot-swap caddies on the front of the PC**. Pull the **Windows** caddies (note which slot each came from) and slide in the **two Linux SSD caddies**, which are labelled as a pair. Always move both together: never boot one Linux SSD on its own, and never put one Linux SSD in a different PC from the other.
3. Power on and press **Del** (or F2) to enter the BIOS. Switch to Advanced Mode and set **storage mode to AHCI** (Windows uses **Intel RST Premium**). Leave every other BIOS setting alone. Save and exit (F10).
4. The PC boots Ubuntu. If it goes back into the BIOS or says no boot device, check both SSDs are seated, and that the boot order lists the SSD (UEFI) first.
5. At the login screen choose **chbh-stim** and enter the password (ask the CHBH technical team; it is not written down here). The desktop has icons for **MATLAB R2019a** and **VPUtil**.

Check the mirror is healthy before you start: open Terminal and run `cat /proc/mdstat`. You want `[UU]`. `[U_]` or `[_U]` means one SSD is missing or failed: tell the technical team, you can still work.

### Switch back to Windows (end of your booking)

1. Set the PROPixx back to normal (`propixx-120hz` in a terminal) and put it to sleep (VPUtil `ppx s`).
2. Shut Ubuntu down (top-right menu > Power Off).
3. Pull the two Linux caddies and slide the Windows caddies back **into the same front slots they came from**.
4. BIOS: set storage mode back to **Intel RST Premium**. Save and exit. Windows boots.

MATLAB on Linux is licensed to this PC only, so the Linux SSDs give you MATLAB on chbh-st-mri-l01 and nowhere else.

## Before every session

The console monitor can stay plugged in; the scripts switch it off and on.

1. **Click the top-right panel once** (the network/sound/power area), then press Escape. Ubuntu 24.04's GNOME desktop has a bug that stops PTB page-flipping until this is done, and the fix lasts only until logout ([PTB forum 5459](https://psychtoolbox.discourse.group/t/no-pageflipping-on-ubuntu-24-04-lts-with-ubuntu-gnome-desktop-gui/5459)). Do it after every login.
2. **Wake the projector**: VPUtil (desktop icon), `ppx a`.
3. **Start MATLAB from the MATLAB R2019a icon** (it uses the launcher `/usr/local/bin/matlab2019a`, which R2019a needs on Ubuntu 24.04; never start `/usr/local/MATLAB/R2019a/bin/matlab` directly). PTB is already on the path.
4. **Check timing:** `cd ~/stimpc-tests`, run `flipcheck_v003`. Expect no `didn't use pageflipping` warnings, about 119.96 Hz and `missed=0`. Never use `SkipSyncTests` to get past a failure. To keep the output: `diary(fullfile('logs', ['flipcheck_' datestr(now,'yyyymmdd-HHMM') '.log'])); flipcheck_v003; diary off` (the 8 and 9 Dec build logs are in `logs/`).

## Projector mode and console: `stimpc_projector`

PTB needs the PROPixx as its only display (with the 60 Hz console on it fails its sync test or loses page-flipping), and the fast modes need the PROPixx's sequencer set. One MATLAB call does both, through vputil, so the VPixx device server stays on:

```matlab
stimpc_projector('480');    % or '1440', or '120' for normal mode: sets the sequencer, console off
try
    % ... your PTB experiment ...
    sca;
    stimpc_projector('done');   % projector back to 120 Hz, console back on
catch err
    sca;
    stimpc_projector('done');
    rethrow(err);
end
```

Call it **before** opening any PTB window; it reloads PTB's Screen so PTB sees the new layout. It lives in `~/stimpc-tests` (add that folder to your path, or copy the file). The test scripts (v003) use exactly this pattern, and Escape aborts them cleanly. From a terminal the same projector change is `propixx-mode 480` (or `1440`, `120`); `propixx-120hz` is short for `propixx-mode 120`.

## VPUtil and Datapixx: who owns the USB link

VPixx 1.10.3 runs `vpixx-device-server` all the time, and VPUtil talks to the PROPixx through it. While it runs, PTB's `Datapixx('Open')` fails with `Could not set configuration [-16]`, because the server holds the USB device. This is deliberate: VPUtil is the normal way to control the projector here. So:

- **Projector settings (wake, sleep, sequencer, LED, rear projection): use VPUtil.** No Datapixx calls are needed in your script.
- **If a script must call `Datapixx` itself** (triggers, digital I/O, `SetPropixxDlpSequenceProgram`): run `sudo systemctl stop vpixx-device-server` first, and `sudo systemctl start vpixx-device-server` afterwards so VPUtil works again. Do this by hand; it is not automated on purpose.

## RIFT at 480 Hz colour (PROPixx RGB Quad 480Hz)

The PROPixx shows the four quadrants of each 1920x1080 frame one after another, full colour, each 960x540 sub-frame shown full-screen: 4 x 120 = 480 Hz.

1. `stimpc_projector('480')` at the start of your script (see above), `stimpc_projector('done')` at the end.
2. MATLAB (panel clicked, see above). Each `QueueImage` is one full-colour 960x540 sub-frame; PTB flips after every 4th. Sub-frame order is top-left, top-right, bottom-left, bottom-right:

```matlab
PsychDefaultSetup(2);
w = PsychImaging('OpenWindow', max(Screen('Screens')), 0);
PsychProPixx('SetupFastDisplayMode', w, 4, 2);    % 4 x 120 = 480 Hz; 2 = Linux non-blocking flips
img = PsychProPixx('GetImageBuffer');             % 960x540 sub-frame
for k = 0:nSubframes-1
    lum = 0.5 + 0.5*sin(2*pi*fTag*k/480);         % frequency tag, sampled at 480 Hz
    Screen('FillRect', img, 0); Screen('FillOval', img, lum * [1 0.5 0], discRect);   % any RGB colour
    PsychProPixx('QueueImage', img);
end
t = PsychProPixx('GetTimingSamples');             % one timestamp per 120 Hz frame
PsychProPixx('DisableFastDisplayMode'); sca;
```

   The full test is `tests/rift480check_v003.m` (also open-able from `~/stimpc-tests`).

Checked 9 Dec 2026 with `tests/rift480check_v003.m`: 10 s of red/green/blue/white sub-frames gave 1200 of 1200 composite frames, 8.336 ms apart (sd 0.0017 ms), no gaps, no page-flip warnings, device server running. Reading the framebuffer back, all four quadrants held exactly the colours queued (255,0,0 / 0,255,0 / 0,0,255 / 64,128,192), so PTB's packing is correct. That is the PC side; VPUtil cannot read pixels back from the PROPixx (`vline` is only for DATAPixx-type devices), so confirm the light output with a photodiode or high-speed camera. Quick visual check (done 9 Dec, Dagmar): during the red/green/blue/white cycle (part A of `rift480check_v003.m`) the projector looked **white**, then during the held red/green/blue/slate frame (part B) a dim bluish **grey** (the time-average, about 80/96/112), i.e. the four sub-frames were shown in sequence and fused; four coloured blocks on the projector would mean the sequencer is not in 480 Hz mode. A monitor that shows the raw video signal (the desktop monitor did on 9 Dec) shows the packed frame instead: **four coloured blocks** in the four quarters. That is correct, and a handy live check that the right colours went into the right quarters.

## RIFT at 1440 Hz (PROPixx GREY Quad 1440 Hz)

The PROPixx shows 12 greyscale sub-frames per 120 Hz video frame: each of the four quadrants of the 1920x1080 image, in each of the R, G and B channels, is one 960x540 sub-frame. PTB's `PsychProPixx` packs your sub-frames for you.

1. `stimpc_projector('1440')` at the start of your script, `stimpc_projector('done')` at the end (see above).
2. In MATLAB (panel clicked, see above):

```matlab
PsychDefaultSetup(2);
w = PsychImaging('OpenWindow', max(Screen('Screens')), 0);
PsychProPixx('SetupFastDisplayMode', w, 12, 2);   % 12 x 120 = 1440 Hz; 2 = Linux non-blocking flips
img = PsychProPixx('GetImageBuffer');             % 960x540 sub-frame
for k = 0:nSubframes-1
    lum = 0.5 + 0.5*sin(2*pi*fTag*k/1440);        % frequency tag, sampled at 1440 Hz
    Screen('FillRect', img, 0); Screen('FillOval', img, lum, discRect);
    PsychProPixx('QueueImage', img);              % flips after every 12th image
end
t = PsychProPixx('GetTimingSamples');             % one timestamp per 120 Hz frame
PsychProPixx('DisableFastDisplayMode'); sca;
```

A full working version is `tests/rift1440check_v003.m`. On 9 Dec 2026 it ran 10 s of a 60 Hz tag: 1200 of 1200 composite frames, 8.336 ms apart (sd 0.0015 ms), no gaps, no page-flip warnings, with the device server left running. That checks the PC side only; **confirm the flicker optically** (photodiode on the screen, or VPixx's light sensor) before collecting data. `PsychProPixx` is marked experimental in PTB: copy it into your project rather than relying on the installed one.

Trigger timing for MEG: if you send triggers through the PROPixx (Pixel Mode or Datapixx digital out), you need the Datapixx route above (device server stopped).

## Undo a broken system with Timeshift

Timeshift keeps snapshots of the **system** (programs, drivers, settings, MATLAB, PTB, VPixx) on the SSD mirror: a "golden" one taken on 9 Dec 2026 after the build was tested (`2026-12-09_09-53-55`), plus any you take yourself. **There is no automatic schedule**: snapshots happen only when someone asks (the PC is offline much of the time, and a catch-up snapshot at boot would compete with an experiment). Home folders are **not** included, so restoring never touches your data or scripts in `/home`, and does not bring back files you deleted there. Restoring takes about 10 minutes; the golden snapshot took 10 minutes to make.

**If the PC still boots to the desktop:**

1. Open a terminal and list the snapshots: `sudo timeshift --list`
2. Restore the one you want (the golden one, or your own from before the problem):
   `sudo timeshift --restore --snapshot '2026-12-09_09-53-55' --skip-grub`
   (`--skip-grub`: the boot loader lives on both SSDs and is not part of the problem; leave it alone.) Confirm, and the PC reboots into the restored system.
   The graphical version is **Timeshift** in the app menu: pick the snapshot, Restore, and untick "reinstall GRUB" if asked.
3. After the reboot: run `tests/flipcheck_v003.m` (see above) to check timing is as before.

**If it no longer boots:** boot an Ubuntu 24.04 live USB ("Try Ubuntu"), connect to the network, then in a terminal:

```
sudo apt update && sudo apt install -y mdadm timeshift
sudo mdadm --assemble --scan          # brings up the mirror, /dev/md0
sudo timeshift --list --snapshot-device /dev/md0p1
sudo timeshift --restore --snapshot-device /dev/md0p1 --snapshot '2026-12-09_09-53-55' --target /dev/md0p1 --skip-grub
```

Then remove the USB and reboot. If neither works, ask the technical team: the fallback is a full disk image of both SSDs (Clonezilla; planned, not made yet as of 9 Dec).

To take your own snapshot before a risky change (a new driver, a PTB update): `sudo timeshift --create --comments "before <what>"`.

## If something is wrong

- **Stuck on a black or frozen PTB screen** (a script crashed without cleaning up): press **Ctrl+C** in MATLAB, then type `sca` and Enter, blind if need be (the Command Window has focus). The test scripts (v002) do this themselves: any error, or **Escape** held during a run, closes the PTB window and returns to the desktop. Copy that `try ... catch err, sca; rethrow(err); end` pattern into your own experiments.

- No picture on the PROPixx: VPUtil `ppx a`; check line 180 of `rr` reads `1920x1080x119.9xHz` dual-link (install guide 7b).
- PTB sync failure: check the script calls `stimpc_projector` before opening its window (console must be off); if it still fails, log out, log in, click the top-right panel, try again.
- Garbled, quartered or grey picture: the sequencer is still on a fast mode; run `propixx-120hz` (or VPUtil `seq`, `0`).
- **Fast-mode script shows four separate blocks on the projector:** the projector is still in normal 120 Hz mode: the script is missing `stimpc_projector('480')` (or `'1440'`) before it opens its window. By hand: `propixx-mode 480`.
- Do **not** update VPixx firmware.
