#!/bin/bash
set -e
set -u

# ═══════════════════════════════════════════════════
#  elapsed_time_image.sh
#  1. Tentukan BASE_DIR sesuai platform
#  2. Simpan INIT_TIME
#  3. Download DejaVuSansMono.ttf jika belum ada
#  4. Install Pillow jika belum ada
#  5. Inject kode ke uploadserver __init__.py
#     (jika belum ada)
#  Setelah itu script selesai — generate PNG
#  dilakukan oleh uploadserver saat ada GET /
# ═══════════════════════════════════════════════════

# ───────────────────────────────────────────────────
# Tentukan BASE_DIR sesuai platform
# ───────────────────────────────────────────────────
detect_base_dir() {
    if [ -f /app/proxy.py ] || [ -f /app/supervisord.conf ]; then
        echo "/app"; return
    fi
    if [ -n "${P_SERVER_UUID:-}" ] || [ -d "/home/container" ]; then
        echo "/home/container"; return
    fi
    if [ -n "${REPL_SLUG:-}" ]; then
        echo "/home/runner/${REPL_SLUG}"; return
    fi
    if [ -d "/data/data/com.termux" ]; then
        echo "/data/data/com.termux/files/home"; return
    fi
    if [ -n "${CODESPACES:-}" ] || [ -n "${GITHUB_CODESPACE_TOKEN:-}" ]; then
        if [ -n "${GITHUB_REPOSITORY:-}" ]; then
            echo "/workspaces/$(basename "$GITHUB_REPOSITORY")"; return
        fi
        echo "/workspaces"; return
    fi
    if [ -n "${GITPOD_WORKSPACE_ID:-}" ]; then
        if [ -n "${GITPOD_REPO_ROOT:-}" ]; then
            echo "${GITPOD_REPO_ROOT}"; return
        fi
        echo "/workspace"; return
    fi
    echo "$HOME"
}

BASE_DIR=$(detect_base_dir)
UPLOAD_DIR="${BASE_DIR}/data/uploads"
INIT_TIME_FILE="${BASE_DIR}/elapsed_init_time.txt"
FONT_FILE="${BASE_DIR}/DejaVuSansMono.ttf"

# UPLOADSERVER_DIR: direktori yang di-serve uploadserver (bisa beda dengan UPLOAD_DIR)
# Di Docker uploadserver jalan sebagai root, jadi serve dari /root/data/uploads
detect_uploadserver_dir() {
    if [ -f /app/proxy.py ] || [ -f /app/supervisord.conf ] || [ -f /app/supervisord.railway.conf ]; then
        echo "/root/data/uploads"; return
    fi
    echo "$UPLOAD_DIR"
}
UPLOADSERVER_DIR=$(detect_uploadserver_dir)
# Detect path uploadserver __init__.py sesuai versi Python di venv
detect_uploadserver_init() {
    # 1. Coba dari venv Python langsung
    if [ -x /venv/bin/python ]; then
        local pyver
        pyver=$(/venv/bin/python -c "import sys; print(f'python{sys.version_info.major}.{sys.version_info.minor}')")
        local path="/venv/lib/${pyver}/site-packages/uploadserver/__init__.py"
        if [ -f "$path" ]; then
            echo "$path"; return
        fi
    fi

    # 2. Glob venv
    for f in /venv/lib/python*/site-packages/uploadserver/__init__.py; do
        if [ -f "$f" ]; then echo "$f"; return; fi
    done

    # 3. Tanya python3/python yang aktif di sistem
    for PY in python3 python; do
        if command -v "$PY" > /dev/null 2>&1; then
            local p
            p=$("$PY" -c "import importlib.util,sys; spec=importlib.util.find_spec('uploadserver'); print(spec.submodule_search_locations[0] if spec else '')" 2>/dev/null)
            if [ -n "$p" ] && [ -f "${p}/__init__.py" ]; then
                echo "${p}/__init__.py"; return
            fi
        fi
    done

    # 4. Glob system site-packages
    for f in /usr/lib/python*/dist-packages/uploadserver/__init__.py               /usr/local/lib/python*/dist-packages/uploadserver/__init__.py               /usr/lib/python*/site-packages/uploadserver/__init__.py               /usr/local/lib/python*/site-packages/uploadserver/__init__.py               "$HOME/.local/lib/python*/site-packages/uploadserver/__init__.py"; do
        if [ -f "$f" ]; then echo "$f"; return; fi
    done

    echo ""
}

UPLOADSERVER_INIT=$(detect_uploadserver_init)

mkdir -p "$UPLOADSERVER_DIR"

echo ""
echo "╔══════════════════════════════════╗"
echo "║     elapsed_time_image.sh        ║"
echo "╚══════════════════════════════════╝"
echo ""
echo "[INFO] BASE_DIR        : $BASE_DIR"
echo "[INFO] UPLOAD_DIR      : $UPLOAD_DIR"
echo "[INFO] INIT_TIME_FILE  : $INIT_TIME_FILE"
echo "[INFO] FONT_FILE       : $FONT_FILE"
echo ""

# ───────────────────────────────────────────────────
# 1. Simpan INIT_TIME (hanya jika belum ada)
# ───────────────────────────────────────────────────
if [ ! -f "$INIT_TIME_FILE" ]; then
    date -u > "$INIT_TIME_FILE"
    echo "[INFO] INIT_TIME disimpan: $(cat "$INIT_TIME_FILE")"
else
    echo "[INFO] INIT_TIME sudah ada: $(cat "$INIT_TIME_FILE")"
fi

# ───────────────────────────────────────────────────
# 2. Download DejaVuSansMono.ttf jika belum ada
# ───────────────────────────────────────────────────
if [ ! -f "$FONT_FILE" ]; then
    echo "[INFO] Download DejaVuSansMono.ttf..."
    curl -L "https://github.com/dejavu-fonts/dejavu-fonts/raw/master/ttf/DejaVuSansMono.ttf" \
        -o "$FONT_FILE"
    echo "[INFO] Font berhasil didownload: $FONT_FILE"
else
    echo "[INFO] Font sudah ada: $FONT_FILE"
fi

# ───────────────────────────────────────────────────
# 3. Install Pillow jika belum ada
# ───────────────────────────────────────────────────
# Detect python & pip — cari yang sama dengan yang dipakai uploadserver
if [ -x /venv/bin/python ]; then
    VENV_PY=/venv/bin/python
    VENV_PIP=/venv/bin/pip
elif command -v python3 > /dev/null 2>&1; then
    VENV_PY=$(command -v python3)
    VENV_PIP=$(command -v pip3 2>/dev/null || command -v pip 2>/dev/null || echo "$VENV_PY -m pip")
elif command -v python > /dev/null 2>&1; then
    VENV_PY=$(command -v python)
    VENV_PIP=$(command -v pip 2>/dev/null || echo "$VENV_PY -m pip")
else
    echo "[ERROR] Python tidak ditemukan!"
    exit 1
fi
echo "[INFO] VENV_PY     : $VENV_PY"

if ! "$VENV_PY" -c "import PIL" 2>/dev/null; then
    echo "[INFO] Install Pillow..."
    for _attempt in 1 2 3; do
        if "$VENV_PIP" install Pillow --no-cache-dir; then
            echo "[INFO] Pillow berhasil diinstall"
            break
        fi
        echo "[WARN] Attempt ${_attempt} gagal, retry..."
        sleep 3
    done
else
    echo "[INFO] Pillow sudah ada"
fi

# ───────────────────────────────────────────────────
# 4. Inject kode ke uploadserver __init__.py
# ───────────────────────────────────────────────────
INJECT_MARKER="# [elapsed_time_image] injected"
INJECT_VERSION="v6"
INJECT_VERSION_MARKER="# [elapsed_time_image] version=${INJECT_VERSION}"

if [ -z "$UPLOADSERVER_INIT" ]; then
    echo "[WARN] uploadserver __init__.py tidak ditemukan, skip inject."
elif grep -q "$INJECT_VERSION_MARKER" "$UPLOADSERVER_INIT" 2>/dev/null; then
    echo "[INFO] Kode inject sudah up-to-date (${INJECT_VERSION}), skip."
else
    # Hapus inject lama jika ada versi berbeda
    if grep -q "$INJECT_MARKER" "$UPLOADSERVER_INIT" 2>/dev/null; then
        echo "[INFO] Inject lama ditemukan, hapus dan re-inject..."
        "$VENV_PY" - << PYEOF2
import re
path = "$UPLOADSERVER_INIT"
content = open(path).read()
# Hapus blok inject lama (dari marker sampai sebelum def get_upload_page)
content = re.sub(r'
# \[elapsed_time_image\] injected.*?(?=
def get_upload_page)', '', content, flags=re.DOTALL)
# Hapus _generate_elapsed_png() call di do_GET
content = content.replace("        _generate_elapsed_png()

", "", 1)
open(path, "w").write(content)
print("Inject lama dihapus.")
PYEOF2
    fi
    echo "[INFO] Inject kode ke $UPLOADSERVER_INIT ..."

    # Tulis inject code ke file terpisah — bash expand $INIT_TIME_FILE, $FONT_FILE, $UPLOAD_DIR di sini
    cat > /tmp/elapsed_inject_code.py << BASHEOF
# [elapsed_time_image] injected
# [elapsed_time_image] version=v6
import os as _os, glob as _glob
try:
    from PIL import Image as _Image, ImageDraw as _ImageDraw, ImageFont as _ImageFont
    _ELAPSED_READY = True
except ImportError:
    _ELAPSED_READY = False

_ELAPSED_INIT_FILE = "$INIT_TIME_FILE"
_ELAPSED_FONT_FILE = "$FONT_FILE"
_ELAPSED_UPLOAD_DIR = "$UPLOADSERVER_DIR"

def _generate_elapsed_png():
    if not _ELAPSED_READY:
        return
    if not _os.path.isfile(_ELAPSED_INIT_FILE):
        return
    import datetime as _dt
    _os.makedirs(_ELAPSED_UPLOAD_DIR, exist_ok=True)
    try:
        with open(_ELAPSED_INIT_FILE) as _f:
            _init_str = _f.read().strip()
        _init_dt = _dt.datetime.strptime(_init_str, "%a %b %d %H:%M:%S %Z %Y")
        _init_dt = _init_dt.replace(tzinfo=_dt.timezone.utc)
    except Exception:
        return
    _now = _dt.datetime.now(_dt.timezone.utc)
    _diff = int((_now - _init_dt).total_seconds())
    if _diff < 0:
        _diff = 0
    _total_minutes = _diff // 60
    _seconds = _diff
    _days = _total_minutes // 1440
    _minutes = _total_minutes % 1440
    if _days == 0:
        _filename = f"{_minutes}.minutes.png"
    else:
        _filename = f"{_minutes}.minutes_{_days}.day.png"
    _out_path = _os.path.join(_ELAPSED_UPLOAD_DIR, _filename)
    for _old in _glob.glob(_os.path.join(_ELAPSED_UPLOAD_DIR, "*.minutes*.png")):
        try:
            _os.remove(_old)
        except Exception:
            pass
    try:
        _img = _Image.new("RGB", (500, 250), color=(255, 255, 255))
        _draw = _ImageDraw.Draw(_img)
        try:
            _font = _ImageFont.truetype(_ELAPSED_FONT_FILE, 100)
        except Exception:
            _font = _ImageFont.load_default()
        _text = str(_seconds)
        _bbox = _draw.textbbox((0, 0), _text, font=_font)
        _tw = _bbox[2] - _bbox[0]
        _th = _bbox[3] - _bbox[1]
        _x = (500 - _tw) / 2 - _bbox[0]
        _y = (250 - _th) / 2 - _bbox[1]
        _draw.text((_x, _y), _text, fill=(0, 0, 0), font=_font)
        _img.save(_out_path)
    except Exception:
        pass

BASHEOF

    # Python patcher — baca inject code dari file, patch __init__.py
    "$VENV_PY" << PYEOF
import sys

MARKER = "# [elapsed_time_image] injected"
UPLOADSERVER_INIT = "$UPLOADSERVER_INIT"

with open("/tmp/elapsed_inject_code.py") as f:
    INJECT_CODE = f.read()

target = open(UPLOADSERVER_INIT).read()

if MARKER in target:
    print("Sudah ada, skip.")
else:
    patched = target.replace(
        "def get_upload_page(",
        INJECT_CODE + "\ndef get_upload_page("
    )
    patched = patched.replace(
        "    def do_GET(self):\n        if not check_http_authentication(self): return\n        \n        if self.path == '/upload':",
        "    def do_GET(self):\n        if not check_http_authentication(self): return\n        _generate_elapsed_png()\n        \n        if self.path == '/upload':",
        1
    )
    open(UPLOADSERVER_INIT, "w").write(patched)
    print("Inject berhasil.")
PYEOF
    echo "[INFO] Done."
fi

echo ""
echo "[INFO] elapsed_time_image.sh selesai."
echo "[INFO] PNG akan di-generate setiap ada request GET / ke uploadserver."
echo ""
