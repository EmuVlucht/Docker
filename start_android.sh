#!/bin/bash
# ═══════════════════════════════════════════════════
#  start_android.sh
#  1. Download Android-x86 ISO jika belum ada
#  2. Buat data disk qcow2 jika belum ada
#  3. Setup PulseAudio virtual sink
#  4. Boot QEMU + Android-x86 (TCG, tanpa KVM)
#  5. Wait ADB ready → install APK → launch app
# ═══════════════════════════════════════════════════

set -e

ANDROID_DIR="/android"
ISO_PATH="${ANDROID_DIR}/android-x86.iso"
DATA_PATH="${ANDROID_DIR}/data.qcow2"
ISO_URL="https://sourceforge.net/projects/android-x86/files/Release%209.0/android-x86_64-9.0-r2.iso/download"
ISO_MIRROR="https://osdn.net/projects/android-x86/downloads/71931/android-x86_64-9.0-r2.iso"

mkdir -p "$ANDROID_DIR"

echo ""
echo "╔══════════════════════════════════╗"
echo "║       start_android.sh           ║"
echo "╚══════════════════════════════════╝"
echo ""

# ────────────────────────────────────────
# 1. Download ISO jika belum ada
# ────────────────────────────────────────
if [ ! -f "$ISO_PATH" ]; then
    echo "[INFO] Downloading Android-x86 9.0 ISO (~900MB)..."
    echo "[INFO] Ini hanya terjadi sekali. Mohon tunggu..."

    wget -q --show-progress --timeout=300 --tries=3 \
        -O "$ISO_PATH" "$ISO_MIRROR" || \
    wget -q --show-progress --timeout=300 --tries=3 \
        -O "$ISO_PATH" "$ISO_URL"

    if [ ! -f "$ISO_PATH" ] || [ ! -s "$ISO_PATH" ]; then
        echo "[ERROR] Download ISO gagal!"
        exit 1
    fi
    echo "[INFO] ISO downloaded: $(du -sh "$ISO_PATH" | cut -f1)"
else
    echo "[INFO] ISO sudah ada: $(du -sh "$ISO_PATH" | cut -f1)"
fi

# ────────────────────────────────────────
# 2. Buat data disk jika belum ada
# ────────────────────────────────────────
if [ ! -f "$DATA_PATH" ]; then
    echo "[INFO] Membuat data disk 4GB..."
    qemu-img create -f qcow2 "$DATA_PATH" 4G
    echo "[INFO] Data disk dibuat."
else
    echo "[INFO] Data disk sudah ada."
fi

# ────────────────────────────────────────
# 3. Setup PulseAudio
# ────────────────────────────────────────
echo "[INFO] Setting up PulseAudio..."
pulseaudio --start --exit-idle-time=-1 --realtime=false --disallow-exit 2>/dev/null || true
sleep 2

# Buat virtual sink untuk audio capture
pactl load-module module-null-sink sink_name=android-sink \
    sink_properties=device.description=Android-Virtual-Speaker 2>/dev/null || true
pactl set-default-sink android-sink 2>/dev/null || true
echo "[INFO] PulseAudio siap."

# ────────────────────────────────────────
# 4. Boot QEMU Android-x86
# ────────────────────────────────────────
echo ""
echo "[INFO] Booting Android-x86 via QEMU (TCG mode)..."
echo "[INFO] VNC akan tersedia di :5900"
echo "[INFO] ADB forwarding ke localhost:5555"
echo ""

QEMU_AUDIO_OPTS=""
if pactl info &>/dev/null; then
    QEMU_AUDIO_OPTS="-audiodev pa,id=audio0,server=unix:${XDG_RUNTIME_DIR:-/run/user/0}/pulse/native"
fi

qemu-system-x86_64 \
    -m 2048M \
    -smp cpus=2 \
    -cpu qemu64 \
    -M pc \
    -accel tcg,thread=multi \
    -drive file="${ISO_PATH}",format=raw,media=cdrom,readonly=on,if=ide \
    -drive file="${DATA_PATH}",format=qcow2,if=virtio \
    -netdev user,id=net0,hostfwd=tcp::5555-:5555,hostfwd=tcp::5554-:5554 \
    -device virtio-net-pci,netdev=net0 \
    -device intel-hda \
    -device hda-duplex${QEMU_AUDIO_OPTS:+",audiodev=audio0"} \
    ${QEMU_AUDIO_OPTS:+$QEMU_AUDIO_OPTS} \
    -vga std \
    -vnc 0.0.0.0:0 \
    -display none \
    -boot d \
    -append "root=/dev/ram0 androidboot.selinux=permissive RAMDISK=vda quiet SRC= DATA=/dev/vda" \
    2>&1 | grep -v "^$" &

QEMU_PID=$!
echo "[INFO] QEMU PID: $QEMU_PID"
echo $QEMU_PID > /tmp/qemu.pid

# ────────────────────────────────────────
# 5. Jalankan android_setup.sh di background
#    (akan poll ADB sampai Android siap)
# ────────────────────────────────────────
bash /app/android_setup.sh &

# Tunggu QEMU (proses utama)
wait $QEMU_PID
echo "[WARN] QEMU berhenti. Supervisord akan restart."
