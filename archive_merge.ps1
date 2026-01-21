# Archive Merge Script for Windows PowerShell
# Reconstructs archive from split base64 chunks

param(
    [Parameter(Mandatory=$true)]
    [string]$ChunksDirectory,
    
    [Parameter(Mandatory=$false)]
    [string]$OutputDirectory = "merged_archive"
)

# Configuration
$ChunkPrefix = "go.gen"
$ChunkExtension = ".go"

# Function to print usage
function Show-Usage {
    Write-Host "Usage: .\archive_merge.ps1 -ChunksDirectory <path> [-OutputDirectory <path>]" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "This script will:"
    Write-Host "  1. Find all go.gen.*.go files in the directory"
    Write-Host "  2. Merge them in order"
    Write-Host "  3. Decode base64 to ZIP archive"
    Write-Host "  4. Extract the archive"
    Write-Host ""
    Write-Host "Example: .\archive_merge.ps1 -ChunksDirectory .\split_archive"
    exit 1
}

# Check if directory exists
if (-not (Test-Path -Path $ChunksDirectory -PathType Container)) {
    Write-Host "Error: Directory '$ChunksDirectory' does not exist" -ForegroundColor Red
    Show-Usage
}

# Get absolute paths
$ChunksDirectory = (Resolve-Path $ChunksDirectory).Path
$OutputDirectory = New-Item -ItemType Directory -Force -Path $OutputDirectory | Select-Object -ExpandProperty FullName

Write-Host "Starting archive merge process..." -ForegroundColor Green
Write-Host "Chunks directory: $ChunksDirectory"
Write-Host "Output directory: $OutputDirectory"
Write-Host ""

# Step 1: Find and sort chunk files
Write-Host "Step 1: Finding chunk files..." -ForegroundColor Yellow
$ChunkFiles = Get-ChildItem -Path $ChunksDirectory -Filter "$ChunkPrefix*$ChunkExtension" | 
    Sort-Object { [int]($_.BaseName -replace "$ChunkPrefix\.", "") }

if ($ChunkFiles.Count -eq 0) {
    Write-Host "Error: No chunk files found matching $ChunkPrefix*$ChunkExtension" -ForegroundColor Red
    exit 1
}

Write-Host "Found $($ChunkFiles.Count) chunk files:"
foreach ($file in $ChunkFiles) {
    $Size = $file.Length
    Write-Host "  $($file.Name) ($Size bytes)"
}

# Step 2: Merge chunks
Write-Host "Step 2: Merging chunks..." -ForegroundColor Yellow
$Base64File = Join-Path $OutputDirectory "merged.base64"
$MergedContent = ""

foreach ($file in $ChunkFiles) {
    $MergedContent += [System.IO.File]::ReadAllText($file.FullName)
}

[System.IO.File]::WriteAllText($Base64File, $MergedContent)
$MergedSize = (Get-Item $Base64File).Length
Write-Host "✓ Merged file size: $MergedSize bytes" -ForegroundColor Green

# Step 3: Decode base64 to ZIP
Write-Host "Step 3: Decoding base64 to ZIP archive..." -ForegroundColor Yellow
$ZipFile = Join-Path $OutputDirectory "restored_archive.zip"

try {
    $Base64Bytes = [System.Convert]::FromBase64String($MergedContent)
    [System.IO.File]::WriteAllBytes($ZipFile, $Base64Bytes)
    $ZipSize = (Get-Item $ZipFile).Length
    Write-Host "✓ ZIP archive created: $(Split-Path $ZipFile -Leaf) ($ZipSize bytes)" -ForegroundColor Green
} catch {
    Write-Host "Error: Failed to decode base64: $_" -ForegroundColor Red
    exit 1
}

# Step 4: Extract archive
Write-Host "Step 4: Extracting archive..." -ForegroundColor Yellow
$ExtractDir = Join-Path $OutputDirectory "extracted"
New-Item -ItemType Directory -Force -Path $ExtractDir | Out-Null

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory($ZipFile, $ExtractDir)
Write-Host "✓ Archive extracted to: $ExtractDir" -ForegroundColor Green

# Cleanup temporary base64 file
Remove-Item $Base64File -Force

Write-Host ""
Write-Host "✓ Archive merge completed successfully!" -ForegroundColor Green
Write-Host "Extracted files in: $ExtractDir"
Write-Host "ZIP archive saved as: $ZipFile"
