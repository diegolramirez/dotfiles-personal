#!/usr/bin/env bash
set -euo pipefail

# Opt-in script for personal macOS hosts (never auto-run by `chezmoi apply`).
# Checks whether LibreDNS No Ads DoH is answering real DNS queries, to decide
# whether it is safe to (re)install libredns-noads-doh.mobileconfig.
# A plain ping is not enough: during outages the server answers ICMP while
# most DoH queries time out or return HTTP 403/504.

DOH_URL="https://doh.libredns.gr/noads"
DOH_HOST="doh.libredns.gr"
DOH_IP="116.202.176.26" # same bootstrap address as the mobileconfig
COUNT=10
DELAY=2
TIMEOUT=3

usage() {
  cat <<'EOF'
Usage: check-libredns.sh [options]

Send real DNS-over-HTTPS queries to LibreDNS No Ads and report how many succeed.
Connects to the bootstrap IP directly, so it works with or without the profile installed.

Exit status: 0 if every query succeeded, 1 otherwise.

Options:
  -c, --count N    Number of queries (default: 10)
  -h, --help       Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -c|--count)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        echo "Error: --count needs a positive integer" >&2
        exit 2
      fi
      COUNT="$2"
      shift 2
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

# RFC 8484 wire-format query: A record for apple.com, base64url without padding.
query="$(printf '\x00\x00\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x05apple\x03com\x00\x00\x01\x00\x01' \
  | base64 | tr '+/' '-_' | tr -d '=')"

ok=0
for ((i = 1; i <= COUNT; i++)); do
  result="$(curl -sS -m "$TIMEOUT" -o /dev/null \
    --resolve "${DOH_HOST}:443:${DOH_IP}" \
    -H 'accept: application/dns-message' \
    -w '%{http_code} %{time_total}' \
    "${DOH_URL}?dns=${query}" 2>/dev/null || true)"
  code="${result%% *}"
  if [[ "$code" == "200" ]]; then
    ok=$((ok + 1))
    printf '  %2d/%d  OK      %ss\n' "$i" "$COUNT" "${result##* }"
  elif [[ -z "$code" || "$code" == "000" ]]; then
    printf '  %2d/%d  FAIL    timeout (>%ss)\n' "$i" "$COUNT" "$TIMEOUT"
  else
    printf '  %2d/%d  FAIL    HTTP %s\n' "$i" "$COUNT" "$code"
  fi
  if ((i < COUNT)); then
    sleep "$DELAY"
  fi
done

echo
echo "LibreDNS No Ads: ${ok}/${COUNT} queries OK"
if ((ok == COUNT)); then
  echo "Healthy: safe to install macos/libredns-noads-doh.mobileconfig."
  exit 0
fi

echo "Unhealthy: keep the profile removed (System Settings → General → Device Management) and retry later."
exit 1
