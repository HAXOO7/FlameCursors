#install-flame-cursors.ps1
#Registers the animated Flame cursor pack as a NEW Windows cursor scheme.
#
# - Never overwrites or modifies system cursor files (.cur in C:\Windows\Cursors).
# - Copies the multi-size animated .cur set to %USERPROFILE%\Cursors\FlameAnim.
# - Registers a HKCU scheme "Flame" so it appears as a selectable option in
#   Settings > Personalization > Mouse  /  Mouse Properties > Pointers.
# - Reversible: run with -Uninstall to remove the scheme + files.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File .\install-flame-cursors.ps1
#   powershell -ExecutionPolicy Bypass -File .\install-flame-cursors.ps1 -Uninstall

param(
    [switch]$Uninstall,
    [ValidateSet('32','64','128')]
    [string]$Size = '32'
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot        # repo root (contains 'out')
$SrcDir = Join-Path $Root (Join-Path 'out' $Size)   # e.g. out\32
$SchemeName = 'Flame'
$DestDir = Join-Path $env:USERPROFILE "Cursors\$SchemeName"
$RegPath = 'HKCU:\Control Panel\Cursors\Schemes'
$RegKey = Join-Path $RegPath $SchemeName

function Write-Step($msg) { Write-Host "  $msg" -ForegroundColor Cyan }

# ---------------------------------------------------------------------------
if ($Uninstall) {
    Write-Host "Uninstalling $SchemeName cursor scheme..." -ForegroundColor Yellow
    if (Test-Path $RegKey) {
        Remove-Item -LiteralPath $RegKey -ErrorAction SilentlyContinue
        Write-Step "Removed HKCU scheme registry key."
    } else {
        Write-Step "No registry key found (already uninstalled?)."
    }
    if (Test-Path $DestDir) {
        Remove-Item -LiteralPath $DestDir -Recurse -Force
        Write-Step "Removed cursor files from $DestDir."
    } else {
        Write-Step "No cursor files found to remove."
    }
    # Refresh the cursor subsystem (best-effort, silent).
    try { Start-Process -FilePath 'rundll32.exe' -ArgumentList 'shell32.dll,Control_RunDLL,main.cpl' -WindowStyle Hidden } catch {}
    Write-Host "Uninstall complete. Native system cursors were never modified." -ForegroundColor Green
    return
}

# ---------------------------------------------------------------------------
Write-Host "Installing $SchemeName animated cursor pack..." -ForegroundColor Green

# 1. Sanity-check source files
$curFiles = Get-ChildItem -Path $SrcDir -Recurse -Filter *.cur
if (-not $curFiles -or $curFiles.Count -eq 0) {
    throw "No .cur files found under '$SrcDir'. Run 'python gen_frames.py' first."
}
Write-Step "Found $($curFiles.Count) source .cur files."

# 2. Copy the chosen-size .cur set to the user scheme dir (flat).
if (-not (Test-Path $DestDir)) {
    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
}
Copy-Item -Path (Join-Path $SrcDir '*.cur') -Destination $DestDir -Force
Write-Step "Copied $Size-px cursors to $DestDir"

# 3. Build the scheme string.
#    Windows scheme slot order (15 slots):
#    Arrow, I-Beam, Busy, Busy Alternate, Crosshair, Hand, No, Not Allowed,
#    Sizing NE-SW, Sizing NW-SE, Sizing N-S, Sizing E-W, Up-arrow, Wait, Alias
#    The scheme value is the comma-joined list of the .cur file names in this
#    canonical order. (Windows resolves them against the scheme's directory.)
$SchemeOrder = @(
    'pntr.cur',   # Arrow
    'txt.cur',    # I-Beam
    'wrk.cur',    # Busy
    'alt.cur',    # Busy Alternate
    'crs.cur',    # Crosshair
    'hnd.cur',    # Hand
    'unvl.cur',   # No
    'lnk.cur',    # Not Allowed
    'dgn2.cur',   # Sizing NE-SW
    'dgn1.cur',   # Sizing NW-SE
    'vrt.cur',    # Sizing N-S
    'hrz.cur',    # Sizing E-W
    'mv.cur',     # Up-arrow
    'bsy.cur',    # Wait
    'hlp.cur'     # Alias
)
$SchemeValue = $SchemeOrder -join ','

# 4. Register the HKCU scheme (create parent if missing)
if (-not (Test-Path $RegPath)) {
    New-Item -Path $RegPath -Force | Out-Null
}
if (Test-Path $RegKey) { Remove-Item -LiteralPath $RegKey }
New-Item -Path $RegKey -Force | Out-Null
Set-ItemProperty -Path $RegKey -Name '(Default)' -Value $SchemeValue -Type String
Write-Step "Registered scheme '$SchemeName' at $RegKey"

# 5. Apply as the active scheme for the user.
Set-ItemProperty -Path 'HKCU:\Control Panel\Cursors' -Name '(Default)' -Value $SchemeName -Type String
Write-Step "Set '$SchemeName' as your active cursor scheme."

# 6. Refresh the cursor subsystem (best-effort, silent).
try { Start-Process -FilePath 'rundll32.exe' -ArgumentList 'shell32.dll,Control_RunDLL,main.cpl' -WindowStyle Hidden } catch {}

Write-Host ""
Write-Host "Done. To apply immediately, sign out/in or:" -ForegroundColor Green
Write-Host "  Settings > Personalization > Mouse  (select 'Flame')"
Write-Host "Reversible anytime:  .\install-flame-cursors.ps1 -Uninstall"
Write-Host "Native system cursors were not modified." -ForegroundColor DarkGray
