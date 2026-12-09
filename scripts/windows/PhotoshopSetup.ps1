[CmdletBinding()]
param(
    [Alias("d")]
    [string]$InstallDir = "",

    [Alias("c")]
    [string]$CacheDir = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "SharedFuncs.ps1")

function Install-PhotoshopSE {
    param(
        [string]$DataDir,
        [string]$CachePath,
        [string]$ResourcesPath
    )

    $fileName = "photoshopCC-V19.1.6-2018x64.tgz"
    $fileMd5  = "b63f6ed690343ee12b6195424f94c33f"
    $fileLink = "https://victor.poshtiban.io/p/gictor/photoshopCC/photoshopCC-V19.1.6-2018x64.tgz"
    $filePath = Join-Path $CachePath $fileName

    Invoke-ComponentDownload -FilePath $filePath -ExpectedMd5 $fileMd5 -Url $fileLink -FileName $fileName -CacheDir $CachePath

    $extractDir = Join-Path $ResourcesPath "photoshopCC"
    New-Item -ItemType Directory -Path $extractDir -Force | Out-Null

    Show-Message "Extracting Photoshop installer..."
    Expand-TgzArchive -ArchivePath $filePath -DestinationDir $extractDir

    Show-Message "Launching Photoshop CC v19 installer..." -Color Cyan
    Show-Message "Please keep the default Destination Folder (or note the folder you choose)." -Color Yellow

    $installerExe = Join-Path $extractDir "photoshop_cc.exe"
    Invoke-WindowsInstaller -ExePath $installerExe -ErrorMessage "Something went wrong during Photoshop installation"

    $psInstallDir = Find-PhotoshopInstallDir -DataDir $DataDir
    Save-PsPaths -DataDir $DataDir -CacheDir $CachePath -PsInstallDir $psInstallDir

    $helperExe = Join-Path $psInstallDir "Required\Plug-ins\Spaces\Adobe Spaces Helper.exe"
    if (Test-Path -LiteralPath $helperExe) {
        Show-Message "Removing Adobe Spaces Helper.exe plugin to avoid errors..."
        try {
            Remove-Item -LiteralPath $helperExe -Force
        } catch {
            Show-Warning "Could not remove Adobe Spaces Helper.exe: $_"
        }
    }

    Show-Message "Photoshop CC v19 x64 installed..." -Color Green
    return $psInstallDir
}

function Install-ReplacementIcons {
    param(
        [string]$CachePath,
        [string]$ResourcesPath,
        [string]$PsInstallDir
    )

    $fileName = "replacement.tgz"
    $fileMd5  = "6441a8e77c082897a99c2b7b588c9ac4"
    $fileLink = "https://victor.poshtiban.io/p/gictor/photoshopCC/replacement.tgz"
    $filePath = Join-Path $CachePath $fileName

    Invoke-ComponentDownload -FilePath $filePath -ExpectedMd5 $fileMd5 -Url $fileLink -FileName $fileName -CacheDir $CachePath

    $extractDir = Join-Path $ResourcesPath "replacement"
    New-Item -ItemType Directory -Path $extractDir -Force | Out-Null

    Show-Message "Extracting replacement icon component..."
    Expand-TgzArchive -ArchivePath $filePath -DestinationDir $extractDir

    $destPath = Join-Path $PsInstallDir "Resources"
    if (-not (Test-Path -LiteralPath $destPath)) {
        Stop-WithError "Resources directory not found at $destPath"
    }

    $replaceFiles = @("IconResources.idx", "PSIconsHighRes.dat", "PSIconsLowRes.dat")
    foreach ($f in $replaceFiles) {
        $src = Join-Path $extractDir $f
        if (-not (Test-Path -LiteralPath $src)) {
            Stop-WithError "Replacement file not found: $src"
        }
        Copy-Item -LiteralPath $src -Destination $destPath -Force
    }

    Show-Message "Replacement component applied..." -Color Green
}

function Main {
    $dataDir = if ([string]::IsNullOrWhiteSpace($InstallDir)) {
        Write-Host "-InstallDir (-d) not specified, default directory used..."
        Join-Path $env:USERPROFILE ".photoshopCCV19"
    } else {
        $resolved = Get-FullPathSafe $InstallDir
        Write-Host "Install data path is $resolved"
        $resolved
    }

    $cachePath = if ([string]::IsNullOrWhiteSpace($CacheDir)) {
        Write-Host "-CacheDir (-c) not specified, default directory used..."
        Join-Path $env:USERPROFILE ".cache\photoshopCCV19"
    } else {
        $resolved = Get-FullPathSafe $CacheDir
        Write-Host "Cache path is $resolved"
        $resolved
    }

    New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
    New-Item -ItemType Directory -Path $cachePath -Force | Out-Null

    Set-LogDirectory -DataDir $dataDir
    Save-PsPaths -DataDir $dataDir -CacheDir $cachePath

    Write-SetupLog "================| Windows script executed |================"

    Test-Is64Bit

    $resourcesPath = Join-Path $dataDir "resources"
    Reset-Directory -Path $resourcesPath

    $psInstallDir = Install-PhotoshopSE -DataDir $dataDir -CachePath $cachePath -ResourcesPath $resourcesPath

    Install-ReplacementIcons -CachePath $cachePath -ResourcesPath $resourcesPath -PsInstallDir $psInstallDir

    if (Test-Path -LiteralPath $resourcesPath) {
        Show-Message "Deleting temporary resources folder..."
        Remove-Item -LiteralPath $resourcesPath -Recurse -Force
    }

    New-PhotoshopLauncher -DataDir $dataDir -PsInstallDir $psInstallDir

    Show-Message "Photoshop CC v19 x64 installation completed!" -Color Green
    Show-Message "When you run Photoshop for the first time, it may take a moment to initialize." -Color Yellow
}

Main
