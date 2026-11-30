#!/bin/bash
set -u

usage() {
    echo "Usage: $0 -s <source_dir> -o <output_dir>" >&2
    exit 1
}

SOURCE_DIR=""
OUTPUT_DIR=""
while getopts ":s:o:h" opt; do
    case "$opt" in
        s) SOURCE_DIR="$OPTARG" ;;
        o) OUTPUT_DIR="$OPTARG" ;;
        *) usage ;;
    esac
done

[ -z "$SOURCE_DIR" ] || [ -z "$OUTPUT_DIR" ] && usage

LEVELS=("INFO" "WARN" "ERROR" "CRITICAL")

# ---------- Validasi ----------
if [ ! -d "$SOURCE_DIR" ]; then
    echo "[ERROR] Folder sumber '$SOURCE_DIR' tidak ditemukan" >&2
    exit 1
fi

mapfile -t LOG_FILES < <(find "$SOURCE_DIR" -maxdepth 1 -type f -name "*.log" | sort)
if [ "${#LOG_FILES[@]}" -eq 0 ]; then
    echo "[ERROR] Tidak ada file .log di '$SOURCE_DIR'" >&2
    exit 2
fi

mkdir -p "$OUTPUT_DIR" || { echo "[ERROR] Gagal membuat '$OUTPUT_DIR'" >&2; exit 1; }
COLLECTOR_LOG="$OUTPUT_DIR/collector.log"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [COLLECTOR] $*" | tee -a "$COLLECTOR_LOG"; }

log "Mulai. source=$SOURCE_DIR output=$OUTPUT_DIR"
log "Ditemukan ${#LOG_FILES[@]} file log"

# Bersihkan hasil lama (kecuali collector.log) agar tidak dobel saat dijalankan ulang
for lv in "${LEVELS[@]}"; do
    rm -rf "${OUTPUT_DIR:?}/$lv"
    mkdir -p "$OUTPUT_DIR/$lv"
done
log "Subfolder severity dibuat: ${LEVELS[*]}"

# ---------- Pilah per severity ----------
ALL_TMP="$(mktemp)"
trap 'rm -f "$ALL_TMP"' EXIT
SKIPPED=0

for f in "${LOG_FILES[@]}"; do
    base="$(basename "$f")"
    log "Memproses $base"
    # Kolom: $1=tanggal $2=jam $3=LEVEL $4=SOURCE $5..=pesan
    skipped_here=$(awk -v out="$OUTPUT_DIR" -v base="$base" -v all="$ALL_TMP" '
        $3=="INFO" || $3=="WARN" || $3=="ERROR" || $3=="CRITICAL" {
            print >> (out "/" $3 "/" base)
            print >> all
            next
        }
        NF > 0 { bad++ }
        END { print bad+0 }
    ' "$f")
    SKIPPED=$((SKIPPED + skipped_here))
    [ "$skipped_here" -gt 0 ] && log "WARN: $skipped_here baris format tidak valid di $base (dilewati)"
done

# ---------- Summary ----------
TOTAL=$(wc -l < "$ALL_TMP")
SUMMARY="$OUTPUT_DIR/summary.txt"
{
    echo "=============================================="
    echo "        RINGKASAN LOG COLLECTOR"
    echo "=============================================="
    echo "Dibuat pada     : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Source          : $SOURCE_DIR"
    echo "File diproses   : ${#LOG_FILES[@]}"
    echo "Total baris     : $TOTAL"
    echo "Baris tak valid : $SKIPPED"
    echo
    echo "--- Jumlah per Severity ---"
    for lv in "${LEVELS[@]}"; do
        c=$(awk -v l="$lv" '$3==l' "$ALL_TMP" | wc -l)
        printf "%-10s: %s\n" "$lv" "$c"
    done
    echo
    echo "--- Top 5 Pesan ERROR ---"
    awk '$3=="ERROR" { $1=$2=$3=$4=""; sub(/^ +/, ""); print }' "$ALL_TMP" \
        | sort | uniq -c | sort -rn | head -5 \
        | awk '{ c=$1; $1=""; sub(/^ +/, ""); printf "%2d. [%sx] %s\n", NR, c, $0 }'
    echo
    echo "--- Rentang Timestamp ---"
    sorted=$(awk '{print $1" "$2}' "$ALL_TMP" | sort)
    echo "Awal  : $(echo "$sorted" | head -1)"
    echo "Akhir : $(echo "$sorted" | tail -1)"
} > "$SUMMARY"

log "Summary dibuat: $SUMMARY (total $TOTAL baris)"
log "Selesai dengan sukses"
