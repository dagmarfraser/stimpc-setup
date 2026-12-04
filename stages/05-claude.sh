# shellcheck shell=bash
# Optional: Claude Code CLI for remote troubleshooting during the build (current user only).
# Docs: https://code.claude.com/docs/en/setup.md  Remove with ./claude-remove.sh before data collection.
stage_claude() {
  if [[ ${INSTALL_CLAUDE_CODE:-0} != 1 ]]; then log "INSTALL_CLAUDE_CODE=0: skipping"; STAGE_NOTE="skipped"; return; fi
  if [[ ! -x $HOME/.local/bin/claude ]]; then
    curl -fsSL https://claude.ai/install.sh -o "$CACHE/claude-install.sh"   # official native installer
    bash "$CACHE/claude-install.sh"
  fi
  check "claude binary installed" test -x "$HOME/.local/bin/claude"
  log "INFO: $("$HOME/.local/bin/claude" --version)"
  [[ :$PATH: == *":$HOME/.local/bin:"* ]] || warn "$HOME/.local/bin is not on PATH in this shell; open a new terminal before running 'claude'"
  # A stimulus PC should not change under you: turn off background self-updates (docs: DISABLE_AUTOUPDATER).
  local s=$HOME/.claude/settings.json
  if [[ ! -e $s ]]; then mkdir -p "$HOME/.claude"; printf '{\n  "env": {"DISABLE_AUTOUPDATER": "1"}\n}\n' > "$s"; pass "auto-updater disabled in $s"
  else grep -q DISABLE_AUTOUPDATER "$s" || warn "$s exists without DISABLE_AUTOUPDATER; add \"env\": {\"DISABLE_AUTOUPDATER\": \"1\"} by hand"; fi
  apt_install tmux
  todo "Claude Code: run 'claude auth login' (opens a browser link), then in tmux: 'claude remote-control'. Ctrl+C stops it."
  todo "Claude Code: run ./claude-remove.sh (signs out, deletes credentials and binary) BEFORE collecting participant data"
}
