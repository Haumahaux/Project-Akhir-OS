#!/bin/bash

# Integrity Checker
# Fungsi: Memeriksa integritas file arsip menggunakan checksum SHA-256.

CHECK_DIR=""

usage() {
    echo "Usage: $0 -d <archive_dir>"
    exit 1
}

# Membaca parameter
while getopts ":d:" opt; do
    case "$opt" in
        d) CHECK_DIR="$OPTARG" ;;
        *) usage ;;
    esac
done

# Validasi parameter
if [[ -z "$CHECK_DIR" ]]; then
    echo "ERROR: Directory harus diisi."
    usage
fi

if [[ ! -d "$CHECK_DIR" ]]; then
    echo "ERROR: Directory tidak ditemukan: $CHECK_DIR"
    exit 1
fi

CHECKSUM_FILE="$CHECK_DIR/checksums.sha256"

if [[ ! -f "$CHECKSUM_FILE" ]]; then
    echo "ERROR: File checksum tidak ditemukan."
    exit 1
fi

echo "=================================="
echo "     INTEGRITY CHECKER"
echo "=================================="
echo "Directory: $CHECK_DIR"
echo

TOTAL=0
FAILED=0

# Memeriksa setiap file berdasarkan checksum
while IFS= read -r line; do
    [[ -z "$line" ]] && continue

    EXPECTED="${line%% *}"
    FILENAME="${line#"$EXPECTED"}"
    FILENAME="${FILENAME# }"
    FILENAME="${FILENAME# }"
    FILENAME="${FILENAME#\*}"

    FILE_PATH="$CHECK_DIR/$FILENAME"
    TOTAL=$((TOTAL + 1))

    if [[ ! -f "$FILE_PATH" ]]; then
        echo "CORRUPTED: $FILENAME (file tidak ditemukan)"
        FAILED=$((FAILED + 1))
        continue
    fi

    ACTUAL=$(sha256sum "$FILE_PATH" | awk '{print $1}')

    if [[ "$EXPECTED" == "$ACTUAL" ]]; then
        echo "VALID: $FILENAME"
    else
        echo "CORRUPTED: $FILENAME"
        FAILED=$((FAILED + 1))
    fi

done < "$CHECKSUM_FILE"

echo
echo "=== HASIL PEMERIKSAAN ==="
echo "Total file : $TOTAL"
echo "Valid      : $((TOTAL - FAILED))"
echo "Corrupted  : $FAILED"

if [[ "$TOTAL" -eq 0 || "$FAILED" -gt 0 ]]; then
    echo "STATUS: FAIL"
    exit 1
else
    echo "STATUS: PASS"
    exit 0
fi
