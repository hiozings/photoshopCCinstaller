#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1
source "$SCRIPT_DIR/sharedFuncs.sh"

function main() {
    mkdir -p "$SCR_PATH"
    mkdir -p "$CACHE_PATH"

    setup_log "================| script executed |================"

    is64

    RESOURCES_PATH="$SCR_PATH/resources"

    if is_windows; then
        main_windows
        return 0
    fi

    #make sure wine and winetricks package is already installed
    package_installed wine
    package_installed wine64
    package_installed md5sum
    package_installed winetricks

    WINE_PREFIX="$SCR_PATH/prefix"

    #create new wine prefix for photoshop
    rmdir_if_exist "$WINE_PREFIX"

    #export necessary variable for wine
    export_var

    #config wine prefix and install mono and gecko automatic
    echo -e "\033[1;93mplease install mono and gecko packages then click on OK button, do not change Windows version from Windows 7\e[0m"
    winecfg 2> "$SCR_PATH/wine-error.log"
    if [ $? -eq 0 ];then
        show_message "prefix configured..."
        sleep 5
    else
        error "prefix config failed :("
    fi

    sleep 5
    if [ -f "$WINE_PREFIX/user.reg" ];then
        #add dark mod
        set_dark_mod
    else
        error "user.reg Not Found :("
    fi

    #create resources directory
    rmdir_if_exist "$RESOURCES_PATH"

    # winetricks atmlib corefonts fontsmooth=rgb gdiplus vcrun2008 vcrun2010 vcrun2012 vcrun2013 vcrun2015 atmlib msxml3 msxml6 gdiplus
    winetricks atmlib fontsmooth=rgb vcrun2008 vcrun2010 vcrun2012 vcrun2013 atmlib msxml3 msxml6

    #install photoshop
    sleep 3
    install_photoshopSE
    sleep 5

    replacement

    if [ -d "$RESOURCES_PATH" ];then
        show_message "deleting resources folder"
        rm -rf "$RESOURCES_PATH"
    else
        error "resources folder Not Found"
    fi

    launcher
    show_message "\033[1;33mwhen you run photoshop for the first time it may take a while\e[0m"
    show_message "Almost finished..."
    sleep 30
}

function main_windows() {
    show_message "Windows environment detected - installing Photoshop CC natively (no Wine required)..."

    package_installed tar

    #create resources directory
    rmdir_if_exist "$RESOURCES_PATH"

    #install photoshop
    install_photoshopSE_windows

    replacement_windows

    if [ -d "$RESOURCES_PATH" ];then
        show_message "deleting resources folder"
        rm -rf "$RESOURCES_PATH"
    else
        warning "resources folder Not Found"
    fi

    launcher
    show_message "\033[1;32mPhotoshop CC V19 x64 installation completed!\e[0m"
    show_message "\033[1;33mwhen you run photoshop for the first time it may take a while\e[0m"
}

function replacement() {
    local filename="replacement.tgz"
    local filemd5="6441a8e77c082897a99c2b7b588c9ac4"
    local filelink="https://victor.poshtiban.io/p/gictor/photoshopCC/replacement.tgz"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    mkdir -p "$RESOURCES_PATH/replacement"
    show_message "extract replacement component..."
    tar -xzf "$filepath" -C "$RESOURCES_PATH/replacement" || error "failed to extract $filename"

    local replacefiles=("IconResources.idx" "PSIconsHighRes.dat" "PSIconsLowRes.dat")
    local destpath="$WINE_PREFIX/drive_c/users/$USER/PhotoshopSE/Resources"

    for f in "${replacefiles[@]}";do
        local sourcepath="$RESOURCES_PATH/replacement/$f"
        cp -f "$sourcepath" "$destpath" || error "cant copy replacement $f file..."
    done

    show_message "replace component completed..."
    unset filename filemd5 filelink filepath
}

function replacement_windows() {
    local filename="replacement.tgz"
    local filemd5="6441a8e77c082897a99c2b7b588c9ac4"
    local filelink="https://victor.poshtiban.io/p/gictor/photoshopCC/replacement.tgz"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    mkdir -p "$RESOURCES_PATH/replacement"
    show_message "extract replacement component..."
    tar -xzf "$filepath" -C "$RESOURCES_PATH/replacement" || error "failed to extract $filename"

    local replacefiles=("IconResources.idx" "PSIconsHighRes.dat" "PSIconsLowRes.dat")
    local destpath="$PS_INSTALL_DIR/Resources"

    if [ ! -d "$destpath" ]; then
        error "Resources directory not found at $destpath"
    fi

    for f in "${replacefiles[@]}";do
        local sourcepath="$RESOURCES_PATH/replacement/$f"
        cp -f "$sourcepath" "$destpath/" || error "cant copy replacement $f file..."
    done

    show_message "replace component completed..."
    unset filename filemd5 filelink filepath
}

function install_photoshopSE() {
    local filename="photoshopCC-V19.1.6-2018x64.tgz"
    local filemd5="b63f6ed690343ee12b6195424f94c33f"
    local filelink="https://victor.poshtiban.io/p/gictor/photoshopCC/photoshopCC-V19.1.6-2018x64.tgz"
    # local filelink="http://127.0.0.1:8080/photoshopCC-V19.1.6-2018x64.tgz"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    mkdir -p "$RESOURCES_PATH/photoshopCC"
    show_message "extract photoshop..."
    tar -xzf "$filepath" -C "$RESOURCES_PATH/photoshopCC" || error "failed to extract $filename"

    echo "===============| photoshop CC v19 |===============" >> "$SCR_PATH/wine-error.log"
    show_message "install photoshop..."
    show_message "\033[1;33mPlease don't change default Destination Folder\e[0m"

    wine64 "$RESOURCES_PATH/photoshopCC/photoshop_cc.exe" &>> "$SCR_PATH/wine-error.log" || error "sorry something went wrong during photoshop installation"

    show_message "removing useless helper.exe plugin to avoid errors"
    local helper_exe="$WINE_PREFIX/drive_c/users/$USER/PhotoshopSE/Required/Plug-ins/Spaces/Adobe Spaces Helper.exe"
    if [ -f "$helper_exe" ]; then
        rm -f "$helper_exe"
    fi

    send_notification "Photoshop CC" "photoshop installed successfully" "photoshop"
    show_message "photoshopCC V19 x64 installed..."
    unset filename filemd5 filelink filepath
}

function install_photoshopSE_windows() {
    local filename="photoshopCC-V19.1.6-2018x64.tgz"
    local filemd5="b63f6ed690343ee12b6195424f94c33f"
    local filelink="https://victor.poshtiban.io/p/gictor/photoshopCC/photoshopCC-V19.1.6-2018x64.tgz"
    local filepath="$CACHE_PATH/$filename"

    download_component "$filepath" "$filemd5" "$filelink" "$filename"

    mkdir -p "$RESOURCES_PATH/photoshopCC"
    show_message "extract photoshop..."
    tar -xzf "$filepath" -C "$RESOURCES_PATH/photoshopCC" || error "failed to extract $filename"

    show_message "launching photoshop installer..."
    show_message "\033[1;33mPlease keep the default Destination Folder (or note the folder you choose)\e[0m"

    run_windows_exe "$RESOURCES_PATH/photoshopCC/photoshop_cc.exe" || error "sorry something went wrong during photoshop installation"

    detect_ps_install_dir
    save_paths

    local helper_exe="$PS_INSTALL_DIR/Required/Plug-ins/Spaces/Adobe Spaces Helper.exe"
    if [ -f "$helper_exe" ]; then
        show_message "removing Adobe Spaces Helper.exe plugin to avoid errors"
        rm -f "$helper_exe" || warning "could not remove Adobe Spaces Helper.exe"
    fi

    show_message "photoshopCC V19 x64 installed..."
    unset filename filemd5 filelink filepath
}

check_arg "$@"
save_paths
main
