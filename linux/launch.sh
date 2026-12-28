#!/bin/sh
# Starts the program of this name in bin/ with the libraries that came with it. In the engine
# bundle for the app's setup, which runs without Docker; bun scripts/publish-engine-linux.ts
# puts a copy next to bin/ for each program.
dir="$(dirname "$(readlink -f "$0")")"
LD_LIBRARY_PATH="$dir/lib" exec "$dir/bin/$(basename "$0")" "$@"
