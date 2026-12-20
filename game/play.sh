#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -x .godot-bin/Godot_v4.8-stable_linux.x86_64 ]; then
    exec godot --path . "$@"
fi
exec .godot-bin/Godot_v4.8-stable_linux.x86_64 --path . "$@"
