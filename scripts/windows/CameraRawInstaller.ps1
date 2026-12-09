[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "SharedFuncs.ps1")

function Main {
    $paths = Get-PsPaths
    $dataDir = $paths.DataDir
    $cachePath = $paths.CacheDir
    $psInstallDir = $paths.PsInstallDir

    if (Test-Path -LiteralPath $dataDir) {
        Set-LogDirectory -DataDir $dataDir
    }

    $psExe = Join-Path $psInstallDir "Photoshop.exe"
    if (Test-Path -LiteralPath $psExe) {
        Show-Message "Photoshop installation found at $psInstallDir" -Color Green
    } elseif (Test-Path -LiteralPath $dataDir) {
        Show-Warning "Photoshop.exe was not found in $psInstallDir, continuing anyway..."
    } else {
        Stop-WithError "Photoshop not found. Please install Photoshop CC first."
    }

    New-Item -ItemType Directory -Path $cachePath -Force | Out-Null

    $fileName = "CameraRaw_12_2_1.exe"
    $fileMd5  = "b6a6b362e0c159be5ba1d0eb1ebd0054"
    $fileLink = "https://download.adobe.com/pub/adobe/photoshop/cameraraw/win/12.x/CameraRaw_12_2_1.exe"
    $filePath = Join-Path $cachePath $fileName

    Invoke-ComponentDownload -FilePath $filePath -ExpectedMd5 $fileMd5 -Url $fileLink -FileName $fileName -CacheDir $cachePath

    Show-Message "Starting Adobe Camera Raw v12 installer..." -Color Cyan
    Invoke-WindowsInstaller -ExePath $filePath -ErrorMessage "Something went wrong during Adobe Camera Raw v12 installation"

    Show-Message "Adobe Camera Raw v12 installed successfully!" -Color Green
}

Main
