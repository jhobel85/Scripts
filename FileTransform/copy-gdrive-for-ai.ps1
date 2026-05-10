# PowerShell Script: Copy Google Drive Files to Local Archive
# Purpose: Copy files from Google Drive to local folder (1:1 recursive copy)
# Skips specified folders: RecoveryCodes, Karty, Dane
# Skips zip files (.zip extension)
# Usage:
#   .\copy-gdrive-for-ai.ps1                 # Force copy all files
#   .\copy-gdrive-for-ai.ps1 -SkipExisting   # Incremental copy (skip existing files)
#   .\copy-gdrive-for-ai.ps1 -DryRun         # Preview without copying
#   .\copy-gdrive-for-ai.ps1 -SkipExisting -DryRun  # Preview incremental mode

param(
    [string]$Source = "G:\My Drive\",
    [string]$Dest = "F:\GDrive",
    [switch]$DryRun = $false,
    [switch]$SkipExisting = $false
)

Write-Host "`n========================================" -ForegroundColor Blue
Write-Host "Google Drive Archive Copy (1:1)" -ForegroundColor Blue
Write-Host "========================================`n" -ForegroundColor Blue

# Validate source
if (-not (Test-Path $Source)) {
    Write-Host "ERROR: Source not found: $Source" -ForegroundColor Red
    exit 1
}
Write-Host "Source: $Source" -ForegroundColor Green

# Create destination if needed
if (-not $DryRun) {
    if (-not (Test-Path $Dest)) {
        New-Item -ItemType Directory -Path $Dest -Force | Out-Null
    }
}
Write-Host "Destination: $Dest" -ForegroundColor Green

# Skip existing files mode
if ($SkipExisting) {
    Write-Host "Skip existing: Yes (incremental mode)" -ForegroundColor Yellow
} else {
    Write-Host "Skip existing: No (force copy mode)" -ForegroundColor Yellow
}
$skipFolders = @("RecoveryCodes", "Karty", "Dane")
$skipExtensions = @(".zip")
Write-Host "Skipping folders: $($skipFolders -join ', ')" -ForegroundColor Yellow
Write-Host "Skipping extensions: $($skipExtensions -join ', ')" -ForegroundColor Yellow

function Should-SkipPath {
    param([string]$Path)
    
    foreach ($skip in $skipFolders) {
        if ($Path -like "*\$skip\*" -or $Path -like "*\$skip") {
            return $true
        }
    }
    return $false
}

# Recursive copy function
function Copy-DirectoryRecursive {
    param(
        [string]$SourcePath,
        [string]$DestPath,
        [bool]$DryRun,
        [bool]$SkipExisting,
        [ref]$Stats
    )
    
    try {
        $items = Get-ChildItem -Path $SourcePath -Force -ErrorAction SilentlyContinue
        
        foreach ($item in $items) {
            # Check if path should be skipped
            if (Should-SkipPath -Path $item.FullName) {
                Write-Host "  SKIP: $($item.Name)" -ForegroundColor Gray
                continue
            }
            
            $destItem = Join-Path $DestPath $item.Name
            
            if ($item.PSIsContainer) {
                # Directory
                if (-not $DryRun -and -not (Test-Path $destItem)) {
                    New-Item -ItemType Directory -Path $destItem -Force | Out-Null
                }
                
                Write-Host "  DIR:  $($item.Name)" -ForegroundColor Cyan
                $Stats.Value.Directories++
                
                # Recurse into subdirectory
                Copy-DirectoryRecursive -SourcePath $item.FullName -DestPath $destItem -DryRun $DryRun -SkipExisting $SkipExisting -Stats $Stats
            } else {
                # Skip files with excluded extensions
                if ($skipExtensions -contains $item.Extension.ToLower()) {
                    Write-Host "  SKIP: $($item.Name) (zip)" -ForegroundColor Gray
                    $Stats.Value.Skipped++
                    $Stats.Value.SkippedSize += $item.Length
                    continue
                }
                
                # File
                # Check if file already exists and SkipExisting is enabled
                if ($SkipExisting -and (Test-Path $destItem)) {
                    $sizeKb = [Math]::Round($item.Length / 1KB, 2)
                    Write-Host "  SKIP: $($item.Name) (exists)" -ForegroundColor Gray
                    $Stats.Value.Skipped++
                    $Stats.Value.SkippedSize += $item.Length
                } else {
                    # Copy the file
                    if (-not $DryRun) {
                        Copy-Item -Path $item.FullName -Destination $destItem -Force -ErrorAction SilentlyContinue
                    }
                    
                    $sizeKb = [Math]::Round($item.Length / 1KB, 2)
                    Write-Host "  FILE: $($item.Name) ($sizeKb KB)" -ForegroundColor Green
                    $Stats.Value.Files++
                    $Stats.Value.TotalSize += $item.Length
                }
            }
        }
    } catch {
        Write-Host "  ERROR: $_" -ForegroundColor Red
    }
}

# Perform copy
Write-Host "`nCopying files..." -ForegroundColor Yellow
Write-Host ""

$stats = @{
    Files = 0
    Directories = 0
    TotalSize = 0
    Skipped = 0
    SkippedSize = 0
}

$statsRef = [ref]$stats
Copy-DirectoryRecursive -SourcePath $Source -DestPath $Dest -DryRun $DryRun -SkipExisting $SkipExisting -Stats $statsRef

# Summary
Write-Host ""
Write-Host "`n========================================" -ForegroundColor Blue
Write-Host "Summary" -ForegroundColor Blue
Write-Host "========================================" -ForegroundColor Blue
Write-Host "Source:       $Source"
Write-Host "Destination:  $Dest"
Write-Host "Skip folders: $($skipFolders -join ', ')"
Write-Host "Skip extensions: $($skipExtensions -join ', ')"
Write-Host "Skip existing: $(if($SkipExisting) { 'Yes' } else { 'No' })"
Write-Host "Directories:  $($stats.Directories)" -ForegroundColor Cyan
Write-Host "Files:        $($stats.Files)" -ForegroundColor Cyan
Write-Host "Total size:   $([Math]::Round($stats.TotalSize / 1MB, 2)) MB" -ForegroundColor Cyan

if ($stats.Skipped -gt 0) {
    Write-Host "Skipped:      $($stats.Skipped) files" -ForegroundColor Yellow
    Write-Host "Skipped size: $([Math]::Round($stats.SkippedSize / 1MB, 2)) MB" -ForegroundColor Yellow
}

Write-Host ""
if ($DryRun) {
    Write-Host "DRY RUN MODE: No files were copied" -ForegroundColor Yellow
    Write-Host "Run without -DryRun to execute: .\copy-gdrive-for-ai.ps1" -ForegroundColor White
}

Write-Host "Complete!" -ForegroundColor Green
Write-Host ""
