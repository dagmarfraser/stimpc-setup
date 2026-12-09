# Stim PC user guide: chbh-st-mri-l01 (Ubuntu 24.04, MATLAB R2019a, PTB 3.0.19.16, PROPixx)

For people running experiments. Tested 9 Dec 2026. Build details are in `install-guide-24.04.md`.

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

Do these in this order; the console monitor can stay plugged in.

1. **Click the top-right panel once** (the network/sound/power area), then press Escape. Ubuntu 24.04's GNOME desktop has a bug that stops PTB page-flipping until this is done, and the fix lasts only until logout ([PTB forum 5459](https://psychtoolbox.discourse.group/t/no-pageflipping-on-ubuntu-24-04-lts-with-ubuntu-gnome-desktop-gui/5459)). Do it after every login.
2. **Open VPUtil** (desktop icon) and wake the projector: `ppx a`. For a fast mode, set the sequencer now, **before** MATLAB: `seq`, then `2` (480 Hz colour) or `5` (1440 Hz grey). Leave it on `0` for normal 120 Hz work.
3. **Start MATLAB from the "MATLAB R2019a (experiment)" icon.** It switches the console monitor off (PTB must see the PROPixx alone: with the 60 Hz console on, PTB fails its sync test or loses page-flipping), starts MATLAB with PTB ready on the path, and switches the console back on when you quit MATLAB. Your scripts need no display commands of their own.
4. **Check timing:** run `flipcheck_v002` (in `~/stimpc-tests`; repo copies in `tests/`). Expect no `didn't use pageflipping` warnings, about 119.96 Hz and `missed=0`. Never use `SkipSyncTests` to get past a failure. To keep the output: `diary(fullfile('logs', ['flipcheck_' datestr(now,'yyyymmdd-HHMM') '.log'])); flipcheck_v002; diary off` (the 8 and 9 Dec build logs are in `~/stimpc-tests/logs/`).
5. **When you finish:** quit MATLAB (the console comes back), then run `propixx-120hz` in a terminal so the projector is back in normal mode for the next person.

**Which MATLAB icon?** "MATLAB R2019a (experiment)" for anything with PTB on the projector. The plain "MATLAB R2019a" icon leaves the console on, for analysis or editing only. Both use the launcher `/usr/local/bin/matlab2019a`, which R2019a needs on Ubuntu 24.04; never start `/usr/local/MATLAB/R2019a/bin/matlab` directly. If you change the displays by hand (unplug, replug, `xrandr --output DisplayPort-0 --off` / `--mode 1920x1080 --rate 60 --same-as DisplayPort-3`) while MATLAB is open, restart MATLAB: PTB reads the display layout when it loads. MATLAB scripts here contain no `system()` calls by design; display and projector changes happen outside MATLAB.

## VPUtil and Datapixx: who owns the USB link

VPixx 1.10.3 runs `vpixx-device-server` all the time, and VPUtil talks to the PROPixx through it. While it runs, PTB's `Datapixx('Open')` fails with `Could not set configuration [-16]`, because the server holds the USB device. This is deliberate: VPUtil is the normal way to control the projector here. So:

- **Projector settings (wake, sleep, sequencer, LED, rear projection): use VPUtil.** No Datapixx calls are needed in your script.
- **If a script must call `Datapixx` itself** (triggers, digital I/O, `SetPropixxDlpSequenceProgram`): run `sudo systemctl stop vpixx-device-server` first, and `sudo systemctl start vpixx-device-server` afterwards so VPUtil works again. Do this by hand; it is not automated on purpose.

## RIFT at 480 Hz colour (PROPixx RGB Quad 480Hz)

The PROPixx shows the four quadrants of each 1920x1080 frame one after another, full colour, each 960x540 sub-frame shown full-screen: 4 x 120 = 480 Hz.

1. VPUtil: `seq`, then `2` (RGB Quad 480Hz). Afterwards run `propixx-120hz` in a terminal, which sets the normal 120 Hz mode back and checks it.
2. MATLAB (console off, panel clicked, see above). Each `QueueImage` is one full-colour 960x540 sub-frame; PTB flips after every 4th. Sub-frame order is top-left, top-right, bottom-left, bottom-right:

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

   The full test is `tests/rift480check_v002.m` (also open-able from `~/stimpc-tests`).

Checked 9 Dec 2026 with `tests/rift480check_v002.m`: 10 s of red/green/blue/white sub-frames gave 1200 of 1200 composite frames, 8.336 ms apart (sd 0.0017 ms), no gaps, no page-flip warnings, device server running. Reading the framebuffer back, all four quadrants held exactly the colours queued (255,0,0 / 0,255,0 / 0,0,255 / 64,128,192), so PTB's packing is correct. That is the PC side; VPUtil cannot read pixels back from the PROPixx (`vline` is only for DATAPixx-type devices), so confirm the light output with a photodiode or high-speed camera. Quick visual check (done 9 Dec, Dagmar): during the red/green/blue/white cycle (part A of `rift480check_v002.m`) the projector looked **white**, then during the held red/green/blue/slate frame (part B) a dim bluish **grey** (the time-average, about 80/96/112), i.e. the four sub-frames were shown in sequence and fused; four coloured blocks on the projector would mean the sequencer is not in 480 Hz mode. A monitor that shows the raw video signal (the desktop monitor did on 9 Dec) shows the packed frame instead: **four coloured blocks** in the four quarters. That is correct, and a handy live check that the right colours went into the right quarters.

## RIFT at 1440 Hz (PROPixx GREY Quad 1440 Hz)

The PROPixx shows 12 greyscale sub-frames per 120 Hz video frame: each of the four quadrants of the 1920x1080 image, in each of the R, G and B channels, is one 960x540 sub-frame. PTB's `PsychProPixx` packs your sub-frames for you.

1. In VPUtil: `seq`, then `5` (GREY Quad 1440Hz). Check with `seq` again: it reports the current sequencer. Set it back with `propixx-120hz` when you finish, or the next user gets a scrambled picture.
2. In MATLAB (console off, panel clicked, see above):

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

A full working version is `tests/rift1440check_v002.m`. On 9 Dec 2026 it ran 10 s of a 60 Hz tag: 1200 of 1200 composite frames, 8.336 ms apart (sd 0.0015 ms), no gaps, no page-flip warnings, with the device server left running. That checks the PC side only; **confirm the flicker optically** (photodiode on the screen, or VPixx's light sensor) before collecting data. `PsychProPixx` is marked experimental in PTB: copy it into your project rather than relying on the installed one.

Trigger timing for MEG: if you send triggers through the PROPixx (Pixel Mode or Datapixx digital out), you need the Datapixx route above (device server stopped).

## Undo a broken system with Timeshift

Timeshift keeps snapshots of the **system** (programs, drivers, settings, MATLAB, PTB, VPixx) on the SSD mirror: a "golden" one taken on 9 Dec 2026 after the build was tested (`2026-12-09_09-53-55`), plus any you take yourself. **There is no automatic schedule**: snapshots happen only when someone asks (the PC is offline much of the time, and a catch-up snapshot at boot would compete with an experiment). Home folders are **not** included, so restoring never touches your data or scripts in `/home`, and does not bring back files you deleted there. Restoring takes about 10 minutes; the golden snapshot took 10 minutes to make.

**If the PC still boots to the desktop:**

1. Open a terminal and list the snapshots: `sudo timeshift --list`
2. Restore the one you want (the golden one, or your own from before the problem):
   `sudo timeshift --restore --snapshot '2026-12-09_09-53-55' --skip-grub`
   (`--skip-grub`: the boot loader lives on both SSDs and is not part of the problem; leave it alone.) Confirm, and the PC reboots into the restored system.
   The graphical version is **Timeshift** in the app menu: pick the snapshot, Restore, and untick "reinstall GRUB" if asked.
3. After the reboot: run `tests/flipcheck_v002.m` (see above) to check timing is as before.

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
- PTB sync failure with the console unplugged: log out, log in, click the top-right panel, try again.
- Garbled, quartered or grey picture: the sequencer is still on a fast mode; run `propixx-120hz` (or VPUtil `seq`, `0`).
- **Fast-mode script shows four separate blocks on the projector:** the opposite problem, the projector is still in normal 120 Hz mode. Set the sequencer first (VPUtil `seq`, then `2` for 480 Hz or `5` for 1440 Hz), then run the script again.
- Do **not** update VPixx firmware.
