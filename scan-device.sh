#!/usr/bin/env bash
#
# Find open TCP ports on devices you own or have permission to scan.
# Give it one or more IPv4 addresses or hostnames. By default it checks
# the 100 most common TCP ports. Use -p to check specific ports or ranges
# and have Nmap try to identify the services and versions running on them.
# This can help identify an unfamiliar device on your local network.
#
# Requires Bash and Nmap. On macOS, install Nmap with: brew install nmap
#
# Examples (replace 192.168.1.42 with your device's IP address):
#   bash scan-device.sh 192.168.1.42
#   bash scan-device.sh -p 56789,56790 192.168.1.42
#   bash scan-device.sh -h

set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: scan-device.sh [-p PORTS] HOST [HOST ...]' \
    '' \
    'Scan the 100 most common TCP ports on each IPv4 address or hostname.' \
    'Use -p to scan only the listed TCP ports and identify their services.' \
    'PORTS accepts individual numbers, ranges, or comma-separated lists.' \
    '' \
    'Examples:' \
    '  scan-device.sh 192.168.1.42 192.168.1.43' \
    '  scan-device.sh -p 56789,56790 192.168.1.42' \
    '  scan-device.sh -p 80,443,8008-8009 tv.local'
}

fail() {
  printf 'Error: %s\n' "$1" >&2
  exit 2
}

ports=''
while getopts ':hp:' option; do
  case "$option" in
    h) usage; exit 0 ;;
    p)
      ports=$OPTARG
      if [[ ! $ports =~ ^[0-9]+(-[0-9]+)?(,[0-9]+(-[0-9]+)?)*$ ]]; then
        fail 'Use a list of TCP ports or ranges, such as 80,443,8008-8009.'
      fi
      ;;
    :) fail "Option -$OPTARG needs a value." ;;
    \?) fail "Unknown option -$OPTARG. Use -h for help." ;;
  esac
done
shift "$((OPTIND - 1))"

(( $# > 0 )) || fail 'Specify at least one IPv4 address or hostname. Use -h for help.'
for host in "$@"; do
  if [[ ! $host =~ ^[[:alnum:]][[:alnum:].-]*$ ]] ||
    [[ $host =~ ^[0-9.-]+$ && $host == *-* ]]; then
    fail "Invalid target '$host'. Supply individual IPv4 addresses or hostnames."
  fi
done

command -v nmap >/dev/null 2>&1 || fail 'Nmap is required. On macOS with Homebrew, run brew install nmap.'

# TCP connect scanning works without sudo. Skip host discovery for known targets.
options=(-sT -Pn -n --open --reason)
if [[ -n $ports ]]; then
  options+=(-p "$ports" -sV --version-light)
else
  options+=(--top-ports 100)
fi

exec nmap "${options[@]}" "$@"
