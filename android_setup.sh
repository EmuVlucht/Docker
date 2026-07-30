#!/bin/bash
# ═══════════════════════════════════════════════════
#  android_setup.sh
#  Poll sampai Android booted → install APK → launch
#  Dijalankan setelah QEMU start (background)
# ═══════════════════════════════════════════════════

APK_PACKAGE="com.kcstream.cing"
MAX_WAIT=600   # maks tunggu 10 menit
POLL_INTERVAL=10

echo ""
echo "[SETUP] android_setup.sh dimulai."
echo "[SETUP] Menunggu QEMU VNC siap di :5900..."

# Tunggu VNC port terbuka (QEMU sudah start)
for i in $(seq 1 60); do
    if nc -z localhost 5900 2>/dev/null; then
        echo "[SETUP] VNC port 5900 siap!"
        break
    fi
    echo "[SETUP] Menunggu VNC... ($i/60)"
    sleep 5
done

echo "[SETUP] Tunggu 30 detik agar Android mulai boot..."
sleep 30

# Sambungkan ADB ke Android di QEMU
echo "[SETUP] Menghubungkan ADB ke localhost:5555..."
for i in $(seq 1 10); do
    adb connect localhost:5555 2>&1 && break
    sleep 5
done

# ────────────────────────────────────────
# Poll sampai Android fully booted
# ────────────────────────────────────────
echo "[SETUP] Polling ADB boot_completed..."
WAITED=0
while true; do
    BOOT=$(adb -s localhost:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
    if [ "$BOOT" = "1" ]; then
        echo "[SETUP] ✅ Android sudah BOOTED!"
        break
    fi

    WAITED=$((WAITED + POLL_INTERVAL))
    if [ $WAITED -ge $MAX_WAIT ]; then
        echo "[WARN] Timeout tunggu Android boot. Lanjut anyway..."
        break
    fi

    echo "[SETUP] Boot belum selesai... ($WAITED/${MAX_WAIT}s)"
    sleep $POLL_INTERVAL
done

sleep 5

# ────────────────────────────────────────
# Disable screen lock & stay awake
# ────────────────────────────────────────
echo "[SETUP] Setting screen & wake lock..."
adb -s localhost:5555 shell settings put global stay_on_while_plugged_in 3 2>/dev/null || true
adb -s localhost:5555 shell settings put secure screensaver_enabled 0 2>/dev/null || true
adb -s localhost:5555 shell input keyevent 82 2>/dev/null || true  # unlock

# ────────────────────────────────────────
# Install APK
# ────────────────────────────────────────
bash /app/install_apk.sh

echo "[SETUP] android_setup.sh selesai."
