#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# recent-files.sh - List files created or modified within a recent time window.
#
# Requirements: Bash, date, find, and either macOS or GNU stat.
# Works on macOS, Raspberry Pi OS, and other Linux distributions with these tools.
# Creation mode skips files whose filesystem does not report a birth timestamp.
# A scan starting at / skips /proc.
#
# Examples:
#   ./recent-files.sh                    # Created in the last 24 hours here
#   ./recent-files.sh -t 4 /             # Created in the last 4 hours under /
#   ./recent-files.sh -m -t 4 /          # Modified in the last 4 hours under /
#   ./recent-files.sh -c -m -t 4 /       # Modified: -m appears last
#   ./recent-files.sh -m -c -t 4 /       # Created: -c appears last

usage() {
    printf 'Usage: %s [-t HOURS] [-c] [-m] [DIRECTORY]\n' "${0##*/}"
    printf '  -t HOURS  Look back this many whole hours (default: 24)\n'
    printf '  -c        Match by creation time (default)\n'
    printf '  -m        Match by modification time\n'
    printf '  -h        Show this help\n'
    printf '\nIf both -c and -m are given, the last one wins.\n'
}

hours=24
timestamp_kind=creation

while getopts ':t:cmh' option; do
    case "$option" in
        t) hours=$OPTARG ;;
        c) timestamp_kind=creation ;;
        m) timestamp_kind=modification ;;
        h) usage; exit 0 ;;
        :) printf 'Option -%s requires a value.\n' "$OPTARG" >&2; exit 2 ;;
        \?) printf 'Unknown option -%s.\n' "$OPTARG" >&2; usage >&2; exit 2 ;;
    esac
done
shift "$((OPTIND - 1))"

if [[ ! $hours =~ ^[0-9]{1,9}$ ]] || (( 10#$hours == 0 )); then
    printf 'HOURS must be a positive whole number of up to nine digits.\n' >&2
    exit 2
fi

if (( $# > 1 )); then
    usage >&2
    exit 2
fi

directory=${1:-.}
now=$(date +%s) || exit 1
cutoff=$((now - 10#$hours * 3600))

case "$directory" in
    /*) ;;
    *) directory="./$directory" ;;
esac

# Select the stat syntax once, before walking the directory.
if stat --version >/dev/null 2>&1; then
    stat_option=-c
    creation_format=%W
    modification_format=%Y
elif stat -f %m -- . >/dev/null 2>&1; then
    stat_option=-f
    creation_format=%B
    modification_format=%m
else
    printf 'This script requires GNU or macOS-compatible stat.\n' >&2
    exit 1
fi

timestamp_format=$creation_format
if [[ $timestamp_kind == modification ]]; then
    timestamp_format=$modification_format
fi

find "$directory" -path /proc -prune -o -type f -exec bash -c '
    cutoff=$1
    now=$2
    timestamp_kind=$3
    stat_option=$4
    timestamp_format=$5
    shift 5

    status=0
    for file do
        if ! timestamp=$(stat "$stat_option" "$timestamp_format" -- "$file"); then
            status=1
            continue
        fi

        # Skip missing creation timestamps (zero or negative).
        if [[ $timestamp_kind == creation ]] && (( timestamp <= 0 )); then
            continue
        fi

        if (( timestamp >= cutoff && timestamp <= now )); then
            printf "%s\n" "$file"
        fi
    done
    exit "$status"
' bash "$cutoff" "$now" "$timestamp_kind" "$stat_option" "$timestamp_format" {} +
