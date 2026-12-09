#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1
source "$SCRIPT_DIR/sharedFuncs.sh"

main() {
    send_notification "Photoshop CC" "photoshop uninstaller started" "photoshop"

    ask_question "you are uninstalling photoshop cc v19 are you sure?" "N"
    if [ "$question_result" == "no" ];then
        echo "Ok good Bye :)"
        exit 0
    fi

    if is_windows; then
        uninstall_windows
    else
        uninstall_linux
    fi

    #delete cache directory
    if [ -d "$CACHE_PATH" ];then
        echo "--------------------------------"
        echo "all downloaded components are in cache directory and you can use them for photoshop installation next time without wasting internet traffic"
        echo -e "your cache directory is \033[1;36m$CACHE_PATH\e[0m"
        echo "--------------------------------"
        ask_question "would you delete cache directory?" "N"
        if [ "$question_result" == "yes" ];then
            rm -rf "$CACHE_PATH" || error2 "couldn't remove cache directory"
            show_message2 "cache directory removed."
        else
            echo "nice, you can use downloaded data later for photoshop installation"
        fi
    else
        echo "cache directory Not Found!"
    fi
}

uninstall_windows() {
    #remove Photoshop installation directory
    if [ -n "${PS_INSTALL_DIR:-}" ] && [ -d "$PS_INSTALL_DIR" ]; then
        if [ -f "$PS_INSTALL_DIR/unins000.exe" ]; then
            echo "running Photoshop uninstaller..."
            run_windows_exe "$PS_INSTALL_DIR/unins000.exe" || warning2 "uninstaller returned non-zero exit code"
        elif [ -f "$PS_INSTALL_DIR/Uninstall.exe" ]; then
            echo "running Photoshop uninstaller..."
            run_windows_exe "$PS_INSTALL_DIR/Uninstall.exe" || warning2 "uninstaller returned non-zero exit code"
        fi

        if [ -d "$PS_INSTALL_DIR" ]; then
            echo "removing photoshop installation directory ($PS_INSTALL_DIR)..."
            rm -rf "$PS_INSTALL_DIR" || error2 "couldn't remove photoshop installation directory"
        fi
    else
        echo "photoshop installation directory Not Found!"
    fi

    #remove installer data/launcher directory
    if [ -d "$SCR_PATH" ];then
        echo "removing photoshop data directory ($SCR_PATH)..."
        rm -rf "$SCR_PATH" || error2 "couldn't remove photoshop data directory"
    else
        echo "photoshop data directory Not Found!"
    fi

    #remove Desktop and Start Menu shortcuts
    local desktop_lnk startmenu_lnk
    desktop_lnk="$(get_win_userprofile)/Desktop/Photoshop CC.lnk"
    startmenu_lnk="$(get_win_appdata)/Microsoft/Windows/Start Menu/Programs/Photoshop CC.lnk"

    if [ -f "$desktop_lnk" ]; then
        echo "removing Desktop shortcut..."
        rm -f "$desktop_lnk" || warning2 "couldn't remove Desktop shortcut"
    fi

    if [ -f "$startmenu_lnk" ]; then
        echo "removing Start Menu shortcut..."
        rm -f "$startmenu_lnk" || warning2 "couldn't remove Start Menu shortcut"
    fi
}

uninstall_linux() {
    CMD_PATH="/usr/local/bin/photoshop"
    ENTRY_PATH="$HOME/.local/share/applications/photoshop.desktop"

    #remove photoshop directory
    if [ -d "$SCR_PATH" ];then
        echo "remove photoshop directory..."
        rm -rf "$SCR_PATH" || error2 "couldn't remove photoshop directory"
        sleep 4
    else
        echo "photoshop directory Not Found!"
    fi

    #Unlink command
    if [ -L "$CMD_PATH" ];then
        echo "remove launcher command..."
        sudo unlink "$CMD_PATH" || error2 "couldn't remove launcher command"
    else
        echo "launcher command Not Found!"
    fi

    #delete desktop entry
    if [ -f "$ENTRY_PATH" ];then
        echo "remove desktop entry...."
        echo "$SCR_PATH"
        rm "$ENTRY_PATH" || error2 "couldn't remove desktop entry"
    else
        echo "desktop entry Not Found!"
    fi
}

load_paths
main
