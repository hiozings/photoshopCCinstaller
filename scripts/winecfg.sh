#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1
source "$SCRIPT_DIR/sharedFuncs.sh"

function main() {
    if is_windows; then
        show_message2 "winecfg is only needed on Linux. On Windows, Photoshop CC runs natively without Wine."
        exit 0
    fi

    send_notification "Photoshop CC" "winecfg started" "photoshop"
    load_paths
    RESOURCES_PATH="$SCR_PATH/resources"
    WINE_PREFIX="$SCR_PATH/prefix"
    export WINEPREFIX="$WINE_PREFIX"
    winecfg
}

main
