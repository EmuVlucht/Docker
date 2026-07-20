import socket
import threading
import os
import ssl
from urllib.parse import urlparse

LISTEN_PORT = int(os.environ.get("PORT", os.environ.get("LISTEN_PORT", 1234)))

TARGET_URL = os.environ.get("TARGET_URL", "")
TARGET_PORT = int(os.environ.get("TARGET_PORT", 1998))
TARGET_HOST = os.environ.get("TARGET_HOST", "127.0.0.1")
USE_SSL = False

if TARGET_URL:
    parsed = urlparse(TARGET_URL)
    TARGET_HOST = parsed.hostname
    TARGET_PORT = parsed.port or (443 if parsed.scheme == "https" else 80)
    USE_SSL = parsed.scheme == "https"


def rewrite_host(data, new_host):
    try:
        text = data.decode("utf-8", errors="replace")
        lines = text.split("\r\n")
        result = []
        for line in lines:
            if line.lower().startswith("host:"):
                result.append(f"Host: {new_host}")
            else:
                result.append(line)
        return "\r\n".join(result).encode("utf-8")
    except:
        return data


def forward(src, dst, rewrite_host_to=None):
    first = True
    try:
        while True:
            data = src.recv(4096)
            if not data:
                break
            if first and rewrite_host_to:
                data = rewrite_host(data, rewrite_host_to)
                first = False
            dst.sendall(data)
    except:
        pass
    finally:
        src.close()
        dst.close()


def handle(client):
    try:
        raw = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        raw.connect((TARGET_HOST, TARGET_PORT))

        if USE_SSL:
            ctx = ssl.create_default_context()
            server = ctx.wrap_socket(raw, server_hostname=TARGET_HOST)
        else:
            server = raw

        rewrite_to = TARGET_HOST if TARGET_URL else None

        threading.Thread(target=forward, args=(client, server, rewrite_to), daemon=True).start()
        threading.Thread(target=forward, args=(server, client), daemon=True).start()
    except Exception as e:
        print(f"[ERROR] {e}")
        client.close()


def main():
    listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    listener.bind(("0.0.0.0", LISTEN_PORT))
    listener.listen(100)

    mode = f"-> {TARGET_URL}" if TARGET_URL else f"-> {TARGET_HOST}:{TARGET_PORT}"
    print(f"[PROXY] Listening on :{LISTEN_PORT} {mode}")

    while True:
        client, addr = listener.accept()
        print(f"[CONN] {addr}")
        threading.Thread(target=handle, args=(client,), daemon=True).start()


if __name__ == "__main__":
    main()
