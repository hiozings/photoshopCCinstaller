[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "SharedFuncs.ps1")

function Main {
    $paths = Get-PsPaths
    $dataDir = $paths.DataDir
    $cachePath = $paths.CacheDir
    $psInstallDir = $paths.PsInstallDir

    if (-not (Confirm-Action -Prompt "You are uninstalling Photoshop CC v19. Are you sure?" -Default "N")) {
        Write-Host "Ok, good bye :)"
        exit 0
    }

    # Remove Photoshop installation directory
    if (-not [string]::IsNullOrWhiteSpace($psInstallDir) -and (Test-Path -LiteralPath $psInstallDir)) {
        $unins1 = Join-Path $psInstallDir "unins000.exe"
        $unins2 = Join-Path $psInstallDir "Uninstall.exe"

        if (Test-Path -LiteralPath $unins1) {
            Write-Host "Running Photoshop uninstaller..."
            try { Start-Process -FilePath $unins1 -Wait } catch { Show-Warning "Uninstaller error: $_" }
        } elseif (Test-Path -LiteralPath $unins2) {
            Write-Host "Running Photoshop uninstaller..."
            try { Start-Process -FilePath $unins2 -Wait } catch { Show-Warning "Uninstaller error: $_" }
        }

        if (Test-Path -LiteralPath $psInstallDir) {
            Write-Host "Removing Photoshop installation directory ($psInstallDir)..."
            Remove-Item -LiteralPath $psInstallDir -Recurse -Force
        }
    } else {
        Write-Host "Photoshop installation directory not found."
    }

    # Remove installer data/launcher directory
    if (Test-Path -LiteralPath $dataDir) {
        Write-Host "Removing Photoshop data directory ($dataDir)..."
        Remove-Item -LiteralPath $dataDir -Recurse -Force
    } else {
        Write-Host "Photoshop data directory not found."
    }

    # Remove Desktop shortcut
    $desktopDir = [Environment]::GetFolderPath("Desktop")
    if (-not [string]::IsNullOrWhiteSpace($desktopDir)) {
        $desktopLnk = Join-Path $desktopDir "Photoshop CC.lnk"
        if (Test-Path -LiteralPath $desktopLnk) {
            Write-Host "Removing Desktop shortcut..."
            Remove-Item -LiteralPath $desktopLnk -Force
        }
    }

    # Remove Start Menu shortcut
    $startMenuLnk = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Photoshop CC.lnk"
    if (Test-Path -LiteralPath $startMenuLnk) {
        Write-Host "Removing Start Menu shortcut..."
        Remove-Item -LiteralPath $startMenuLnk -Force
    }

    # Optionally delete cache directory
    if (Test-Path -LiteralPath $cachePath) {
        Write-Host "--------------------------------"
        Write-Host "All downloaded components are stored in the cache directory so you can reinstall without downloading again."
        Write-Host "Your cache directory is: $cachePath" -ForegroundColor Cyan
        Write-Host "--------------------------------"
        if (Confirm-Action -Prompt "Would you like to delete the cache directory?" -Default "N") {
            Remove-Item -LiteralPath $cachePath -Recurse -Force
            Write-Host "Cache directory removed." -ForegroundColor Green
        } else {
            Write-Host "Cache directory kept for future installations."
        }
    } else {
        Write-Host "Cache directory not found."
    }

    Write-Host "Photoshop CC v19 uninstall completed." -ForegroundColor Green
}

Main
