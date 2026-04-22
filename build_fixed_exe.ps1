# Project Rapidez Updater - Build Script for Fixed GUI
# Compiles ProjectRapidezUpdater_Fixed.ps1 into a standalone Windows executable using PS2EXE

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "PROJECT RAPIDEZ UPDATER - BUILD (FIXED)" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan

$sourceScript = "$PSScriptRoot\ProjectRapidezUpdater_Fixed.ps1"
$outputExe    = "$PSScriptRoot\RapidezUpdater.exe"

# Check if source exists
if (-not (Test-Path $sourceScript)) {
    Write-Host "ERROR: Source script not found at $sourceScript" -ForegroundColor Red
    exit 1
}

Write-Host "Source: $sourceScript" -ForegroundColor Green
Write-Host "Output: $outputExe" -ForegroundColor Green

try {
    # Try to use ps2exe if available
    if (Get-Module -ListAvailable -Name ps2exe) {
        Write-Host "Using ps2exe module..." -ForegroundColor Yellow
        Import-Module ps2exe
    } else {
        Write-Host "ps2exe module not found. Installing to CurrentUser scope..." -ForegroundColor Yellow
        Install-Module -Name ps2exe -Force -Scope CurrentUser
        Import-Module ps2exe
    }

    # Build with no console window, appropriate metadata
    Invoke-ps2exe `
        -inputFile  $sourceScript `
        -outputFile $outputExe `
        -noConsole `
        -title    "Project Rapidez Updater" `
        -version  "2.0.0.0" `
        -company  "Rapidez" `
        -product  "Project Rapidez Updater"

    if (Test-Path $outputExe) {
        Write-Host "✅ SUCCESS: EXE compiled successfully!" -ForegroundColor Green
        Write-Host "Output: $outputExe" -ForegroundColor Cyan
        $fileSize = (Get-Item $outputExe).Length / 1MB
        Write-Host "Size: $([math]::Round($fileSize, 2)) MB" -ForegroundColor Cyan
    } else {
        Write-Host "❌ ERROR: EXE compilation failed (output file not found)" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "❌ ERROR: Failed to compile EXE - $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "💡 You can still run the updater directly with:" -ForegroundColor Yellow
    Write-Host "   powershell -ExecutionPolicy Bypass -File `"$sourceScript`"" -ForegroundColor Cyan
    exit 1
}

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "BUILD COMPLETE" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
