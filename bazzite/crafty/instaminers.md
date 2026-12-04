# InstaMiners

**Fabric 26.2** Minecraft Java server, vanilla+ / quality-of-life style, hosted on `bazzite` and administered by Crafty Controller.

## Access

| Item | Value |
|---|---|
| Game address | `bazzite:25565` |
| Crafty panel | `https://bazzite:8443` |
| Network | Tailscale |
| Account type | Online and offline/cracked (`online-mode=false`) |

The server is reachable only over the tailnet; there is no public port-forwarding.

## World configuration

| Property | Value |
|---|---|
| Loader | Fabric 0.19.5 |
| Minecraft | 26.2 |
| Java | 25 |
| Mode | Survival |
| Difficulty | Hard |
| World type | Normal, random seed |
| Port | 25565 |
| Max players | 20 |
| View/simulation distance | 10 chunks |
| Memory | 4–8 GB |
| Autostart and crash detection | On |
| MOTD | `Minerando pelo meme!` |

The current world was generated on September 4, 2026. To generate another one, stop Crafty, delete only `world/` inside the server folder and start it again.

## Visual identity

- Name in Crafty: **InstaMiners**
- MOTD: **Minerando pelo meme!**
- Icon shown in the client: [`instaminers-server-icon.png`](instaminers-server-icon.png), 64×64 PNG derived from `instagrau.jpeg` with pixelated downscaling.

## Server mods

| Mod | Purpose |
|---|---|
| Fabric API | Base for Fabric mods |
| Carry On | Carry chests, machines and some mobs |
| RightClickHarvest | Harvest and replant with right click |
| Architectury API + JamLib | Dependencies of RightClickHarvest |
| Clumps | Groups XP orbs and reduces lag |
| Jade | Block and entity information |
| Lithium | Game logic optimizations |
| FerriteCore | Lower memory usage |
| Skin Restorer | Restores skins in offline mode |

## Client mods

Each player needs **Fabric 26.2**. For compatibility with the server, install Fabric API, Carry On and JamLib on the client; without them warnings appear in the log and Carry On's synchronized features are not sent to the client.

These mods are client-only and recommended:

```text
Mouse Tweaks
Inventory Profiles Next
Shulker Box Tooltip
Jade
AppleSkin
Better Advancements
Roughly Enough Items (REI)
Controlling
Xaero's Minimap
Xaero's World Map
Sodium
Lithium
FerriteCore
ImmediatelyFast
Entity Culling
```

Always use builds filtered for **Minecraft 26.2 + Fabric** on Modrinth. Do not install Sodium, ImmediatelyFast or Entity Culling on the server: they are client rendering optimizations.

## Skins in offline mode

Because `online-mode=false`, Minecraft does not authenticate profiles through Mojang and does not automatically assign a skin to the account. Skin Restorer is configured to fetch the skin at each login, in this order:

1. Mojang;
2. Ely.by.

It does not overwrite a skin that is already saved. After installing or changing a skin, reconnect to the server. For an offline account without a skin registered with Mojang, associate the same username on Ely.by.

## Operation and files

Crafty runs as a rootless Podman container; the server is not a separate container. The data lives in `~/.local/share/crafty/` on `bazzite`:

| Path | Contents |
|---|---|
| `servers/1e9f95b5-c01c-4b3e-8cfc-709f21c255e1/` | World, mods and settings of InstaMiners |
| `backups/` | Crafty backups |
| `config/` | Crafty database and settings |

Useful commands on `bazzite`:

```bash
systemctl --user status crafty.service
systemctl --user restart crafty.service
tail -f ~/.local/share/crafty/servers/1e9f95b5-c01c-4b3e-8cfc-709f21c255e1/logs/latest.log
```

The server files belong to Podman's rootless namespace. To fix permissions after a manual change:

```bash
podman unshare chown -R 1000:0 \
  ~/.local/share/crafty/servers/1e9f95b5-c01c-4b3e-8cfc-709f21c255e1
```
