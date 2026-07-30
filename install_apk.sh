#!/bin/bash
# ═══════════════════════════════════════════════════
#  install_apk.sh
#  Cari APK terbaru di uploads/ → install via ADB
#  → launch com.kcstream.cing
#  Bisa dipanggil ulang kapan saja (auto update APK)
# ═══════════════════════════════════════════════════

APK_PACKAGE="com.kcstream.cing"
UPLOAD_DIR="/root/data/uploads"
ADB_TARGET="localhost:5555"

echo ""
echo "[APK] install_apk.sh dimulai."

# Pastikan ADB terhubung
adb connect "$ADB_TARGET" 2>/dev/null || true

# Cari APK terbaru
APK_FILE=$(ls -t "${UPLOAD_DIR}"/com.kcstream.cing_*.apk 2>/dev/null | head -n 1)

if [ -z "$APK_FILE" ]; then
    echo "[APK] ⚠️ Belum ada APK di ${UPLOAD_DIR}. Menunggu apk_daemon download..."

    # Tunggu sampai APK ada (maks 30 menit)
    for i in $(seq 1 180); do
        sleep 10
        APK_FILE=$(ls -t "${UPLOAD_DIR}"/com.kcstream.cing_*.apk 2>/dev/null | head -n 1)
        if [ -n "$APK_FILE" ]; then
            echo "[APK] APK ditemukan: $APK_FILE"
            break
        fi
        echo "[APK] Menunggu APK... ($((i * 10))s)"
    done
fi

if [ -z "$APK_FILE" ]; then
    echo "[APK] ❌ APK tidak ditemukan setelah timeout. Exit."
    exit 1
fi

echo "[APK] APK target: $APK_FILE"

# ────────────────────────────────────────
# Cek apakah APK ini sudah terinstall sebelumnya
# ────────────────────────────────────────
INSTALLED=$(adb -s "$ADB_TARGET" shell pm list packages 2>/dev/null | grep "$APK_PACKAGE" || true)
APK_VERSION=$(basename "$APK_FILE" | grep -oP '\d+\.\d+\.\d+' | head -n 1)

if [ -n "$INSTALLED" ]; then
    echo "[APK] $APK_PACKAGE sudah terinstall."
    INSTALLED_VER=$(adb -s "$ADB_TARGET" shell dumpsys package "$APK_PACKAGE" 2>/dev/null | grep versionName | head -n1 | grep -oP '[\d.]+')
    echo "[APK] Versi installed: $INSTALLED_VER | Versi APK: $APK_VERSION"
    if [ "$INSTALLED_VER" = "$APK_VERSION" ]; then
        echo "[APK] Versi sama, skip install."
        # Langsung launch
        echo "[APK] 🚀 Launching $APK_PACKAGE..."
        adb -s "$ADB_TARGET" shell monkey -p "$APK_PACKAGE" -c android.intent.category.LAUNCHER 1 2>/dev/null || true
        exit 0
    fi
fi

# ────────────────────────────────────────
# Install APK
# ────────────────────────────────────────
echo "[APK] 📦 Installing $APK_FILE..."
adb -s "$ADB_TARGET" install -r -g "$APK_FILE"
INSTALL_EXIT=$?

if [ $INSTALL_EXIT -ne 0 ]; then
    echo "[APK] ❌ Install gagal (exit $INSTALL_EXIT)."
    exit 1
fi

echo "[APK] ✅ Install berhasil!"

# ────────────────────────────────────────
# Grant permissions
# ────────────────────────────────────────
echo "[APK] Granting permissions..."
for PERM in \
    android.permission.INTERNET \
    android.permission.ACCESS_NETWORK_STATE \
    android.permission.ACCESS_WIFI_STATE \
    android.permission.RECORD_AUDIO \
    android.permission.MODIFY_AUDIO_SETTINGS; do
    adb -s "$ADB_TARGET" shell pm grant "$APK_PACKAGE" "$PERM" 2>/dev/null || true
done

# ────────────────────────────────────────
# Launch App
# ────────────────────────────────────────
echo "[APK] 🚀 Launching $APK_PACKAGE..."
sleep 2
adb -s "$ADB_TARGET" shell monkey -p "$APK_PACKAGE" \
    -c android.intent.category.LAUNCHER 1 2>/dev/null || \
adb -s "$ADB_TARGET" shell am start \
    -n "${APK_PACKAGE}/.MainActivity" 2>/dev/null || true

echo "[APK] ✅ App launched!"

# ────────────────────────────────────────
# Loop: re-install jika ada APK baru (tiap 6 jam)
# ────────────────────────────────────────
echo "[APK] Masuk mode watch untuk update APK..."
while true; do
    sleep 21600  # 6 jam
    NEW_APK=$(ls -t "${UPLOAD_DIR}"/com.kcstream.cing_*.apk 2>/dev/null | head -n 1)
    if [ -n "$NEW_APK" ] && [ "$NEW_APK" != "$APK_FILE" ]; then
        echo "[APK] APK baru ditemukan: $NEW_APK"
        APK_FILE="$NEW_APK"
        adb -s "$ADB_TARGET" install -r -g "$APK_FILE" && \
            adb -s "$ADB_TARGET" shell monkey -p "$APK_PACKAGE" \
                -c android.intent.category.LAUNCHER 1 2>/dev/null || true
        echo "[APK] ✅ Update selesai."
    fi
done
