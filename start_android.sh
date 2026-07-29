#!/bin/bash

# ═══════════════════════════════════════════════════
#  start_android.sh
#  Setup dan jalankan Android-x86 via QEMU
#  - Download ISO jika belum ada
#  - Buat disk image jika belum ada
#  - Deteksi KVM otomatis (fallback ke TCG/software)
#  - VNC output di :5900 (tanpa password)
#  - ADB tersedia di port 5555
# ═══════════════════════════════════════════════════

ANDROID_DIR="/root/data/android"
ISO_PATH="$ANDROID_DIR/android.iso"
DISK_PATH="$ANDROID_DIR/android.qcow2"
DISK_SIZE="${ANDROID_DISK_SIZE:-8G}"
ANDROID_RAM="${ANDROID_RAM:-2048}"
ANDROID_SMP="${ANDROID_SMP:-2}"

# URL Android-x86 9.0-r2 (64-bit)
ANDROID_URL="${ANDROID_ISO_URL:-https://downloads.sourceforge.net/project/android-x86/Release%209.0/android-x86_64-9.0-r2.iso}"

mkdir -p "$ANDROID_DIR"

echo ""
echo "╔══════════════════════════════════╗"
echo "║        start_android.sh          ║"
echo "╚══════════════════════════════════╝"
echo ""
echo "[INFO] ANDROID_DIR  : $ANDROID_DIR"
echo "[INFO] DISK_SIZE    : $DISK_SIZE"
echo "[INFO] RAM          : ${ANDROID_RAM}MB"
echo "[INFO] SMP          : ${ANDROID_SMP} vCPU"
echo ""

# ───────────────────────────────────────────────────
# 1. Download ISO jika belum ada
# ───────────────────────────────────────────────────
if [ ! -f "$ISO_PATH" ]; then
    echo "[Android] Downloading Android-x86 9.0-r2 (~900MB)..."
    echo "[Android] URL: $ANDROID_URL"
    curl -L "$ANDROID_URL" -o "$ISO_PATH" --progress-bar
    if [ $? -ne 0 ] || [ ! -s "$ISO_PATH" ]; then
        echo "[ERROR] Download gagal!"
        rm -f "$ISO_PATH"
        exit 1
    fi
    echo "[Android] Download selesai: $ISO_PATH"
else
    echo "[Android] ISO sudah ada: $ISO_PATH ($(du -sh $ISO_PATH | cut -f1))"
fi

# ───────────────────────────────────────────────────
# 2. Buat disk image jika belum ada
# ───────────────────────────────────────────────────
if [ ! -f "$DISK_PATH" ]; then
    echo "[Android] Membuat disk image $DISK_SIZE..."
    qemu-img create -f qcow2 "$DISK_PATH" "$DISK_SIZE"
    echo "[Android] Disk dibuat: $DISK_PATH"
else
    echo "[Android] Disk sudah ada: $DISK_PATH ($(du -sh $DISK_PATH | cut -f1))"
fi

# ───────────────────────────────────────────────────
# 3. Deteksi akselerasi
# ───────────────────────────────────────────────────
if [ -e /dev/kvm ]; then
    ACCEL_OPTS="-enable-kvm -cpu host"
    echo "[Android] ✅ KVM tersedia → akselerasi hardware aktif"
else
    ACCEL_OPTS="-machine accel=tcg -cpu qemu64"
    echo "[Android] ⚠️  KVM tidak tersedia → software mode (TCG, lebih lambat)"
fi

# ───────────────────────────────────────────────────
# 4. Tentukan mode boot
#    Jika disk masih kosong (<200MB) → boot dari ISO
#    Jika sudah ada data → boot dari disk
# ───────────────────────────────────────────────────
DISK_BYTES=$(stat -c%s "$DISK_PATH" 2>/dev/null || echo 0)
if [ "$DISK_BYTES" -lt 209715200 ]; then
    BOOT_OPTS="-cdrom $ISO_PATH -boot order=dc"
    echo "[Android] Mode: Boot dari ISO (first run / live)"
    echo "[Android] Tip: Pilih 'Run Android-x86' untuk mode live,"
    echo "[Android]      atau 'Installation' untuk install ke disk."
else
    BOOT_OPTS="-boot order=c"
    echo "[Android] Mode: Boot dari disk (sudah terinstall)"
fi

echo ""
echo "[Android] Menjalankan QEMU..."
echo "[Android] VNC tersedia di :5900 (diakses via noVNC di browser)"
echo "[Android] ADB tersedia di port 5555 (adb connect localhost:5555)"
echo ""

exec qemu-system-x86_64 \
    $ACCEL_OPTS \
    -m "$ANDROID_RAM" \
    -smp "$ANDROID_SMP" \
    -hda "$DISK_PATH" \
    $BOOT_OPTS \
    -vga virtio \
    -vnc :0,password=off \
    -net nic,model=e1000 \
    -net user,hostfwd=tcp::5555-:5555 \
    -rtc base=localtime \
    -usb -device usb-tablet \
    -no-reboot \
    -display none
