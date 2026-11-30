#!/bin/bash
# =============================================================
# recovery.sh
# Fungsi : Memeriksa arsip, lalu memulihkan arsip yang korup
#          atau hilang dari archive_dir/backup/, kemudian
#          memverifikasi ulang dengan integrity-checker.sh.
# Usage  : recovery.sh -d <archive_dir>
# Exit   : 0 semua arsip valid atau berhasil dipulihkan
#          1 parameter/direktori/checksums.sha256 bermasalah
#          2 ada arsip yang gagal dipulihkan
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
BACKUP_DIR="$CHECK_DIR/backup"
LOG_FILE="$CHECK_DIR/recovery.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

sha_of() {
    sha256sum "$1" | awk '{print $1}'
}

if [[ ! -f "$CHECKSUM_FILE" ]]; then
    log "ERROR: File checksum tidak ditemukan: $CHECKSUM_FILE"
    exit 1
fi

echo "=================================="
echo "          RECOVERY"
echo "=================================="
log "START: recovery pada $CHECK_DIR"

TOTAL=0
RESTORED=0
FAILED=0

while read -r EXPECTED FILENAME; do
    [[ -z "$EXPECTED" ]] && continue
    FILENAME="${FILENAME#\*}"
    TARGET="$CHECK_DIR/$FILENAME"
    BACKUP="$BACKUP_DIR/$FILENAME"
    TOTAL=$((TOTAL + 1))

    # Arsip masih utuh
    if [[ -f "$TARGET" && "$(sha_of "$TARGET")" == "$EXPECTED" ]]; then
        log "VALID: $FILENAME (tidak perlu dipulihkan)"
        continue
    fi

    log "CORRUPTED/HILANG: $FILENAME"

    # Backup harus ada dan harus cocok dengan checksum asli
    if [[ ! -f "$BACKUP" ]]; then
        log "GAGAL: backup tidak ditemukan untuk $FILENAME"
        FAILED=$((FAILED + 1))
        continue
    fi
    if [[ "$(sha_of "$BACKUP")" != "$EXPECTED" ]]; then
        log "GAGAL: backup $FILENAME juga tidak cocok dengan checksum"
        FAILED=$((FAILED + 1))
        continue
    fi

    # Simpan file korup sebagai barang bukti, lalu restore
    [[ -f "$TARGET" ]] && mv -f "$TARGET" "$TARGET.corrupted"

    if cp "$BACKUP" "$TARGET" && [[ "$(sha_of "$TARGET")" == "$EXPECTED" ]]; then
        log "RESTORED: $FILENAME dipulihkan dari backup"
        RESTORED=$((RESTORED + 1))
    else
        log "GAGAL: restore $FILENAME tidak berhasil"
        FAILED=$((FAILED + 1))
    fi
done < "$CHECKSUM_FILE"

echo
echo "=== HASIL RECOVERY ==="
log "Total=$TOTAL Dipulihkan=$RESTORED Gagal=$FAILED"

if [[ "$FAILED" -gt 0 ]]; then
    log "STATUS: RECOVERY GAGAL"
    exit 2
fi

# Verifikasi ulang
echo
log "Verifikasi ulang dengan integrity-checker..."
if bash "$SCRIPT_DIR/integrity-checker.sh" -d "$CHECK_DIR"; then
    log "STATUS: RECOVERY BERHASIL"
    exit 0
else
    log "STATUS: RECOVERY GAGAL (verifikasi ulang tidak lolos)"
    exit 2
fi
