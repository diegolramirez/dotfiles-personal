#!/usr/bin/env bash
set -euo pipefail

# Opt-in script for personal macOS hosts (never auto-run by `chezmoi apply`).
# Enables the macOS Application Firewall (inbound) and stealth mode via socketfilterfw.

FW="/usr/libexec/ApplicationFirewall/socketfilterfw"
ACTION="enable"
DRY_RUN=false

usage() {
  cat <<'EOF'
Usage: enable-firewall.sh [options]

Enable (or inspect/disable) the macOS Application Firewall and stealth mode.
Intended for personal Macs only; requires sudo when changing state.

Options:
  --status       Show current firewall & stealth mode state (no sudo)
  --disable      Disable firewall and stealth mode (requires sudo)
  -n, --dry-run  Print planned commands without running sudo
  -h, --help     Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --status)
      ACTION="status"
      shift
      ;;
    --disable)
      ACTION="disable"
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

if [[ ! -x "$FW" ]]; then
  echo "Error: socketfilterfw not found at $FW" >&2
  exit 1
fi

show_status() {
  "$FW" --getglobalstate
  "$FW" --getstealthmode
}

if [[ "$ACTION" == "status" ]]; then
  show_status
  exit 0
fi

current_global="$("$FW" --getglobalstate)"
current_stealth="$("$FW" --getstealthmode)"

if [[ "$ACTION" == "enable" ]]; then
  if [[ "$current_global" == *"enabled"* && "$current_stealth" == *"on"* ]]; then
    echo "macOS Application Firewall and stealth mode are already enabled."
    show_status
    exit 0
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] Would run:"
    echo "  sudo $FW --setglobalstate on"
    echo "  sudo $FW --setstealthmode on"
    exit 0
  fi

  sudo "$FW" --setglobalstate on
  sudo "$FW" --setstealthmode on
  show_status
  exit 0
fi

if [[ "$ACTION" == "disable" ]]; then
  if [[ "$current_global" == *"disabled"* && "$current_stealth" == *"off"* ]]; then
    echo "macOS Application Firewall and stealth mode are already disabled."
    show_status
    exit 0
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] Would run:"
    echo "  sudo $FW --setstealthmode off"
    echo "  sudo $FW --setglobalstate off"
    exit 0
  fi

  sudo "$FW" --setstealthmode off
  sudo "$FW" --setglobalstate off
  show_status
  exit 0
fi
