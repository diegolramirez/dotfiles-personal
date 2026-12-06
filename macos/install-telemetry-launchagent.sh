#!/usr/bin/env bash
set -euo pipefail

# Opt-in script for personal macOS hosts (never auto-run by `chezmoi apply`).
# Installs a user-domain LaunchAgent + named helper (~/.local/bin/dotfiles-telemetry-env)
# that sets telemetry opt-out environment variables in the macOS Aqua GUI session
# (`launchctl setenv`), so GUI apps launched from Finder/Spotlight/Dock inherit them
# without needing sudo, and macOS Login Items & Extensions displays
# "dotfiles-telemetry-env" instead of generic "sh".

LABEL="local.dotfiles.telemetry-env"
HELPER_NAME="dotfiles-telemetry-env"
HELPER_DIR="${HOME}/.local/bin"
HELPER_PATH="${HELPER_DIR}/${HELPER_NAME}"
PLIST_DIR="${HOME}/Library/LaunchAgents"
PLIST_PATH="${PLIST_DIR}/${LABEL}.plist"
ACTION="install"
DRY_RUN=false

# Pairs of "KEY=VALUE" exported into the user's macOS GUI session
ENV_PAIRS=(
  "DO_NOT_TRACK=1"
  "OTEL_SDK_DISABLED=true"
  "T3CODE_TELEMETRY_ENABLED=false"
  "T3CODE_OTEL_SDK_DISABLED=true"
  "CLERK_TELEMETRY_DISABLED=1"
  "COPILOT_TELEMETRY_DISABLED=true"
  "COPILOT_INSTALLATION_TELEMETRY=false"
  "GEMINI_TELEMETRY_ENABLED=false"
  "HOMEBREW_NO_ANALYTICS=1"
  "GH_TELEMETRY=false"
  "GLAB_SEND_TELEMETRY=false"
  "GLAB_CHECK_UPDATE=false"
  "CHECKPOINT_DISABLE=1"
  "NPM_CONFIG_UPDATE_NOTIFIER=false"
  "NPM_CONFIG_FUND=false"
)

usage() {
  cat <<EOF
Usage: install-telemetry-launchagent.sh [options]

Install (or inspect/remove) a per-user macOS LaunchAgent (${LABEL})
and helper (${HELPER_PATH}) that sets telemetry opt-out variables in the
Aqua GUI domain via launchctl setenv.
Runs entirely in the current user domain (no sudo required).

Options:
  --status       Show helper/plist presence and current launchctl getenv values
  --uninstall    Unload/remove the LaunchAgent + helper and unset its launchctl variables
  -n, --dry-run  Print planned actions without writing files or calling launchctl
  -h, --help     Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --status)
      ACTION="status"
      shift
      ;;
    --uninstall)
      ACTION="uninstall"
      shift
      ;;
    -n|--dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: this script is macOS-only." >&2
  exit 1
fi

UID_NUM="$(id -u)"
GUI_DOMAIN="gui/${UID_NUM}"

show_status() {
  if [[ -x "$HELPER_PATH" ]]; then
    echo "Helper script:     present ($HELPER_PATH)"
  else
    echo "Helper script:     not installed ($HELPER_PATH)"
  fi
  if [[ -f "$PLIST_PATH" ]]; then
    echo "LaunchAgent plist: present ($PLIST_PATH)"
  else
    echo "LaunchAgent plist: not installed ($PLIST_PATH)"
  fi
  echo "Current launchctl GUI environment:"
  for pair in "${ENV_PAIRS[@]}"; do
    key="${pair%%=*}"
    val="$(launchctl getenv "$key" 2>/dev/null || true)"
    printf '  %-32s = %s\n' "$key" "${val:-<unset>}"
  done
}

render_helper() {
  local pair key val
  printf '#!/bin/sh\n'
  printf '# Managed by install-telemetry-launchagent.sh\n'
  for pair in "${ENV_PAIRS[@]}"; do
    key="${pair%%=*}"
    val="${pair#*=}"
    printf '/bin/launchctl setenv %s %s\n' "$key" "$val"
  done
}

render_plist() {
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${HELPER_PATH}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
EOF
}

if [[ "$ACTION" == "status" ]]; then
  show_status
  exit 0
fi

if [[ "$ACTION" == "uninstall" ]]; then
  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] Would bootout ${GUI_DOMAIN}/${LABEL}, remove ${PLIST_PATH} and ${HELPER_PATH}, and unset ${#ENV_PAIRS[@]} launchctl env vars."
    exit 0
  fi

  launchctl bootout "${GUI_DOMAIN}/${LABEL}" 2>/dev/null || true
  rm -f "$PLIST_PATH" "$HELPER_PATH"
  for pair in "${ENV_PAIRS[@]}"; do
    key="${pair%%=*}"
    launchctl unsetenv "$key" 2>/dev/null || true
  done
  echo "Removed ${LABEL}, ${HELPER_PATH}, and unset launchctl GUI variables."
  show_status
  exit 0
fi

if [[ "$DRY_RUN" == true ]]; then
  echo "[dry-run] Would write ${HELPER_PATH}:"
  render_helper
  echo ""
  echo "[dry-run] Would write ${PLIST_PATH} and load ${GUI_DOMAIN}/${LABEL}:"
  render_plist
  exit 0
fi

mkdir -p "$HELPER_DIR" "$PLIST_DIR"

tmp_helper="$(mktemp "${HELPER_PATH}.XXXXXX")"
tmp_plist="$(mktemp "${PLIST_PATH}.XXXXXX")"
trap 'rm -f "${tmp_helper:-}" "${tmp_plist:-}"' EXIT

render_helper > "$tmp_helper"
chmod 755 "$tmp_helper"
if [[ -f "$HELPER_PATH" ]] && cmp -s "$tmp_helper" "$HELPER_PATH" && [[ -x "$HELPER_PATH" ]]; then
  rm -f "$tmp_helper"
  echo "Helper script already up to date: $HELPER_PATH"
else
  mv "$tmp_helper" "$HELPER_PATH"
  echo "Installed helper script: $HELPER_PATH"
fi

render_plist > "$tmp_plist"
plutil -lint "$tmp_plist" >/dev/null
chmod 644 "$tmp_plist"
if [[ -f "$PLIST_PATH" ]] && cmp -s "$tmp_plist" "$PLIST_PATH"; then
  rm -f "$tmp_plist"
  echo "LaunchAgent plist already up to date: $PLIST_PATH"
else
  mv "$tmp_plist" "$PLIST_PATH"
  echo "Installed LaunchAgent plist: $PLIST_PATH"
fi
trap - EXIT

# Reload into the current GUI session so variables apply immediately (and on future logins)
launchctl bootout "${GUI_DOMAIN}/${LABEL}" 2>/dev/null || true
launchctl bootstrap "$GUI_DOMAIN" "$PLIST_PATH"
"$HELPER_PATH"

echo ""
echo "Active now for newly launched GUI apps (restart already-open GUI apps to inherit)."
show_status
