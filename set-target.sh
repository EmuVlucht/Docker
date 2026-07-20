#!/bin/bash
# ═══════════════════════════════════════════════════
#  set-target.sh
#  Ubah TARGET_HOST/TARGET_PORT/TARGET_URL
#  tanpa redeploy
#
#  Usage:
#    bash /app/set-target.sh 1999
#    bash /app/set-target.sh 1.2.3.4 1999
#    bash /app/set-target.sh https://example.com
#    bash /app/set-target.sh status
# ═══════════════════════════════════════════════════

ENV_FILE="/app/.proxy-env"

# Status
if [ "$1" = "status" ] || [ -z "$1" ]; then
    echo "[STATUS] Current target:"
    cat "$ENV_FILE" 2>/dev/null || echo "  (default — TARGET_HOST=127.0.0.1 TARGET_PORT=1998)"
    echo ""
    supervisorctl status
    exit 0
fi

# Deteksi input
if echo "$1" | grep -qE "^https?://"; then
    # URL mode
    cat > "$ENV_FILE" << ENVEOF
export TARGET_URL="$1"
export TARGET_HOST=""
export TARGET_PORT=""
ENVEOF
    echo "[INFO] TARGET_URL = $1"
elif [ -n "$2" ]; then
    # HOST + PORT mode
    cat > "$ENV_FILE" << ENVEOF
export TARGET_HOST="$1"
export TARGET_PORT="$2"
export TARGET_URL=""
ENVEOF
    echo "[INFO] TARGET_HOST = $1"
    echo "[INFO] TARGET_PORT = $2"
else
    # PORT only mode
    cat > "$ENV_FILE" << ENVEOF
export TARGET_PORT="$1"
export TARGET_URL=""
ENVEOF
    echo "[INFO] TARGET_PORT = $1"
fi

# Restart proxy dengan nilai baru
supervisorctl restart proxy

echo ""
echo "[INFO] Done. Status:"
supervisorctl status
