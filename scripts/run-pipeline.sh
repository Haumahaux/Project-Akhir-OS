#!/bin/bash
# ============================================
# run-pipeline.sh — Orkestrasi pipeline log
# Alur: generate → collect → archive → verify
# ============================================

# --- Konfigurasi ---
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
LOG_FILE="${PROJECT_DIR}/pipeline.log"

# Source config (interface contract)
source "${PROJECT_DIR}/config/pipeline.conf"

# Deteksi environment (host vs container)
if [ -d "/data" ]; then
    # Di dalam container
    SOURCE_DIR="$CONTAINER_LOG_SOURCE"
    PROCESSED_DIR="$CONTAINER_LOG_PROCESSED"
    ARCHIVE_DIR="$CONTAINER_LOG_ARCHIVE"
else
    # Di host
    SOURCE_DIR="${PROJECT_DIR}/${LOG_SOURCE_DIR}"
    PROCESSED_DIR="${PROJECT_DIR}/${LOG_PROCESSED_DIR}"
    ARCHIVE_DIR="${PROJECT_DIR}/${LOG_ARCHIVE_DIR}"
fi

# --- Fungsi Helper ---

log_msg() {
    local level="$1"
    local msg="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] [pipeline] $msg" | tee -a "$LOG_FILE"
}

run_step() {
    local step_num="$1"
    local step_name="$2"
    local command="$3"

    log_msg "INFO" "========== STEP $step_num: $step_name =========="
    log_msg "INFO" "Menjalankan: $command"

    # Jalankan command
    eval "$command" 2>&1 | tee -a "$LOG_FILE"
    local exit_code=${PIPESTATUS[0]}

    if [ $exit_code -ne 0 ]; then
        log_msg "ERROR" "STEP $step_num GAGAL (exit code: $exit_code)"
        log_msg "ERROR" "Pipeline DIHENTIKAN."
        echo ""
        echo "❌ Pipeline gagal di Step $step_num: $step_name"
        echo "   Periksa log: $LOG_FILE"
        exit $exit_code
    fi

    log_msg "INFO" "STEP $step_num BERHASIL ✓"
    echo ""
}

# --- Validasi Awal ---

log_msg "INFO" "================================================"
log_msg "INFO" "MEMULAI PIPELINE LOG MANAGEMENT"
log_msg "INFO" "================================================"
log_msg "INFO" "Source dir  : $SOURCE_DIR"
log_msg "INFO" "Processed   : $PROCESSED_DIR"
log_msg "INFO" "Archive dir : $ARCHIVE_DIR"

# Pastikan folder ada
mkdir -p "$SOURCE_DIR" "$PROCESSED_DIR" "$ARCHIVE_DIR"

# Cek semua script ada
for script in "$GENERATOR_SCRIPT" "$COLLECTOR_SCRIPT" "$ARCHIVER_SCRIPT" "$CHECKER_SCRIPT"; do
    script_path="${PROJECT_DIR}/${script}"
    if [ ! -f "$script_path" ]; then
        log_msg "ERROR" "Script tidak ditemukan: $script_path"
        exit 1
    fi
done

# --- Jalankan Pipeline ---

# Step 1: Generate log simulasi
run_step 1 "GENERATE LOG" \
    "bash ${PROJECT_DIR}/${GENERATOR_SCRIPT} ${SOURCE_DIR}"

# Step 2: Kumpulkan dan pilah log
run_step 2 "COLLECT & CLASSIFY LOG" \
    "bash ${PROJECT_DIR}/${COLLECTOR_SCRIPT} -s ${SOURCE_DIR} -o ${PROCESSED_DIR}"

# Step 3: Arsipkan log
run_step 3 "ARCHIVE LOG" \
    "bash ${PROJECT_DIR}/${ARCHIVER_SCRIPT} -i ${PROCESSED_DIR} -o ${ARCHIVE_DIR}"

# Step 4: Verifikasi integritas
run_step 4 "VERIFY INTEGRITY" \
    "bash ${PROJECT_DIR}/${CHECKER_SCRIPT} -d ${ARCHIVE_DIR}"

# --- Ringkasan ---

log_msg "INFO" "================================================"
log_msg "INFO" "PIPELINE SELESAI — SEMUA STEP BERHASIL ✓"
log_msg "INFO" "================================================"

echo ""
echo "✅ Pipeline selesai!"
echo "   📂 Log source    : $SOURCE_DIR"
echo "   📂 Log processed : $PROCESSED_DIR"
echo "   📂 Archives      : $ARCHIVE_DIR"
echo "   📄 Pipeline log  : $LOG_FILE"
echo ""
echo "   Jalankan 'bash scripts/monitor.sh' untuk monitoring container."

exit 0
