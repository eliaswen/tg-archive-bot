FROM rust:1.97-bookworm AS chef
RUN cargo install --locked cargo-chef
WORKDIR /usr/src/tg-archive-bot

FROM chef AS planner
COPY . .
RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS builder
COPY --from=planner /usr/src/tg-archive-bot/recipe.json recipe.json
RUN SQLX_OFFLINE=true cargo chef cook --release --locked --recipe-path recipe.json
COPY . .
RUN SQLX_OFFLINE=true CARGO_TARGET_DIR=/usr/src/tg-archive-bot/target cargo install --locked --path .

FROM debian:bookworm-slim AS cpu-runtime
RUN apt-get update && apt-get install -y ca-certificates curl libgomp1 tar && \
    curl -fsSL --retry 4 --retry-all-errors --retry-max-time 180 --connect-timeout 15 \
      https://github.com/microsoft/onnxruntime/releases/download/v1.31.1/onnxruntime-linux-x64-1.31.1.tgz -o /tmp/ort.tgz && \
    echo "c849e36a1ef3e22d4ff217b9d1ce4a3cf5b9467b975610913ae959ad5b16bdc9  /tmp/ort.tgz" | sha256sum -c - && \
    tar -xzf /tmp/ort.tgz -C /opt && \
    ln -s /opt/onnxruntime-linux-x64-1.31.1/lib/libonnxruntime.so /usr/local/lib/libonnxruntime.so && \
    rm /tmp/ort.tgz && rm -rf /var/lib/apt/lists/*
ENV ORT_DYLIB_PATH=/opt/onnxruntime-linux-x64-1.31.1/lib/libonnxruntime.so
COPY --from=builder /usr/local/cargo/bin/tg-archive-bot /usr/local/bin/tg-archive-bot
EXPOSE 3000
ENTRYPOINT ["tg-archive-bot"]
CMD ["bot"]

FROM nvidia/cuda:13.5.0-cudnn-runtime-ubuntu26.04 AS cuda-runtime
RUN apt-get update && apt-get install -y ca-certificates curl libgomp1 tar && \
    curl -fsSL --retry 4 --retry-all-errors --retry-max-time 180 --connect-timeout 15 \
      https://github.com/microsoft/onnxruntime/releases/download/v1.31.1/onnxruntime-linux-x64-gpu_cuda13-1.31.1.tgz -o /tmp/ort.tgz && \
    echo "b2146862e691f7e338f5aff9c7a9a5567c2ca57cf01442a1adb3a13bf62d9095  /tmp/ort.tgz" | sha256sum -c - && \
    tar -xzf /tmp/ort.tgz -C /opt && \
    ln -s /opt/onnxruntime-linux-x64-gpu_cuda13-1.31.1/lib/libonnxruntime.so /usr/local/lib/libonnxruntime.so && \
    rm /tmp/ort.tgz && rm -rf /var/lib/apt/lists/*
ENV ORT_DYLIB_PATH=/opt/onnxruntime-linux-x64-gpu_cuda13-1.31.1/lib/libonnxruntime.so
COPY --from=builder /usr/local/cargo/bin/tg-archive-bot /usr/local/bin/tg-archive-bot
EXPOSE 3000
ENTRYPOINT ["tg-archive-bot"]
CMD ["ml"]

FROM cpu-runtime AS default
