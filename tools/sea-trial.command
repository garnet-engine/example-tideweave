#!/bin/sh
# Open a throwaway practice voyage with the packaged macOS player.
set -eu
tools=$(CDPATH= cd "$(dirname "$0")" && pwd)
game="$tools/../.garnet/dist/Tideweave.app/Contents/MacOS/Tideweave"
if [ ! -x "$game" ]; then
    echo 'Build the archipelago release first. See the Tideweave README.' >&2
    exit 1
fi
trial=${1-}
if [ -z "$trial" ]; then
    printf '%s\n' 'Tideweave   /   Sailing practice' '' \
        '1   Wind and trim       W to sail, A/D to steer, Z/X to trim' \
        '2   Breaking waves      Hold W + Shift from the start, release Shift to reef' \
        '3   Right the paraw     E to climb, E for the rope, cross and lean' \
        '4   Shark encounter     Take the fast reach or dodge as the shark turns in' ''
    printf 'Choose 1–4 or press Return to cancel   '
    read -r trial
fi
case "$trial" in
    1|wind)     name=wind ;;
    2|storm)    name=storm ;;
    3|recovery) name=recovery ;;
    4|shark)    name=shark ;;
    '') exit 0 ;;
    *) echo 'Choose wind, storm, recovery or shark.' >&2; exit 2 ;;
esac
session=$(mktemp -d "${TMPDIR:-/tmp}/tideweave-$name.XXXXXX")
trap 'rm -rf "$session"' EXIT
mkdir "$session/saves"
cp "$tools/trials/$name.json" "$session/saves/voyage.json"
export TIDEWEAVE_SAVE_DIR="$session"
unset GARNET_PROJECT GARNET_SCENE GARNET_SCENE_SOURCE
"$game"
