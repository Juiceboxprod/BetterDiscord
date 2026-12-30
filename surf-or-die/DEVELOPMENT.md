# Development log

## Current phase: 1, movement prototype plus solo loop (awaiting Studio playtest)

A playability pass was added before the playtest, at the owner's request. Phase 2 is next.

## Completed

- Rojo project with client / server / shared separation.
- Fixed-step (120 Hz) movement: ground accel and friction, air strafing, bunny hop with auto-hop,
  jump buffer, coyote time, surfing, sliding, step-up, wall ride and wall jump, launch pads, speed cap.
- Own collision: swept box against convex block and wedge brushes.
- First-person camera with dynamic FOV, landing dip and surf lean.
- Hand and knife viewmodel: 8 knives, 4 animation sets, equip, inspect, flip, slash, stab,
  sway, bob, airborne and surf poses, landing reaction, trails and particles.
  Attacks pop balloons; there is no player combat yet.
- Speedometer, speed lines, quips, settings menu, touch and controller input.
- Debug readout, 3D debug visuals, live tuning panel.
- Movement test map with six stations and checkpoints.
- Server spawn authority, movement speed validation, snapshot replication with interpolation.
- Solo loop: style combos with banking and loss, 17 rings, 11 balloons, two timed courses.
- Server-rolled Dopamine Boxes (free, cosmetic, odds shown) with card reveal and skip.
- Title card, confetti, flashes (can be turned off), FOV kicks, pitch-climbing ring sounds.
- 45 headless tests.

## Not verified (needs Roblox Studio)

Nothing has been run inside Roblox. Type checking and the headless tests cannot confirm:

- How the movement feels, and whether mouse and camera are free of jitter.
- Viewmodel position, scale, knife readability and animation appeal.
- UI layout on desktop, phone and console.
- Built-in `rbxasset://sounds/...` files load and sound right.
- Two or more clients seeing each other.
- Frame time on a low-end phone.

## Playtest checklist

1. Spawn on the black plaza with a knife in view. No errors in Output.
2. Walk, jump, hold Space: hops chain without losing speed.
3. Station 2: walk off the edge, hold into the ramp, ride both ramps to the green pad, land back home.
4. Station 3: each angle is rideable without sticking or jitter.
5. Station 4: move into a wall at speed; you slide down slowly; Space kicks off.
6. Station 5: hold Shift downhill; speed climbs well past 24.
7. Station 6: hit the yellow wall flat out; you stop, never pass through.
8. F, G, both mouse buttons, Q/E on several knives.
9. Press B: state reads SURF on ramps, GROUND on floors, ticks are steady.
10. Test > Start with 2 players: the other avatar moves smoothly.
11. Device emulator (phone): stick, look drag and buttons work and fit on screen.
12. Spawn, press DROP IN, hold W: a box opens within two seconds and does not stop you.
13. Ride station 2: rings chime upward, the race timer runs, a time shows at the pink gate.
14. Slice a balloon; spin 360 in a launch; fall with a combo running and see it lost.

Report anything that feels wrong with the station number and what you were pressing.

## Known limitations and bugs

- The server limits speed and distance but does not check for passing through walls (noclip).
  Required before competitive play (Phase 4).
- Only Block parts and WedgeParts collide correctly. Meshes, terrain, cylinders and unions do not;
  a tagged Ball or Cylinder is treated as a box.
- Brushes are read when parts are tagged; moving a solid afterwards is not picked up.
  Phase 2 collapsing sections will need an update path.
- Players do not collide with each other.
- Sliding does not lower the hitbox, only the camera.
- Settings, records, score and knife collection are not saved (Phase 4).
- Score and race times are computed on the client, so they must be server-checked before any
  leaderboard or reward uses them.
- Box reach is checked against the server's slightly delayed position (70 stud tolerance).
- Rings and boxes are placed on simulated paths; real riders may need them moved.
- Other players show as default avatars without stepped animation (Phase 3).

## Architectural decisions

- **Own collision instead of Roblox shapecasts.** Gives Source-style clipping with exact control
  over contact normals, avoids shapecasts ignoring initial overlaps, and makes physics testable
  headlessly. Cost: only blocks and wedges. Tag a part `SurfSolid` to make it collide.
- **Client simulates, server validates.** Input response is immediate. The server owns spawns and
  teleports, and an epoch number discards samples sent before a teleport.
- **Characters are anchored.** Roblox character physics is not used; others are interpolated 100 ms back.
- **FOV uses `MaxAxisFieldOfView`**, so 90 means horizontal 90 on a landscape screen, as in Source games.
- **`airAccel` is 15, not the 100+ of surf servers.** Strafe gain is identical above about 12;
  lower values stop a counter-strafe from killing momentum almost instantly.
- **Maps are data** (`src/shared/Map`), used by both the builder and the tests.

## Remaining phases

2. Windows 99 map, three weapons, Dopamine Boxes, combat, health, match flow, shrinking arena, victory.
3. Comic visuals, stepped animation, HUD polish, reveal animations, audio.
4. Persistence, inventory, coins, XP, challenges, spectating, more weapons, noclip validation.
5. Shop, passes, MarketplaceService receipts, battle pass. Check current Roblox policies first.
6. Performance, mobile, onboarding, analytics, balance, release checklist.
