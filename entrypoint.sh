#!/bin/sh

# ═══════════════════════════════════════════════════
#  entrypoint.sh — Android VNC Stream
# ═══════════════════════════════════════════════════

set -e

echo ""
echo "╔══════════════════════════════════╗"
echo "║    Android VNC Stream — Boot     ║"
echo "╚══════════════════════════════════╝"
echo ""
echo "[INFO] PORT        : ${PORT:-8080}"
echo "[INFO] RAILWAY_ENV : ${RAILWAY_ENVIRONMENT:-(tidak di-set)}"
echo ""

# ────────────────────────────────────────
# Generate nginx.conf dari template
# (substitusi ${PORT})
# ────────────────────────────────────────
LISTEN_PORT="${PORT:-8080}"
export PORT="$LISTEN_PORT"

echo "[INFO] Generate nginx.conf (PORT=$LISTEN_PORT)..."
envsubst '${PORT}' < /app/nginx.template.conf > /etc/nginx/nginx.conf
echo "[INFO] nginx.conf siap."

# ────────────────────────────────────────
# Copy index.html ke noVNC webroot
# ────────────────────────────────────────
NOVNC_PATH="/usr/share/novnc"
if [ -d "$NOVNC_PATH" ]; then
    cp /app/index.html "$NOVNC_PATH/index.html"
    echo "[INFO] index.html disalin ke $NOVNC_PATH"
fi

# ────────────────────────────────────────
# elapsed_time_image inject
# ────────────────────────────────────────
if [ -f /app/elapsed_time_image.sh ]; then
    echo "[INFO] Menjalankan elapsed_time_image.sh..."
    bash /app/elapsed_time_image.sh
fi

# ────────────────────────────────────────
# Pilih supervisord config
# ────────────────────────────────────────
if [ -n "$RAILWAY_ENVIRONMENT" ] || [ -n "$RAILWAY_SERVICE_NAME" ]; then
    SUPERVISORD_CONF="/app/supervisord.railway.conf"
else
    SUPERVISORD_CONF="/etc/supervisord.conf"
fi

echo "[INFO] Supervisord config: $SUPERVISORD_CONF"
echo ""

exec supervisord -c "$SUPERVISORD_CONF"
