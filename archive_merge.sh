#!/bin/bash
# Archive Merge Script for Mac/Linux
# Reconstructs archive from split base64 chunks

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
CHUNK_PREFIX="go.gen"
CHUNK_EXTENSION=".go"

# Function to print usage
usage() {
    echo "Usage: $0 <chunks_directory> [output_directory]"
    echo ""
    echo "This script will:"
    echo "  1. Find all go.gen.*.go files in the directory"
    echo "  2. Merge them in order"
    echo "  3. Decode base64 to ZIP archive"
    echo "  4. Extract the archive"
    echo ""
    echo "Example: $0 ./split_archive"
    exit 1
}

# Check arguments
if [ $# -lt 1 ]; then
    echo -e "${RED}Error: Chunks directory is required${NC}"
    usage
fi

CHUNKS_DIR="$1"
OUTPUT_DIR="${2:-merged_archive}"

# Check if directory exists
if [ ! -d "$CHUNKS_DIR" ]; then
    echo -e "${RED}Error: Directory '$CHUNKS_DIR' does not exist${NC}"
    exit 1
fi

# Get absolute paths
CHUNKS_DIR=$(cd "$CHUNKS_DIR" && pwd)
OUTPUT_DIR=$(mkdir -p "$OUTPUT_DIR" && cd "$OUTPUT_DIR" && pwd)

echo -e "${GREEN}Starting archive merge process...${NC}"
echo "Chunks directory: $CHUNKS_DIR"
echo "Output directory: $OUTPUT_DIR"
echo ""

# Step 1: Find and sort chunk files
echo -e "${YELLOW}Step 1: Finding chunk files...${NC}"
CHUNK_FILES=($(ls "$CHUNKS_DIR"/${CHUNK_PREFIX}.*${CHUNK_EXTENSION} 2>/dev/null | sort -V))

if [ ${#CHUNK_FILES[@]} -eq 0 ]; then
    echo -e "${RED}Error: No chunk files found matching ${CHUNK_PREFIX}.*${CHUNK_EXTENSION}${NC}"
    exit 1
fi

echo "Found ${#CHUNK_FILES[@]} chunk files:"
for file in "${CHUNK_FILES[@]}"; do
    SIZE=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null)
    echo "  $(basename "$file") (${SIZE} bytes)"
done

# Step 2: Merge chunks
echo -e "${YELLOW}Step 2: Merging chunks...${NC}"
BASE64_FILE="$OUTPUT_DIR/merged.base64"
cat "${CHUNK_FILES[@]}" > "$BASE64_FILE"
MERGED_SIZE=$(stat -f%z "$BASE64_FILE" 2>/dev/null || stat -c%s "$BASE64_FILE" 2>/dev/null)
echo -e "${GREEN}✓ Merged file size: ${MERGED_SIZE} bytes${NC}"

# Step 3: Decode base64 to ZIP
echo -e "${YELLOW}Step 3: Decoding base64 to ZIP archive...${NC}"
ZIP_FILE="$OUTPUT_DIR/restored_archive.zip"
base64 -d -i "$BASE64_FILE" -o "$ZIP_FILE"
ZIP_SIZE=$(stat -f%z "$ZIP_FILE" 2>/dev/null || stat -c%s "$ZIP_FILE" 2>/dev/null)
echo -e "${GREEN}✓ ZIP archive created: $(basename "$ZIP_FILE") (${ZIP_SIZE} bytes)${NC}"

# Step 4: Extract archive
echo -e "${YELLOW}Step 4: Extracting archive...${NC}"
EXTRACT_DIR="$OUTPUT_DIR/extracted"
mkdir -p "$EXTRACT_DIR"
unzip -q "$ZIP_FILE" -d "$EXTRACT_DIR"
echo -e "${GREEN}✓ Archive extracted to: $EXTRACT_DIR${NC}"

# Cleanup temporary base64 file
rm -f "$BASE64_FILE"

echo ""
echo -e "${GREEN}✓ Archive merge completed successfully!${NC}"
echo "Extracted files in: $EXTRACT_DIR"
echo "ZIP archive saved as: $ZIP_FILE"
