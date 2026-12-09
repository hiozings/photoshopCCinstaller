#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/scripts/sharedFuncs.sh"

EXTRA_ARGS=("$@")

function main() {
    #print banner
    banner

    #read inputs
    read_input
    local answer=$?

    case "$answer" in

    1)
        echo "run photoshop CC Installation..."
        if is_windows; then
            echo -n "running native Windows installer..."
        else
            echo -n "using winetricks for component installation..."
        fi
        run_script "scripts/PhotoshopSetup.sh" "PhotoshopSetup.sh" "${EXTRA_ARGS[@]}"
        ;;
    2)
        echo -n "run adobe camera Raw installer"
        run_script "scripts/cameraRawInstaller.sh" "cameraRawInstaller.sh"
        ;;
    3)
        if is_windows; then
            echo "launch photoshop CC..."
            launch_windows_photoshop
        else
            echo "run winecfg..."
            echo -n "open virtualdrive configuration..."
            run_script "scripts/winecfg.sh" "winecfg.sh"
        fi
        ;;
    4)
        echo -n "uninstall photoshop CC ..."
        run_script "scripts/uninstaller.sh" "uninstaller.sh"
        ;;
    5)
        echo "exit setup..."
        exitScript
        ;;
    esac
}

function launch_windows_photoshop() {
    load_paths
    local ps_exe="$PS_INSTALL_DIR/Photoshop.exe"
    if [[ -f "$ps_exe" ]]; then
        echo "Launching $ps_exe ..."
        "$ps_exe" &
    else
        error2 "Photoshop.exe not found at $ps_exe. Please install Photoshop CC first."
    fi
}

#arguments: 1=script_path 2=script_name [extra args...]
function run_script() {
    local script_path="$SCRIPT_DIR/$1"
    local script_name="$2"
    shift 2

    wait_second 3
    if [ -f "$script_path" ];then
        echo "$script_path Found..."
        chmod +x "$script_path" 2>/dev/null || true
    else
        error2 "$script_name not Found..."
    fi
    (cd "$SCRIPT_DIR/scripts" && bash "$script_name" "$@")
}

function wait_second() {
    for (( i=0 ; i<$1 ; i++ ));do
        echo -n "."
        sleep 1
    done
    echo ""
}

function read_input() {
    while true ;do
        read -r -p "[choose an option]$ " choose
        if [[ "$choose" =~ ^[1-5]$ ]];then
            break
        fi
        warning2 "choose a number between 1 to 5"
    done

    return "$choose"
}

function exitScript() {
    echo "Good Bye :)"
}

function banner() {
    if is_windows; then
        clear 2>/dev/null || true
        cat <<'EOF'

  +========================================================================+
  |                  Photoshop CC v19 Installer (Windows)                  |
  +========================================================================+
  |                                                                        |
  |    1 - Install Photoshop CC v19                                        |
  |    2 - Install Adobe Camera Raw v12                                    |
  |    3 - Launch Photoshop CC                                             |
  |    4 - Uninstall Photoshop CC                                          |
  |    5 - Exit                                                            |
  |                                                                        |
  +========================================================================+

EOF
        return 0
    fi

    local banner_path="$SCRIPT_DIR/images/banner"
    if [ -f "$banner_path" ];then
        clear && echo ""
        cat "$banner_path"
        echo ""
    else
        error2 "banner not Found..."
    fi
    unset banner_path
}

main
