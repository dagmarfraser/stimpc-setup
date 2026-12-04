# shellcheck shell=bash
# Final checklist: runs every check (no early stop), writes a dated report, fails if any check fails.
fw_unchanged() { local a; a=$(vpixx_fw) && [[ $a == "$(cat "$STATE/firmware-before")" ]]; }
stage_verify() {
  require_x11
  local rep; rep="$HOME/stimpc-verify-$(date +%Y%m%d-%H%M).txt"; local nfail=0
  row() { local d=$1 r=PASS; shift; ( "$@" ) >>"$rep.log" 2>&1 || { r=FAIL; nfail=$((nfail+1)); }; printf '%s  %s\n' "$r" "$d" | tee -a "$rep"; }
  : > "$rep"; echo "Stimulus PC verification $(date -Is), Ubuntu $REL.04, host $(hostname)" | tee -a "$rep"
  row "X11 session"                         in_x11
  row "root mirror [UU]"                    md_healthy
  [[ $REL == 26 ]] && row "rd.auto=1 on kernel command line" grep -qw rd.auto=1 /proc/cmdline
  row "low-latency kernel/boot settings"    verify_lowlatency
  row "GPU $GPU_MATCH, direct rendering"    bash -c "glxinfo -B | grep -q 'direct rendering: Yes' && glxinfo -B | grep -q '$GPU_MATCH'"
  row "both EFI partitions bootable"        verify_esps
  row "mdadm HOMEHOST <ignore>"             grep -qx 'HOMEHOST <ignore>' /etc/mdadm/mdadm.conf
  row "fstab by UUID/LABEL"                 bash -c "! grep -vE '^\s*(#|\$)' /etc/fstab | awk '{print \$1}' | grep -qE '^/dev/(sd|nvme|hd|vd|md)'"
  row "network up (NetworkManager)"         nm-online -q -t 10
  if grep -q '^LABEL=stimdata ' /etc/fstab; then row "/data mounted (HDD)" findmnt -n /data
  else echo "INFO  no HDD configured on this machine" | tee -a "$rep"; fi
  row "MATLAB go/no-go"                     matlab_gonogo
  row "Psychtoolbox $PTB_TAG + Screen mex"  ptb_check
  row "vputil libraries resolve"            bash -c "v=\$(cat $STATE/vputil-path) && ! ldd \"\$v\" | grep -q 'not found'"
  row "VPixx firmware readable and unchanged since install" fw_unchanged
  if [[ -f $STATE/propixx ]]; then
    # shellcheck disable=SC1091
    . "$STATE/propixx"
    row "PROPixx ${PROPIXX_MODE}@${PROPIXX_RATE}" bash -c "DISPLAY=${DISPLAY%.*}.$PROPIXX_XSCREEN xrandr | grep -A50 '^$PROPIXX_OUTPUT ' | grep -m1 -E '^\s+$PROPIXX_MODE' | grep -qE '${PROPIXX_RATE}\.[0-9]+\*'"
  else row "PROPixx output configured (display stage)" false; fi
  row "Claude Code removed (run ./claude-remove.sh before participants)" bash -c "! test -e $HOME/.local/bin/claude && ! test -e $HOME/.claude"
  { echo; echo "Warnings:"; cat "$STATE/warnings"; echo; echo "Manual steps still to do:"; cat "$STATE/manual-todo"
    echo "- In MATLAB (PROPixx connected), save as the timing baseline:"
    echo "  diary(sprintf('%s/ptb-baseline-%s.txt',getenv('HOME'),datestr(now,'yyyymmdd'))); Screen('Preference','Verbosity',4);"
    echo "  PerceptualVBLSyncTest; VBLSyncTest; diary off   % flips at 8.33 ms, no PTB-WARNING. Never SkipSyncTests."
    echo "- When all of the above pass: ./setup.sh --hold"; } | tee -a "$rep"
  log "report: $rep (command output: $rep.log)"
  ((nfail == 0)) || die "$nfail check(s) failed: NOT ready for participants"
}
