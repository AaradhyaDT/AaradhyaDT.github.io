<#
.SYNOPSIS
    One-click setup for Universal Media Downloader (downloader-scripts).
.DESCRIPTION
    Installs missing prerequisites (Git, Python, FFmpeg) via winget, clones or updates
    downloader-scripts, fetches yt-dlp.exe, installs Pillow, registers global hotkeys,
    optionally registers the browser extension Native Messaging host, and creates a
    Desktop shortcut.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = $(Join-Path $env:USERPROFILE "downloader-scripts"),
    [string]$RepoUrl = "https://github.com/Aaradhya-Dev-Tamrakar/downloader-scripts.git",
    [switch]$WithPlaywright,
    [string]$ExtensionId = $env:UMD_EXTENSION_ID
)

$ErrorActionPreference = "Stop"

function Ensure-WingetPackage {
    param([string]$CmdName, [string]$PackageId, [string]$Label)
    if (Get-Command $CmdName -ErrorAction SilentlyContinue) {
        Write-Host "[OK] $Label already installed." -ForegroundColor Green
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "$Label is missing and winget is unavailable. Install $PackageId manually."
    }
    Write-Host "[+] Installing $Label ($PackageId)..." -ForegroundColor Cyan
    winget install --id $PackageId -e --accept-package-agreements --accept-source-agreements --silent
}

function Update-SessionPath {
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
}

# The Windows Store "python" alias passes Get-Command but does not print a Python 3 version
function Test-RealPython {
    try {
        $v = (& python --version 2>&1 | Out-String).Trim()
        return ($LASTEXITCODE -eq 0 -and $v -match '^Python 3\.')
    } catch {
        return $false
    }
}

function Ensure-Python {
    if (Test-RealPython) {
        Write-Host "[OK] Python 3 already installed." -ForegroundColor Green
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "Python 3 is missing and winget is unavailable. Install Python.Python.3.12 manually."
    }
    Write-Host "[+] Installing Python 3 (Python.Python.3.12)..." -ForegroundColor Cyan
    winget install --id Python.Python.3.12 -e --accept-package-agreements --accept-source-agreements --silent
    Update-SessionPath
    if (-not (Test-RealPython)) {
        throw "Python 3 was installed but 'python' does not work in this window yet. Open a new PowerShell and run the setup again."
    }
}

Write-Host "=== Universal Media Downloader Setup ===" -ForegroundColor Cyan
Ensure-WingetPackage -CmdName "git" -PackageId "Git.Git" -Label "Git"
Ensure-Python
Ensure-WingetPackage -CmdName "ffmpeg" -PackageId "Gyan.FFmpeg" -Label "FFmpeg"

# Refresh PATH in current session after winget installs
Update-SessionPath

if (Test-Path (Join-Path $InstallDir ".git")) {
    Write-Host "[+] Updating existing install at $InstallDir..." -ForegroundColor Cyan
    git -C $InstallDir pull --rebase --autostash
    if ($LASTEXITCODE -ne 0) { throw "git pull failed in $InstallDir." }
} else {
    Write-Host "[+] Cloning repository into $InstallDir..." -ForegroundColor Cyan
    git clone $RepoUrl $InstallDir
    if ($LASTEXITCODE -ne 0) {
        throw "git clone failed for $RepoUrl. The repository may be private; it needs to be public (or shared with you) for this one-click setup to work."
    }
}

$ytDlpExe = Join-Path $InstallDir "yt-dlp.exe"
if (-not (Test-Path $ytDlpExe)) {
    Write-Host "[+] Downloading yt-dlp.exe..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe" -OutFile $ytDlpExe -UseBasicParsing
}

Write-Host "[+] Installing Python dependencies (pillow)..." -ForegroundColor Cyan
python -m pip install --quiet --upgrade pillow
# Also settable as an env var, because "irm ... | iex" cannot pass switches:  $env:UMD_WITH_PLAYWRIGHT='1'
if ($WithPlaywright -or ($env:UMD_WITH_PLAYWRIGHT -eq '1')) {
    Write-Host "[+] Installing Playwright & Chromium for Gate 3..." -ForegroundColor Cyan
    python -m pip install --quiet --upgrade playwright
    python -m playwright install chromium
}

$hotkeyScript = Join-Path $InstallDir "scripts\setup-hotkeys.ps1"
if (Test-Path $hotkeyScript) {
    Write-Host "[+] Registering global hotkeys (Ctrl+Alt+Y / M / V)..." -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File $hotkeyScript
}

$hostInstaller = Join-Path $InstallDir "native-host\install-host.ps1"
$extDir = Join-Path $InstallDir "extension"
if ((Test-Path $hostInstaller) -and (Test-Path $extDir)) {
    if ($ExtensionId -and ($ExtensionId -match '^[a-p]{32}$')) {
        Write-Host "[+] Registering browser extension Native Messaging host..." -ForegroundColor Cyan
        & powershell -NoProfile -ExecutionPolicy Bypass -File $hostInstaller -ExtensionId $ExtensionId
    } else {
        Write-Host ""
        Write-Host "[i] Browser extension folder: $extDir" -ForegroundColor Yellow
        Write-Host "    Load unpacked in Chrome/Edge/Brave/Vivaldi, then run:" -ForegroundColor Yellow
        Write-Host "    powershell -ExecutionPolicy Bypass -File `"$hostInstaller`" -ExtensionId <YOUR_32_CHAR_ID>" -ForegroundColor Gray
    }
}

# Create Desktop shortcut to download.bat
$desktopDir = [Environment]::GetFolderPath("Desktop")
if ($desktopDir -and (Test-Path $desktopDir)) {
    $sh = New-Object -ComObject WScript.Shell
    $lnk = $sh.CreateShortcut((Join-Path $desktopDir "Universal Media Downloader.lnk"))
    $lnk.TargetPath = Join-Path $InstallDir "download.bat"
    $lnk.WorkingDirectory = $InstallDir
    $lnk.Description = "Launch Universal Media Downloader"
    $lnk.Save()
    Write-Host "[OK] Desktop shortcut created." -ForegroundColor Green
}

Write-Host "`nSetup complete! Launching Universal Media Downloader..." -ForegroundColor Green
Start-Process -FilePath (Join-Path $InstallDir "download.bat") -WorkingDirectory $InstallDir
