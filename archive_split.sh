#!/bin/bash
# Archive Split Script for Mac/Linux
# Archives a folder, converts to base64, and splits into 24MB chunks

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
ZIP_NAME="archive_$(date +%Y%m%d_%H%M%S).zip"
ZIP_PATH="$OUTPUT_DIR/$ZIP_NAME"

echo -e "${YELLOW}Step 1: Creating ZIP archive...${NC}"
cd "$(dirname "$FOLDER_TO_ARCHIVE")"
FOLDER_BASENAME=$(basename "$FOLDER_TO_ARCHIVE")

if ! zip -r "$ZIP_PATH" "$FOLDER_BASENAME" > /dev/null 2>&1; then
    echo -e "${RED}Error: Failed to create ZIP archive${NC}"
    exit 1
fi

if [ ! -f "$ZIP_PATH" ]; then
    echo -e "${RED}Error: ZIP file was not created${NC}"
    exit 1
fi

ZIP_SIZE=$(stat -f%z "$ZIP_PATH" 2>/dev/null || stat -c%s "$ZIP_PATH" 2>/dev/null)
echo -e "${GREEN}✓ Archive created: $ZIP_NAME ($ZIP_SIZE bytes)${NC}"

# Step 2: Convert to base64
echo -e "${YELLOW}Step 2: Converting to base64...${NC}"
BASE64_FILE="$OUTPUT_DIR/${ZIP_NAME}.base64"

# Try different base64 commands for compatibility
if command -v base64 >/dev/null 2>&1; then
    # Try Mac syntax first
    if base64 -i "$ZIP_PATH" -o "$BASE64_FILE" 2>/dev/null; then
        echo -e "${GREEN}✓ Base64 file created (Mac syntax)${NC}"
    # Try Linux syntax
    elif base64 "$ZIP_PATH" > "$BASE64_FILE" 2>/dev/null; then
        echo -e "${GREEN}✓ Base64 file created (Linux syntax)${NC}"
    else
        echo -e "${RED}Error: Failed to convert to base64${NC}"
        exit 1
    fi
else
    echo -e "${RED}Error: base64 command not found${NC}"
    exit 1
fi

if [ ! -f "$BASE64_FILE" ]; then
    echo -e "${RED}Error: Base64 file was not created${NC}"
    exit 1
fi

# Step 3: Split base64 into chunks
echo -e "${YELLOW}Step 3: Splitting into chunks (max 24MB each)...${NC}"

# Get file size
FILE_SIZE=$(stat -f%z "$BASE64_FILE" 2>/dev/null || stat -c%s "$BASE64_FILE" 2>/dev/null)

if [ -z "$FILE_SIZE" ] || [ "$FILE_SIZE" -eq 0 ]; then
    echo -e "${RED}Error: Base64 file is empty or size could not be determined${NC}"
    exit 1
fi

CHUNK_COUNT=$(( (FILE_SIZE + MAX_CHUNK_SIZE - 1) / MAX_CHUNK_SIZE ))

echo "Base64 file size: $FILE_SIZE bytes"
echo "Number of chunks: $CHUNK_COUNT"

# Read base64 content
BASE64_CONTENT=$(cat "$BASE64_FILE")
CONTENT_LENGTH=${#BASE64_CONTENT}

if [ "$CONTENT_LENGTH" -eq 0 ]; then
    echo -e "${RED}Error: Base64 content is empty${NC}"
    exit 1
fi

# Split the file
CHUNK_NUM=1
OFFSET=0

while [ $OFFSET -lt $CONTENT_LENGTH ]; do
    CHUNK_FILE="$OUTPUT_DIR/${CHUNK_PREFIX}.$(printf "%02d" $CHUNK_NUM)${CHUNK_EXTENSION}"
    
    # Calculate chunk size
    REMAINING=$((CONTENT_LENGTH - OFFSET))
    CURRENT_CHUNK_SIZE=$((REMAINING < MAX_CHUNK_SIZE ? REMAINING : MAX_CHUNK_SIZE))
    
    # Extract chunk substring
    CHUNK_CONTENT="${BASE64_CONTENT:$OFFSET:$CURRENT_CHUNK_SIZE}"
    echo -n "$CHUNK_CONTENT" > "$CHUNK_FILE"
    
    if [ ! -f "$CHUNK_FILE" ]; then
        echo -e "${RED}Error: Failed to create chunk file $CHUNK_FILE${NC}"
        exit 1
    fi
    
    ACTUAL_SIZE=$(stat -f%z "$CHUNK_FILE" 2>/dev/null || stat -c%s "$CHUNK_FILE" 2>/dev/null)
    echo "  Created: $(basename "$CHUNK_FILE") (${ACTUAL_SIZE} bytes)"
    
    OFFSET=$((OFFSET + CURRENT_CHUNK_SIZE))
    CHUNK_NUM=$((CHUNK_NUM + 1))
done

# Cleanup temporary files
rm -f "$BASE64_FILE" "$ZIP_PATH"

echo ""
echo -e "${GREEN}✓ Archive split completed successfully!${NC}"
echo "Chunks saved in: $OUTPUT_DIR"
echo "Total chunks: $((CHUNK_NUM - 1))"
