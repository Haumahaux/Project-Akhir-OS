#!/bin/bash

# Log Archiver
# Fungsi: Mengarsipkan log hasil collector dan membuat checksum.

set -e

# Menampilkan penggunaan script
usage() {
    echo "Usage: $0 -i <input_dir> -o <output_dir>"
    exit 1
}

# Membaca parameter
while getopts ":i:o:" opt; do
    case "$opt" in
        i) INPUT_DIR="$OPTARG" ;;
        o) OUTPUT_DIR="$OPTARG" ;;
        *) usage ;;
    esac
done

# Validasi parameter
if [[ -z "$INPUT_DIR" || -z "$OUTPUT_DIR" ]]; then
    echo "ERROR: Input dan output directory harus diisi."
    usage
fi

# Validasi input directory
if [[ ! -d "$INPUT_DIR" ]]; then
    echo "ERROR: Input directory tidak ditemukan: $INPUT_DIR"
    exit 1
fi

# Memastikan input berisi file
if ! find "$INPUT_DIR" -type f -print -quit | grep -q .; then
    echo "ERROR: Input directory kosong atau tidak memiliki file."
    exit 1
fi

# Membuat output directory jika belum ada
mkdir -p "$OUTPUT_DIR"

# Membuat nama arsip berdasarkan timestamp
TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
ARCHIVE_NAME="logs-${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="$OUTPUT_DIR/$ARCHIVE_NAME"

echo "=================================="
echo "       LOG ARCHIVER"
echo "=================================="
echo "Input  : $INPUT_DIR"
echo "Output : $OUTPUT_DIR"
echo "Archive: $ARCHIVE_NAME"
echo

# Membuat arsip tar.gz
if tar -czf "$ARCHIVE_PATH" -C "$INPUT_DIR" .; then
    echo "SUCCESS: Archive berhasil dibuat."
else
    echo "ERROR: Gagal membuat archive."
    exit 1
fi

# Membuat checksum seluruh arsip
(
    cd "$OUTPUT_DIR"
    sha256sum logs-*.tar.gz > checksums.sha256
)

echo "SUCCESS: Checksum berhasil dibuat."
echo

# Menampilkan informasi hasil
echo "=== HASIL ARCHIVE ==="
ls -lh "$ARCHIVE_PATH"
echo

echo "=== CHECKSUM ==="
cat "$OUTPUT_DIR/checksums.sha256"
echo

echo "Archiving selesai."
exit 0
