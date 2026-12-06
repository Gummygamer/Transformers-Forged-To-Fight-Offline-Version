# Online alliances, chat and alliance missions

## Table of contents

- [Status](#status)
- [For players](#for-players)
- [How it works](#how-it-works)
- [Wire protocol](#wire-protocol)
- [Code map](#code-map)
- [Limits and open questions](#limits-and-open-questions)

## Status

Single-player alliance missions were verified on a Samsung A52: starting, board moves, fights, retrying a lost fight,
the final boss and quest completion. The level-1 lock showed “LEVEL 2”. The ARM64 APK built from commit `f40dd7c`
on 2026-12-06 includes the online features and compiled without errors, but has not been run on a phone. Chat, online
alliances and shared mission progress have not been tested on a phone or between two devices. Their client behaviour
is **[⚠ inferred]** until then.

Desktop checks cover the server (`Server/run_tests.sh`), WebSocket handshake and RPC (`social_mesh_test/run.sh`),
three-node global and member-room chat and history catch-up (`integration.py`), two-node alliance create, discovery,
join and leave (`alliance_integration.py`), and two-node mission progress, score and departed-member filtering
(`ave_integration.py`).

## For players

At profile level 2, open the **ALLIANCE** tab to create or join an alliance. Open alliances accept joins when their
leader receives the request. Alliance members can see one another. Chat offers global, alliance, leadership and
alliance mission battlegroup rooms **[⚠ inferred]**.

For alliance missions, choose **FIGHT → ALLIANCE MISSIONS → JOIN**, select a difficulty, then **START**, a battlegroup
and a team. Play the board and its fights. Each member plays their own board; their progress and score are shared with
the alliance **[⚠ inferred]**. The 11-node Offline Alliance Operation offers normal, heroic and master difficulties.
The Offline Alliance (tag OFF) remains available for single-player play; its alliance rooms stay
on the device. Without a network, chat stays local.

## How it works

The game connects its Sparx chat client to a shell WebSocket server at `ws://127.0.0.1:8091/chat`. The local server
supplies room configuration in `/account/data` and `/chat/data`; `/chat/token` is a stub. The shell saves local chat
and signs shared messages with the raid identity in `tftf_raid_key.txt`. Global messages are flooded with rate limits;
member rooms are sent to known member nodes, with a limited flood as fallback. Neighbours exchange history digests.

Alliance leaders sign versioned alliance records, including the roster. Joins and leaves are signed by the requesting
member and sent to the leader. The local server handles membership and supplies changes to the shell through
`POST /tftf/alliance/sync`. AvE signs each member's progress separately; `POST /tftf/ave/sync` transfers records between
the shell and local server. The server shows progress only for current members of the same alliance and quest.

The bootstrap node is for discovery only; peers exchange data over the mesh. See [the P2P network](ONLINE_PVP.md#the-p2p-network)
and [running the bootstrap node](ONLINE_PVP.md#running-the-bootstrap-node), including `TFTF_P2P_BOOTSTRAP` and `FLY_APP`.

## Wire protocol

These are space-separated mesh service bodies carried by the P2P network. Text fields named `escaped` are URI-escaped;
`public` and `signature` are the raid identity public key and signature. Signatures cover the preceding record body,
excluding the public key and signature, except chat where the public key is included in the signed body.

| Service body | Meaning |
|---|---|
| `CG <chat record>` | Flooded global message |
| `CM <chat record>` | Member-room message |
| `CH <uid> <room>:<latest>,...` | Neighbour history digest |
| `CR <chat record>` | Neighbour catch-up record |
| `AD <aid>:<version>,...` | Alliance digest |
| `AG <aid>` | Request an alliance record |
| `AS <alliance record>` | Alliance record |
| `AJ <aid> <uid> <escaped name> <timestamp> <public> <signature>` | Signed join request |
| `AL <aid> <uid> <timestamp> <public> <signature>` | Signed leave request |
| `VP <progress record>` | Signed AvE progress |
| `VD <aid> <uid>:<timestamp>,...` | AvE digest; newer records are returned as `VP` |

Record formats, in field order:

- Chat: `1 <id> <room> <uid> <timestamp> <escaped name> <escaped text> <escaped attributes JSON> <public> <signature>`.
- Alliance: `1 <aid> <version> <escaped name> <escaped tag> <escaped message> <open 0|1> <dissolved 0|1> <leader uid> <created> <roster> <signer uid> <public> <signature>`. The roster is comma-separated `uid:rank:escaped-name:joined`, with rank `l`, `o` or `m`.
- AvE: `1 <aid> <escaped event> <escaped quest> <uid> <escaped name> <bg> <x> <y> <cleared> <points> <completed 0|1> <escaped hero> <timestamp> <public> <signature>`.

The WebSocket subprotocol is `io.sparx.chat`. JSON frames are call `[0,id,name,args]`, reply `[1,id,err,result]`
and notification `[2,id,name,args]`. `join` takes a room and optional history options; `history` reads history;
`send` takes room, text and attributes. A send requires a joined room.

Loopback bridge requests are JSON, with responses in the local server's `error`/`result` envelope:

| Route | Request body | Result |
|---|---|---|
| `POST /tftf/alliance/sync` | `{"uid": "…", "name": "…", "records": [], "joins": [], "leaves": []}` | `own`, `outbox`, `current`, `members`, `changed` |
| `POST /tftf/ave/sync` | `{"uid": "…", "name": "…", "records": []}` | `own`, `aid` |

Alliance `records` contain documents with `aid`, `ver`, `name`, `tag`, `msg`, `open`, `dissolved`, `leader`,
`created` and `members` (`uid`, `rank`, `name`, `joined`). `joins` contain `aid`, `uid`, `name`; `leaves` contain
`aid`, `uid`. AvE `records` contain `aid`, `event`, `quest`, `uid`, `name`, `bg`, `x`, `y`, `cleared`, `points`,
`completed`, `hero`, `ts`. The shell verifies mesh signatures before passing records to these local routes.

## Code map

| File | Purpose |
|---|---|
| `Server/chat.lbl`, `Server/social.lbl`, `Server/ave.lbl`, `Server/fakeserver.lbl` | Chat configuration, alliance and mission state, game routes and loopback bridges |
| `shell/Tftf/TftfSocialNet.cs`, `TftfChatMesh.cs` | Loopback chat server and signed mesh chat |
| `shell/Tftf/TftfAllianceMesh.cs`, `TftfAveMesh.cs` | Alliance and mission mesh workers |
| `shell/TftfMain/TftfSocialGlue.cs` | Starts workers and supplies room membership |
| `Server/logs/.fakeserver-alliance.json`, `.fakeserver-ave.json`, `.fakeserver-ave-peers.json` | Local server state |
| `tftf_chat_store.txt`, `tftf_chat_mesh.txt`, `tftf_alliance_mesh.txt`, `tftf_ave_mesh.txt` | Shell stores in the app data folder |
| `Server/run_tests.sh`, `Server/test_chat*`, `Server/test_social*`, `Server/test_ave*` | Server tests |
| `tools/social_mesh_test/` | WebSocket and multi-node integration tests |

## Limits and open questions

- Shared fights are not implemented: each member plays their own board. Foreign board markers have `team:[]`; their
  rendering is **[⚠ inferred]**.
- Private chat rooms are not shared over the mesh. Offline Alliance rooms never leave the device.
- History digests cover stored rooms and the current alliance rooms, not arbitrary rooms never known to the mesh store.
  Chat retains up to 100 records per room for one week; catch-up is bounded per digest.
- Alliance IDs are 48-bit hashes, so collisions are possible. Open joins need the leader to receive and process them;
  pending joins expire after ten minutes. Invite and member-request routes are stubs.
- Battlegroup rooms are shared with alliance members; the mesh does not restrict them to a specific battlegroup.
- Signatures authenticate records, but the mesh traffic is not encrypted. Phone behaviour and multi-device connectivity
  remain unverified.
