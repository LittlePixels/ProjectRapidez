# Project Rapidez Updater - Advanced Version
# Features: Pause/Resume downloads, Exit functionality, Status bar, Progress tracking

# Ensure script is running with administrator privileges (required for winget / system updates)
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Please start PowerShell as *Administrator* before running ProjectRapidezUpdater_Fixed.ps1." -ForegroundColor Yellow
    Write-Host "Updater will not continue without admin rights." -ForegroundColor Yellow
    if ($Host.Name -eq 'ConsoleHost') {
        Write-Host "Press Enter to close this window..." -ForegroundColor DarkGray
        [void](Read-Host)
    }
    return
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http

# Global variables for update management
$global:isPaused = $false
$global:isDownloading = $false
$global:shouldExit = $false
$global:shouldSkip = $false
$global:currentDownload = $null
$global:downloadProgress = 0
$global:totalFiles = 0
$global:completedFiles = 0
$global:skippedFiles = 0
$global:downloadSpeed = 0
$global:timeRemaining = "Calculating..."
$global:currentFile = ""

# Update configuration
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$updateConfig = @{
    LocalPath  = $ScriptDir
    BackupPath = "$ScriptDir\Backup"
    TempPath   = "$ScriptDir\Temp"
    LogPath    = "$ScriptDir\updater.log"
}

# Create directories if they don't exist
function Initialize-UpdaterDirectories {
    foreach ($path in @($updateConfig.BackupPath, $updateConfig.TempPath)) {
        if (-not (Test-Path $path)) {
            New-Item -ItemType Directory -Path $path -Force | Out-Null
        }
    }
}

# Logging function
function Write-UpdateLog {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$Level] $Message"
    Add-Content -Path $updateConfig.LogPath -Value $logEntry
    Write-Host $logEntry -ForegroundColor $(switch($Level) {
        "INFO" { "Green" }
        "WARNING" { "Yellow" } 
        "ERROR" { "Red" }
        default { "White" }
    })
}

# Create the main updater window
function New-UpdaterWindow {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Project Rapidez Updater v2.0"
    $form.Size = New-Object System.Drawing.Size(600, 500)
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $form.ForeColor = [System.Drawing.Color]::White
    $form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
    $form.MaximizeBox = $false
    $form.MinimizeBox = $true
    
    # Header Label
    $headerLabel = New-Object System.Windows.Forms.Label
    $headerLabel.Text = "Project Rapidez Updater"
    $headerLabel.Location = New-Object System.Drawing.Point(20, 20)
    $headerLabel.Size = New-Object System.Drawing.Size(400, 30)
    $headerLabel.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
    $headerLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 122, 255)
    $form.Controls.Add($headerLabel)
    
    # Status Label
    $global:statusLabel = New-Object System.Windows.Forms.Label
    $global:statusLabel.Text = "Ready to check for updates..."
    $global:statusLabel.Location = New-Object System.Drawing.Point(20, 60)
    $global:statusLabel.Size = New-Object System.Drawing.Size(550, 25)
    $global:statusLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10)
    $form.Controls.Add($global:statusLabel)
    
    # Progress Bar
    $global:progressBar = New-Object System.Windows.Forms.ProgressBar
    $global:progressBar.Location = New-Object System.Drawing.Point(20, 100)
    $global:progressBar.Size = New-Object System.Drawing.Size(550, 25)
    $global:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
    $global:progressBar.Value = 0
    $form.Controls.Add($global:progressBar)
    
    # Progress Details Panel
    $detailsPanel = New-Object System.Windows.Forms.Panel
    $detailsPanel.Location = New-Object System.Drawing.Point(20, 140)
    $detailsPanel.Size = New-Object System.Drawing.Size(550, 120)
    $detailsPanel.BackColor = [System.Drawing.Color]::FromArgb(37, 37, 38)
    $detailsPanel.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $form.Controls.Add($detailsPanel)
    
    # Current File Label
    $global:currentFileLabel = New-Object System.Windows.Forms.Label
    $global:currentFileLabel.Text = "Current file: None"
    $global:currentFileLabel.Location = New-Object System.Drawing.Point(10, 10)
    $global:currentFileLabel.Size = New-Object System.Drawing.Size(530, 20)
    $global:currentFileLabel.ForeColor = [System.Drawing.Color]::White
    $detailsPanel.Controls.Add($global:currentFileLabel)
    
    # Files Progress Label
    $global:filesProgressLabel = New-Object System.Windows.Forms.Label
    $global:filesProgressLabel.Text = "Files: 0 / 0 completed, 0 skipped"
    $global:filesProgressLabel.Location = New-Object System.Drawing.Point(10, 35)
    $global:filesProgressLabel.Size = New-Object System.Drawing.Size(250, 20)
    $global:filesProgressLabel.ForeColor = [System.Drawing.Color]::LightGray
    $detailsPanel.Controls.Add($global:filesProgressLabel)
    
    # Download Speed Label
    $global:speedLabel = New-Object System.Windows.Forms.Label
    $global:speedLabel.Text = "Speed: 0 KB/s"
    $global:speedLabel.Location = New-Object System.Drawing.Point(280, 35)
    $global:speedLabel.Size = New-Object System.Drawing.Size(250, 20)
    $global:speedLabel.ForeColor = [System.Drawing.Color]::LightGray
    $detailsPanel.Controls.Add($global:speedLabel)
    
    # Time Remaining Label
    $global:timeLabel = New-Object System.Windows.Forms.Label
    $global:timeLabel.Text = "Time remaining: Calculating..."
    $global:timeLabel.Location = New-Object System.Drawing.Point(10, 60)
    $global:timeLabel.Size = New-Object System.Drawing.Size(530, 20)
    $global:timeLabel.ForeColor = [System.Drawing.Color]::LightGray
    $detailsPanel.Controls.Add($global:timeLabel)
    
    # Control Buttons Panel
    $buttonPanel = New-Object System.Windows.Forms.Panel
    $buttonPanel.Location = New-Object System.Drawing.Point(20, 280)
    $buttonPanel.Size = New-Object System.Drawing.Size(550, 50)
    $form.Controls.Add($buttonPanel)
    
    # Check for Updates Button
    $global:checkButton = New-Object System.Windows.Forms.Button
    $global:checkButton.Text = "Check for Updates"
    $global:checkButton.Location = New-Object System.Drawing.Point(0, 0)
    $global:checkButton.Size = New-Object System.Drawing.Size(130, 35)
    $global:checkButton.BackColor = [System.Drawing.Color]::FromArgb(0, 122, 255)
    $global:checkButton.ForeColor = [System.Drawing.Color]::White
    $global:checkButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $global:checkButton.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $buttonPanel.Controls.Add($global:checkButton)
    
    # Pause/Resume Button
    $global:pauseButton = New-Object System.Windows.Forms.Button
    $global:pauseButton.Text = "Pause"
    $global:pauseButton.Location = New-Object System.Drawing.Point(140, 0)
    $global:pauseButton.Size = New-Object System.Drawing.Size(80, 35)
    $global:pauseButton.BackColor = [System.Drawing.Color]::FromArgb(255, 193, 7)
    $global:pauseButton.ForeColor = [System.Drawing.Color]::Black
    $global:pauseButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $global:pauseButton.Enabled = $false
    $buttonPanel.Controls.Add($global:pauseButton)
    
    # Cancel Button
    $global:cancelButton = New-Object System.Windows.Forms.Button
    $global:cancelButton.Text = "Cancel"
    $global:cancelButton.Location = New-Object System.Drawing.Point(230, 0)
    $global:cancelButton.Size = New-Object System.Drawing.Size(80, 35)
    $global:cancelButton.BackColor = [System.Drawing.Color]::FromArgb(220, 53, 69)
    $global:cancelButton.ForeColor = [System.Drawing.Color]::White
    $global:cancelButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $global:cancelButton.Enabled = $false
    $buttonPanel.Controls.Add($global:cancelButton)
    
    # Skip Button
    $global:skipButton = New-Object System.Windows.Forms.Button
    $global:skipButton.Text = "Skip Update"
    $global:skipButton.Location = New-Object System.Drawing.Point(320, 0)
    $global:skipButton.Size = New-Object System.Drawing.Size(100, 35)
    $global:skipButton.BackColor = [System.Drawing.Color]::FromArgb(108, 117, 125)
    $global:skipButton.ForeColor = [System.Drawing.Color]::White
    $global:skipButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $global:skipButton.Enabled = $false
    $buttonPanel.Controls.Add($global:skipButton)
    
    # Exit Button
    $global:exitButton = New-Object System.Windows.Forms.Button
    $global:exitButton.Text = "Exit"
    $global:exitButton.Location = New-Object System.Drawing.Point(430, 0)
    $global:exitButton.Size = New-Object System.Drawing.Size(80, 35)
    $global:exitButton.BackColor = [System.Drawing.Color]::FromArgb(72, 72, 72)
    $global:exitButton.ForeColor = [System.Drawing.Color]::White
    $global:exitButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $buttonPanel.Controls.Add($global:exitButton)
    
    # Log TextBox
    $global:logTextBox = New-Object System.Windows.Forms.TextBox
    $global:logTextBox.Location = New-Object System.Drawing.Point(20, 350)
    $global:logTextBox.Size = New-Object System.Drawing.Size(550, 100)
    $global:logTextBox.Multiline = $true
    $global:logTextBox.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
    $global:logTextBox.ReadOnly = $true
    $global:logTextBox.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $global:logTextBox.ForeColor = [System.Drawing.Color]::LightGray
    $global:logTextBox.Font = New-Object System.Drawing.Font("Consolas", 8)
    $form.Controls.Add($global:logTextBox)
    
    # Status Strip (Status Bar)
    $statusStrip = New-Object System.Windows.Forms.StatusStrip
    $statusStrip.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $statusStrip.ForeColor = [System.Drawing.Color]::White
    
    # Status Label in Strip
    $global:statusStripLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $global:statusStripLabel.Text = "Ready"
    $global:statusStripLabel.ForeColor = [System.Drawing.Color]::White
    [void]$statusStrip.Items.Add($global:statusStripLabel)
    
    # Progress Label in Strip
    $global:progressStripLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $global:progressStripLabel.Text = "0%"
    $global:progressStripLabel.ForeColor = [System.Drawing.Color]::LightBlue
    [void]$statusStrip.Items.Add($global:progressStripLabel)
    
    # Spring element to right-align next items
    $spring = New-Object System.Windows.Forms.ToolStripStatusLabel
    $spring.Spring = $true
    [void]$statusStrip.Items.Add($spring)
    
    # Version Label in Strip
    $versionLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $versionLabel.Text = "v2.0"
    $versionLabel.ForeColor = [System.Drawing.Color]::Gray
    [void]$statusStrip.Items.Add($versionLabel)
    
    $form.Controls.Add($statusStrip)
    
    # Set up event handlers
    $global:checkButton.Add_Click({
        $global:checkButton.Enabled = $false
        $global:pauseButton.Enabled = $true
        $global:cancelButton.Enabled = $true
        $global:skipButton.Enabled = $true
        $global:isDownloading = $true
        [System.Windows.Forms.Application]::DoEvents()
        Start-UpdateCheck
    })
    
    $global:pauseButton.Add_Click({
        Switch-Pause
    })
    
    $global:cancelButton.Add_Click({
        Stop-Update
    })
    
    $global:skipButton.Add_Click({
        Skip-Update
    })
    
    $global:exitButton.Add_Click({
        Exit-Application $form
    })
    
    # Handle form closing
    $form.add_FormClosing({
        param($eventSender, $e)
        
        # Allow window to close immediately; if downloading, mark exit and log, but no popup
        if ($global:isDownloading -and -not $global:shouldExit) {
            Write-UpdateLog "Window closed while update in progress; cancelling update and exiting" "WARNING"
            Stop-Update
        }
        
        $global:shouldExit = $true
        Write-UpdateLog "Application closing" "INFO"
    })
    
    return $form
}

# Update status in both main label and status bar
function Update-Status {
    param([string]$Status, [string]$ProgressText = "")
    
    if ($global:statusLabel) {
        $global:statusLabel.Text = $Status
    }
    
    if ($global:statusStripLabel) {
        $global:statusStripLabel.Text = $Status
    }
    
    if ($ProgressText -and $global:progressStripLabel) {
        $global:progressStripLabel.Text = $ProgressText
    }
    
    # Add to log
    $timestamp = Get-Date -Format "HH:mm:ss"
    $logEntry = "[$timestamp] $Status"
    
    if ($global:logTextBox) {
        $global:logTextBox.AppendText($logEntry + "`r`n")
        $global:logTextBox.SelectionStart = $global:logTextBox.Text.Length
        $global:logTextBox.ScrollToCaret()
    }
    
    # Allow UI to update
    [System.Windows.Forms.Application]::DoEvents()
}

# Update progress display
function Update-Progress {
    param([int]$Percentage, [string]$CurrentFile = "", [int]$FilesCompleted = 0, [int]$TotalFiles = 0, [double]$Speed = 0)
    
    if ($global:progressBar) {
        $global:progressBar.Value = [Math]::Min(100, [Math]::Max(0, $Percentage))
    }
    
    if ($global:progressStripLabel) {
        $global:progressStripLabel.Text = "$Percentage%"
    }
    
    if ($CurrentFile -and $global:currentFileLabel) {
        $global:currentFileLabel.Text = "Current file: $CurrentFile"
    }
    
    if ($TotalFiles -gt 0 -and $global:filesProgressLabel) {
        $skippedText = if ($global:skippedFiles -gt 0) { ", $($global:skippedFiles) skipped" } else { "" }
        $global:filesProgressLabel.Text = "Files: $FilesCompleted / $TotalFiles completed$skippedText"
    }
    
    if ($Speed -gt 0 -and $global:speedLabel) {
        $speedText = if ($Speed -gt 1024) { 
            "{0:N1} MB/s" -f ($Speed / 1024) 
        } else { 
            "{0:N1} KB/s" -f $Speed 
        }
        $global:speedLabel.Text = "Speed: $speedText"
    }
    
    # Calculate time remaining
    if ($Speed -gt 0 -and $Percentage -lt 100 -and $Percentage -gt 0 -and (Get-Variable -Name 'global:downloadStartTime' -ErrorAction SilentlyContinue)) {
        $remainingPercent = 100 - $Percentage
        $elapsedTime = (Get-Date).Subtract($global:downloadStartTime).TotalSeconds
        $timeRemainingSeconds = ($remainingPercent / $Percentage) * $elapsedTime
        
        if ($timeRemainingSeconds -gt 3600) {
            $timeText = "{0:N0}h {1:N0}m" -f ($timeRemainingSeconds / 3600), (($timeRemainingSeconds % 3600) / 60)
        } elseif ($timeRemainingSeconds -gt 60) {
            $timeText = "{0:N0}m {1:N0}s" -f ($timeRemainingSeconds / 60), ($timeRemainingSeconds % 60)
        } else {
            $timeText = "{0:N0}s" -f $timeRemainingSeconds
        }
        
        if ($global:timeLabel) {
            $global:timeLabel.Text = "Time remaining: $timeText"
        }
    }
    
    # Allow UI to update
    [System.Windows.Forms.Application]::DoEvents()
}

# Compact custom dialog listing available updates (avoids oversized MessageBox)
function Show-UpdatesDialog {
    param([object[]]$packages)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = "Updates Available"
    $dialog.Size = New-Object System.Drawing.Size(540, 370)
    $dialog.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $dialog.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $dialog.ForeColor = [System.Drawing.Color]::White
    $dialog.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $dialog.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "$($packages.Count) update(s) available. Install all now?"
    $lbl.Location = New-Object System.Drawing.Point(15, 12)
    $lbl.Size = New-Object System.Drawing.Size(500, 20)
    $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $dialog.Controls.Add($lbl)

    $list = New-Object System.Windows.Forms.ListBox
    $list.Location = New-Object System.Drawing.Point(15, 40)
    $list.Size = New-Object System.Drawing.Size(500, 240)
    $list.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $list.ForeColor = [System.Drawing.Color]::White
    $list.Font = New-Object System.Drawing.Font("Consolas", 8)
    $list.HorizontalScrollbar = $true
    foreach ($pkg in $packages) {
        [void]$list.Items.Add("$($pkg.Name)   $($pkg.Version) -> $($pkg.Available)")
    }
    $dialog.Controls.Add($list)

    $yesBtn = New-Object System.Windows.Forms.Button
    $yesBtn.Text = "Install All"
    $yesBtn.Location = New-Object System.Drawing.Point(310, 295)
    $yesBtn.Size = New-Object System.Drawing.Size(95, 30)
    $yesBtn.BackColor = [System.Drawing.Color]::FromArgb(0, 122, 255)
    $yesBtn.ForeColor = [System.Drawing.Color]::White
    $yesBtn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $yesBtn.DialogResult = [System.Windows.Forms.DialogResult]::Yes
    $dialog.Controls.Add($yesBtn)

    $noBtn = New-Object System.Windows.Forms.Button
    $noBtn.Text = "Skip"
    $noBtn.Location = New-Object System.Drawing.Point(420, 295)
    $noBtn.Size = New-Object System.Drawing.Size(95, 30)
    $noBtn.BackColor = [System.Drawing.Color]::FromArgb(108, 117, 125)
    $noBtn.ForeColor = [System.Drawing.Color]::White
    $noBtn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $noBtn.DialogResult = [System.Windows.Forms.DialogResult]::No
    $dialog.Controls.Add($noBtn)

    $dialog.AcceptButton = $yesBtn
    $dialog.CancelButton = $noBtn
    return $dialog.ShowDialog()
}

# Check for real updates using winget
function Start-UpdateCheck {
    Update-Status "Checking for available updates via winget..." "Scanning"
    $global:downloadStartTime = Get-Date

    # Verify winget is available
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Update-Status "Error: winget (Windows Package Manager) not found." "Error"
        Write-UpdateLog "winget not found on this system" "ERROR"
        $global:isDownloading = $false
        $global:checkButton.Enabled = $true
        $global:pauseButton.Enabled = $false
        $global:cancelButton.Enabled = $false
        $global:skipButton.Enabled = $false
        [System.Windows.Forms.MessageBox]::Show(
            "winget (Windows Package Manager) is not installed or not in PATH.`nPlease install it via the Microsoft Store (search 'App Installer').",
            "winget Not Found",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
        return
    }

    Update-Progress 15 "Querying installed packages..." 0 0 0
    [System.Windows.Forms.Application]::DoEvents()

    if ($global:shouldExit) { Stop-Update; return }

    # Run winget upgrade asynchronously so DoEvents keeps the UI alive
    $tempOut = [System.IO.Path]::GetTempFileName()
    $proc = Start-Process -FilePath "winget" `
        -ArgumentList @("upgrade", "--include-unknown", "--accept-source-agreements") `
        -RedirectStandardOutput $tempOut `
        -NoNewWindow -PassThru -ErrorAction SilentlyContinue

    if (-not $proc) {
        Update-Status "Error: failed to launch winget." "Error"
        Write-UpdateLog "Start-Process winget returned null" "ERROR"
        $global:isDownloading = $false
        $global:checkButton.Enabled = $true
        $global:pauseButton.Enabled = $false
        $global:cancelButton.Enabled = $false
        $global:skipButton.Enabled = $false
        Remove-Item $tempOut -Force -ErrorAction SilentlyContinue
        return
    }

    while (-not $proc.HasExited) {
        if ($global:shouldExit) {
            $proc.Kill()
            Remove-Item $tempOut -Force -ErrorAction SilentlyContinue
            Stop-Update
            return
        }
        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 250
    }

    $rawLines = Get-Content $tempOut -Encoding UTF8 -ErrorAction SilentlyContinue
    Remove-Item $tempOut -Force -ErrorAction SilentlyContinue

    Update-Progress 80 "Parsing results..." 0 0 0
    [System.Windows.Forms.Application]::DoEvents()

    $upgradablePackages = Get-WingetUpgradeList $rawLines

    Update-Progress 100 "Scan complete" 0 0 0
    [System.Windows.Forms.Application]::DoEvents()

    if ($global:shouldExit) { Stop-Update; return }

    Write-UpdateLog "winget scan complete. Found $($upgradablePackages.Count) upgradable package(s)." "INFO"

    if ($upgradablePackages.Count -eq 0) {
        Update-Status "All packages are up to date!" "Up to date"
        $global:isDownloading = $false
        $global:checkButton.Enabled = $true
        $global:pauseButton.Enabled = $false
        $global:cancelButton.Enabled = $false
        $global:skipButton.Enabled = $false
        [System.Windows.Forms.MessageBox]::Show(
            "All installed packages are up to date!",
            "No Updates Available",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
        return
    }

    if ($global:shouldSkip) { Complete-Skip; return }

    $updateDialog = Show-UpdatesDialog $upgradablePackages

    if ($updateDialog -eq [System.Windows.Forms.DialogResult]::No) {
        Update-Status "Updates available but skipped by user." "Skipped"
        Complete-Skip
        return
    }

    Update-Status "Starting updates..." "0%"
    Start-PackageUpdates $upgradablePackages
}

# Parse 'winget upgrade' table output into objects
function Get-WingetUpgradeList {
    param([string[]]$lines)

    $packages = @()
    $separatorFound = $false

    foreach ($line in $lines) {
        # Winget uses a dashed separator between the header row and data rows
        if (-not $separatorFound) {
            if ($line -match '^-{5,}') { $separatorFound = $true }
            continue
        }

        # Stop at the trailing summary line or blank lines
        if ($line -match '^\d+ (upgrade|package)' -or $line.Trim() -eq '') { continue }

        # Columns: Name <2+spaces> Id <2+spaces> Version <2+spaces> Available [Source]
        if ($line -match '^(.+?)\s{2,}(\S+)\s{2,}(\S+)\s{2,}(\S+)') {
            $packages += [PSCustomObject]@{
                Name      = $Matches[1].Trim()
                Id        = $Matches[2].Trim()
                Version   = $Matches[3].Trim()
                Available = $Matches[4].Trim()
            }
        }
    }

    return $packages
}

# Install real updates via winget, one package at a time
function Start-PackageUpdates {
    param([object[]]$packages)

    $global:totalFiles = $packages.Count
    $global:completedFiles = 0
    $global:downloadStartTime = Get-Date

    foreach ($pkg in $packages) {
        if ($global:shouldExit) { Stop-Update; return }

        # Honour pause/skip while waiting between packages
        while ($global:isPaused) {
            if ($global:shouldExit) { Stop-Update; return }
            if ($global:shouldSkip) { Complete-Skip; return }
            Update-Status "Paused - ready to install $($pkg.Name)" "Paused"
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 500
        }

        if ($global:shouldSkip) { Complete-Skip; return }

        $overallPct = if ($global:totalFiles -gt 0) {
            [Math]::Round($global:completedFiles * 100 / $global:totalFiles)
        } else { 0 }

        Update-Status "Installing $($pkg.Name) $($pkg.Available)..." "$overallPct%"
        Update-Progress $overallPct $pkg.Name $global:completedFiles $global:totalFiles 0
        Write-UpdateLog "Upgrading: $($pkg.Name)  ($($pkg.Version) -> $($pkg.Available))  [id: $($pkg.Id)]" "INFO"

        # Marquee while winget is running (real percentage unknown)
        $global:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
        $global:progressBar.MarqueeAnimationSpeed = 30
        [System.Windows.Forms.Application]::DoEvents()

        $tempOut = [System.IO.Path]::GetTempFileName()
        $proc = Start-Process -FilePath "winget" `
            -ArgumentList @("upgrade", "--id", $pkg.Id, "--silent", "--accept-source-agreements", "--accept-package-agreements") `
            -RedirectStandardOutput $tempOut `
            -NoNewWindow -PassThru -ErrorAction SilentlyContinue

        if (-not $proc) {
            Write-UpdateLog "Failed to launch winget for: $($pkg.Name)" "WARNING"
            $global:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
            Remove-Item $tempOut -Force -ErrorAction SilentlyContinue
            $global:completedFiles++
        } else {
            # Wait with UI still responsive
            while (-not $proc.HasExited) {
                if ($global:shouldExit) {
                    $proc.Kill()
                    Remove-Item $tempOut -Force -ErrorAction SilentlyContinue
                    $global:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
                    Stop-Update
                    return
                }
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 300
            }

            $global:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
            Remove-Item $tempOut -Force -ErrorAction SilentlyContinue
            $global:completedFiles++

            if ($proc.ExitCode -eq 0) {
                Write-UpdateLog "Successfully upgraded: $($pkg.Name)" "INFO"
            } else {
                Write-UpdateLog "Upgrade returned exit code $($proc.ExitCode) for: $($pkg.Name)" "WARNING"
            }
        }

        $newPct = [Math]::Round($global:completedFiles * 100 / $global:totalFiles)
        Update-Progress $newPct $pkg.Name $global:completedFiles $global:totalFiles 0
        [System.Windows.Forms.Application]::DoEvents()
    }

    if (-not $global:shouldExit) {
        Complete-Update
    }
}

# Complete the update process
function Complete-Update {
    Update-Status "Update completed successfully!" "100%"
    Update-Progress 100 "All files updated" $global:totalFiles $global:totalFiles 0
    
    $global:isDownloading = $false
    $global:checkButton.Enabled = $true
    $global:pauseButton.Enabled = $false
    $global:cancelButton.Enabled = $false
    $global:skipButton.Enabled = $false
    $global:pauseButton.Text = "Pause"
    $global:isPaused = $false
    $global:shouldSkip = $false
    
    Write-UpdateLog "Update completed successfully" "INFO"
}

# Cancel update process
function Stop-Update {
    $global:shouldExit = $false  # Reset exit flag
    $global:isDownloading = $false
    $global:isPaused = $false
    $global:shouldSkip = $false
    
    Update-Status "Update cancelled by user" "Cancelled"
    
    $global:checkButton.Enabled = $true
    $global:pauseButton.Enabled = $false
    $global:cancelButton.Enabled = $false
    $global:skipButton.Enabled = $false
    $global:pauseButton.Text = "Pause"
    
    Write-UpdateLog "Update cancelled by user" "WARNING"
}

# Toggle pause/resume
function Switch-Pause {
    if ($global:isDownloading) {
        $global:isPaused = -not $global:isPaused
        
        if ($global:isPaused) {
            $global:pauseButton.Text = "Resume"
            Update-Status "Download paused" "Paused"
            Write-UpdateLog "Download paused by user" "INFO"
        } else {
            $global:pauseButton.Text = "Pause"
            Update-Status "Resuming download..." "Resuming"
            Write-UpdateLog "Download resumed by user" "INFO"
        }
    }
}

# Skip update functionality (no confirmation popup)
function Skip-Update {
    if ($global:isDownloading) {
        $global:shouldSkip = $true
        Update-Status "Skipping update..." "Skipped"
        Write-UpdateLog "Update skipped by user" "INFO"
    }
}

# Complete skip process (no notification popup)
function Complete-Skip {
    Update-Status "Update skipped - You can check again later" "Skipped"
    
    $global:isDownloading = $false
    $global:checkButton.Enabled = $true
    $global:pauseButton.Enabled = $false
    $global:cancelButton.Enabled = $false
    $global:skipButton.Enabled = $false
    $global:pauseButton.Text = "Pause"
    $global:isPaused = $false
    $global:shouldSkip = $false
    
    Write-UpdateLog "Update skipped - ready for next check" "INFO"
}

# Exit application (no confirmation popup)
function Exit-Application {
    param($formToClose)
    
    if ($global:isDownloading) {
        Write-UpdateLog "Application exit requested while downloading; cancelling update and exiting" "WARNING"
        Stop-Update
    }
    
    Write-UpdateLog "Application exiting" "INFO"
    $global:shouldExit = $true
    
    if ($formToClose) {
        $formToClose.Close()
    }
}

# Main execution
Write-Host "Initializing Project Rapidez Updater..." -ForegroundColor Cyan

# Create necessary directories
Initialize-UpdaterDirectories

Write-UpdateLog "Project Rapidez Updater v2.0 starting" "INFO"

# Create and configure the main window
$form = New-UpdaterWindow
Write-Host "Form object type: $($form.GetType().FullName)" -ForegroundColor Magenta
Write-Host "Form object value: $form" -ForegroundColor Magenta

# Initialize status
Update-Status "Ready to check for updates" "Ready"
Write-UpdateLog "Updater interface initialized" "INFO"

# Show the form and run the application
Write-Host "Launching Project Rapidez Updater GUI..." -ForegroundColor Green
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::Run($form)

Write-Host "Project Rapidez Updater closed." -ForegroundColor Yellow