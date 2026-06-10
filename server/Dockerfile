FROM ubuntu:24.04

ARG GODOT_VERSION=4.6.3

RUN apt-get update \
 && apt-get install -y --no-install-recommends wget unzip ca-certificates libfontconfig1 \
 && rm -rf /var/lib/apt/lists/*

RUN wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" \
 && unzip "Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -d /usr/local/bin \
 && mv "/usr/local/bin/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot \
 && rm "Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"

COPY . /game

RUN godot --headless --path /game --import || true

EXPOSE 7777/udp

CMD ["godot", "--headless", "--path", "/game", "--", "--server", "--port=7777"]
