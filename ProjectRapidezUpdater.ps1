# Project Rapidez Updater - Advanced Version
# Features: Pause/Resume downloads, Exit functionality, Status bar, Progress tracking

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http

# Global variables for update management
$global:isPaused = $false
$global:isDownloading = $false
$global:shouldExit = $false
$global:currentDownload = $null
$global:downloadProgress = 0
$global:totalFiles = 0
$global:completedFiles = 0
$global:downloadSpeed = 0
$global:timeRemaining = "Calculating..."
$global:currentFile = ""

# Update configuration
$updateConfig = @{
    ServerUrl = "https://api.github.com/repos/ProjectRapidez/Updates"  # Example URL
    LocalPath = "C:\Users\April\Desktop\Projects\ProjectRapidezUpdater"
    BackupPath = "C:\Users\April\Desktop\Projects\ProjectRapidezUpdater\Backup"
    TempPath = "C:\Users\April\Desktop\Projects\ProjectRapidezUpdater\Temp"
    LogPath = "C:\Users\April\Desktop\Projects\ProjectRapidezUpdater\updater.log"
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
function Create-UpdaterWindow {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Project Rapidez Updater v2.0"
    $form.Size = New-Object System.Drawing.Size(600, 500)
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $form.ForeColor = [System.Drawing.Color]::White
    $form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false
    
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
    $global:progressBar.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 65)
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
    $global:filesProgressLabel.Text = "Files: 0 / 0 completed"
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
    
    # Exit Button
    $global:exitButton = New-Object System.Windows.Forms.Button
    $global:exitButton.Text = "Exit"
    $global:exitButton.Location = New-Object System.Drawing.Point(470, 0)
    $global:exitButton.Size = New-Object System.Drawing.Size(80, 35)
    $global:exitButton.BackColor = [System.Drawing.Color]::FromArgb(108, 117, 125)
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
    $global:statusStrip = New-Object System.Windows.Forms.StatusStrip
    $global:statusStrip.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $global:statusStrip.ForeColor = [System.Drawing.Color]::White
    
    # Status Label in Strip
    $global:statusStripLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $global:statusStripLabel.Text = "Ready"
    $global:statusStripLabel.ForeColor = [System.Drawing.Color]::White
    [void]$global:statusStrip.Items.Add($global:statusStripLabel)
    
    # Progress Label in Strip
    $global:progressStripLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $global:progressStripLabel.Text = "0%"
    $global:progressStripLabel.ForeColor = [System.Drawing.Color]::LightBlue
    [void]$global:statusStrip.Items.Add($global:progressStripLabel)
    
    # Spring element to right-align next items
    $spring = New-Object System.Windows.Forms.ToolStripStatusLabel
    $spring.Spring = $true
    [void]$global:statusStrip.Items.Add($spring)
    
    # Version Label in Strip
    $versionLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $versionLabel.Text = "v2.0"
    $versionLabel.ForeColor = [System.Drawing.Color]::Gray
    [void]$global:statusStrip.Items.Add($versionLabel)
    
    $form.Controls.Add($global:statusStrip)
    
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
        $global:filesProgressLabel.Text = "Files: $FilesCompleted / $TotalFiles completed"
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

# Simulate checking for updates
function Start-UpdateCheck {
    Update-Status "Checking for updates..." "0%"
    $global:downloadStartTime = Get-Date
    
    # Simulate update check
    for ($i = 1; $i -le 10; $i++) {
        if ($global:shouldExit) { 
            Cancel-Update
            return
        }
        
        if ($global:isPaused) {
            $i-- # Stay at same progress when paused
            Update-Status "Check paused..." "Paused"
            Start-Sleep -Milliseconds 500
            continue
        }
        
        Update-Progress ($i * 10) "Checking server..." $i 10 (Get-Random -Min 50 -Max 200)
        Start-Sleep -Milliseconds 300
    }
    
    if (-not $global:shouldExit) {
        if ($global:isPaused) {
            Update-Status "Updates found! Paused before download." "Paused"
            return
        }
        
        Update-Status "Updates available! Starting download..." "0%"
        Start-UpdateDownload
    }
}

# Simulate downloading updates
function Start-UpdateDownload {
    $global:downloadStartTime = Get-Date
    $simulatedFiles = @(
        "ProjectRapidez.exe",
        "config.json", 
        "assets/textures.pak",
        "assets/audio.pak",
        "libs/engine.dll",
        "data/levels.dat",
        "docs/changelog.txt"
    )
    
    $global:totalFiles = $simulatedFiles.Count
    $global:completedFiles = 0
    
    foreach ($file in $simulatedFiles) {
        if ($global:shouldExit) { break }
        
        # Handle pause
        while ($global:isPaused) {
            if ($global:shouldExit) { 
                Cancel-Update
                return 
            }
            
            Update-Status "Download paused - $file" "$($global:completedFiles * 100 / $global:totalFiles)%"
            Start-Sleep -Milliseconds 500
        }
        
        if ($global:shouldExit) { break }
        
        Update-Status "Downloading $file..." "$($global:completedFiles * 100 / $global:totalFiles)%"
        
        # Simulate file download with progress
        $fileSize = Get-Random -Min 100 -Max 1000  # KB
        $downloaded = 0
        
        while ($downloaded -lt $fileSize) {
            # Check if we should exit
            if ($global:shouldExit) { 
                Cancel-Update
                return 
            }
            
            # Handle pause during file download
            if ($global:isPaused) {
                Update-Status "Download paused - $file" "$([Math]::Round(($global:completedFiles + ($downloaded / $fileSize)) * 100 / $global:totalFiles))%"
                Start-Sleep -Milliseconds 500
                continue
            }
            
            if ($global:shouldExit) { break }
            
            $chunkSize = Get-Random -Min 10 -Max 50
            $downloaded = [Math]::Min($fileSize, $downloaded + $chunkSize)
            $speed = Get-Random -Min 100 -Max 500
            
            $fileProgress = ($downloaded / $fileSize) * 100
            $overallProgress = [Math]::Round(($global:completedFiles + ($downloaded / $fileSize)) * 100 / $global:totalFiles)
            
            Update-Progress $overallProgress $file $global:completedFiles $global:totalFiles $speed
            Start-Sleep -Milliseconds (Get-Random -Min 50 -Max 150)
        }
        
        if ($global:shouldExit) { break }
        
        $global:completedFiles++
        Update-Progress ($global:completedFiles * 100 / $global:totalFiles) $file $global:completedFiles $global:totalFiles 0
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
    $global:pauseButton.Text = "Pause"
    $global:isPaused = $false
    
    Write-UpdateLog "Update completed successfully" "INFO"
}

# Cancel update process
function Cancel-Update {
    $global:shouldExit = $true
    $global:isDownloading = $false
    $global:isPaused = $false
    
    Update-Status "Update cancelled by user" "Cancelled"
    
    $global:checkButton.Enabled = $true
    $global:pauseButton.Enabled = $false
    $global:cancelButton.Enabled = $false
    $global:pauseButton.Text = "Pause"
    
    Write-UpdateLog "Update cancelled by user" "WARNING"
}

# Toggle pause/resume
function Toggle-Pause {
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

# Exit application
function Exit-Application {
    if ($global:isDownloading) {
        $result = [System.Windows.Forms.MessageBox]::Show(
            "An update is currently in progress. Are you sure you want to exit?",
            "Exit Confirmation",
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Question
        )
        
        if ($result -eq [System.Windows.Forms.DialogResult]::No) {
            return
        }
    }
    
    Write-UpdateLog "Application exiting" "INFO"
    $global:shouldExit = $true
    $form.Close()
}

# Main execution
Write-Host "Initializing Project Rapidez Updater..." -ForegroundColor Cyan

Initialize-UpdaterDirectories
Write-UpdateLog "Project Rapidez Updater v2.0 starting" "INFO"

# Create and configure the main window
$form = Create-UpdaterWindow

# Wire up button events
$global:checkButton.Add_Click({
    Start-Sleep -Milliseconds 100  # Prevent double-clicks
    $global:checkButton.Enabled = $false
    $global:pauseButton.Enabled = $true
    $global:cancelButton.Enabled = $true
    $global:isDownloading = $true
    
    # Run update check on UI thread using a timer
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 100
    $timer.Add_Tick({
        $timer.Stop()
        $timer.Dispose()
        Start-UpdateCheck
    })
    $timer.Start()
})

$global:pauseButton.Add_Click({ Toggle-Pause })
$global:cancelButton.Add_Click({ Cancel-Update })
$global:exitButton.Add_Click({ Exit-Application })

# Handle form closing
$form.Add_FormClosing({
    param($sender, $e)
    if ($global:isDownloading -and -not $global:shouldExit) {
        $result = [System.Windows.Forms.MessageBox]::Show(
            "An update is currently in progress. Are you sure you want to exit?",
            "Exit Confirmation", 
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Question
        )
        
        if ($result -eq [System.Windows.Forms.DialogResult]::No) {
            $e.Cancel = $true
            return
        }
    }
    
    $global:shouldExit = $true
    Write-UpdateLog "Application closing" "INFO"
})

# Initialize status
Update-Status "Ready to check for updates" "Ready"
Write-UpdateLog "Updater interface initialized" "INFO"

# Show the form and run the application
Write-Host "Launching Project Rapidez Updater GUI..." -ForegroundColor Green
[void][System.Windows.Forms.Application]::EnableVisualStyles()
$form.ShowDialog()

Write-Host "Project Rapidez Updater closed." -ForegroundColor Yellow
