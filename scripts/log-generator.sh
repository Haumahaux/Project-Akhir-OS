#!/bin/bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OUT_DIR="${1:-$PROJECT_DIR/data/sample-logs}"
LINES="${2:-60}"
BASE_DATE="2024-11-28 08:01:12"

# ---------- Validasi ----------
if ! [[ "$LINES" =~ ^[0-9]+$ ]] || [ "$LINES" -lt 50 ]; then
    echo "[ERROR] Jumlah baris harus angka >= 50 (diberikan: $LINES)" >&2
    exit 1
fi

if [ ! -d "$OUT_DIR" ]; then
    echo "[WARN] Folder output '$OUT_DIR' belum ada, mencoba membuat..."
    mkdir -p "$OUT_DIR" || { echo "[ERROR] Gagal membuat folder $OUT_DIR" >&2; exit 1; }
fi
if [ ! -w "$OUT_DIR" ]; then
    echo "[ERROR] Folder '$OUT_DIR' tidak bisa ditulis" >&2
    exit 1
fi

# ---------- Pesan per sumber ----------
SYS_INFO=("Sistem startup berhasil" "Service cron started" "Network interface eth0 up" "NTP sync berhasil" "Service nginx started")
SYS_WARN=("Disk usage mencapai 80%" "Memory usage tinggi 85%" "CPU load average tinggi" "Swap usage meningkat")
SYS_ERROR=("Gagal mount /dev/sdb1" "Service mysql gagal start" "Timeout koneksi ke DNS server" "Disk I/O error pada /dev/sda")
SYS_CRITICAL=("Kernel panic detected" "Filesystem read-only terdeteksi" "Out of memory: proses dibunuh oleh OOM killer")

AUTH_INFO=("Login berhasil user admin" "Session dibuka untuk user loguser" "Logout user admin" "Public key diterima untuk loguser")
AUTH_WARN=("Percobaan login gagal untuk user root" "Password salah untuk user admin" "Login dari IP tidak dikenal 10.0.0.99")
AUTH_ERROR=("Autentikasi gagal untuk user guest" "Invalid user oracle dari 192.168.1.50" "Maksimum percobaan login terlampaui")
AUTH_CRITICAL=("Brute force attack terdeteksi dari 203.0.113.7" "Akses root tidak sah terdeteksi" "File /etc/shadow diubah tanpa izin")

APP_INFO=("Aplikasi berjalan pada port 8080" "Request GET /api/users 200" "Cache berhasil dimuat" "Backup terjadwal selesai")
APP_WARN=("Response time lambat 2500ms" "Koneksi database hampir penuh" "Deprecated API dipanggil" "Retry koneksi ke service payment")
APP_ERROR=("Gagal koneksi ke database" "Exception: NullPointerException di UserService" "Request POST /api/orders 500" "File upload gagal: ukuran melebihi batas")
APP_CRITICAL=("Database connection pool habis" "Aplikasi crash: unhandled exception" "Data corruption terdeteksi pada tabel orders")

# Pilih level dengan bobot: INFO 50%, WARN 25%, ERROR 17%, CRITICAL 8%
pick_level() {
    local r=$((RANDOM % 100))
    if   [ $r -lt 50 ]; then echo "INFO"
    elif [ $r -lt 75 ]; then echo "WARN"
    elif [ $r -lt 92 ]; then echo "ERROR"
    else echo "CRITICAL"; fi
}

# generate_log <file> <source> <prefix_array>
generate_log() {
    local file="$1" source="$2" p="$3"
    local epoch level arr_name msg
    epoch=$(date -d "$BASE_DATE" +%s) || return 1
    : > "$file" || return 1

    for ((i = 1; i <= LINES; i++)); do
        epoch=$((epoch + (RANDOM % 20) + 1))
        # Baris 1-4 dipaksa INFO/WARN/ERROR/CRITICAL agar semua level pasti ada
        case $i in
            1) level="INFO" ;; 2) level="WARN" ;; 3) level="ERROR" ;; 4) level="CRITICAL" ;;
            *) level=$(pick_level) ;;
        esac
        arr_name="${p}_${level}[@]"
        local arr=("${!arr_name}")
        msg="${arr[$((RANDOM % ${#arr[@]}))]}"
        echo "$(date -d "@$epoch" '+%Y-%m-%d %H:%M:%S') $level $source $msg" >> "$file" || return 1
    done
    echo "[OK] $file ($(wc -l < "$file") baris)"
}

generate_syslog()  { generate_log "$OUT_DIR/syslog.log" "syslog" "SYS"; }
generate_authlog() { generate_log "$OUT_DIR/auth.log"   "auth"   "AUTH"; }
generate_applog()  { generate_log "$OUT_DIR/app.log"    "app"    "APP"; }

# ---------- Main ----------
echo "Generate log ke: $OUT_DIR"
generate_syslog  || { echo "[ERROR] Gagal generate syslog.log" >&2; exit 1; }
generate_authlog || { echo "[ERROR] Gagal generate auth.log" >&2; exit 1; }
generate_applog  || { echo "[ERROR] Gagal generate app.log" >&2; exit 1; }
echo "Selesai."

