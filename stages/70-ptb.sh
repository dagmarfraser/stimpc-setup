# shellcheck shell=bash
# Psychtoolbox from the GitHub tag (never apt), mex dependencies, setup inside MATLAB.
ptb_dir() { echo "$PTB_ROOT/Psychtoolbox-3-$PTB_TAG/Psychtoolbox"; }
# libraries the mex files cannot resolve (MATLAB's own libs put on the path so they don't count)
ptb_missing() {
  local M=$MATLAB_ROOT
  find "$(ptb_dir)" -name '*.mexa64' -print0 | xargs -0 -n1 env LD_LIBRARY_PATH="$M/bin/glnxa64:$M/sys/os/glnxa64" ldd 2>&1 |
    awk '/=> not found/{print $1} /GLIBCXX.*not found/{print "GLIBCXX"}' | sort -u || true
}
stage_ptb() {
  local dir; dir=$(ptb_dir)
  if [[ ! -f $dir/PsychBasic/Screen.mexa64 ]]; then
    sudo mkdir -p "$PTB_ROOT"; sudo chown "$USER": "$PTB_ROOT"
    fetch "https://github.com/Psychtoolbox-3/Psychtoolbox-3/archive/refs/tags/$PTB_TAG.zip" "$CACHE/ptb-$PTB_TAG.zip"
    unzip -q -o "$CACHE/ptb-$PTB_TAG.zip" -d "$PTB_ROOT"
  fi
  check "Screen.mexa64 present" test -f "$dir/PsychBasic/Screen.mexa64"
  local miss lib pkg pkgs=()
  miss=$(ptb_missing)
  grep -qx GLIBCXX <<<"$miss" && die "GLIBCXX not found in mex deps: the MATLAB bundled-libs step did not take effect"
  for lib in $miss; do
    pkg=$(apt-file search -l -x "/$lib\$" | head -1 || true)
    [[ -n $pkg ]] || die "no package provides $lib (apt-file search $lib)"
    log "mex needs $lib -> $pkg"; pkgs+=("$pkg")
  done
  ((${#pkgs[@]} == 0)) || apt_install "${pkgs[@]}"
  miss=$(ptb_missing); [[ -z $miss ]] || die "mex libraries still missing: $miss"
  pass "every PTB mex file resolves its libraries"
  log "MATLAB opens in this terminal: answer SetupPsychtoolbox and PsychLinuxConfiguration (linux-lowlatency is already installed)."
  interactive "$MATLAB_LAUNCHER" -nodesktop -nosplash -r "try, cd('$dir'); SetupPsychtoolbox; PsychLinuxConfiguration; catch e, disp(getReport(e)), exit(1), end, exit(0)"
  ptb_check
  if getent group psychtoolbox | grep -qw "$USER" && ! id -nG | grep -qw psychtoolbox; then
    log "added to the psychtoolbox group: needs a new login"; need_reboot
  fi
  check "PTB udev rules installed" bash -c 'ls /etc/udev/rules.d/ | grep -qi psychtoolbox'
}
ptb_check() {
  local out rc=0 want=${PTB_TAG%.*}
  out=$(matlab_batch "v=PsychtoolboxVersion; disp(v); assert(strncmp(v,'$want',numel('$want')),'PTB is not $want'); Screen('Version')") || rc=$?
  echo "$out"
  if ((rc != 0)); then
    grep -qiE 'Invalid MEX|undefined symbol' <<<"$out" &&
      log "HINT: PTB 3.0.19 mex built against R2022b+. Do not rebuild PTB: use an older 3.0.18.x tag (PTB_TAG) or the newer MATLAB per the guide"
    grep -qi 'Undefined function' <<<"$out" && log "HINT: PTB not on MATLAB's saved path; check SetupPsychtoolbox's savepath message"
    die "PTB check failed in MATLAB (exit $rc)"
  fi
  pass "PsychtoolboxVersion $want and Screen mex load in MATLAB"
}
