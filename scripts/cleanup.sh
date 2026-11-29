#!/bin/bash
# ============================================
# cleanup.sh — Bersihkan seluruh environment
# ============================================

echo "Memulai cleanup..."

# 1. Stop dan hapus container
echo "  → Menghentikan container..."
docker-compose down 2>/dev/null

# 2. Hapus volume (data akan hilang!)
read -p "apus volume data juga? (y/n): " confirm
if [ "$confirm" = "y" ]; then
    docker-compose down -v 2>/dev/null
    echo "  → Volume dihapus."
fi

# 3. Hapus image
read -p "apus docker image juga? (y/n): " confirm
if [ "$confirm" = "y" ]; then
    docker-compose down --rmi local 2>/dev/null
    echo "  → Image dihapus."
fi

# 4. Bersihkan output lokal
rm -rf data/processed/*
rm -rf data/archives/*
rm -f pipeline.log

echo ""
echo "Cleanup selesai."
echo "   Untuk membangun ulang: docker-compose build && docker-compose up -d"
