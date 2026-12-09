#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1
source "$SCRIPT_DIR/sharedFuncs.sh"

function main() {
    load_paths

    if is_windows; then
        check_ps_installed_windows
        mkdir -p "$CACHE_PATH"
        install_cameraRaw_windows
        return 0
    fi

    WINE_PREFIX="$SCR_PATH/prefix"

    #resources will be remove after installation
    RESOURCES_PATH="$SCR_PATH/resources"

    check_ps_installed

    export_var
    install_cameraRaw
}

function check_ps_installed() {
    ([ -d "$SCR_PATH" ] && [ -d "$CACHE_PATH" ] && [ -d "$WINE_PREFIX" ] && show_message2 "photoshop installed") || error2 "photoshop not found you should install photoshop first"
}

function check_ps_installed_windows() {
    if [ -d "$PS_INSTALL_DIR" ] && [ -f "$PS_INSTALL_DIR/Photoshop.exe" ]; then
        show_message2 "photoshop installed at $PS_INSTALL_DIR"
    elif [ -d "$SCR_PATH" ]; then
        warning2 "Photoshop.exe not found in $PS_INSTALL_DIR, continuing anyway..."
    else
        error2 "photoshop not found, you should install photoshop first"
    fi
}

function install_cameraRaw() {
    local filename="CameraRaw_12_2_1.exe"
    local filemd5="b6a6b362e0c159be5ba1d0eb1ebd0054"
    local filelink="https://download.adobe.com/pub/adobe/photoshop/cameraraw/win/12.x/CameraRaw_12_2_1.exe"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    echo "===============| Adobe Camera Raw v12 |===============" >> "$SCR_PATH/wine-error.log"
    show_message2 "Adobe Camera Raw v12 installation..."

    wine "$filepath" &>> "$SCR_PATH/wine-error.log" || error2 "sorry something went wrong during Adobe Camera Raw v12 installation"

    send_notification "Photoshop CC" "Adobe Camera Raw v12 installed successfully" "photoshop"
    show_message2 "Adobe Camera Raw v12 installed..."
    unset filename filemd5 filelink filepath
}

function install_cameraRaw_windows() {
    local filename="CameraRaw_12_2_1.exe"
    local filemd5="b6a6b362e0c159be5ba1d0eb1ebd0054"
    local filelink="https://download.adobe.com/pub/adobe/photoshop/cameraraw/win/12.x/CameraRaw_12_2_1.exe"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    show_message2 "Adobe Camera Raw v12 installation..."
    run_windows_exe "$filepath" || error2 "sorry something went wrong during Adobe Camera Raw v12 installation"

    show_message2 "Adobe Camera Raw v12 installed..."
    unset filename filemd5 filelink filepath
}

main
