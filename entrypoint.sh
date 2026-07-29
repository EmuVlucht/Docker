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
echo "[INFO] VNC_MODE     : ${VNC_MODE:-0}"
echo ""

# ─────────────────────────────────────────────────────────────
# Generate nginx config untuk VNC mode
# PORT diambil dari env $PORT (Railway inject otomatis)
# ─────────────────────────────────────────────────────────────
generate_nginx_vnc_conf() {
    NGINX_PORT="${PORT:-1234}"
    echo "[INFO] Generating nginx VNC config di port $NGINX_PORT..."
    cat > /etc/nginx/sites-enabled/default << NGINXEOF
server {
    listen ${NGINX_PORT};

    # noVNC web client (static files)
    location / {
        root /usr/share/novnc;
        index vnc.html vnc_auto.html;
        try_files \$uri \$uri/ /vnc.html;
    }

    # WebSocket bridge → websockify → QEMU VNC :5900
    location /websockify {
        proxy_pass http://127.0.0.1:6080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_read_timeout 86400;
    }

    # Upload server (file manager)
    location /files {
        proxy_pass http://127.0.0.1:1998/;
        proxy_set_header Host \$host;
    }
}
NGINXEOF
    echo "[INFO] Nginx config selesai."
    echo ""
}

# ─────────────────────────────────────────────────────────────
# Pilih supervisord config berdasarkan platform + mode
# ─────────────────────────────────────────────────────────────
if [ -n "$RAILWAY_ENVIRONMENT" ] || [ -n "$RAILWAY_SERVICE_NAME" ]; then
    if [ "${VNC_MODE:-0}" = "1" ]; then
        SUPERVISORD_CONF="/app/supervisord.railway.vnc.conf"
        generate_nginx_vnc_conf
        echo "[INFO] Mode: Railway + VNC (Android QEMU)"
    else
        SUPERVISORD_CONF="/app/supervisord.railway.conf"
        echo "[INFO] Mode: Railway + Proxy"
    fi
elif [ -n "$RENDER" ]; then
    SUPERVISORD_CONF="/app/supervisord.render.conf"
elif [ -n "$FLY_APP_NAME" ]; then
    SUPERVISORD_CONF="/app/supervisord.flyio.conf"
else
    if [ "${VNC_MODE:-0}" = "1" ]; then
        SUPERVISORD_CONF="/app/supervisord.railway.vnc.conf"
        generate_nginx_vnc_conf
        echo "[INFO] Mode: VPS + VNC (Android QEMU)"
    else
        SUPERVISORD_CONF="/etc/supervisord.conf"
        echo "[INFO] Mode: Default (Proxy)"
    fi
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
