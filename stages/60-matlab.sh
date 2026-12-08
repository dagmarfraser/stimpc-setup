# shellcheck shell=bash
# MATLAB R2019a [WORKAROUND throughout]: libs, GUI installer, bundled libs aside, launcher, licence, go/no-go.
MLIBS=(libasound2t64 libgtk-3-0t64 libgtk2.0-0t64 libnss3 libxt6t64 libxss1 libxtst6 libxft2 libxmu6
       libxpm4 libxrandr2 libgbm1 libcrypt1 libpam0g libsndfile1 locales-all unzip)
stage_matlab() {
  apt_install_strict "${MLIBS[@]}"
  local M=$MATLAB_ROOT
  if [[ ! -x $M/bin/matlab ]]; then
    local inst=$MATLAB_INSTALLER_DIR/install
    [[ -x $inst ]] || die "MATLAB not installed and no installer at $inst. Either install headless with mpm (guide 4b) or unpack the R2019a ISO/zip into $MATLAB_INSTALLER_DIR, then re-run"
    require_x11
    log "Installer: folder $M, tick 'create symbolic links', toolboxes as listed under 'MATLAB toolboxes' in README.md. If clicks do nothing on the login pane use Tab/Enter."
    confirm "Launch the MATLAB installer GUI now?" || die "MATLAB install declined"
    xhost +SI:localuser:root
    local rc=0
    (cd "$MATLAB_INSTALLER_DIR" && sudo -H env LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libstdc++.so.6 DISPLAY="$DISPLAY" ./install) </dev/tty >/dev/tty 2>&1 || rc=$?
    xhost -SI:localuser:root
    ((rc == 0)) || die "MATLAB installer exited with $rc"
    check "MATLAB installed at $M" test -x "$M/bin/matlab"
  fi
  # Move bundled old libraries aside (reversible). A pattern found nowhere means R2019a lays it out differently.
  local d pat f hit
  for pat in sys/os/glnxa64/libstdc++.so.6 sys/os/glnxa64/libgcc_s.so.1 bin/glnxa64/libfreetype.so.6 cefclient/sys/os/glnxa64/libgio-2 \
             cefclient/sys/os/glnxa64/libgmodule-2 cefclient/sys/os/glnxa64/libglib-2; do
    d=$M/$(dirname "$pat"); hit=0
    for f in "$M/$pat"*; do [[ -e $f ]] || continue; sudo mkdir -p "$d/exclude"; sudo mv "$f" "$d/exclude/"; log "moved aside: $f"; hit=1; done
    compgen -G "$d/exclude/$(basename "$pat")*" >/dev/null && hit=1
    ((hit)) || warn "no $pat* in R2019a (layout differs): noted, continuing"
  done
  # Launcher
  local pre=/usr/lib/x86_64-linux-gnu/libstdc++.so.6
  if [[ ${MATLAB_TCMALLOC:-0} == 1 ]]; then
    apt_install_strict libtcmalloc-minimal4t64
    pre="$pre:/usr/lib/x86_64-linux-gnu/libtcmalloc_minimal.so.4"
    warn "tcmalloc preloaded into MATLAB (unsupported by MathWorks; record it)"
  fi
  printf '#!/bin/bash\n# R2019a on Ubuntu %s.04: force the system C++ runtime [WORKAROUND]\nexport LD_PRELOAD=%s\nexec %s/bin/matlab "$@"\n' \
    "$REL" "$pre" "$M" | sudo tee "$MATLAB_LAUNCHER" >/dev/null
  sudo chmod +x "$MATLAB_LAUNCHER"
  # Licence: network licence server keeps the SSD pair portable
  if [[ -n ${MATLAB_LICENSE_SERVER:-} ]]; then
    [[ $MATLAB_LICENSE_SERVER =~ ^([0-9]+)@(.+)$ ]] || die "MATLAB_LICENSE_SERVER must be port@host"
    sudo mkdir -p "$M/licenses"
    printf 'SERVER %s ANY %s\nUSE_SERVER\n' "${BASH_REMATCH[2]}" "${BASH_REMATCH[1]}" | sudo tee "$M/licenses/network.lic" >/dev/null
    pass "network licence file points at $MATLAB_LICENSE_SERVER"
  elif ! compgen -G "$M/licenses/*.lic" >/dev/null && ! compgen -G "$HOME/.matlab/R2019a_licenses/*.lic" >/dev/null; then
    require_x11
    warn "no licence server set: individual activation is MAC-bound and breaks when the SSDs move"
    log "MATLAB will open for activation; activate, then quit MATLAB."
    interactive "$MATLAB_LAUNCHER"
  fi
  matlab_gonogo
}
n_dumps() { local a=("$HOME"/matlab_crash_dump.*); [[ -e ${a[0]} ]] && echo ${#a[@]} || echo 0; }
matlab_gonogo() {
  local n0 n1 out rc=0
  n0=$(n_dumps)
  out=$(matlab_batch "disp(version); opengl info") || rc=$?
  echo "$out"
  n1=$(n_dumps)
  if ((rc != 0 || n1 > n0)); then
    grep -q 'smallbin' <<<"$out" && log "HINT: 'chunks in smallbin' crash: set MATLAB_TCMALLOC=1 in config.env and --redo matlab"
    grep -q GLIBCXX <<<"$out" && log "HINT: GLIBCXX error: bundled libstdc++ still in use, or MATLAB started without $MATLAB_LAUNCHER"
    die "MATLAB go/no-go failed (exit $rc, new crash dumps $((n1-n0))). Keep ~/matlab_crash_dump.*; consider R2024b (24.04) / R2026b (26.04) per the guide"
  fi
  grep -q "^$MATLAB_VERSION_PREFIX" <<<"$out" || die "MATLAB version is not $MATLAB_VERSION_PREFIX.x"
  pass "MATLAB starts and exits cleanly ($(grep -m1 "^$MATLAB_VERSION_PREFIX" <<<"$out"))"
  todo "MATLAB desktop check: run matlab2019a, plot(1:10), close all, exit (if figure errors: matlab2019a -softwareopengl)"
}
