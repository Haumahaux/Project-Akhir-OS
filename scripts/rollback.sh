#!/bin/bash
# ============================================
# rollback.sh — Rollback / restore dari backup
# ============================================

source "$(dirname "$0")/../config/pipeline.conf"

ARCHIVE_DIR="${1:-data/archives}"

echo "Memulai rollback..."

# 1. Cek arsip tersedia
if [ ! -d "$ARCHIVE_DIR" ]; then
    echo "❌ Folder arsip tidak ditemukan: $ARCHIVE_DIR"
    exit 1
fi

# 2. Tampilkan arsip yang tersedia
echo "📦 Arsip yang tersedia:"
ls -lt "$ARCHIVE_DIR"/*.tar.gz 2>/dev/null
if [ $? -ne 0 ]; then
    echo "❌ Tidak ada file arsip (.tar.gz) di $ARCHIVE_DIR"
    exit 1
fi

# 3. Pilih arsip terbaru
LATEST=$(ls -t "$ARCHIVE_DIR"/*.tar.gz 2>/dev/null | head -1)
echo ""
echo "Arsip terbaru: $LATEST"

# 4. Verifikasi integritas sebelum restore
echo "🔍 Memverifikasi integritas arsip..."
if [ -f "$ARCHIVE_DIR/checksums.sha256" ]; then
    cd "$ARCHIVE_DIR"
    BASENAME=$(basename "$LATEST")
    HASH_CHECK=$(sha256sum -c checksums.sha256 2>&1 | grep "$BASENAME")
    if echo "$HASH_CHECK" | grep -q "OK"; then
        echo "   ✅ Integritas arsip VALID"
    else
        echo "   ❌ Arsip CORRUPT — rollback dibatalkan"
        echo "   Detail: $HASH_CHECK"
        exit 2
    fi
    cd - > /dev/null
fi

# 5. Restore
RESTORE_DIR="data/processed"
echo "📂 Merestore ke: $RESTORE_DIR"
rm -rf "$RESTORE_DIR"/*
tar -xzf "$LATEST" -C "$RESTORE_DIR"

if [ $? -eq 0 ]; then
    echo "✅ Rollback berhasil!"
    echo "   Isi yang direstore:"
    ls -R "$RESTORE_DIR"
else
    echo "❌ Gagal extract arsip"
    exit 2
fi
