# Shared helper functions for Photoshop CC v19 Windows installer (PowerShell 5.1+ / 7+)

$script:LogFile = $null

function Set-LogDirectory {
    param([Parameter(Mandatory = $true)][string]$DataDir)
    if (-not (Test-Path -LiteralPath $DataDir)) {
        New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
    }
    $script:LogFile = Join-Path $DataDir "setuplog.log"
}

function Write-SetupLog {
    param([string]$Message)
    if ($script:LogFile) {
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Add-Content -LiteralPath $script:LogFile -Value "$timestamp : $Message" -Encoding UTF8
    }
}

function Show-Message {
    param(
        [string]$Message,
        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )
    Write-Host $Message -ForegroundColor $Color
    Write-SetupLog $Message
}

function Show-Warning {
    param([string]$Message)
    Write-Host "Warning: $Message" -ForegroundColor Yellow
    Write-SetupLog "Warning: $Message"
}

function Stop-WithError {
    param([string]$Message)
    Write-Host "error: $Message" -ForegroundColor Red
    Write-SetupLog "error: $Message"
    exit 1
}

function Confirm-Action {
    param(
        [Parameter(Mandatory = $true)][string]$Prompt,
        [ValidateSet("Y", "N")][string]$Default = "N"
    )
    $suffix = if ($Default -eq "Y") { "[Y/n]" } else { "[N/y]" }
    $response = Read-Host "$Prompt $suffix"
    if ([string]::IsNullOrWhiteSpace($response)) {
        return ($Default -eq "Y")
    }
    if ($response -match '^(y|yes)$') {
        return $true
    }
    if ($response -match '^(n|no)$') {
        return $false
    }
    return ($Default -eq "Y")
}

function Test-Is64Bit {
    if (-not [Environment]::Is64BitOperatingSystem) {
        Show-Warning "Your Windows OS is not 64-bit."
        if (-not (Confirm-Action -Prompt "Would you continue?" -Default "N")) {
            Write-Host "Good Bye!"
            exit 0
        }
    }
    Show-Message "64-bit OS checked..." -Color Cyan
}

function Convert-PosixToWinPath {
    param([string]$PathValue)
    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        return ""
    }
    $p = $PathValue.Trim()
    if ($p -match '^/cygdrive/([a-zA-Z])/(.*)$') {
        return ("{0}:\{1}" -f $Matches[1].ToUpper(), ($Matches[2] -replace '/', '\'))
    }
    if ($p -match '^/([a-zA-Z])/(.*)$') {
        return ("{0}:\{1}" -f $Matches[1].ToUpper(), ($Matches[2] -replace '/', '\'))
    }
    return $p
}

function Get-FullPathSafe {
    param([string]$PathValue)
    $converted = Convert-PosixToWinPath $PathValue
    return [System.IO.Path]::GetFullPath($converted)
}

function Save-PsPaths {
    param(
        [Parameter(Mandatory = $true)][string]$DataDir,
        [Parameter(Mandatory = $true)][string]$CacheDir,
        [string]$PsInstallDir = ""
    )
    $dataFile = Join-Path $env:USERPROFILE ".psdata.txt"
    $lines = @($DataDir, $CacheDir)
    if (-not [string]::IsNullOrWhiteSpace($PsInstallDir)) {
        $lines += $PsInstallDir
    }
    Set-Content -LiteralPath $dataFile -Value $lines -Encoding ASCII
}

function Get-PsPaths {
    $dataFile = Join-Path $env:USERPROFILE ".psdata.txt"
    if (-not (Test-Path -LiteralPath $dataFile)) {
        Stop-WithError "Photoshop installation metadata ($dataFile) not found. Please install Photoshop first."
    }
    $lines = @(Get-Content -LiteralPath $dataFile)
    $dataDir = if ($lines.Count -ge 1) { Convert-PosixToWinPath $lines[0] } else { Join-Path $env:USERPROFILE ".photoshopCCV19" }
    $cacheDir = if ($lines.Count -ge 2) { Convert-PosixToWinPath $lines[1] } else { Join-Path $env:USERPROFILE ".cache\photoshopCCV19" }
    $psInstallDir = if ($lines.Count -ge 3 -and -not [string]::IsNullOrWhiteSpace($lines[2])) {
        Convert-PosixToWinPath $lines[2]
    } else {
        Join-Path $env:USERPROFILE "PhotoshopSE"
    }

    return [PSCustomObject]@{
        DataDir      = $dataDir
        CacheDir     = $cacheDir
        PsInstallDir = $psInstallDir
    }
}

function Reset-Directory {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (Test-Path -LiteralPath $Path) {
        Show-Message "$Path directory exists, deleting it..." -Color Cyan
        Remove-Item -LiteralPath $Path -Recurse -Force
    }
    New-Item -ItemType Directory -Path $Path -Force | Out-Null
    Show-Message "Created $Path directory..." -Color Cyan
}

function Get-FileMd5 {
    param([Parameter(Mandatory = $true)][string]$FilePath)
    return (Get-FileHash -LiteralPath $FilePath -Algorithm MD5).Hash.ToLowerInvariant()
}

function Invoke-ComponentDownload {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string]$ExpectedMd5,
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)][string]$CacheDir
    )

    if (-not (Test-Path -LiteralPath $CacheDir)) {
        New-Item -ItemType Directory -Path $CacheDir -Force | Out-Null
    }

    $expected = $ExpectedMd5.ToLowerInvariant()
    $attempts = 0

    while ($true) {
        if ($attempts -ge 3) {
            Stop-WithError "Sorry, something went wrong during download of $FileName"
        }

        if (Test-Path -LiteralPath $FilePath) {
            $actualMd5 = Get-FileMd5 -FilePath $FilePath
            if ($actualMd5 -eq $expected) {
                Show-Message "$FileName detected (MD5 verified)" -Color Cyan
                return
            } else {
                Show-Warning "MD5 mismatch for $FileName (expected $expected, got $actualMd5). Re-downloading..."
                Remove-Item -LiteralPath $FilePath -Force
            }
        } else {
            Show-Message "Downloading $FileName ..."
            $aria2 = Get-Command aria2c -ErrorAction SilentlyContinue
            $curl = Get-Command curl.exe -ErrorAction SilentlyContinue

            $prevEap = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            try {
                if ($aria2) {
                    Show-Message "Using aria2c to download $FileName"
                    & $aria2.Source -c -x 8 -d $CacheDir -o $FileName $Url
                } elseif ($curl) {
                    Show-Message "Using curl.exe to download $FileName"
                    & $curl.Source -L --fail --progress-bar $Url -o $FilePath
                } else {
                    Show-Message "Using PowerShell Invoke-WebRequest to download $FileName"
                    try {
                        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                    } catch {
                        # Ignore on platforms where SecurityProtocol is managed automatically
                    }
                    $oldProgress = $ProgressPreference
                    $ProgressPreference = "SilentlyContinue"
                    try {
                        Invoke-WebRequest -Uri $Url -OutFile $FilePath -UseBasicParsing
                    } catch {
                        Show-Warning "Download attempt failed: $_"
                    } finally {
                        $ProgressPreference = $oldProgress
                    }
                }
            } finally {
                $ErrorActionPreference = $prevEap
            }
            $attempts++
        }
    }
}

function Expand-TgzArchive {
    param(
        [Parameter(Mandatory = $true)][string]$ArchivePath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    if (-not (Test-Path -LiteralPath $DestinationDir)) {
        New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null
    }

    $tarCmd = Get-Command tar.exe -ErrorAction SilentlyContinue
    if ($tarCmd) {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & $tarCmd.Source -xzf $ArchivePath -C $DestinationDir
            $tarExit = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        if ($tarExit -eq 0) {
            return
        }
        Show-Warning "tar.exe extraction exited with code $tarExit, trying fallback..."
    }

    $sevenZipPaths = @(
        (Get-Command 7z.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
        "C:\Program Files\7-Zip\7z.exe",
        "C:\Program Files (x86)\7-Zip\7z.exe"
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }

    if ($sevenZipPaths.Count -gt 0) {
        $sevenZip = $sevenZipPaths[0]
        $tempTarDir = Join-Path $DestinationDir "_tar_tmp"
        New-Item -ItemType Directory -Path $tempTarDir -Force | Out-Null
        & $sevenZip x $ArchivePath "-o$tempTarDir" -y | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Stop-WithError "7-Zip failed to decompress $ArchivePath"
        }
        $tarFile = Get-ChildItem -LiteralPath $tempTarDir -Filter "*.tar" | Select-Object -First 1
        if (-not $tarFile) {
            Stop-WithError "Expected .tar archive inside $ArchivePath was not found"
        }
        & $sevenZip x $tarFile.FullName "-o$DestinationDir" -y | Out-Null
        $extractCode = $LASTEXITCODE
        Remove-Item -LiteralPath $tempTarDir -Recurse -Force -ErrorAction SilentlyContinue
        if ($extractCode -ne 0) {
            Stop-WithError "7-Zip failed to extract $($tarFile.Name)"
        }
        return
    }

    Stop-WithError "No archive tool (tar.exe or 7z.exe) found. Please use Windows 10 1803+/11 or install 7-Zip."
}

function Invoke-WindowsInstaller {
    param(
        [Parameter(Mandatory = $true)][string]$ExePath,
        [string]$ErrorMessage = "Installer exited with an error"
    )

    if (-not (Test-Path -LiteralPath $ExePath)) {
        Stop-WithError "Installer executable not found: $ExePath"
    }

    try {
        $proc = Start-Process -FilePath $ExePath -Wait -PassThru
    } catch {
        Stop-WithError "$ErrorMessage ($_)"
    }

    if ($null -ne $proc -and $proc.ExitCode -ne 0) {
        Stop-WithError "$ErrorMessage (exit code: $($proc.ExitCode))"
    }
}

function Find-PhotoshopInstallDir {
    param([Parameter(Mandatory = $true)][string]$DataDir)

    $defaultDir = Join-Path $env:USERPROFILE "PhotoshopSE"
    $candidates = @(
        (Join-Path $DataDir "PhotoshopSE"),
        $DataDir,
        $defaultDir
    )

    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir "Photoshop.exe")) {
            Show-Message "Photoshop installation detected at: $dir" -Color Green
            return $dir
        }
    }

    Show-Warning "Could not automatically find Photoshop.exe in default locations."
    $userInput = Read-Host "Enter the Photoshop installation directory [default: $defaultDir]"
    $chosen = if ([string]::IsNullOrWhiteSpace($userInput)) { $defaultDir } else { Get-FullPathSafe $userInput }
    if (-not (Test-Path -LiteralPath (Join-Path $chosen "Photoshop.exe"))) {
        Show-Warning "Photoshop.exe was not found in $chosen"
    }
    return $chosen
}

function New-WindowsShortcut {
    param(
        [Parameter(Mandatory = $true)][string]$ShortcutPath,
        [Parameter(Mandatory = $true)][string]$TargetPath,
        [Parameter(Mandatory = $true)][string]$WorkingDirectory,
        [string]$Description = "Adobe Photoshop CC v19"
    )
    $wsh = New-Object -ComObject WScript.Shell
    $sc = $wsh.CreateShortcut($ShortcutPath)
    $sc.TargetPath = $TargetPath
    $sc.WorkingDirectory = $WorkingDirectory
    $sc.IconLocation = "$TargetPath,0"
    $sc.Description = $Description
    $sc.Save()
}

function New-PhotoshopLauncher {
    param(
        [Parameter(Mandatory = $true)][string]$DataDir,
        [Parameter(Mandatory = $true)][string]$PsInstallDir
    )

    $launcherDir = Join-Path $DataDir "launcher"
    Reset-Directory -Path $launcherDir

    $psExe = Join-Path $PsInstallDir "Photoshop.exe"
    $batPath = Join-Path $launcherDir "photoshop.bat"
    @(
        "@echo off",
        "start `"`" `"$psExe`" %*"
    ) | Set-Content -LiteralPath $batPath -Encoding ASCII

    $desktopDir = [Environment]::GetFolderPath("Desktop")
    if (-not [string]::IsNullOrWhiteSpace($desktopDir) -and (Test-Path -LiteralPath $desktopDir)) {
        try {
            $desktopLnk = Join-Path $desktopDir "Photoshop CC.lnk"
            New-WindowsShortcut -ShortcutPath $desktopLnk -TargetPath $psExe -WorkingDirectory $PsInstallDir
            Show-Message "Created Desktop shortcut: $desktopLnk" -Color Green
        } catch {
            Show-Warning "Could not create Desktop shortcut: $_"
        }
    }

    $startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
    if (Test-Path -LiteralPath $startMenuDir) {
        try {
            $startMenuLnk = Join-Path $startMenuDir "Photoshop CC.lnk"
            New-WindowsShortcut -ShortcutPath $startMenuLnk -TargetPath $psExe -WorkingDirectory $PsInstallDir
            Show-Message "Created Start Menu shortcut: $startMenuLnk" -Color Green
        } catch {
            Show-Warning "Could not create Start Menu shortcut: $_"
        }
    }
}
