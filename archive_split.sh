#!/bin/bash
# Archive Split Script for Mac/Linux
# Archives a folder, converts to base64, and splits into 24MB chunks

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
MAX_CHUNK_SIZE=$((24 * 1024 * 1024))  # 24MB in bytes
CHUNK_PREFIX="go.gen"
CHUNK_EXTENSION=".go"
OUTPUT_DIR="split_archive"

# Function to print usage
usage() {
    echo "Usage: $0 <folder_to_archive> [output_directory]"
    echo ""
    echo "This script will:"
    echo "  1. Create a ZIP archive of the specified folder"
    echo "  2. Convert the archive to base64"
    echo "  3. Split base64 into chunks of max 24MB each"
    echo "  4. Save chunks as go.gen.01.go, go.gen.02.go, etc."
    echo ""
    echo "Example: $0 ./cache_data"
    exit 1
}

# Check arguments
if [ $# -lt 1 ]; then
    echo -e "${RED}Error: Folder path is required${NC}"
    usage
fi

FOLDER_TO_ARCHIVE="$1"
OUTPUT_DIR="${2:-$OUTPUT_DIR}"

# Check if folder exists
if [ ! -d "$FOLDER_TO_ARCHIVE" ]; then
    echo -e "${RED}Error: Folder '$FOLDER_TO_ARCHIVE' does not exist${NC}"
    exit 1
fi

# Get absolute paths
FOLDER_TO_ARCHIVE=$(cd "$FOLDER_TO_ARCHIVE" && pwd)
OUTPUT_DIR=$(mkdir -p "$OUTPUT_DIR" && cd "$OUTPUT_DIR" && pwd)

echo -e "${GREEN}Starting archive split process...${NC}"
echo "Folder to archive: $FOLDER_TO_ARCHIVE"
echo "Output directory: $OUTPUT_DIR"
echo ""

# Step 1: Create ZIP archive
TEMP_ZIP=$(mktemp)
ZIP_NAME="archive_$(date +%Y%m%d_%H%M%S).zip"

echo -e "${YELLOW}Step 1: Creating ZIP archive...${NC}"
cd "$(dirname "$FOLDER_TO_ARCHIVE")"
zip -r "$TEMP_ZIP" "$(basename "$FOLDER_TO_ARCHIVE")" > /dev/null
mv "$TEMP_ZIP" "$OUTPUT_DIR/$ZIP_NAME"
echo -e "${GREEN}✓ Archive created: $ZIP_NAME${NC}"

# Step 2: Convert to base64
echo -e "${YELLOW}Step 2: Converting to base64...${NC}"
BASE64_FILE="$OUTPUT_DIR/${ZIP_NAME}.base64"
base64 -i "$OUTPUT_DIR/$ZIP_NAME" -o "$BASE64_FILE"
echo -e "${GREEN}✓ Base64 file created${NC}"

# Step 3: Split base64 into chunks
echo -e "${YELLOW}Step 3: Splitting into chunks (max 24MB each)...${NC}"

# Get file size
FILE_SIZE=$(stat -f%z "$BASE64_FILE" 2>/dev/null || stat -c%s "$BASE64_FILE" 2>/dev/null)
CHUNK_COUNT=$(( (FILE_SIZE + MAX_CHUNK_SIZE - 1) / MAX_CHUNK_SIZE ))

echo "Base64 file size: $FILE_SIZE bytes"
echo "Number of chunks: $CHUNK_COUNT"

# Split the file
CHUNK_NUM=1
OFFSET=0

while [ $OFFSET -lt $FILE_SIZE ]; do
    CHUNK_FILE="$OUTPUT_DIR/${CHUNK_PREFIX}.$(printf "%02d" $CHUNK_NUM)${CHUNK_EXTENSION}"
    
    # Calculate chunk size
    REMAINING=$((FILE_SIZE - OFFSET))
    CURRENT_CHUNK_SIZE=$((REMAINING < MAX_CHUNK_SIZE ? REMAINING : MAX_CHUNK_SIZE))
    
    # Extract chunk using dd
    dd if="$BASE64_FILE" of="$CHUNK_FILE" bs=1 skip=$OFFSET count=$CURRENT_CHUNK_SIZE 2>/dev/null
    
    ACTUAL_SIZE=$(stat -f%z "$CHUNK_FILE" 2>/dev/null || stat -c%s "$CHUNK_FILE" 2>/dev/null)
    echo "  Created: $(basename "$CHUNK_FILE") (${ACTUAL_SIZE} bytes)"
    
    OFFSET=$((OFFSET + CURRENT_CHUNK_SIZE))
    CHUNK_NUM=$((CHUNK_NUM + 1))
done

# Cleanup temporary files
rm -f "$BASE64_FILE" "$OUTPUT_DIR/$ZIP_NAME"

echo ""
echo -e "${GREEN}✓ Archive split completed successfully!${NC}"
echo "Chunks saved in: $OUTPUT_DIR"
echo "Total chunks: $((CHUNK_NUM - 1))"
