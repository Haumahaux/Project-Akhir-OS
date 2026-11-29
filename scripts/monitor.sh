#!/bin/bash
# ============================================
# monitor.sh — Monitoring container & resource
# ============================================

source "$(dirname "$0")/../config/pipeline.conf"

echo "============================================"
echo "  LOG MANAGEMENT — MONITORING DASHBOARD"
echo "  $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# --- 1. Status Container ---
echo "STATUS CONTAINER:"
echo "--------------------------------------------"
docker ps --filter "name=log-" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""

# Cek apakah ada container yang mati
DEAD=$(docker ps -a --filter "name=log-" --filter "status=exited" --format "{{.Names}}")
if [ -n "$DEAD" ]; then
    echo "ONTAINER MATI TERDETEKSI:"
    echo "$DEAD"
    echo ""
fi

# --- 2. Resource Usage ---
echo "📊 RESOURCE USAGE:"
echo "--------------------------------------------"

for container in $(docker ps --filter "name=log-" --format "{{.Names}}"); do
    docker stats --no-stream \
        --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.NetIO}}" \
        "$container"
done

echo ""

# --- 3. Resource Limit Verification ---
echo "RESOURCE LIMITS:"
echo "--------------------------------------------"
for container in $(docker ps --filter "name=log-" --format "{{.Names}}"); do
    MEM_LIMIT=$(docker inspect "$container" --format '{{.HostConfig.Memory}}')
    CPU_LIMIT=$(docker inspect "$container" --format '{{.HostConfig.NanoCpus}}')

    # Convert dari bytes/nano ke readable
    if [ "$MEM_LIMIT" -gt 0 ] 2>/dev/null; then
        MEM_MB=$((MEM_LIMIT / 1024 / 1024))
        echo "  $container → Memory: ${MEM_MB}MB limit"
    else
        echo "  $container → Memory:TIDAK ADA LIMIT"
    fi

    if [ "$CPU_LIMIT" -gt 0 ] 2>/dev/null; then
        CPU_VAL=$(echo "scale=2; $CPU_LIMIT / 1000000000" | bc)
        echo "  $container → CPU: ${CPU_VAL} cores limit"
    else
        echo "  $container → CPU: TIDAK ADA LIMIT"
    fi
done
echo ""

# --- 4. Log Terakhir ---
echo "LOG TERAKHIR (5 baris per container):"
echo "--------------------------------------------"
for container in $(docker ps --filter "name=log-" --format "{{.Names}}"); do
    echo "--- $container ---"
    docker logs --tail 5 "$container" 2>&1
    echo ""
done

# --- 5. Volume Usage ---
echo "VOLUME DATA:"
echo "--------------------------------------------"
docker volume ls --filter "name=log" --format "table {{.Name}}\t{{.Driver}}"
echo ""

# --- 6. Pipeline Log Terakhir ---
PIPELINE_LOG="$(dirname "$0")/../pipeline.log"
if [ -f "$PIPELINE_LOG" ]; then
    echo "PIPELINE LOG (10 baris terakhir):"
    echo "--------------------------------------------"
    tail -10 "$PIPELINE_LOG"
else
    echo "Pipeline log belum ada (pipeline belum pernah dijalankan)"
fi
echo ""
echo "============================================"
echo "  Monitoring selesai."
echo "============================================"
