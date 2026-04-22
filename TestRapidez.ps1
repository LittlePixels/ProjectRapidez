# Test script for Rapidez
Write-Host "=== Testing Rapidez Program ===" -ForegroundColor Cyan
Write-Host ""

# Check if executable exists
if (Test-Path "C:\Users\April\Desktop\RapidezProject.exe") {
    Write-Host "[OK] RapidezProject.exe found" -ForegroundColor Green
} else {
    Write-Host "[FAIL] RapidezProject.exe not found" -ForegroundColor Red
    exit 1
}

# Check file size
$fileInfo = Get-Item "C:\Users\April\Desktop\RapidezProject.exe"
Write-Host "[OK] File size: $([math]::Round($fileInfo.Length / 1MB, 2)) MB" -ForegroundColor Green

# Test if it's a valid PE executable
try {
    $peHeader = [System.Reflection.AssemblyName]::GetAssemblyName("C:\Users\April\Desktop\RapidezProject.exe")
    Write-Host "[OK] Valid .NET executable" -ForegroundColor Green
} catch {
    # Single-file executables may not be inspectable this way, try alternative
    $signature = Get-AuthenticodeSignature "C:\Users\April\Desktop\RapidezProject.exe"
    if ($signature.Status -ne "UnknownError") {
        Write-Host "[OK] Valid Windows executable" -ForegroundColor Green
    }
}

# Check if winget is available
Write-Host ""
Write-Host "Checking prerequisites..." -ForegroundColor Yellow
try {
    $wingetVersion = winget --version
    Write-Host "[OK] winget is available: $wingetVersion" -ForegroundColor Green
} catch {
    Write-Host "[WARN] winget not found - program may prompt for this" -ForegroundColor Yellow
}

# Check admin privileges
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    Write-Host "[OK] Running with administrator privileges" -ForegroundColor Green
} else {
    Write-Host "[INFO] Not running as admin - program will request elevation" -ForegroundColor Cyan
}

Write-Host ""
Write-Host "=== Test Complete ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "To run the program manually:" -ForegroundColor White
Write-Host "  Right-click RapidezProject.exe -> Run as Administrator" -ForegroundColor Gray
Write-Host ""
Write-Host "Expected behavior:" -ForegroundColor White
Write-Host "  1. Shows colorful banner with 'RAPIDEZ - Windows Package Updater'" -ForegroundColor Gray
Write-Host "  2. Checks for admin privileges (requests if needed)" -ForegroundColor Gray
Write-Host "  3. Checks for winget availability" -ForegroundColor Gray
Write-Host "  4. Shows controls (ESC to stop, P to pause)" -ForegroundColor Gray
Write-Host "  5. Runs winget upgrade --all" -ForegroundColor Gray
Write-Host "  6. Shows progress bar with package updates" -ForegroundColor Gray
Write-Host "  7. Creates winget_update_log.txt in the same directory" -ForegroundColor Gray
