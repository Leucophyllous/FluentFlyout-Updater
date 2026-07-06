#Requires -Version 5.1
[CmdletBinding()]
param([switch]$Silent)

$ErrorActionPreference = 'Stop'

$DownloadUrl = 'https://fluentflyout.com/files/latest/x64'
$TempDir     = Join-Path $env:TEMP 'FluentFlyoutUpdater'
$ZipPath     = Join-Path $TempDir 'FluentFlyout.zip'

function Write-Step    { param([string]$m) Write-Host "[Updater] $m" -ForegroundColor Cyan   }
function Write-Success { param([string]$m) Write-Host "[Updater] $m" -ForegroundColor Green  }
function Write-Warn    { param([string]$m) Write-Host "[Updater] $m" -ForegroundColor Yellow }
function Write-Fail    { param([string]$m) Write-Host "[Updater] $m" -ForegroundColor Red    }

function Assert-Admin {
    $p = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Warn 'Requires admin. Restarting elevated...'
        $a = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
        if ($Silent) { $a += ' -Silent' }
        Start-Process powershell -Verb RunAs -ArgumentList $a
        exit
    }
}

function Download-Package {
    Write-Step 'Downloading package...'
    if (-not (Test-Path $TempDir)) { New-Item -ItemType Directory -Path $TempDir -Force | Out-Null }
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add('User-Agent', 'Mozilla/5.0 FluentFlyoutUpdater/1.0')
    try { $wc.DownloadFile($DownloadUrl, $ZipPath) } finally { $wc.Dispose() }
    if (-not (Test-Path $ZipPath) -or (Get-Item $ZipPath).Length -eq 0) {
        throw 'Download failed or file is empty.'
    }
    Write-Success 'Download complete.'
}

function Expand-Package {
    Write-Step 'Extracting ZIP...'
    $out = Join-Path $TempDir 'Extracted'
    if (Test-Path $out) { Remove-Item $out -Recurse -Force }
    Expand-Archive -Path $ZipPath -DestinationPath $out -Force
    Write-Success 'Extraction complete.'
    return $out
}

function Find-File {
    param([string]$Root, [string]$Pattern)
    Get-ChildItem -Path $Root -Recurse -Filter $Pattern -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Install-Certificate {
    param([string]$ExtractDir)
    Write-Step 'Searching for certificate...'
    $sysDir = Join-Path $ExtractDir 'SystemFiles'
    $search = if (Test-Path $sysDir) { $sysDir } else { $ExtractDir }
    $cert = Find-File $search '*.cer'
    if (-not $cert) { $cert = Find-File $search '*.p7b' }
    if (-not $cert) { $cert = Find-File $ExtractDir '*.cer' }
    if (-not $cert) { $cert = Find-File $ExtractDir '*.p7b' }
    if (-not $cert) {
        Write-Warn 'Certificate not found. Skipping certificate install.'
        return
    }
    Write-Step "Installing certificate: $($cert.Name)"
    $store = New-Object System.Security.Cryptography.X509Certificates.X509Store(
        [System.Security.Cryptography.X509Certificates.StoreName]::Root,
        [System.Security.Cryptography.X509Certificates.StoreLocation]::LocalMachine
    )
    $store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
    $x509 = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cert.FullName)
    $store.Add($x509)
    $store.Close()
    Write-Success "Certificate installed to Trusted Root CA: $($x509.Subject)"
}

function Install-MsixBundle {
    param([string]$ExtractDir)
    Write-Step 'Searching for MSIX bundle...'
    $msix = Find-File $ExtractDir '*.msixbundle'
    if (-not $msix) { $msix = Find-File $ExtractDir '*.msix' }
    if (-not $msix) { throw 'MSIX bundle not found.' }
    Write-Step "Installing: $($msix.Name)"
    try {
        Add-AppxPackage -Path $msix.FullName -ForceApplicationShutdown
        Write-Success 'FluentFlyout installed successfully.'
    } catch {
        Write-Warn "Add-AppxPackage failed. Opening with Explorer: $_"
        Start-Process $msix.FullName
        Write-Step 'Installer launched. Follow on-screen instructions.'
    }
}

function Remove-TempFiles {
    Write-Step 'Cleaning up temp files...'
    Remove-Item $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Success 'Temp files removed.'
}

function Stop-FluentFlyout {
    $procs = Get-Process -Name 'FluentFlyout' -ErrorAction SilentlyContinue
    if ($procs) {
        Write-Step 'Stopping FluentFlyout...'
        $procs | Stop-Process -Force
        Start-Sleep -Milliseconds 800
        Write-Success 'FluentFlyout stopped.'
        return $true
    }
    return $false
}

function Start-FluentFlyout {
    Write-Step 'Restarting FluentFlyout...'
    # Try launch via AppX package
    $pkg = Get-AppxPackage -Name '*FluentFlyout*' -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($pkg) {
        $appId = (Get-AppxPackageManifest $pkg).Package.Applications.Application.Id
        $aumid = "$($pkg.PackageFamilyName)!$appId"
        try {
            Start-Process "shell:AppsFolder\$aumid"
            Write-Success 'FluentFlyout restarted.'
            return
        } catch { }
    }
    # Fallback: find exe directly
    $exe = Get-ChildItem "$env:ProgramFiles\WindowsApps" -Recurse -Filter 'FluentFlyout.exe' `
               -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($exe) {
        Start-Process $exe.FullName
        Write-Success 'FluentFlyout restarted.'
    } else {
        Write-Warn 'Could not locate FluentFlyout executable to restart.'
    }
}

# ---- Main ----
Assert-Admin

Write-Host ''
Write-Host '======================================' -ForegroundColor Cyan
Write-Host '  FluentFlyout Updater                ' -ForegroundColor Cyan
Write-Host '======================================' -ForegroundColor Cyan
Write-Host ''

try {
    $wasRunning = Stop-FluentFlyout
    Download-Package
    $dir = Expand-Package
    Install-Certificate -ExtractDir $dir
    Install-MsixBundle  -ExtractDir $dir
    Remove-TempFiles
    if ($wasRunning) { Start-FluentFlyout }
    Write-Host ''
    Write-Success 'All done!'
} catch {
    Write-Host ''
    Write-Fail "Error: $_"
    Write-Warn "Temp folder: $TempDir"
    if (-not $Silent) { Read-Host 'Press Enter to exit' | Out-Null }
    exit 1
}

if (-not $Silent) {
    Write-Host ''
    Read-Host 'Press Enter to exit' | Out-Null
}
