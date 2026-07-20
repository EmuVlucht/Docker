#!/bin/sh

# ═══════════════════════════════════════════════════
#  entrypoint.sh — Shared
# ═══════════════════════════════════════════════════

set -e

echo ""
echo "╔══════════════════════════════════╗"
echo "║       entrypoint.sh — proxy      ║"
echo "╚══════════════════════════════════╝"
echo ""

echo "[INFO] PORT         : ${PORT:-tidak di-set, proxy pakai LISTEN_PORT}"
echo "[INFO] LISTEN_PORT  : ${LISTEN_PORT:-1234}"
echo "[INFO] TARGET_HOST  : ${TARGET_HOST:-127.0.0.1}"
echo "[INFO] TARGET_PORT  : ${TARGET_PORT:-1998}"
echo "[INFO] TARGET_URL   : ${TARGET_URL:-(tidak di-set)}"
echo ""

# Pilih supervisord config berdasarkan platform
if [ -n "$RAILWAY_ENVIRONMENT" ] || [ -n "$RAILWAY_SERVICE_NAME" ]; then
    SUPERVISORD_CONF="/app/supervisord.railway.conf"
elif [ -n "$RENDER" ]; then
    SUPERVISORD_CONF="/app/supervisord.render.conf"
elif [ -n "$FLY_APP_NAME" ]; then
    SUPERVISORD_CONF="/app/supervisord.flyio.conf"
else
    SUPERVISORD_CONF="/etc/supervisord.conf"
fi

echo "[INFO] Supervisord config: $SUPERVISORD_CONF"
echo ""

# Jalankan elapsed_time_image.sh dulu sebelum supervisord
# agar inject ke uploadserver/__init__.py selesai sebelum uploadserver start
if [ -f /app/elapsed_time_image.sh ]; then
    echo "[INFO] Menjalankan elapsed_time_image.sh (inject) sebelum supervisord..."
    bash /app/elapsed_time_image.sh
    echo "[INFO] elapsed_time_image.sh selesai."
    echo ""
fi

exec supervisord -c "$SUPERVISORD_CONF"
