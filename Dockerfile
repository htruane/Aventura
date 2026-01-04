# Stage 1: Builder
FROM node:20-bookworm AS builder

# Install Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"

# Install Tauri build dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    pkg-config \
    libssl-dev \
    libgtk-3-dev \
    libwebkit2gtk-4.1-dev \
    libappindicator3-dev \
    librsvg2-dev \
    patchelf \
    && rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /app

# Copy package files
COPY package*.json ./
COPY src-tauri/Cargo.toml src-tauri/Cargo.lock* src-tauri/

# Install npm dependencies
RUN npm install

# Copy source code
COPY . .

# Build frontend
RUN npm run build

# Build Tauri application
RUN npm run tauri build -- --target x86_64-unknown-linux-gnu

# Stage 2: Runtime
FROM debian:bookworm-slim

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    xvfb \
    x11vnc \
    novnc \
    websockify \
    supervisor \
    libgtk-3-0 \
    libwebkit2gtk-4.1-0 \
    libssl3 \
    ca-certificates \
    fontconfig \
    fonts-liberation \
    libnss3 \
    libxss1 \
    dbus \
    x11-utils \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user
RUN useradd -m -u 1000 aventura && \
    mkdir -p /app/data /var/log && \
    chown -R aventura:aventura /app /var/log

# Copy binary from builder
COPY --from=builder /app/src-tauri/target/x86_64-unknown-linux-gnu/release/aventura /app/aventura

# Copy supervisor configuration
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Set permissions
RUN chmod +x /app/aventura && \
    chown aventura:aventura /app/aventura

# Create data directory
VOLUME ["/app/data"]

# Expose noVNC port
EXPOSE 6080

# Set environment variables
ENV DISPLAY=:99

# Start supervisor
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]
