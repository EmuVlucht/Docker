#!/bin/bash
set -e
set -u

# ═══════════════════════════════════════════════════
#  apk_release_daemon.sh
#  Cek & download APK terbaru dari linkpoi.me setiap 6 jam
#  Path otomatis menyesuaikan platform (sama dengan install.sh / unlock.sh)
# ═══════════════════════════════════════════════════

URL="https://linkpoi.me/getApp/"

# ───────────────────────────────────────────────────
# Tentukan BASE_DIR sesuai platform
# ───────────────────────────────────────────────────
detect_base_dir() {
    # Docker / Railway / Heroku / Koyeb / dll
    if [ -f /app/proxy.py ] || [ -f /app/supervisord.conf ]; then
        echo "/root/data"
        return
    fi

    # Pterodactyl / Pelican / Pufferfish
    if [ -n "${P_SERVER_UUID:-}" ] || [ -d "/home/container" ]; then
        echo "/home/container/data"
        return
    fi

    # Replit
    if [ -n "${REPL_SLUG:-}" ]; then
        echo "/home/runner/${REPL_SLUG}/data"
        return
    fi

    # Termux
    if [ -d "/data/data/com.termux" ]; then
        echo "/data/data/com.termux/files/home/data"
        return
    fi

    # GitHub Codespaces
    if [ -n "${CODESPACES:-}" ] || [ -n "${GITHUB_CODESPACE_TOKEN:-}" ]; then
        if [ -n "${GITHUB_REPOSITORY:-}" ]; then
            echo "/workspaces/$(basename "$GITHUB_REPOSITORY")/data"
        else
            echo "/workspaces/data"
        fi
        return
    fi

    # GitPod
    if [ -n "${GITPOD_WORKSPACE_ID:-}" ]; then
        if [ -n "${GITPOD_REPO_ROOT:-}" ]; then
            echo "${GITPOD_REPO_ROOT}/data"
        else
            echo "/workspace/data"
        fi
        return
    fi

    # macOS
    if [ "$(uname)" = "Darwin" ]; then
        echo "$HOME/data"
        return
    fi

    # Fallback — Linux VPS / bare metal
    echo "$HOME/data"
}

BASE_DIR=$(detect_base_dir)
UPLOAD_DIR="${BASE_DIR}/uploads"
LAST_FILE="${BASE_DIR}/last_url.txt"

mkdir -p "$UPLOAD_DIR"

echo ""
echo "╔══════════════════════════════════╗"
echo "║     apk_release_daemon.sh        ║"
echo "╚══════════════════════════════════╝"
echo ""
echo "[INFO] BASE_DIR    : $BASE_DIR"
echo "[INFO] UPLOAD_DIR  : $UPLOAD_DIR"
echo "[INFO] LAST_FILE   : $LAST_FILE"
echo "[INFO] URL         : $URL"
echo ""

# ───────────────────────────────────────────────────
# Loop utama — cek setiap 6 jam
# ───────────────────────────────────────────────────
while true; do
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Cek update..."

    # Ambil redirectUrl dari HTML
    REDIRECT=$(curl -s "$URL" | grep -oP 'var redirectUrl = "\K[^"]+' || true)

    if [ -z "$REDIRECT" ]; then
        echo "[WARN] Gagal ambil redirectUrl. Coba lagi dalam 6 jam."
        sleep 21600
        continue
    fi

    echo "[INFO] redirectUrl : $REDIRECT"

    # Cek apakah berubah dari versi terakhir
    if [ -f "$LAST_FILE" ] && grep -qF "$REDIRECT" "$LAST_FILE"; then
        echo "[INFO] Tidak ada perubahan."
    else
        echo "[INFO] Versi baru ditemukan!"

        # Simpan URL terbaru
        echo "$REDIRECT" > "$LAST_FILE"

        # Parse nama file → versi
        FILENAME=$(basename "$REDIRECT")   # contoh: app25301.apk
        NUM=${FILENAME#app}
        NUM=${NUM%.apk}

        major=${NUM:0:1}
        minor=${NUM:1:1}
        patch=${NUM:2:1}
        build=${NUM:3:2}

        NEWNAME="com.kcstream.cing_${major}.${minor}.${patch}-build${build}.apk"

        echo "[INFO] Mengunduh sebagai: $NEWNAME"
        set -x
        curl -L "$REDIRECT" -o "$UPLOAD_DIR/$NEWNAME"
        set +x

        echo "[INFO] Download selesai: $UPLOAD_DIR/$NEWNAME"
    fi

    echo "[INFO] Tunggu 6 jam..."
    echo ""
    sleep 21600
done
