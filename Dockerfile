# ═══════════════════════════════════════════════════
#  Dockerfile
#  Platform: Railway (Android-x86 + VNC + Audio)
# ═══════════════════════════════════════════════════

FROM python:3.11-slim

LABEL maintainer="EmuVlucht"
LABEL description="Android-x86 VNC Stream + Audio"

RUN apt-get update -y && apt-get install -y \
    imagemagick \
    ffmpeg \
    nano \
    potrace \
    tree \
    wget \
    php \
    git \
    nodejs \
    npm \
    python3 \
    python3-pip \
    python-is-python3 \
    file \
    zip \
    unzip \
    screen \
    openssh-client \
    which \
    curl \
    procps \
    net-tools \
    iputils-ping \
    htop \
    socat \
    openssh-server \
    adb \
    microsocks \
    jq \
    netcat-openbsd \
    qemu-system-x86 \
    qemu-utils \
    novnc \
    websockify \
    pulseaudio \
    nginx \
    gettext-base \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install bore (tunnel tool, auto-detect arch)
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "x86_64" ]; then BORE_ARCH="x86_64-unknown-linux-musl"; \
    elif [ "$ARCH" = "aarch64" ]; then BORE_ARCH="aarch64-unknown-linux-musl"; \
    else BORE_ARCH="x86_64-unknown-linux-musl"; fi && \
    curl -L "https://github.com/ekzhang/bore/releases/download/v0.6.0/bore-v0.6.0-${BORE_ARCH}.tar.gz" | tar xz && \
    mv bore /usr/local/bin/

# Install chisel (HTTP tunnel, auto-detect arch)
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "x86_64" ]; then CHISEL_ARCH="amd64"; \
    elif [ "$ARCH" = "aarch64" ]; then CHISEL_ARCH="arm64"; \
    else CHISEL_ARCH="amd64"; fi && \
    curl -L "https://github.com/jpillora/chisel/releases/download/v1.11.8/chisel_1.11.8_linux_${CHISEL_ARCH}.gz" | gunzip > /usr/local/bin/chisel && \
    chmod +x /usr/local/bin/chisel

# Install ttyd (web terminal, auto-detect arch)
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "x86_64" ]; then TTYD_ARCH="x86_64"; \
    elif [ "$ARCH" = "aarch64" ]; then TTYD_ARCH="aarch64"; \
    else TTYD_ARCH="x86_64"; fi && \
    curl -L "https://github.com/tsl0922/ttyd/releases/latest/download/ttyd.${TTYD_ARCH}" -o /usr/local/bin/ttyd && \
    chmod +x /usr/local/bin/ttyd

# Install cloudflared (auto-detect arch)
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "x86_64" ]; then CF_ARCH="amd64"; \
    elif [ "$ARCH" = "aarch64" ]; then CF_ARCH="arm64"; \
    else CF_ARCH="arm"; fi && \
    curl -L "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${CF_ARCH}" \
        -o /usr/local/bin/cloudflared && chmod +x /usr/local/bin/cloudflared

# Install rclone
RUN curl https://rclone.org/install.sh | bash

# Install yarn via npm
RUN npm install -g yarn

# Install fastfetch (auto-detect arch)
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "x86_64" ]; then FF_ARCH="amd64"; \
    else FF_ARCH="aarch64"; fi && \
    curl -L "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${FF_ARCH}.deb" \
        -o /tmp/fastfetch.deb && dpkg -i /tmp/fastfetch.deb && rm /tmp/fastfetch.deb

RUN python3 -m venv /venv && /venv/bin/pip install --no-cache-dir supervisor flask uploadserver "requests[socks]"

ENV PATH="/venv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

WORKDIR /app

# Copy semua script & config
COPY proxy.py .
COPY supervisord.conf /app/supervisord.conf
COPY supervisord.railway.conf /app/supervisord.railway.conf
RUN cp /app/supervisord.conf /etc/supervisord.conf

COPY entrypoint.sh /entrypoint.sh
COPY set-target.sh /app/set-target.sh
COPY apk_release_daemon.sh /app/apk_release_daemon.sh
COPY elapsed_time_image.sh /app/elapsed_time_image.sh

# Script baru khusus Android
COPY start_android.sh /app/start_android.sh
COPY android_setup.sh /app/android_setup.sh
COPY install_apk.sh /app/install_apk.sh
COPY index.html /app/index.html
COPY nginx.template.conf /app/nginx.template.conf

RUN chmod +x /entrypoint.sh \
    /app/set-target.sh \
    /app/apk_release_daemon.sh \
    /app/elapsed_time_image.sh \
    /app/start_android.sh \
    /app/android_setup.sh \
    /app/install_apk.sh

# Dir untuk Android data
RUN mkdir -p /android

EXPOSE 8080

ENTRYPOINT ["/entrypoint.sh"]
