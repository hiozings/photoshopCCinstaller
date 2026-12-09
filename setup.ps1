[CmdletBinding()]
param(
    [Alias("d")]
    [string]$InstallDir = "",

    [Alias("c")]
    [string]$CacheDir = ""
)

$ErrorActionPreference = "Stop"
$WinScriptsDir = Join-Path $PSScriptRoot "scripts\windows"
. (Join-Path $WinScriptsDir "SharedFuncs.ps1")

function Show-Banner {
    Clear-Host
    Write-Host ""
    Write-Host "  +========================================================================+" -ForegroundColor Cyan
    Write-Host "  |                  Photoshop CC v19 Installer (Windows)                  |" -ForegroundColor Cyan
    Write-Host "  +========================================================================+" -ForegroundColor Cyan
    Write-Host "  |                                                                        |" -ForegroundColor Cyan
    Write-Host "  |    1 - Install Photoshop CC v19                                        |" -ForegroundColor White
    Write-Host "  |    2 - Install Adobe Camera Raw v12                                    |" -ForegroundColor White
    Write-Host "  |    3 - Launch Photoshop CC                                             |" -ForegroundColor White
    Write-Host "  |    4 - Uninstall Photoshop CC                                          |" -ForegroundColor White
    Write-Host "  |    5 - Exit                                                            |" -ForegroundColor White
    Write-Host "  |                                                                        |" -ForegroundColor Cyan
    Write-Host "  +========================================================================+" -ForegroundColor Cyan
    Write-Host ""
}

function Read-MenuChoice {
    while ($true) {
        $choice = Read-Host "[choose an option]"
        if ($choice -match '^[1-5]$') {
            return [int]$choice
        }
        Write-Host "Warning: choose a number between 1 to 5" -ForegroundColor Yellow
    }
}

function Start-PhotoshopApp {
    $paths = Get-PsPaths
    $psExe = Join-Path $paths.PsInstallDir "Photoshop.exe"
    if (Test-Path -LiteralPath $psExe) {
        Write-Host "Launching $psExe ..." -ForegroundColor Green
        Start-Process -FilePath $psExe -WorkingDirectory $paths.PsInstallDir
    } else {
        Stop-WithError "Photoshop.exe not found at $psExe. Please install Photoshop CC first."
    }
}

function Main {
    Show-Banner
    $answer = Read-MenuChoice

    switch ($answer) {
        1 {
            Write-Host "Running Photoshop CC v19 installation..." -ForegroundColor Cyan
            $setupArgs = @{}
            if (-not [string]::IsNullOrWhiteSpace($InstallDir)) { $setupArgs["InstallDir"] = $InstallDir }
            if (-not [string]::IsNullOrWhiteSpace($CacheDir))   { $setupArgs["CacheDir"] = $CacheDir }
            & (Join-Path $WinScriptsDir "PhotoshopSetup.ps1") @setupArgs
        }
        2 {
            Write-Host "Running Adobe Camera Raw v12 installer..." -ForegroundColor Cyan
            & (Join-Path $WinScriptsDir "CameraRawInstaller.ps1")
        }
        3 {
            Start-PhotoshopApp
        }
        4 {
            Write-Host "Running Photoshop CC uninstaller..." -ForegroundColor Cyan
            & (Join-Path $WinScriptsDir "Uninstaller.ps1")
        }
        5 {
            Write-Host "Good Bye :)"
        }
    }
}

Main
