# Launcher changelog

## Table of contents

- [1.4.1](#141)
- [1.4](#14)
- [1.3.1](#131)
- [1.3](#13)
- [1.2.3](#123)
- [1.2.2](#122)
- [1.2.1](#121)
- [1.2](#12)
- [1.1.3](#113)
- [1.1.2](#112)
- [1.1.1](#111)
- [1.1](#11)
- [1.0](#10)
- [0.18](#018)
- [0.17.1](#0171)
- [0.17](#017)
- [0.16.1](#0161)
- [0.16](#016)
- [0.15](#015)
- [0.14.3](#0143)
- [0.14.2](#0142)
- [0.14.1](#0141)
- [0.13](#013)
- [0.12.1](#0121)
- [0.12](#012)
- [0.11.2](#0112)
- [0.11.1](#0111)
- [0.11](#011)
- [0.10](#010)
- [0.9](#09)
- [0.8](#08)
- [0.7.3](#073)
- [0.7.2](#072)
- [0.7.0](#070)
- [0.6.1](#061)
- [0.6.0](#060)
- [0.5.2](#052)
- [0.5.0](#050)
- [0.4.3](#043)
- [0.4.2 (development snapshot)](#042-development-snapshot)
- [0.4.1](#041)
- [0.4.0](#040)
- [0.3.0](#030)
- [0.2.0](#020)
- [0.1.0 (internal, never released)](#010-internal-never-released)

## 1.4.1

**Fixed**

- Ranking up a bot keeps its level, so it no longer gets weaker (ranking up used to put the level back to 1).
- Bots that an earlier rank up reset get their levels back, up to the level cap of the rank before.

## 1.4

**Fixed**

- Blocking, critical hits and class advantage now work in fights.
- The class advantage tutorial no longer shows as unfinished at login.
- Nickname and alliance name and tag limits count letters, so names with accents or other scripts fit.

## 1.3.1

**Fixed**

- Android: Daily Patrol and Daily Expedition work without a separate file. The Daily button used to say no missions
  were available until the 600 MB add-on was loaded.

**Changed**

- Android generates the daily routes the way iOS does, from Laya scores included in the app. The add-on and its
  Settings button are gone, and an add-on loaded earlier is deleted at start-up to free its space.

## 1.3

- Daily Patrol and Daily Expedition are built into the iOS launcher. New routes are generated
  on the device each UTC day using bundled Laya scores. Android keeps its optional 1.2 add-on.

## 1.2.3

**New**

- Bots keep their damage between mission fights and across missions, and a bot that loses stays knocked out. Repair
  Kits, Team Repair Kits and Revives restore them. Arena, raids and alliance missions do not add to this damage.
- Repair Kits are no longer unlimited. A profile starts with 5 Repair Kits, 1 Team Repair Kit and 2 Revives. The first
  win of each mission fight gives a Repair Kit, and a final boss also gives a Team Repair Kit and a Revive.

**Fixed**

- Closing the repair popup with Android's Back button now updates the bot's health on the pre-fight screen. The fight
  used to start with the health from before the repair.

## 1.2.2

**Fixed**

- After a mission's final fight, the Mission Complete screen closes after a few seconds and the game returns to
  the mission list instead of leaving you on an empty map.

## 1.2.1

**New**

- The fight's pause menu has a frame-rate button that switches between 30, 60 and 120 FPS. The choice is kept
  (default 120). Offline fights still simulate at 60 Hz.

## 1.2

- Daily Patrol and Daily Expedition offer six or ten battles with new maps each UTC day.
- Daily missions come with an optional add-on (about 600 MB): Laya generates both maps on the phone each day. Load or remove it in Settings → DAILY MISSIONS. Without it, daily missions are off and the game APKs keep their size.

## 1.1.3

- iOS uses a dedicated shader for map paths and separate lighting for terrain and fighters.
- Updated sky textures, rating backgrounds and foreground visibility during combat.

## 1.1.2

- iOS now limits battle bloom to bright pixels and clips scrolling UI elements to their panel bounds.

## 1.1.1

**New**

- iOS build for iPhone and iPad (arm64, iOS 12 or later), made from the same Android game files: pick the 3.1.0 and
  9.2.0 APKs and the Netflix 3.0.1 package with the Files picker. Fighters and maps draw with the stand-in shaders (the
  iOS player has no OpenGL ES). After the install the app closes; open it again to play. See
  [`shell/ios/README.md`](shell/ios/README.md).
- On iOS, `tftf/player.log` and `tftf/crash.log` in the app's folder (visible in the Files app) record each run for bug
  reports.

**Fixed**

- iOS: the app no longer closes right after opening (Unity's splash screen required a launch storyboard, which the
  Linux build cannot compile).
- iOS: crashes right after the Unity splash screen (the Linux build compiled the game's generated code with an aliasing
  optimisation that Unity's own toolchain turns off).
- iOS: black screen after the Unity logo: the game server stopped at once because it tried to run shell commands, which
  iOS does not allow (`TFTF_NO_SHELL`).
- iOS: the first-run screen could not read its own data files (streaming asset paths need `file://` there).
- iOS: system frameworks other than the core ones are weak-linked, so a framework missing from a newer iOS no longer
  stops the app from starting.

## 1.1

**New**

- Fights use the 9.2.0 release's own compiled shaders on Android, taken from your 9.2.0 APK during install.
- Battle damage shows on fighters as they lose health, with smoke at low health.
- Higher default graphics settings: more detailed shaders, high shadows and anisotropic filtering.
- Offline fights simulate at 60 Hz and the game targets 120 FPS on phones with fast displays. Online arena fights
  keep the 30 Hz lockstep.
- Nicknames can use any letters, including Chinese, Japanese and Korean.

**Fixed**

- Projectiles and explosions of the 9.2.0 and Netflix 3.0.1 bots (bullets, blasts, special shots) are visible again.
- Text typed with the Android keyboard is no longer lost when you press Done.
- SP3 special moves pick the right actor regardless of letter case, and the HUD fade and glow shaders render.
- Missing EBG/UI shaders are completed, and placeholder Lambert shaders are no longer exported.

**Changed**

- Existing Android installs convert the game data once more on first start.

## 1.0

**New**

- Chromia and Dead End, the two bots of the Netflix 3.0.1 release, can be unlocked from the Bot Crystal. Each Bot
  Crystal has a 20% chance to unlock one while either is still locked.
- Alliance missions (AvE): playable offline with your single-player alliance, unlocked at profile level 2.
- Online alliances: create or join an alliance over the P2P network and see its members.
- Chat with players in global, alliance, leadership and alliance mission battlegroup rooms over the P2P network.
- Alliance mission progress and score are shared with alliance members. Offline play works as before.

**Changed**

- The first-run screen also asks for the Netflix 3.0.1 release as its split package (`.xapk`, `.apks` or `.apkm`),
  which holds the models, moves and portraits of Chromia and Dead End. Existing installs ask for all three files once
  more.

## 0.18

**New**

- Story: the story is one act with four chapters (Bludgeon's Ambush, Resource Scanners, Bludgeon's Reckoning and Starscream's Device, Motormaster's Reckoning), with chapter names and the act image shown.
- Story boards are dressed with theme landmarks, energon harvesters and landmasses.

**Fixed**

- Transform sound and faction icon follow the character's generation (movie, B&W, Generations).

## 0.17.1

**Fixed**

- Fight HUD: empty special-meter segments show again, and the ready glow no longer draws as a solid green hexagon.
- Fight HUD: each health bar shows the remaining health as a percentage, and bot names are in capitals.
- Story: moving on the board no longer costs energy.

## 0.17

**New**

- Crystals: the CRYSTALS menu lists the Ore-13, Bot and Spark crystals. Claim a free one, open it in the crystal room
  and get its prize (Ore-13, a bot, or Spark). Free crystals come back on their 4-hour and 24-hour timers.
- Base crystals: in the BASE view, tap a floating crystal to claim it, then tap OPEN to go to the crystal room.

**Fixed**

- The CRYSTALS screen stayed an empty dimmed overlay, and was empty again on later visits in the same session.
- Claiming or opening a crystal hung on the loading screen: the content package now includes the crystal room and the
  crystal models. Existing installs rebuild their content package once on first launch.

## 0.16.1

- Story: the Motormaster chapter adds a Jetfire encounter between the Ratchet/Waspinator fork and Motormaster.
- Windows: robots, arenas and story boards draw with the game's own shaders, as on Android. The installer converts the
  9.2.0 APK's OpenGL ES 3 shader programs to desktop OpenGL on your PC, and the Windows build now renders with OpenGL
  Core (Direct3D 11 with the stand-in shaders remains the fallback). Existing installs convert again on first launch.
- Windows x64 build refreshed from the latest code.

## 0.16

**Fixed**

- Slow or frozen loading, textures that vanish after tapping something, and Karma Six screens going black. The game
  sized its memory budget from a phone figure the launcher never reported, so the budget was 0 MB: every load threw
  out the assets it could and every phone ran the low-memory path that rebuilds the boards on each screen change.
  Windows gets a budget from system memory.
- The black lower half behind menus: the blurred backdrop was captured with a camera that skipped the lit passes.
- Karma Six enemy cards show the enemy's portrait and rating instead of a black card with 0.
- The Special Missions card shows its art instead of a white or invisible card.

## 0.15

- Story boards accept exactly the moves the game offers: re-entering your own tile or following a tile's links.
- Raid fight health is kept between 1% and 100%.

## 0.14.3

- Installer refreshes `character_fx` from the donor APK.

## 0.14.2

- Windows: unsupported donor PBR shaders now use the textured fallback, restoring the magenta base terrain. Verified with GE-Proton against the original 0.14.1 release.
- Windows: recover saved emissive textures, colors, intensity, atlas coordinates, and pulses from unsupported materials; enable bloom from emission masks so lights glow without washing out the terrain.
- Windows build includes the current shared ARM64 launcher, game repairs, and server payload.

## 0.14.1

- Windows x64 build refreshed from the latest code, including raid progression, foreign-base matches, reports, and the local base editor.

## 0.13

**Fixed**

- 3-bar specials: the opponent no longer drifts out of the shot during the cinematic. It now plays the attacker's hit
  reaction instead of its own clip.
- Text no longer shows raw ids such as `MS_ID_UI_FIGHT_KO` in languages other than English and Spanish. The installer
  copies the full string tables from the 9.2.0 APK, and anything a language still lacks falls back to English. This
  forces one reinstall (choose the two APKs again).
- Menu sound effects play again. The audio player started before the sound system and silently dropped every UI sound.
- The Arena can be entered again after a finished series. An event refresh emptied the client's event list, so `ENTER`
  and `PLAY ANOTHER` did nothing until the game restarted.
- A phone set to a supported language now starts in that language on first launch instead of always in English.

**Added**

- The story's dialogue, mission names and mission descriptions are translated into every language.

## 0.12.1

**Changed**

- The game runs at 60 FPS by default (it was capped at 30). Cinematics still play at 30, as authored.

## 0.12

**Changed**

- The Arena is an online mode: while its screen is open the game looks for another player in an Arena, over a P2P
  network of the games themselves, and the next match both start is played against each other. The ONLINE PVP button
  and panel (relay address, room code, Host on this phone) are gone; a status line on the Arena screen says whether an
  opponent was found. A small bootstrap node (`Server/p2p_bootstrap`, on fly.io, capped at $50 a month) only introduces
  a joining game to a few others; matchmaking and fight traffic go between the games, directly or through other
  players' games when two NATs do not let each other through. The bootstrap node's address comes from the
  environment variable `TFTF_P2P_BOOTSTRAP` when the build is assembled. A game remembers the games it played
  with and its port, and tries those first when it rejoins, so the network keeps working while the bootstrap node is
  flooded or down; the bootstrap node is only asked when none of them answers. The bootstrap node only lists a game
  after a return-address cookie check, so forged joins cannot fill it with fake games or use it to amplify traffic. One IP
  address gets at most 64 games in the list the node introduces newcomers to, without refusing any join or evicting
  anyone (players behind one carrier NAT keep playing), and games only pass on private local addresses. See [`ONLINE_PVP.md`](ONLINE_PVP.md).
- The player name is no longer the phone's name (such as "A52 de ..."), which Arena opponents saw. Each player gets a
  random nickname (such as SteelRanger42), and existing players who still have the phone's name get one at their next
  login. The game's own name popup, opened from the button on your profile, changes it at any time (3 to 16 letters,
  digits, - or _).

## 0.11.2

**Fixed**

- G1 Starscream and G1 Optimus Prime looked glitched next to every other bot. Their models came from the 3.1.0 APK,
  whose shaders this player can only draw with the flat stand-in. The installer now takes them from the 9.2.0 APK
  instead (same models, the donor PBR shaders the other bots use). The install version is bumped, so the launcher
  reinstalls once.

## 0.11.1

**Fixed**

- Arena (also online PvP): every fight of a series was the first matchup again. The local server now remembers which
  matchups are fought, so the series goes through all of them in the assigned order and then shows its result. Fixed in
  the server scripts, so the APK must be rebuilt.

## 0.11

**Added**

- Quest VR build: first-person fights with motion controls and hand tracking. The view sits in your fighter's head,
  facing the opponent; the fighter's body stays in view and its arms follow your controllers or tracked hands (two-bone
  IK). Punch for a light attack, punch with both hands or step in to dash, raise both hands and bring them down for a
  heavy, hold a guard in front of your face to block, lean back to dodge, lean sideways to sidestep, hold both fists
  together (or B) for a special. Controllers buzz on hits. X now cycles first-person, arena and flat. Hand tracking
  reads OVRPlugin directly; the manifest declares it as optional. Not yet tested on a headset.

**Fixed**

- Quest VR first-person: the fighter's own collar and shoulders no longer block the view. The eye sat at the head bone,
  inside the neck; it is now at the front of the face, and geometry within 15 cm of the eye is clipped (hands, chest
  and feet stay visible). With controllers, the fighter's wrists now turn with them and its fists, not its wrists, sit
  where you hold the controllers. All tunable in `tftf/vrcombat.txt` (`eyefwd`, `eyeup`, `near`, `wrist`,
  `wristpitch`).
- Quest VR: Y no longer turns motion controls off. Pressed in the menus it switched gestures and the first-person arms
  off, unseen, for every fight after.

## 0.10

**Added**

- Quest VR build: the home base is shown in full VR (base mode), like fights: the base camera's view in stereo from a
  seat on its line of sight, horizon level, at a tenth of its size so it reads as a model town with depth, the HUD on the
  transparent screen in front. Pointing the laser at the base (off the screen) taps and drags that spot. X switches
  both base and arena mode back to the theater screen. Not yet tested on a headset.
- Quest VR build: the online PVP button and panel are on the Arena screen too, and say "headset" instead of "phone"
  ("HOST ON THIS HEADSET").

## 0.9

**Added**

- Player levels: every finished fight earns experience (120 for a win, 40 for a loss, story and Arena), and the level
  shown in the top bar follows it (level 2 at 100 XP, 3 at 300, 4 at 600, up to 60). Saved by the in-app server.
- The Arena (online PVP) is unlocked from level 0.

**Changed**

- Bots, the board and fights keep the 9.2.0 donor PBR shaders (metallic reflections, roughness, normal maps) instead of
  the flat stand-in. Scenes keep their own exposure and tone map, and the launcher's bloom is off by default
  (`tftf/tune.txt` with `bloom 1.1` turns it back on), so the story squad screen and fights are no longer washed out.
- The online PVP button and panel on the Arena screen use the game's own buttons and fonts; the button moved to the
  bottom right, so it no longer covers the arena's ENTER and VIEW DETAILS buttons.

**Fixed**

- BOTS roster portraits show again (a loading-screen `UIStretch` patch from the same change was dropped).
- The hip contact shadow (a dark card between the legs) is hidden without errors every frame.

- Tutorial and mode locks: `ShieldTutorial` is marked completed in the login responses, and `fightLanding_story`,
  `story` and `raids` unlock at player level 0 alongside daily and special missions.
- The server tag in the top-left corner is hidden by the client, so a stale or older server copy on the phone can no
  longer bring back the red "prod" label.

## 0.8

**Added**

- Online Arena fights against another player: an "Online PVP" button on the Arena screen chooses a relay server
  (`Server/pvp_relay.py`) and room code and finds an opponent; fights run in input lockstep with the host deciding
  health and knock-outs. Not yet tested between two phones. See [`ONLINE_PVP.md`](ONLINE_PVP.md).
- "Host on this phone" in the online panel runs the relay inside the app, so other phones can connect to this one
  without a computer.

**Changed**

- Version bump; includes the latest server and SP3 cutscene fixes.

## 0.7.3

**Changed**

- Quest enemies spawn at level 36 (final bosses at 61) instead of 1, stats grow 2.5% per level, and enemy AI profiles are
  harder.

**Fixed**

- The red "prod" server tag no longer shows in the top-left corner of the screen.
- Android shell (`libandroid-signal.so`): fix SP3 character model transformation in cutscenes (e.g. Megatron tank mode,
  weapon parts, and redeco models). Native Matinee tracks expect PascalCase entity paths (e.g.
  `Megatron_GS_Leader2015|Actor0_locator`), but spawned bot root GameObjects use lowercase names
  (`megatron_gs_leader2015`), causing Unity's case-sensitive `Transform.Find` to fail during
  `MatineeActorTrack.FixupEntity`. `libandroid-signal.so` now dynamically intercepts `FixupEntity`, captures the actor
  GameObject from the bound locator hierarchy, and synchronizes the actor name (`MATINEE_ALIAS`).

## 0.7.2

**Fixed**

- Quest VR: magenta upside-down silhouettes over fights in arenas with floor reflections (Karnak). The VR build pointed the
  game's planar reflection camera, which draws into its own buffers, at the VR screen; disabled cameras and the game's light
  cameras are now left alone.

## 0.7.0

**Added**

- Meta Quest VR build (`TFTF_VR=1`, [`QUEST_VR.md`](QUEST_VR.md)): the game on a large screen in a VR room with a
  controller laser as the finger, and fights drawn in stereo with the HUD in front. Built, not yet tested on a headset.

**Fixed**

- Fight arena rendering: baked arena lightmap and fight colour grade, bloom no longer blows the sky out to white,
  magenta FX materials fixed.
- Text shaders: authored text shaders are preferred over the stub, `ShaderFallback` no longer catches "Texture"
  shaders, and the Alpha8 glyph trick is kept out of the image shaders.

## 0.6.1

**Fixed**

- Special Mode opens from level 0 (the `fightLanding_special` and `fightLanding_daily` level locks are tuned to 0), and the
  Karma Six special mission is unlocked from the start.
- Starscream's Device and Motormaster's Reckoning are unlocked in the story.
- The base board no longer hangs on loading when a building model is missing, and the commander portrait shows in the top bar.
- NGUI dynamic-font and soft-clipped text render correctly.

## 0.6.0

First Windows release: the same assetless launcher as a Windows 10/11 x64 program (Mono, Unity 2020.3.31f1), built natively
with `mono310/winbuild.ps1`. Unzip `TFTF-Revival`, run `TFTF.exe`, pick your own 3.1.0 and 9.2.0 APKs; the game server
(`legible.exe`) runs next to it. The Android builds are unchanged apart from the shared fixes below.

**Added (Windows)**

- The installer restamps every bundle it copies from the APKs for the PC player and transcodes their ETC1 textures to
  DXT1 in place (same block size); the PC player refuses Android bundles and cannot sample ETC1.
- Android-only code (JNI glue, Play Games, signal and APK-protection libraries) is stubbed after the build
  (`launcher/tools/jnistub.cs`); permission requests answer "granted".
- Mouse input on the story map, base and in fights: the left button is one finger (click to tap or attack, drag to pan
  or swipe, hold to block).

**Fixed**

- Bundle paths inside the content package and its cache file name use the separators the game expects on Windows.
- The Windows server is built from legible-lang's development branch: older interpreters evaluate both sides of
  `and`/`or` and crashed on every login.

**Known gaps (Windows)**

- No mouse-wheel zoom on the map (pinch only); two-finger fight inputs need a touch screen.
- Three ETC2 textures are not transcoded.
- The game server listens on all network interfaces (this interpreter build has no `LEGIBLE_BIND`); the game itself
  only connects to 127.0.0.1.

## 0.5.2

The 0.5.0 code again, with two fixes. An unreleased 0.5.1 had changed the bundled server profile and the content package, which altered the story data, the starting squad and the base data; those changes are not part of this release.

**Fixed**

- The release code builds against the current ripped game sources (a callback signature in the asset-bundle loading patch).
- Robust fallback loading of `trees.bin` directly from the APK zip or app storage when the streaming-assets request fails on Android, so "Install and play" does not stay disabled.
- Guard the boot-screen capture against runtime capture exceptions, which could hang the transition while the home screen loads.
- Keep launcher warning messages when selecting files and add the specific I/O error to APK validation failures.

## 0.5.0

**Fixed**

- The Karnak arena's sky was magenta: its donor sky shader does not compile on the phone's GPU. The sky dome now uses its own texture
  on an unlit background shader (`TFTF/SkyLite`); when the broken material exposes no texture it is found by name.
- Fight lighting is closer to the original: distance haze and ambient/reflection colour taken from each arena's sky texture, a warm
  sun, stronger shadows (higher shadow resolution), slight saturation and contrast; the base and menus keep the calmer look.
- Robust fallback loading of `trees.bin` directly from APK zip or app storage when streamingAssets `UnityWebRequest` fails on Android, preventing the "Install and play" button from remaining permanently disabled.
- Guard `UIScreenBackground` screen capture against runtime capture exceptions, preventing transition hangs during home-screen loading.
- Retain launcher warning messages when selecting files and append specific I/O exception messages to APK validation failures for clear diagnostics.

**Added**

- Live lighting tuning on the phone through `tftf/tune.txt` ("name value" lines: exposure, sun, ambient, rim, sat, contrast, fog;
  prefix `f` for fights, e.g. `fexposure 0.5`).
- Story-map landmass scenery is placed at the outer edge of the padded board so it does not cover story nodes.
- Quest fights report wins and losses to the client; a final-boss win completes the quest and opens its result flow.
- `tftf/fullmana.txt` enables a development switch that keeps the player's special meter full.

## 0.4.3

**Added**

- ARM64 (`arm64-v8a`) launcher release built with Unity IL2CPP and matching ARM64 native libraries. Verified to start on a
  Samsung Galaxy A52.

**Fixed**

- ARM64 startup left the game on a black screen because `System.Diagnostics.Process.Start` could not start the Legible
  server in the IL2CPP player. Android now starts it with `ProcessBuilder`.

## 0.4.2 (development snapshot)

**Added**

- Initial ARM64 launcher build path using IL2CPP, with matching ARM64 Legible and native stand-in libraries.

**Fixed**

- The black cards with a white glow that floated on the robots (hips, feet, "swords") were the contact-shadow quads: their opaque
  white-on-black mask texture was drawn as a card. They are switched off; the sun light casts real shadows instead.

## 0.4.1

**Fixed**

- Fights in arenas whose donor shaders did not load (Karnak and others) drew magenta, including the enemy robot: materials with an
  empty or unsupported shader now get the stand-in shaders (lights, sky and flares are left to the game).
- The base, story map and menus use a brighter exposure than live fights (the battle state is detected through `BattleArbiter`).

## 0.4.0

**Fixed**

- The game slowed to a crawl when something in the base was selected: the 0.3.0 text-shader fix read `mainTexture` on every
  material every 0.2 s, and each material without a `_MainTex` logged an error (about 950 per second). Now guarded.
- Base buildings and terrain were too dark under the new stand-in shader; the stand-in shader now lights with the scene's own
  sun direction, a wrapped key light, a soft tone curve and a darker underside (more contrast in the base and in fights).
- Selecting a base node left the screen stuck: the edit popup threw in `DefenderSlot.Refresh` (defenders are not authored) and never
  finished opening; the refresh is guarded (patch P48) and the popup opens with its controls.
- Profile picture, BOTS portraits, dialogue and item art stayed unloaded (gears): the content package did not contain the loose
  image files of the donor's portrait/dialogue/item packs; they are now stored in the package (about 64 MB) and listed as raw
  entries in its manifest.
- After the first-run install the app did not come back (it ended on the home screen): the restart now relaunches through an alarm.
- Transparent donor materials (glow cards) are drawn additively by a separate stand-in shader (TFTF/AddFx) instead of opaque.
- Robot and scene shading rebuilt: linear-space PBR-style lighting (sun specular, sky reflection, rim and back light, ACES tone mapping),
  a real shadow-casting sun light, camera-relative key light, full texture quality (the game ran at Unity's Fastest level), and the
  terrain shader's world-projected textures with its colour-layer blend - the story-map ground is textured sand instead of flat grey.
- The file picker keeps the choice on the Java side until the launcher fetches it, takes a persistent permission, and copies files
  from providers whose descriptors cannot be read in place.
- Separate exposure for fights (0.45 / sun 1.5, while a battle is running) and for the base, story map and menus (1.35 / sun 3.0);
  `tftf/tune.txt` ("exposure sun fightExposure fightSun") overrides them on the phone without a rebuild.
- Dev: `tftf/hide.txt` switches renderers off by name part; `tftf/dbg.txt` (1-6) selects shader debug views, `probe_scene.txt` dumps lights, cameras and shaders of the current screen.

## 0.3.0

**Fixed**

- Loading screen showed coloured vertical streaks instead of the planet artwork: `UIStretch` ran before the widget existed
  and scaled the background 770 times too tall (patch P47).
- The loading screen's Autobot/Decepticon logo drew black: its font material sat on a colour shader, which draws an
  alpha-only font texture black; it now gets the text shader.
- In-game splash no longer has the purple tile background (transparent logo).
- Optimus Primal and the other bots started with about 14000 health at 5 stars; the health table is scaled down by about
  half (a 5-star brawler is about 7500), the final boss to 10500.

**Changed**

- The app's package name is now `unicronslair.bigrobot` (it installs next to, and no longer replaces, the original game).
- Robots use a richer stand-in shader (normal, metallic, roughness, ambient occlusion and emissive maps).
- The fast build loop also refreshes the bundled splash/icon images.

## 0.2.0

**Added**

- In-game splash after the Kabam screen: the logo, large, with the words "Unicron's Lair" (a tap skips it after a
  moment).
- The in-app game server listens on 127.0.0.1 only (`LEGIBLE_BIND`), so other devices on the network cannot reach it.
- Launcher version 0.2.0 shown on the first-run screen.

**Changed**

- Everything of 0.1.0 below is part of this build; 0.1.0 was an internal milestone and was never released.

## 0.1.0 (internal, never released)

First version of the assetless launcher: the recompiled 3.1.0 game with no game assets, which prepares them from the
player's own 3.1.0 and 9.2.0 APKs on the phone. Not released: see [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md).

**Added**

- First-run screen with a file picker for the two APKs, immediate checks of what was picked, a free-space check,
  install progress and an install log.
- On-phone converter for the 3.1.0 player data and builder for the 9.2.0 content package; the finished package is
  placed in the game's cache so the first play needs no unpacking.
- Offline game server inside the app (Legible interpreter and the authored server scripts).
- Authored manifest, Java stand-ins and native stand-ins; nothing of the original app is copied into the APK.
  SharpZipLib and BouncyCastle come from NuGet.
- Branding: the app is named "Transformers Forged to Fight Revival", the first-run screen says "revival launcher"
  and shows the logo (a simplified, smiling orange Unicron head with sunglasses, drawn as SVG), which is also the app
  icon.
- The app restarts once after a successful install so the first start is identical to every later start.
- Fighters from the 9.2.0 packs land hits (their move files come from the 9.2.0 APK).

**Fixed compared with the first launcher builds**

- Title screen: logo no longer drawn opaque, button labels present, side bars black.
- Base screen: `/base/active` answers in 0.13 s instead of 65 s on a phone.
- Health bars show remaining health and recent damage.
- First start after installing no longer fails on a missing base file.

**Known limits**

- 32-bit (`armeabi-v7a`) only; tested on one device.
- Purchases, push notifications, analytics and Play Games sign-in are stubs.
- Black terrain hexes on the quest board, missing small portraits and one arena background, as in the
  non-launcher build.
