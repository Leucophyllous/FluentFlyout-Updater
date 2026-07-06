#Requires -Version 5.1
# Build.ps1 - Compiles FluentFlyout-Updater.ps1 into a standalone EXE
$ErrorActionPreference = 'Stop'
$Root    = $PSScriptRoot
$Ps1     = Join-Path $Root 'FluentFlyout-Updater.ps1'
$PngIcon = Join-Path $Root 'icon.png'
$IcoIcon = Join-Path $Root 'icon.ico'
$OutExe  = Join-Path $Root 'FluentFlyout-Updater.exe'

function Write-Step    { param([string]$m) Write-Host "[Build] $m" -ForegroundColor Cyan  }
function Write-Success { param([string]$m) Write-Host "[Build] $m" -ForegroundColor Green }
function Write-Fail    { param([string]$m) Write-Host "[Build] $m" -ForegroundColor Red   }

# ---- 1. Install ps2exe if missing ----
Write-Step 'Checking ps2exe...'
if (-not (Get-Module -ListAvailable -Name ps2exe)) {
    Write-Step 'Installing ps2exe from PSGallery...'
    Install-Module ps2exe -Scope CurrentUser -Force -AllowClobber
}
Import-Module ps2exe -Force
Write-Success 'ps2exe ready.'

# ---- 2. Convert PNG -> ICO ----
if (Test-Path $PngIcon) {
    Write-Step 'Converting icon.png to icon.ico...'
    Add-Type -AssemblyName System.Drawing

    $png    = [System.Drawing.Image]::FromFile($PngIcon)
    $bmp    = New-Object System.Drawing.Bitmap($png)
    $stream = New-Object System.IO.MemoryStream

    # ICO format: ICONDIR + ICONDIRENTRY + BMP/PNG data
    $imgStream = New-Object System.IO.MemoryStream
    $bmp.Save($imgStream, [System.Drawing.Imaging.ImageFormat]::Png)
    $imgBytes = $imgStream.ToArray()

    $bw = New-Object System.IO.BinaryWriter($stream)
    # ICONDIR
    $bw.Write([uint16]0)      # reserved
    $bw.Write([uint16]1)      # type: ICO
    $bw.Write([uint16]1)      # image count

    # ICONDIRENTRY
    $w = [Math]::Min($bmp.Width,  255)
    $h = [Math]::Min($bmp.Height, 255)
    $bw.Write([byte]$w)
    $bw.Write([byte]$h)
    $bw.Write([byte]0)        # color count
    $bw.Write([byte]0)        # reserved
    $bw.Write([uint16]1)      # planes
    $bw.Write([uint16]32)     # bit count
    $bw.Write([uint32]$imgBytes.Length)
    $bw.Write([uint32]22)     # offset (6 + 16)

    $bw.Write($imgBytes)
    $bw.Flush()

    [System.IO.File]::WriteAllBytes($IcoIcon, $stream.ToArray())
    $png.Dispose(); $bmp.Dispose(); $stream.Dispose()
    Write-Success 'icon.ico created.'
} else {
    Write-Host '[Build] icon.png not found - building without icon.' -ForegroundColor Yellow
    $IcoIcon = $null
}

# ---- 3. Compile EXE ----
Write-Step 'Compiling EXE...'
$params = @{
    inputFile       = $Ps1
    outputFile      = $OutExe
    requireAdmin    = $true      # always run as admin
    noConsole       = $false     # keep console window (shows progress)
    title           = 'FluentFlyout Updater'
    description     = 'FluentFlyout auto-updater'
    company         = ''
    product         = 'FluentFlyout Updater'
    copyright       = ''
    version         = '1.0.0.0'
    x64             = $true
}
if ($IcoIcon) { $params['iconFile'] = $IcoIcon }

Invoke-ps2exe @params

if (Test-Path $OutExe) {
    Write-Success "Build complete: $OutExe"
} else {
    Write-Fail 'EXE was not created. Check errors above.'
    exit 1
}

Write-Host ''
Read-Host 'Press Enter to exit' | Out-Null
