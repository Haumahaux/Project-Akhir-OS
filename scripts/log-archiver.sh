#!/bin/bash
# =============================================================
# log-archiver.sh
# Fungsi : Mengarsipkan hasil log collector menjadi tar.gz,
#          lalu membuat checksum SHA-256 dan manifest.
# Usage  : log-archiver.sh -i <input_dir> -o <archive_dir>
# Exit   : 0 sukses
#          1 parameter/input tidak valid atau input kosong
#          2 kompresi atau pembuatan checksum gagal
# =============================================================

INPUT_DIR=""
OUTPUT_DIR=""

usage() {
    echo "Usage: $0 -i <input_dir> -o <archive_dir>" >&2
    exit 1
}

while getopts ":i:o:" opt; do
    case "$opt" in
        i) INPUT_DIR="$OPTARG" ;;
        o) OUTPUT_DIR="$OPTARG" ;;
        *) usage ;;
    esac
done

if [[ -z "$INPUT_DIR" || -z "$OUTPUT_DIR" ]]; then
    echo "ERROR: Input dan output directory harus diisi." >&2
    usage
fi

mkdir -p "$OUTPUT_DIR" || { echo "ERROR: Gagal membuat $OUTPUT_DIR" >&2; exit 1; }

LOG_FILE="$OUTPUT_DIR/archiver.log"
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# Validasi input
if [[ ! -d "$INPUT_DIR" ]]; then
    log "ERROR: Input directory tidak ditemukan: $INPUT_DIR"
    exit 1
fi

if ! find "$INPUT_DIR" -type f -print -quit | grep -q .; then
    log "ERROR: Input directory kosong atau tidak memiliki file: $INPUT_DIR"
    exit 1
fi

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
ARCHIVE_NAME="logs-${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="$OUTPUT_DIR/$ARCHIVE_NAME"
FILE_COUNT=$(find "$INPUT_DIR" -type f | wc -l)

log "START: input=$INPUT_DIR output=$OUTPUT_DIR"

# Kompresi
if ! tar -czf "$ARCHIVE_PATH" -C "$INPUT_DIR" . 2>>"$LOG_FILE"; then
    rm -f "$ARCHIVE_PATH"
    log "ERROR: Kompresi gagal."
    exit 2
fi

# Pastikan arsip bisa dibaca sebelum dibuat checksum
if ! tar -tzf "$ARCHIVE_PATH" > /dev/null 2>&1; then
    rm -f "$ARCHIVE_PATH"
    log "ERROR: Arsip tidak valid setelah dibuat."
    exit 2
fi
log "SUCCESS: Arsip dibuat: $ARCHIVE_NAME ($FILE_COUNT file)"

# Checksum: hanya MENAMBAH hash arsip baru (>>), tidak menimpa hash lama
if ! ( cd "$OUTPUT_DIR" && sha256sum "$ARCHIVE_NAME" >> checksums.sha256 ); then
    log "ERROR: Gagal membuat checksum."
    exit 2
fi
log "SUCCESS: Checksum ditambahkan ke checksums.sha256"

# Backup otomatis (dipakai recovery.sh)
BACKUP_DIR="$OUTPUT_DIR/backup"
if ! mkdir -p "$BACKUP_DIR" || ! cp "$ARCHIVE_PATH" "$BACKUP_DIR/"; then
    log "ERROR: Gagal membuat backup arsip."
    exit 2
fi
log "SUCCESS: Backup disalin ke $BACKUP_DIR"

# Manifest
SIZE=$(stat -c %s "$ARCHIVE_PATH")
{
    echo "Arsip       : $ARCHIVE_NAME"
    echo "Ukuran      : $SIZE bytes"
    echo "Jumlah file : $FILE_COUNT"
    echo "Timestamp   : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "----------------------------------------"
} >> "$OUTPUT_DIR/manifest.txt"
log "SUCCESS: Manifest diperbarui"

echo
echo "=== HASIL ARCHIVE ==="
ls -lh "$ARCHIVE_PATH"
echo
echo "=== CHECKSUM ==="
tail -n 1 "$OUTPUT_DIR/checksums.sha256"
echo
log "SELESAI"
exit 0
