
function is_windows() {
    case "$(uname -s 2>/dev/null)" in
        CYGWIN*|MINGW*|MSYS*|Windows_NT*)
            return 0
            ;;
    esac
    if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" || "$OSTYPE" == "win32" ]]; then
        return 0
    fi
    return 1
}

function to_win_path() {
    local p="$1"
    if command -v cygpath &>/dev/null; then
        cygpath -w "$p"
    else
        echo "$p"
    fi
}

function to_unix_path() {
    local p="$1"
    p="${p//$'\r'/}"
    if [[ -z "$p" ]]; then
        echo ""
        return 0
    fi
    if command -v cygpath &>/dev/null; then
        cygpath -u "$p"
    else
        echo "${p//\\//}"
    fi
}

function get_win_userprofile() {
    if [[ -n "${USERPROFILE:-}" ]]; then
        to_unix_path "$USERPROFILE"
    else
        echo "$HOME"
    fi
}

function get_win_appdata() {
    if [[ -n "${APPDATA:-}" ]]; then
        to_unix_path "$APPDATA"
    else
        echo "$(get_win_userprofile)/AppData/Roaming"
    fi
}

function send_notification() {
    local title="$1"
    local message="$2"
    local icon="${3:-photoshop}"
    if ! is_windows && command -v notify-send &>/dev/null; then
        notify-send "$title" "$message" -i "$icon" 2>/dev/null || true
    fi
}

function get_md5() {
    local filepath="$1"
    if command -v md5sum &>/dev/null; then
        md5sum "$filepath" | awk '{print $1}' | tr -d '\\\r\n' | tr '[:upper:]' '[:lower:]'
    elif is_windows && command -v powershell.exe &>/dev/null; then
        local win_path
        win_path="$(to_win_path "$filepath")"
        MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
            "(Get-FileHash -LiteralPath '$win_path' -Algorithm MD5).Hash.ToLower()" | tr -d '\r\n'
    else
        error "md5sum is not available to verify file integrity"
    fi
}

function run_windows_exe() {
    local exe_path="$1"
    local win_exe
    win_exe="$(to_win_path "$exe_path")"

    if command -v powershell.exe &>/dev/null; then
        local escaped_exe="${win_exe//\'/\'\'}"
        MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
            "\$p = Start-Process -FilePath '${escaped_exe}' -Wait -PassThru; if (\$null -ne \$p) { exit \$p.ExitCode } else { exit 0 }"
        return $?
    else
        "$exe_path"
        return $?
    fi
}

function create_windows_shortcut() {
    local shortcut_path="$1"
    local target_exe="$2"
    local work_dir="$3"
    local description="${4:-Adobe Photoshop CC v19}"

    if ! command -v powershell.exe &>/dev/null; then
        warning "powershell.exe not found; skipping shortcut creation at $shortcut_path"
        return 1
    fi

    local win_lnk win_target win_workdir
    win_lnk="$(to_win_path "$shortcut_path")"
    win_target="$(to_win_path "$target_exe")"
    win_workdir="$(to_win_path "$work_dir")"

    local esc_lnk="${win_lnk//\'/\'\'}"
    local esc_target="${win_target//\'/\'\'}"
    local esc_workdir="${win_workdir//\'/\'\'}"
    local esc_desc="${description//\'/\'\'}"

    MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
        "\$ws = New-Object -ComObject WScript.Shell; \$sc = \$ws.CreateShortcut('${esc_lnk}'); \$sc.TargetPath = '${esc_target}'; \$sc.WorkingDirectory = '${esc_workdir}'; \$sc.IconLocation = '${esc_target},0'; \$sc.Description = '${esc_desc}'; \$sc.Save()"
}

function detect_ps_install_dir() {
    local user_profile
    user_profile="$(get_win_userprofile)"

    local candidates=(
        "$SCR_PATH/PhotoshopSE"
        "$SCR_PATH"
        "$user_profile/PhotoshopSE"
    )

    local dir
    for dir in "${candidates[@]}"; do
        if [[ -f "$dir/Photoshop.exe" ]]; then
            PS_INSTALL_DIR="$dir"
            show_message "Photoshop installation detected at: $PS_INSTALL_DIR"
            return 0
        fi
    done

    warning "Could not automatically find Photoshop.exe in default locations."
    local input_dir=""
    read -r -p "Enter the Photoshop installation directory [default: $(to_win_path "$user_profile/PhotoshopSE")]: " input_dir
    if [[ -z "$input_dir" ]]; then
        PS_INSTALL_DIR="$user_profile/PhotoshopSE"
    else
        PS_INSTALL_DIR="$(to_unix_path "$input_dir")"
    fi

    if [[ ! -f "$PS_INSTALL_DIR/Photoshop.exe" ]]; then
        warning "Photoshop.exe was not found in $PS_INSTALL_DIR"
    fi
}

#has two modes: [pkgName] [mode=summary]
function package_installed() {
    command -v "$1" &>/dev/null
    local pkginstalled="$?"

    if [ "${2:-}" == "summary" ];then
        if [ "$pkginstalled" -eq 0 ];then
            echo "true"
        else
            echo "false"
        fi
    else
        if [ "$pkginstalled" -eq 0 ];then
            show_message "package\033[1;36m $1\e[0m is installed..."
        else
            warning "package\033[1;33m $1\e[0m is not installed.\nplease make sure it's already installed"
            ask_question "would you continue?" "N"
            if [ "$question_result" == "no" ];then
                echo "exit..."
                exit 5
            fi
        fi
    fi
}

function setup_log() {
    if [[ -n "${SCR_PATH:-}" && -d "$SCR_PATH" ]]; then
        echo -e "$(date) : $*" >> "$SCR_PATH/setuplog.log"
    fi
}

function show_message() {
    echo -e "$@"
    setup_log "$@"
}

function error() {
    echo -e "\033[1;31merror:\e[0m $@"
    setup_log "$@"
    exit 1
}

function error2() {
    echo -e "\033[1;31merror:\e[0m $@"
    exit 1
}

function warning() {
    echo -e "\033[1;33mWarning:\e[0m $@"
    setup_log "$@"
}

function warning2() {
    echo -e "\033[1;33mWarning:\e[0m $@"
}

function show_message2() {
    echo -e "$@"
}

function launcher_windows() {
    local launcher_dest="$SCR_PATH/launcher"
    rmdir_if_exist "$launcher_dest"

    local ps_exe="$PS_INSTALL_DIR/Photoshop.exe"
    local win_ps_exe
    win_ps_exe="$(to_win_path "$ps_exe")"

    # Create Windows batch launcher
    cat > "$launcher_dest/photoshop.bat" <<EOF
@echo off
start "" "${win_ps_exe}" %*
EOF

    # Create Git Bash launcher
    cat > "$launcher_dest/launcher.sh" <<EOF
#!/usr/bin/env bash
exec "${ps_exe}" "\$@"
EOF
    chmod +x "$launcher_dest/launcher.sh" 2>/dev/null || true

    # Copy icon for reference if available
    local entry_icon="../images/AdobePhotoshop-icon.png"
    if [[ -f "$entry_icon" ]]; then
        cp "$entry_icon" "$launcher_dest/" 2>/dev/null || true
    fi

    # Create Desktop and Start Menu shortcuts
    local desktop_dir startmenu_dir
    desktop_dir="$(get_win_userprofile)/Desktop"
    startmenu_dir="$(get_win_appdata)/Microsoft/Windows/Start Menu/Programs"

    if [[ -d "$desktop_dir" ]]; then
        show_message "creating Desktop shortcut..."
        create_windows_shortcut "$desktop_dir/Photoshop CC.lnk" "$ps_exe" "$PS_INSTALL_DIR" "Adobe Photoshop CC v19" \
            || warning "could not create Desktop shortcut"
    fi

    if [[ -d "$startmenu_dir" ]]; then
        show_message "creating Start Menu shortcut..."
        create_windows_shortcut "$startmenu_dir/Photoshop CC.lnk" "$ps_exe" "$PS_INSTALL_DIR" "Adobe Photoshop CC v19" \
            || warning "could not create Start Menu shortcut"
    fi

    show_message "Windows launcher and shortcuts created..."
}

function launcher() {
    if is_windows; then
        launcher_windows
        return 0
    fi

    #create launcher script
    local launcher_path="$PWD/launcher.sh"
    local launcher_dest="$SCR_PATH/launcher"
    rmdir_if_exist "$launcher_dest"

    if [ -f "$launcher_path" ];then
        show_message "launcher.sh detected..."

        cp "$launcher_path" "$launcher_dest" || error "can't copy launcher"

        sed -i "s|pspath|$SCR_PATH|g" "$launcher_dest/launcher.sh" && sed -i "s|pscache|$CACHE_PATH|g" "$launcher_dest/launcher.sh" || error "can't edit launcher script"

        chmod +x "$SCR_PATH/launcher/launcher.sh" || error "can't chmod launcher script"
    else
        error "launcher.sh Not Found"
    fi

    #create desktop entry
    local desktop_entry="$PWD/photoshop.desktop"
    local desktop_entry_dir="$HOME/.local/share/applications"
    local desktop_entry_dest="$desktop_entry_dir/photoshop.desktop"

    mkdir -p "$desktop_entry_dir"

    if [ -f "$desktop_entry" ];then
        show_message "desktop entry detected..."

        #delete desktop entry if exists
        if [ -f "$desktop_entry_dest" ];then
            show_message "desktop entry exist deleted..."
            rm "$desktop_entry_dest"
        fi
        cp "$desktop_entry" "$desktop_entry_dest" || error "can't copy desktop entry"
        sed -i "s|pspath|$SCR_PATH|g" "$desktop_entry_dest" || error "can't edit desktop entry"
    else
        error "desktop entry Not Found"
    fi

    #change photoshop icon of desktop entry
    local entry_icon="../images/AdobePhotoshop-icon.png"
    local launch_icon="$launcher_dest/AdobePhotoshop-icon.png"

    cp "$entry_icon" "$launcher_dest" || error "can't copy icon image"
    sed -i "s|photoshopicon|$launch_icon|g" "$desktop_entry_dest" || error "can't edit desktop entry"
    sed -i "s|photoshopicon|$launch_icon|g" "$launcher_dest/launcher.sh" || error "can't edit launcher script"

    #create photoshop command
    show_message "create photoshop command..."
    if [ -f "/usr/local/bin/photoshop" ] || [ -L "/usr/local/bin/photoshop" ];then
        show_message "photoshop command exist deleted..."
        sudo rm "/usr/local/bin/photoshop"
    fi
    sudo mkdir -p "/usr/local/bin"
    sudo ln -s "$SCR_PATH/launcher/launcher.sh" "/usr/local/bin/photoshop" || error "can't create photoshop command"

    unset desktop_entry desktop_entry_dest launcher_path launcher_dest
}

function set_dark_mod() {
    echo " " >> "$WINE_PREFIX/user.reg"
    local colorarray=(
        '[Control Panel\\Colors] 1491939580'
        '#time=1d2b2fb5c69191c'
        '"ActiveBorder"="49 54 58"'
        '"ActiveTitle"="49 54 58"'
        '"AppWorkSpace"="60 64 72"'
        '"Background"="49 54 58"'
        '"ButtonAlternativeFace"="200 0 0"'
        '"ButtonDkShadow"="154 154 154"'
        '"ButtonFace"="49 54 58"'
        '"ButtonHilight"="119 126 140"'
        '"ButtonLight"="60 64 72"'
        '"ButtonShadow"="60 64 72"'
        '"ButtonText"="219 220 222"'
        '"GradientActiveTitle"="49 54 58"'
        '"GradientInactiveTitle"="49 54 58"'
        '"GrayText"="155 155 155"'
        '"Hilight"="119 126 140"'
        '"HilightText"="255 255 255"'
        '"InactiveBorder"="49 54 58"'
        '"InactiveTitle"="49 54 58"'
        '"InactiveTitleText"="219 220 222"'
        '"InfoText"="159 167 180"'
        '"InfoWindow"="49 54 58"'
        '"Menu"="49 54 58"'
        '"MenuBar"="49 54 58"'
        '"MenuHilight"="119 126 140"'
        '"MenuText"="219 220 222"'
        '"Scrollbar"="73 78 88"'
        '"TitleText"="219 220 222"'
        '"Window"="35 38 41"'
        '"WindowFrame"="49 54 58"'
        '"WindowText"="219 220 222"'
    )
    for i in "${colorarray[@]}";do
        echo "$i" >> "$WINE_PREFIX/user.reg"
    done
    show_message "set dark mode for wine..."
    unset colorarray
}

function export_var() {
    export WINEPREFIX="$WINE_PREFIX"
    show_message "wine variables exported..."
}

#parameters is [PATH] [CheckSum] [URL] [FILE NAME]
function download_component() {
    local filepath="$1"
    local expected_md5="$2"
    local url="$3"
    local filename="$4"
    local tout=0

    while true;do
        if [ "$tout" -ge 3 ];then
            error "sorry something went wrong during download $filename"
        fi
        if [ -f "$filepath" ];then
            local FILE_ID
            FILE_ID="$(get_md5 "$filepath")"
            if [ "$FILE_ID" == "$expected_md5" ];then
                show_message "\033[1;36m$filename\e[0m detected"
                return 0
            else
                show_message "md5 is not match"
                rm -f "$filepath"
            fi
        else
            show_message "downloading $filename ..."
            local ariapkg curlpkg wgetpkg
            ariapkg="$(package_installed aria2c "summary")"
            curlpkg="$(package_installed curl "summary")"
            wgetpkg="$(package_installed wget "summary")"

            if [ "$ariapkg" == "true" ];then
                show_message "using aria2c to download $filename"
                aria2c -c -x 8 -d "$CACHE_PATH" -o "$filename" "$url"

                if [ $? -eq 0 ];then
                    send_notification "Photoshop CC" "$filename download completed" "download"
                fi

            elif [ "$curlpkg" == "true" ];then
                show_message "using curl to download $filename"
                curl -L "$url" -o "$filepath"

                if [ $? -eq 0 ];then
                    send_notification "Photoshop CC" "$filename download completed" "download"
                fi
            elif [ "$wgetpkg" == "true" ];then
                show_message "using wget to download $filename"
                wget --no-check-certificate "$url" -O "$filepath"

                if [ $? -eq 0 ];then
                    send_notification "Photoshop CC" "$filename download completed" "download"
                fi
            elif is_windows && command -v powershell.exe &>/dev/null;then
                show_message "using PowerShell to download $filename"
                local win_out
                win_out="$(to_win_path "$filepath")"
                local esc_out="${win_out//\'/\'\'}"
                local esc_url="${url//\'/\'\'}"
                MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
                    "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; \$ProgressPreference = 'SilentlyContinue'; Invoke-WebRequest -Uri '${esc_url}' -OutFile '${esc_out}'"
            else
                error "no download tool (aria2c, curl, wget) found"
            fi
            ((tout++))
        fi
    done
}

function rmdir_if_exist() {
    if [ -d "$1" ];then
        rm -rf "$1"
        show_message "\033[0;36m$1\e[0m directory exists deleting it..."
    fi
    mkdir -p "$1"
    show_message "create\033[0;36m $1\e[0m directory..."
}

function resolve_path() {
    local target="$1"
    if is_windows; then
        target="$(to_unix_path "$target")"
    fi
    if readlink -m "$target" &>/dev/null; then
        readlink -m "$target"
    elif readlink -f "$target" &>/dev/null; then
        readlink -f "$target"
    else
        echo "$target"
    fi
}

function check_arg() {
    local dashd=0
    local dashc=0
    OPTIND=1
    while getopts "hd:c:" OPTION; do
        case $OPTION in
        d)
            PARAMd="$OPTARG"
            SCR_PATH="$(resolve_path "$PARAMd")"

            dashd=1
            echo "install path is $SCR_PATH"
            ;;
        c)
            PARAMc="$OPTARG"
            CACHE_PATH="$(resolve_path "$PARAMc")"
            dashc=1
            echo "cache is $CACHE_PATH"
            ;;
        h)
            usage
            exit 0
            ;;
        *)
            echo "wrong argument"
            exit 1
            ;;
        esac
    done
    shift $((OPTIND - 1))

    if [[ $# != 0 ]];then
        usage
        error2 "unknown argument"
    fi

    if [[ $dashd != 1 ]] ;then
        echo "-d not defined, default directory used..."
        SCR_PATH="$HOME/.photoshopCCV19"
    fi

    if [[ $dashc != 1 ]];then
        echo "-c not defined, default directory used..."
        CACHE_PATH="$HOME/.cache/photoshopCCV19"
    fi
}

function is64() {
    local arch
    arch="$(uname -m 2>/dev/null || echo unknown)"
    local is_64bit=0

    if [[ "$arch" == "x86_64" || "$arch" == "amd64" || "$arch" == "AMD64" ]]; then
        is_64bit=1
    elif is_windows; then
        if [[ "${PROCESSOR_ARCHITECTURE:-}" == "AMD64" || "${PROCESSOR_ARCHITEW6432:-}" == "AMD64" || "${PROCESSOR_ARCHITECTURE:-}" == "ARM64" ]]; then
            is_64bit=1
        fi
    fi

    if [ "$is_64bit" -ne 1 ];then
        warning "your OS is not 64 bit"
        read -r -p "Would you continue? [N/y] " response
        if [[ ! "$response" =~ ^([yY][eE][sS]|[yY])$ ]];then
           echo "Good Bye!"
           exit 0
        fi
    fi
    show_message "is64 checked..."
}

#parameters [Message] [default flag [Y/N]]
function ask_question() {
    question_result=""
    local yes_re no_re
    yes_re="$(locale yesexpr 2>/dev/null || true)"
    no_re="$(locale noexpr 2>/dev/null || true)"
    [[ -z "$yes_re" ]] && yes_re='^[yY]([eE][sS])?$'
    [[ -z "$no_re" ]] && no_re='^[nN]([oO])?$'

    if [ "$2" == "Y" ];then
        read -r -p "$1 [Y/n] " response
        if [[ -n "$response" && "$response" =~ $no_re ]];then
            question_result="no"
        else
            question_result="yes"
        fi
    elif [ "$2" == "N" ];then
        read -r -p "$1 [N/y] " response
        if [[ -n "$response" && "$response" =~ $yes_re ]];then
            question_result="yes"
        else
            question_result="no"
        fi
    fi
}

function usage() {
    echo "USAGE: [-c cache directory] [-d installation directory]"
}

function save_paths() {
    local datafile="$HOME/.psdata.txt"
    {
        echo "$SCR_PATH"
        echo "$CACHE_PATH"
        if [[ -n "${PS_INSTALL_DIR:-}" ]]; then
            echo "$PS_INSTALL_DIR"
        fi
    } > "$datafile"
    unset datafile
}

function load_paths() {
    local datafile="$HOME/.psdata.txt"
    if [[ ! -f "$datafile" ]]; then
        error2 "Photoshop installation metadata ($datafile) not found. Please install Photoshop first."
    fi
    SCR_PATH="$(sed -n '1p' "$datafile" | tr -d '\r')"
    CACHE_PATH="$(sed -n '2p' "$datafile" | tr -d '\r')"
    PS_INSTALL_DIR="$(sed -n '3p' "$datafile" | tr -d '\r')"

    if is_windows; then
        [[ -n "$SCR_PATH" ]] && SCR_PATH="$(to_unix_path "$SCR_PATH")"
        [[ -n "$CACHE_PATH" ]] && CACHE_PATH="$(to_unix_path "$CACHE_PATH")"
        [[ -n "$PS_INSTALL_DIR" ]] && PS_INSTALL_DIR="$(to_unix_path "$PS_INSTALL_DIR")"
        if [[ -z "$PS_INSTALL_DIR" ]]; then
            PS_INSTALL_DIR="$(get_win_userprofile)/PhotoshopSE"
        fi
    fi
    unset datafile
}
