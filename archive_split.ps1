# Archive Split Script for Windows PowerShell
# Archives a folder, converts to base64, and splits into 24MB chunks

param(
    [Parameter(Mandatory=$true)]
    [string]$FolderToArchive,
    
    [Parameter(Mandatory=$false)]
    [string]$OutputDirectory = "split_archive"
)

# Configuration
$MaxChunkSize = 24 * 1024 * 1024  # 24MB in bytes
$ChunkPrefix = "go.gen"
$ChunkExtension = ".go"

# Function to print usage
function Show-Usage {
    Write-Host "Usage: .\archive_split.ps1 -FolderToArchive <path> [-OutputDirectory <path>]" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "This script will:"
    Write-Host "  1. Create a ZIP archive of the specified folder"
    Write-Host "  2. Convert the archive to base64"
    Write-Host "  3. Split base64 into chunks of max 24MB each"
    Write-Host "  4. Save chunks as go.gen.01.go, go.gen.02.go, etc."
    Write-Host ""
    Write-Host "Example: .\archive_split.ps1 -FolderToArchive .\cache_data"
    exit 1
}

# Check if folder exists
if (-not (Test-Path -Path $FolderToArchive -PathType Container)) {
    Write-Host "Error: Folder '$FolderToArchive' does not exist" -ForegroundColor Red
    Show-Usage
}

# Get absolute paths
$FolderToArchive = (Resolve-Path $FolderToArchive).Path
$OutputDirectory = New-Item -ItemType Directory -Force -Path $OutputDirectory | Select-Object -ExpandProperty FullName

Write-Host "Starting archive split process..." -ForegroundColor Green
Write-Host "Folder to archive: $FolderToArchive"
Write-Host "Output directory: $OutputDirectory"
Write-Host ""

# Step 1: Create ZIP archive
Write-Host "Step 1: Creating ZIP archive..." -ForegroundColor Yellow
$ZipName = "archive_$(Get-Date -Format 'yyyyMMdd_HHmmss').zip"
$ZipPath = Join-Path $OutputDirectory $ZipName

# Create ZIP using .NET compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($FolderToArchive, $ZipPath)

$ZipSize = (Get-Item $ZipPath).Length
Write-Host "✓ Archive created: $ZipName ($ZipSize bytes)" -ForegroundColor Green

# Step 2: Convert to base64
Write-Host "Step 2: Converting to base64..." -ForegroundColor Yellow
$Base64File = Join-Path $OutputDirectory "$ZipName.base64"
$ZipBytes = [System.IO.File]::ReadAllBytes($ZipPath)
$Base64String = [System.Convert]::ToBase64String($ZipBytes)
[System.IO.File]::WriteAllText($Base64File, $Base64String)
Write-Host "✓ Base64 file created" -ForegroundColor Green

# Step 3: Split base64 into chunks
Write-Host "Step 3: Splitting into chunks (max 24MB each)..." -ForegroundColor Yellow

$Base64Content = [System.IO.File]::ReadAllText($Base64File)
$FileSize = $Base64Content.Length
$ChunkCount = [Math]::Ceiling($FileSize / $MaxChunkSize)

Write-Host "Base64 file size: $FileSize bytes"
Write-Host "Number of chunks: $ChunkCount"

$ChunkNum = 1
$Offset = 0

while ($Offset -lt $FileSize) {
    $Remaining = $FileSize - $Offset
    $CurrentChunkSize = [Math]::Min($Remaining, $MaxChunkSize)
    
    $ChunkFileName = "$ChunkPrefix.$($ChunkNum.ToString('00'))$ChunkExtension"
    $ChunkFilePath = Join-Path $OutputDirectory $ChunkFileName
    
    # Extract chunk
    $ChunkContent = $Base64Content.Substring($Offset, $CurrentChunkSize)
    [System.IO.File]::WriteAllText($ChunkFilePath, $ChunkContent)
    
    $ActualSize = (Get-Item $ChunkFilePath).Length
    Write-Host "  Created: $ChunkFileName ($ActualSize bytes)"
    
    $Offset += $CurrentChunkSize
    $ChunkNum++
}

# Cleanup temporary files
Remove-Item $Base64File -Force
Remove-Item $ZipPath -Force

Write-Host ""
Write-Host "✓ Archive split completed successfully!" -ForegroundColor Green
Write-Host "Chunks saved in: $OutputDirectory"
Write-Host "Total chunks: $($ChunkNum - 1)"
