#!/bin/bash
# =============================================================
# integrity-checker.sh
# Fungsi : Memeriksa integritas arsip dengan checksum SHA-256.
# Usage  : integrity-checker.sh -d <archive_dir>
# Exit   : 0 semua arsip valid
#          1 parameter/direktori/checksums.sha256 bermasalah
#          2 ada arsip korup atau hilang
# =============================================================

CHECK_DIR=""

usage() {
    echo "Usage: $0 -d <archive_dir>" >&2
    exit 1
}

while getopts ":d:" opt; do
    case "$opt" in
        d) CHECK_DIR="$OPTARG" ;;
        *) usage ;;
    esac
done

if [[ -z "$CHECK_DIR" ]]; then
    echo "ERROR: Directory harus diisi." >&2
    usage
fi

if [[ ! -d "$CHECK_DIR" ]]; then
    echo "ERROR: Directory tidak ditemukan: $CHECK_DIR" >&2
    exit 1
fi

CHECKSUM_FILE="$CHECK_DIR/checksums.sha256"
LOG_FILE="$CHECK_DIR/integrity.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

if [[ ! -f "$CHECKSUM_FILE" ]]; then
    log "ERROR: File checksum tidak ditemukan: $CHECKSUM_FILE"
    exit 1
fi

echo "=================================="
echo "     INTEGRITY CHECKER"
echo "=================================="
log "START: memeriksa $CHECK_DIR"

TOTAL=0
FAILED=0

while read -r EXPECTED FILENAME; do
    [[ -z "$EXPECTED" ]] && continue
    FILENAME="${FILENAME#\*}"
    FILE_PATH="$CHECK_DIR/$FILENAME"
    TOTAL=$((TOTAL + 1))

    if [[ ! -f "$FILE_PATH" ]]; then
        log "CORRUPTED: $FILENAME (file tidak ditemukan)"
        FAILED=$((FAILED + 1))
        continue
    fi

    ACTUAL=$(sha256sum "$FILE_PATH" | awk '{print $1}')
    if [[ "$EXPECTED" == "$ACTUAL" ]]; then
        log "VALID: $FILENAME"
    else
        log "CORRUPTED: $FILENAME"
        FAILED=$((FAILED + 1))
    fi
done < "$CHECKSUM_FILE"

echo
echo "=== HASIL PEMERIKSAAN ==="
log "Total=$TOTAL Valid=$((TOTAL - FAILED)) Corrupted=$FAILED"

if [[ "$TOTAL" -eq 0 ]]; then
    log "STATUS: FAIL (checksums.sha256 kosong)"
    exit 1
elif [[ "$FAILED" -gt 0 ]]; then
    log "STATUS: FAIL"
    exit 2
else
    log "STATUS: PASS"
    exit 0
fi
