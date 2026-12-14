#!/usr/bin/env bash
set -euo pipefail

target="${1:-venu445mm}"
case "$target" in
    venu445mm) output="bin/AIRFLD.PRG" ;;
    d2mach1) output="bin/d2mach1/AIRFLD.PRG" ;;
    *) echo "Usage: $0 [venu445mm|d2mach1]" >&2; exit 1 ;;
esac

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdk_dir="${GARMIN_SDK_HOME:-}"

if [[ -z "$sdk_dir" && -f "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg" ]]; then
    sdk_dir="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
fi

if [[ -n "$sdk_dir" ]]; then
    compiler="$sdk_dir/bin/monkeyc"
else
    compiler="$(command -v monkeyc || true)"
fi

if [[ -z "$compiler" || ! -x "$compiler" ]]; then
    echo "Connect IQ compiler not found. Install the SDK or set GARMIN_SDK_HOME." >&2
    exit 1
fi

key="${GARMIN_DEVELOPER_KEY:-}"
if [[ -z "$key" || ! -f "$key" ]]; then
    echo "Set GARMIN_DEVELOPER_KEY to your Garmin developer signing key." >&2
    exit 1
fi

mkdir -p "$project_dir/$(dirname "$output")"
cd "$project_dir"
"$compiler" -f monkey.jungle -o "$output" -d "$target" -y "$key" -r -w
echo "Built $project_dir/$output ($target)"
