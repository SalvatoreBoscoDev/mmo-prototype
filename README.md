# Small MMO Prototype (Godot 4.3+)

A minimal but real client/server MMO foundation: a dedicated, **server-authoritative**
zone server, a 3D third-person client, multiple players in a shared world, and chat.

## What's in the box

- `scenes/main.tscn` — main menu (join / host) and dedicated-server bootstrap
- `scenes/world.tscn` — the shared zone (ground, obstacles, sky, HUD)
- `scenes/player.tscn` — networked player (capsule + camera + MultiplayerSynchronizer)
- `scripts/net.gd` — autoload: connection state, input map
- `scripts/world.gd` — spawning, chat relay, respawn (server side)
- `scripts/player.gd` — client sends input → server simulates → positions replicate
- `server/Dockerfile` — containerized headless zone server for your Linux boxes

## Run it (5 minutes)

1. Install **Godot 4.3 or newer** from https://godotengine.org/download
2. Open Godot → Import → select this folder's `project.godot`
3. Press **F5**. Click **Host (serve + play)**.
4. To test multiplayer locally: Debug menu → *Run Multiple Instances* → 2-3
   instances, then have one Host and the others Join `127.0.0.1`.

**Controls:** WASD move, mouse look, Space jump, Enter chat, Esc free mouse.

## Dedicated server (your hardware)

Without Docker:

    godot --headless --path . -- --server --port=7777

With Docker (from the project root):

    docker build -f server/Dockerfile -t mmo-zone .
    docker run -d -p 7777:7777/udp --restart unless-stopped --name zone1 mmo-zone

Open UDP 7777 in your firewall. Players then Join using your server's IP.
Run more containers on other ports for extra zones later.

## Distributing the client

Project → Export → add Windows/Linux/macOS presets (Godot will prompt to
download export templates), then export a binary. The same project is both
client and server; the headless/`--server` flag decides which it becomes.

## Architecture notes

- The server is the only authority: clients send input vectors (`send_input`
  RPC), the server runs all physics, and `MultiplayerSynchronizer` replicates
  position/rotation back. A hacked client cannot teleport.
- Chat goes client → server (`submit_chat`) → broadcast (`chat_message`),
  with server-side length clamping.
- Clients load the world scene *before* connecting, which avoids the classic
  Godot spawn-replication race.

## Sensible next steps

1. Persistence: PostgreSQL for accounts/characters; save position on disconnect.
2. Login gateway: small Go/Node service for auth + routing to zone servers.
3. Client-side prediction + interpolation to hide latency.
4. Interest management (only sync nearby players) once population grows.
5. Real character models (Blender) and a tile-based terrain.
