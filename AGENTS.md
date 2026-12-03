# Repository Guidelines

## Step 31 attached foam (accepted 2026-12-03)

The user confirmed step 31 and its follow-up revisions passed on 2026-12-03. Accepted scope includes attached foam, sparse readable shading, local dirty/clean feedback, immersive sponge aim and re-entry, and the final cleaning balance below. Steps 1–31 and additions are accepted; next is step 32 targeted foam rinsing. Six representative original captures are archived in Docs/scenes/kitchen-game with matching SHA256 hashes; details and acceptance source are in Docs/memory-bank/progress.md.

The user's later cleaning-balance revision supersedes historical speed relationships: food residue removes at 0.75 dirt units/s with detergent plus the original wet sponge, 0.5 with the undosed wet sponge, and 0.3 with the held sprayer. Dosed wet-sponge oil remains 0.5. DishWashing exports soapy_sponge_residue_per_second and selects it only for FOOD_RESIDUE plus the same authoritative dish's detergent_applied; dosing never boosts water or a different dish. Wetness, fresh motion, real first-surface contact, pause and state validation still apply. Foam remains independent at 1.0/s with capacity 1. At equal dirt amounts, dosed residue needs one-third less contact time than oil. Verify_spray_cleaning and verify_sponge_cleaning check current plain rates; verify_oil_cleaning additionally measures dosed residue/oil at 30/120 Hz, both modes/hands, dry refusal, neighboring-instance isolation and unchanged dosed spraying. Keep old accepted-step speed records as history; current rules and results are in progress.md.

The readability revision adds sparse asymmetric foam clusters with persistent transparent gaps, two bubble scales, derivative-based normal relief and edge highlights in the same Compatibility shader. Keep visual coverage separate from the fixed foam capacity: even maximum state must leave inspection gaps. No shader TIME, extra physical bubbles, changed cleaning speed, capacity or new input mapping. The manual HUD scene adds non-interactive ContactStatus outside Crosshair so it also works in immersion. During tool use it reads only DishCarry's same-frame first contact and authoritative region state, including a valid stationary immersive hit, and reports remaining residue/oil, clean region or unknown. It never grants cleaning credit or labels the entire dish qualified. Projected held-item bounds keep the label beside tools/dishes; release, lost contact, interface and mode changes clear it.

Tools/verify_foam_readability.gd covers real washing, maximum-foam observation gaps and native dirt contrast across 14 regions, dirty/clean/unknown feedback in both modes, viewport bounds, release, pause and foreground occlusion. Run desktop graphics fixtures sequentially: simultaneous Godot windows can compete for global mouse capture and invalidate preparation. Current metadata is 34 verification scripts, 71 unique GDScript UIDs, 4 shader UIDs and 18 input mappings. The new headless/graphics readability check, original foam graphics and seven relevant headless checks passed during that revision; final records are in progress.md. User acceptance was confirmed on 2026-12-03; foam rinsing remains step 32.

The immersive sponge usability revision adds a non-interactive ToolAim marker: idle/off-surface follows the cursor, used contact shows the actual chosen first-surface point. Only after the central ray reaches the held dish may an active sponge sample 12 nearby first-solid rays within 8 mm; retain matching dish, nearby position, similar surface normal and exact original stain footprint. A central foreground hit blocks all assistance. Do not assist the sprayer, cast through hidden backs/rims, use overlays as collision, or clean several regions per tick. ContactStatus consumes the same final contact. Tools/verify_tool_contact.gd independently certifies an assisted point's native surface/normal and the 8 mm bound.

Immersive sponge use may start with left held off-surface and resume after leaving/re-entering with fresh cursor motion; off-surface contact/progress remains zero. GameInput retains only this sponge intention across target changes, while tool/mode changes, rotation, wheel, F, UI and focus interruptions still require a new press. Sprayer behavior is unchanged. The fresh-motion interval cap is now 0.12 s, replacing the historical step-27 0.05 s cap so 10 Hz small movements retain the configured cleaning rate. Idle time never grants continuous progress or more than 0.12 s on a later packet. Tools/verify_sponge_aim.gd covers plate/mug, both hands, 30/120 Hz, 10 Hz motion, visible marker, idle/refusal, 8 mm assistance, distance, central foreground, re-entry and pause/F; results are recorded in progress.md.

Steps 1–31 are accepted. Step 31 uses the same authoritative regional foam_amount with fixed StainRegionState.FOAM_CAPACITY=1. DishState.get_foam_fraction weights bounded regional fractions by foam_weight, returns zero for zero total weight, and remains independent of dirt amounts, pump count, cleanliness and the actual 95% rack gate. HUD appends whole-dish foam residue; unknown state is unknown.

At physics priority 3, DishWashing grants foam only for the same original wet sponge, matching dish/region state, positive same-frame sponge_scrub_delta and that dish's detergent_applied. Default sponge_foam_per_second=1.0. Already clean regions can lather; keep foam independent from dirt removal and clamp it to the fixed cap. Pumping never creates foam or raises capacity. Spray does not remove foam until step 32. Do not reset foam on mode/tool changes, rotation, F, pause, G or repick.

DishStains creates foam_patches alongside the original patches, sharing only each region's read-only clipped ArrayMesh and using independent ShaderMaterials. dish_foam.gdshader adds 0.1 mm along source normals (0.18 mm total offset), static irregular bubble shading without TIME, collision or shadow; zero/unknown foam is hidden. Keep all overlays outside HandItem Model geometry. Original ready-time meshes join the existing sharp foreground and restore layers on exit. New gameplay resets foam to zero and F6 stays unchanged. Tools/verify_attached_foam.gd obtains production foam through real pumping/wetting/wiping, covers weighted fixtures, native region pixels, both modes/hands/rates, conditions, fixed caps/repeat dosing, clean-region lather and lifecycle. Current results and user acceptance are recorded separately in Docs/memory-bank/progress.md.

Headless and Compatibility graphics pass ATTACHED_FOAM_OK. Thirteen related headless regressions, the updated oil-fading graphics check, final import and startup pass. The oil graphics fixture temporarily hides only the foam visual while sampling original dirt pixels, restores it and never edits state. Eighteen original captures remain in ignored Temp; six representative final readability/aim images are archived in Docs/scenes/kitchen-game. Initial step 31 metadata: 32 verification scripts, 69 unique GDScript UIDs, 4 shader UIDs and 18 input mappings. Step 32 will add foam rinsing; do not treat its absence as a step 31 failure.

An already-open editor can retain the old global StainRegionState definition and reject newly added FOAM_CAPACITY references even when fresh-process tests pass. DishWashing and verify_attached_foam.gd explicitly preload stain_region_state.gd as RegionState and read RegionState.FOAM_CAPACITY. Keep this single capacity authority; do not duplicate a fallback literal or ask users to delete their cache. After the reported parse error, the current editor's actual F5 startup succeeded and the stopped run showed zero red errors.

## Wet-sponge oil removal (step 30, accepted)

Step 30 was accepted by the user on 2026-12-03; steps 1–30 and additions are accepted. Step 30 extends the existing anonymous DishWashing at physics priority 3: the original wet sponge, active first-surface contact, positive same-frame sponge_scrub_delta and matching authoritative DishState are required; oil additionally requires that dish's actual detergent_applied. sponge_oil_per_second defaults to 0.5. Reduce only the matching region's remaining_amount, clamp at zero, and retain whole-dish detergent eligibility across every surface without exhaustion. Spray never removes oil, including on a dosed dish. Do not modify initial amounts, shared configuration, foam, other regions/dishes, occupancy or tool state. Foam remains step 31.

Run Tools/verify_oil_cleaning.gd headless or with -- --capture. It obtains eligibility through actual original pump input and wetness through real water, then checks all plate front/back and mug interior regions, native oil fading, ordinary visible cup-wall contact, both hands/modes, 30/120 Hz with a 60 Hz mouse, missing prerequisites/state/region, per-instance isolation, spray refusal, range/foreground and pause/F/G/repick/reset/F6. The registered cup bottom remains hidden by its real rim from ordinary walkway views; immersion covers it. Do not bypass this occlusion. Ordinary middle drag has no rotation recipient when only a sponge is held. Headless and Compatibility graphics pass OIL_CLEANING_OK; 12 related headless regressions, final import and startup pass. Thirty captures remain in ignored Temp; six representative images are archived in Docs/scenes/kitchen-game with matching SHA256 hashes. Current metadata is 31 verification scripts, 68 unique GDScript UIDs, 3 shader UIDs and 18 input mappings. Results and user acceptance are recorded separately in Docs/memory-bank/progress.md; older sections below preserve historical acceptance scope. Step 31 attached foam has since been accepted; next is step 32 foam rinsing.

## Project Structure & Scope

This project uses Godot 4.7.2, GDScript, Compatibility rendering, Blender 5.3.0 and the built-in Jolt backend. It has a kitchen viewer and separate gameplay entry with WASD, collision, mouse look/zoom, real-surface targeting, 11 registered origin/rack poses and two stable hand slots. Steps 1–31 and additions are accepted as of 2026-12-03. Ordinary 1/2 selects a dish; middle drag rotates that dish in both ordinary and immersive modes, and G releases it into gravity outside immersion. Only the rack retains fixed placement. Ordinary Q return and all placement previews are removed. Keep physical tools, verified F round trips, immersive Q/E, type-specific close wheel ranges, free immersive tool movement, F background blur with sharp held items/UI, actual Esc/focus pause freezing, and first-surface tool contact in both modes. Held-water and wet-sponge food-residue removal are implemented; wet-sponge oil removal is accepted in step 30; foam cleaning remains planned; MVP covers plates and mugs, with extra types/classification post-MVP.

- `project.godot`: project entry point; main scene is `Scenes/kitchen-game.tscn`.
- `Scenes/kitchen-game.tscn`: hand-authored gameplay entry inheriting the kitchen layout, with the viewer script removed and viewer overlay hidden. Generators must not overwrite this file.
- `Scenes/game-hud.tscn`: hand-authored crosshair, target-name label and basic Esc interface, instanced only by the gameplay entry; generators must not overwrite it.
- `Scenes/player.tscn`: hand-authored CharacterBody3D with a capsule and player camera. `Scenes/kitchen-walk-collision.tscn` contains player-only floor, cabinet, wall and boundary blockers; generators must not overwrite either scene.
- `Scenes/Dishes/plate.tscn` and `mug.tscn`: hand-authored StaticBody3D wrappers reusing formal GLBs. Assign a unique `instance_id` and an `initial_slot_id` for gameplay initialization. The registry places the three initial dishes at complete tray marker poses. All inherited display dishes are hidden only in gameplay, leaving the rack empty.
- `Scenes/kitchen-slots.tscn`: hand-authored registry entry with layout and basin paths, without temporary markers. `Resources/Kitchen/kitchen-layout.tres` lists 3 tray initialization origins and 8 rack slots. Only the rack offers fixed placement targets; the basin uses continuous real-surface positions for either dish type. Generators must not overwrite these files.
- `Scenes/kitchen-demo.tscn`: generated viewer scene; open it separately to inspect assets and use viewer controls.
- `Scripts/Dishes/dish_carry.gd` owns two stable hand slots and the original carried nodes; `hand_item.gd` stores each pickup's actual source kind/pose/optional slot, bounds and safe-pose caches. DishBody tracks REGISTERED/HELD/WORLD and an independent motion_body; free position follows its simulated transform. `Scripts/Tools/cleaning_tool.gd` stores identity/home and validates return; `world_cleaning_tools.gd` wraps the existing sponge/head after surface assembly and provides a visual hose. Do not leave old environment collision at a picked-up tool's home.
- `Scripts/Slots/placement_rules.gd` and `placement_result.gd` provide read-only registered-pose authorization through `DishCarry.check_placement`; thin real-triangle space checks also guard G release. Slot dimensions include handles. Preview source, free-surface final-pose rules and static stack sampling are removed; G commits the original body and state.
- `Scripts/`: viewer control in `kitchen_viewer.gd`; input intentions in `Input/game_input.gd`; walking, look and zoom in `Player/player_controller.gd`; HUD bindings in `UI/game_hud.gd`; instance identity in `Dishes/dish_body.gd`; surface collision and targeting in `Interaction/`; marker/config/state registration in `Slots/`; shared Resources in `Data/` and RefCounted data in `State/`. The registry uses independent SlotState objects. Step 25 binds production DishState for stain fading, HUD and rack rules and was accepted on 2026-12-01. Step 26 binds held-water food-residue removal. Step 27 binds wet-sponge food-residue removal. Step 29 binds single-pump detergent application, accepted on 2026-12-01. Step 30 binds wet-sponge oil removal, accepted on 2026-12-03. Step 31 attaches regional foam and was accepted on 2026-12-03. OrderState and foam rinsing remain unbound.
- `Scripts/Rendering/immersion_focus.gd` and `Shaders/immersion_background_blur.gdshader`: gameplay-only background blur and sharp original held-item composition. Keep render layers separate from physical layers, share the original world and lighting, and restore masks/layers on exit.
- `Scripts/UI/game_pause.gd`: gameplay-only SceneTree pause ownership. Gameplay root is PAUSABLE; GameInput, GameHUD and GamePause are ALWAYS so Esc/resume works while physics, tools and bound tweens are frozen. Scene teardown releases its pause.
- `Resources/Examples/`: verification fixtures for dishes, layout and an order; these are not the production order list or complete kitchen slot registry.
- `Resources/Dishes/*-stains.tres` and `Scripts/Dishes/dish_stains.gd`: read-only production stain layouts and original-surface visual patches. DishBody preloads the anonymous component as Stains. Keep overlays out of HandItem physical geometry; step 25 reads authoritative DishState for fading and is accepted.
- `Tools/`: Blender generators, Godot assembly scripts, and PowerShell texture tooling.
- `Assets/`: editable `.blend` sources, exported `.glb` models, and textures, grouped by purpose.
- `Docs/memory-bank/`: design and technology documents. `Docs/assets/` and `Docs/scenes/` contain delivery notes and previews; `Docs/references/` contains visual references.

## Build, Test, and Development Commands

Run PowerShell from the repository root. Adjust these local executable paths as needed:

```powershell
$godotExe = 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe'
$blenderExe = 'D:\Blender\blender.exe'
& $blenderExe --background --factory-startup --python-exit-code 1 --python Tools/build_kitchen_scene.py
& $godotExe --headless --editor --path . --quit
& $godotExe --headless --path . --script Tools/build_kitchen_demo.gd
& $godotExe --headless --path . --quit-after 60
```

These commands assemble/render the kitchen, import resources, rebuild the viewer scene, and smoke-test the default gameplay entry, respectively. Run Python generators through Blender, not standalone Python. Preserve manual edits before rebuilding: generators overwrite outputs. Open `project.godot` and press F5 for the gameplay entry; open `Scenes/kitchen-demo.tscn` and press F6 for interactive viewing. Gameplay supports WASD, direct mouse look, player collision, a crosshair and a basic Esc interface. Right mouse zooms when empty-handed, holding only a tool or holding soap; held dishes rotate with middle drag in both modes. Ordinary 1/2 selects left/right dishes. Wheel distance adjustment is immersive only.

After importing new scripts/resources, verify configuration and runtime-state isolation:

```powershell
& $godotExe --headless --path . --script Tools/verify_runtime_state.gd
```

Success prints `RUNTIME_STATE_OK` and exits with code 0. It checks independent dish/region/slot/tool data, fresh initial values, and unchanged shared configuration without modifying scenes or saves.

Verify weighted cleanliness and the actual 95% requirement separately:

```powershell
& $godotExe --headless --path . --script Tools/verify_cleanliness.gd
```

Success prints `CLEANLINESS_OK` and exits with code 0. It checks unequal initial stain amounts, zero dirt, per-region bounds, foam independence, and 94.9%/95%/95.1% boundaries. Use `DishState.meets_cleanliness_requirement()` for the cleanliness gate; the rounded display percentage must not authorize placement. Step 11 shared rules use this gate for rack slots; confirmation uses the same actual gate without defaulting unknown state to clean.

Verify input bindings, context routing and GUI consumption:

```powershell
& $godotExe --headless --path . --script Tools/verify_game_input.gd
```

Success prints `GAME_INPUT_OK` and exits with code 0. Verify real mouse capture, Esc/resume and focus release interactively using F5. `GameInput` emits intentions through unhandled input; `PlayerController` reads its movement vector instead of polling global key state. In gameplay, GamePause now freezes the scene tree when the interface opens; standalone input fixtures do not instantiate this scene owner. Use the pause check for actual physics/tween freezing.

Verify walking and kitchen collision with the real gameplay scene:

```powershell
& $godotExe --headless --path . --script Tools/verify_player_movement.gd
```

Success prints `PLAYER_MOVEMENT_OK` and exits with code 0 after about 20 seconds. It checks safe spawn, camera ownership, WASD/diagonal speed, 30/120 Hz physics rates, camera-heading projection, mode restrictions, kitchen blockers and task-area paths. Player collision is on layer 2 with mask 16; walk blockers use layer 5 (value 16). Interaction rays exclude both layers and use actual surface/occlusion geometry instead of the coarse cabinet blocker.

Verify direct mouse look, hold-to-zoom and the original viewer controls:

```powershell
& $godotExe --headless --path . --script Tools/verify_mouse_look.gd
```

Success prints `MOUSE_LOOK_OK` and exits with code 0. It checks yaw/pitch, walking while looking, mode/focus recovery, FOV restoration and viewer right-drag/presets. Right mouse uses `game_rotate` only for `zoom_view` when empty, carrying only a tool or holding soap; held dishes neither rotate nor zoom with right mouse. Middle mouse retains the action name `game_rotate_close` and now rotates dishes in both modes. Right release must not end a middle drag; immersive right mouse also must not cancel tool use. Zoom caches the original FOV, defaults to 35 degrees and restores on release, UI, focus loss or hand-mode change. Keep FOV zoom separate from F and immersive wheel distance. Test real capture and zoom interactively with F5.

Verify independent dish identities, real surfaces and crosshair targeting:

```powershell
& $godotExe --headless --path . --script Tools/verify_dish_targeting.gd
```

Success prints `DISH_TARGETING_OK` and exits with code 0. It checks two plates and one mug, full poses, short-ray surface hits/normals, transformed cups, open cup/handle/rack/tray/sink geometry, range, occlusion, target-name feedback, menu/focus clearing and viewer isolation. F5: approach the left tray and aim at each dish; names disappear when looking away or beyond the current 2 m range. Pickup, placement and free-dish repick are accepted; spray and wet-sponge residue removal are accepted in steps 26 and 27.

Dish surfaces use layer 1 (value 1), environment surfaces layer 3 (value 4) and physical cleaning tools layer 4 (value 8), all with mask 0. `DishTargeting.query_surface` retains physical mask 13; world target routing additionally includes water query Areas on layer 7 (64), mask 77, and accepts the first hit. Water never enters the physical release/tool-use mask. G uses the first real surface or a short forward point for release; every foreground object continues to occlude. `MeshSurfaceCollision` scales triangle coordinates by 10 with reciprocal uniform shape scaling to preserve metre dimensions and short-ray precision. Occluders snapshot mesh poses on ready; future animated parts must synchronize their shapes. Coordinate DISH/SLOT/CLEANING_TOOL/NONE routing; actual actions must requery rather than trust cached targets.

Verify registered origins/rack poses and real support:

```powershell
& $godotExe --headless --path . --script Tools/verify_kitchen_slots.gd
```

Success prints `KITCHEN_SLOTS_OK` and exits with code 0. It checks 3 tray origins and 8 rack slots, compatible types, full poses, independent occupancy and 11 simultaneous real dish poses for surface-edge intersections and approximately 0.5 mm support gaps. It also checks removal of fixed basin markers, placed-dish soap intentions and viewer isolation. F5 has an empty rack and no basin plate/cup markers; F6 keeps the original display. Actual placement and pump execution are not implemented by this check.

`KitchenSlot.get_pose()` returns the complete marker transform; do not add another half-height. Free dish poses follow physics, without slot IDs or static support records. `accepts` and `is_empty` are partial checks; use the shared DishCarry checks. The registry owns per-scene SlotState occupancy; future OrderState integration must share or explicitly replace it. `initial_slot_id` is initialization data, not the current position or most recent pickup origin. World queries exclude all held RIDs. In CLOSE_UP/TRANSITION, DishTargeting must not overwrite DishCarry's surface target. Preserve the per-step acceptance workflow: steps 1–31 and additions are accepted; step 28 exclusive soap-bottle pickup is accepted; step 29 single-pump detergent application is accepted; step 30 wet-sponge oil removal is accepted; step 31 attached foam is accepted; step 32 foam rinsing is next.

## Dual-hand, ordinary tool and immersive verification

```powershell
& $godotExe --headless --path . --script Tools/verify_dish_carry.gd
& $godotExe --headless --path . --script Tools/verify_dual_wield.gd
& $godotExe --headless --path . --script Tools/verify_world_tool_use.gd
```

Success prints `DISH_CARRY_OK` / `DUAL_WIELD_OK` and exits 0. The first item goes left, the second right; retain the other item’s hand on return. Allow two dishes or one dish plus a cleaning tool; step 28 exclusive soap-bottle pickup/return is accepted. Pickup releases any current registered SlotState and stores the actual registered/world source per hand; `initial_slot_id` is initialization only. `held_dish` and `origin_slot_id` remain first-dish compatibility getters. Use `selected_dish`, `selected_dish_hand` and `get_selected_dish_item()` for G release.

Use world left-click/E to pick up a tool. When holding a tool, ordinary left hold uses it on the first placed dish hit by the crosshair, while walking and looking remain available. All held RIDs are excluded. The sponge supplies a continuous scrub animation; the sprayer aims its real nozzle. Ordinary release restores that tool's safe hand pose. Invalid hits stop contact but preserve the held intention for re-entry; UI, focus loss or mode/tool changes require a fresh press. `contact_dish` identifies the current surface recipient; contact alone does not authorize washing or water; FaucetWater validates held supply separately.

Ordinary E aimed at the faucet handle toggles its switch before tool return. With a tool and a free hand, E aimed at a dish picks it up; other held-tool contexts attempt return within 1.5 m and line of sight, preserving the other hand. Only F enters/exits immersion for a dish+tool pair; Q/E hold left/right rotation there, and middle-drag also rotates. Keys 1/2/3 do not select, generate or return physical tools. In immersion both tools freely follow the cursor while idle/off-surface/rotating, and only active left use attaches/aims at the current held dish; F restores carry anchors. Immersive free tool movement must stay visible at viewport edges and clear the near plane.

The ordinary tool check prints `WORLD_TOOL_USE_OK` and exits 0. It covers both tools and hand sides, plate/cup surfaces, unchanged target occupancy, continuous aiming, walking/look, first-hit occlusion, range, UI/focus interruption, E pickup during use and F coexistence. Ordinary tool poses also check near-plane clearance, space and approach paths; tray rims may require an approach above the surface. Sprayers retain a 1.5 m home-distance limit. Step 23 adds a 2 m visual hose limit and dish clearance; full environment hose physics remains planned.

Background blur was accepted in step 17; ordinary middle rotation and immersive wheel bounds were accepted in step 16. Actual scene pause/focus freezing was accepted in step 18. Hose links must scale their local Y length after orientation, not world Y; local Y scaling preserves continuity; step 23 separately limits length and probes real dishes without full environment rope simulation. Docked water was accepted in step 21. Sponge wetting was accepted in step 22. Held sprayer water was accepted in step 23. Spray and wet-sponge food-residue removal are accepted in steps 26 and 27; step 30 oil removal is accepted; foam and orders remain planned. Details and current screenshots are in `Docs/scenes/kitchen-game/kitchen-game.md`.

## Single-pump detergent application (step 29, accepted)

Step 29 was accepted by the user on 2026-12-01. The manual gameplay entry adds anonymous Scripts/Tools/soap_application.gd as SoapApplication. It runs at physics priority 1 after carry 0 and before water 2; DishCarry alone positions the original held bottle, and SoapBottle manually advances the original Pump_Press clip and synchronizes all original query meshes after animation. Keep the same nine meshes, materials, animation, nozzle marker, RID and ToolState. The separate SoapDose cylinder is a visual, without collision, foam, shadow or shader TIME; it must not enter HandItem geometry.

A fresh left press while exclusively holding the actual bottle and aiming at a matching placed dish starts one 0.7 s stroke. Requery the 2 m first camera hit, validate the safe bottle pose/approach and the actual original nozzle's finite first-hit path (mask 13, exclude only bottle, contact error <=2 mm). Retain the original recipient throughout the stroke and revalidate every physics tick. The 7/30 to 13/30 s dispensing window grants only that authoritative DishState.detergent_applied once. Dirt, initial amounts, foam, cleanliness, slots and other dishes remain unchanged. Repeated input during animation neither restarts nor queues; holding left never auto-repeats. A fresh later stroke is allowed without increasing eligibility beyond true.

The bottle stands clear of a cup rim and uses a raised, outward approach on cup walls so the real jet remains visible. HUD shows actual per-dish detergent eligibility. E returns/cancels the original stroke; home clearance uses the complete original pickup box at rest height with the existing 0.2 mm support allowance, even while the pump is depressed. Do not cache animated-head triangles for this closed bottle or convexify its tiny imported cap/tube faces. Shared dish placement queries remain unchanged. Lost target, range, space or nozzle path cancels the stroke without retargeting. Esc/focus freezes the exact current head/jet/time; explicit resume discards the interrupted stroke and preserves already committed eligibility. No signal callback may move frozen visuals. A new press is required, and new gameplay starts without detergent. Oil removal is accepted in step 30; attached foam remains step 31. The older bottle exclusivity fixture no longer clicks a dish expecting no pumping; actual pumping is checked separately.

Run Tools/verify_soap_application.gd headless or with -- --capture. SOAP_APPLICATION_OK covers all three dishes at 30/120 Hz, actual original animation/head collision/nozzle/jet pixels, held/rapid/fresh clicks, unchanged dirt/foam/configuration, missing/stale/range/foreground/nozzle-path refusal, recipient changes, Esc/focus/real continue-button recovery, E return, HUD action refresh, F/G/repick retention and fresh-scene/F6 isolation. Headless and Compatibility graphics both pass SOAP_APPLICATION_OK; 16 related headless regressions, import and default startup pass. E return also checks the complete restored head volume while the pump is depressed. Eighteen native captures remain in ignored Temp; six representative images are archived in Docs/scenes/kitchen-game with matching SHA256 hashes. Current metadata is 30 verification scripts, 67 unique GDScript UIDs, 3 shader UIDs and 18 input mappings.

## Exclusive soap bottle (step 28, accepted)

Step 28 was accepted by the user on 2026-12-01. WorldCleaningTools wraps the original Models/SoapDispenser as an anonymous preloaded SoapBottle after removing its environment SurfaceCollision. Keep all nine original meshes, materials, animation and nozzle markers. The wrapper uses physical tool layer 8, mask 0; first-surface targeting routes SOAP_BOTTLE and pickup requeries the current real hit within 2 m. No phantom home shape or bottle copy is allowed.

Empty hands E picks up into the left stable hand, with upright HandItem rotation and the existing near-plane/space solver. DishCarry derives SOAP_BOTTLE mode and exclusions from its actual hands, synchronizing the same FaucetSwitch.state.soap_bottle_is_held. Held-bottle E always requests return, including when aimed at the faucet; it never toggles the switch. Return requires the home centre in the camera frustum, within 1.5 m and unobstructed, plus real home-volume clearance (0.2 mm support-contact allowance), then restores the original full home pose. Rejected returns preserve ownership and explain why. Q/G/F/number keys cannot return, drop or exchange the bottle. Walking, look and right-button FOV zoom remain ordinary; pause/focus freezes the scene and clears old input without changing bottle ownership. Step 29 has since added accepted single-pump detergent application; oil removal remains step 30.

Run Tools/verify_soap_bottle.gd headless, or graphics with -- --capture; success is SOAP_BOTTLE_OK. It covers real E pickup/return, original identity/RID/meshes, vacated home, exclusive dish/tool combinations, stale/range/foreground/hand-space refusal, return sight/volume, tool-return then fresh pickup, faucet E priority, native held pixels, 30/120 Hz walking, real Esc/resume-button/focus, fresh reload and F6 isolation. Headless and Compatibility graphics both pass SOAP_BOTTLE_OK; 14 related headless regressions, import and default startup pass. Six native captures remain in ignored Temp and are also archived in Docs/scenes/kitchen-game, with matching SHA256 hashes. Step 28 metadata was 29 verification scripts, 65 unique GDScript UIDs, 3 shader UIDs and 18 input mappings.

## Wet-sponge residue cleaning (step 27, accepted)

Step 27 was accepted by the user on 2026-12-01. DishWashing consumes the original sponge's existing FaucetSwitch.state.sponge_is_wet, current first-surface region and the same authoritative DishState. Default sponge_residue_per_second is 0.5, below spray's 1.0; closing supply does not remove persistent wetness. Dryness, no target, stationary immersion and oil receive concise feedback. Oil, foam, detergent, initial amounts and other regions remain unchanged.

DishCarry.sponge_scrub_delta is reset each physics frame: valid ordinary scrub supplies delta; immersion requires new absolute cursor movement after left press and outputs the bounded interval (at most 0.05 s) only on such frames. Idle motion, stationary frames and interrupted input never grant progress. Keep contact_active's existing stationary behavior; needs_sponge_motion is feedback only. A 60 Hz mouse must yield the same time-based rate at 30/120 Hz physics, without stationary warnings between normal mouse packets. Every registered-cup sponge approach leg still validates real geometry; the added lift route may cross above the tray rim, not through it.

```powershell
& $godotExe --headless --path . --script Tools/verify_sponge_cleaning.gd
& $godotExe --path . --script Tools/verify_sponge_cleaning.gd -- --capture
```

SPONGE_CLEANING_OK passes headless/graphics with real wetting, 7 residue/7 oil regions, both modes/hands, dry/stationary/idle-motion refusal, native fading, supply-independent wet wiping, range/foreground, pause/focus and F/G retention. Twelve related headless regressions pass. The old pause fixture now moves its absolute cursor after pressing instead of relying on idle movement; preserve this genuine movement requirement. Step 27 metadata was 28 verification scripts, 63 GDScript UIDs, 3 shader UIDs, 18 mappings. Fourteen captures remain in ignored Temp; six representative images are archived in Docs/scenes/kitchen-game. Import and default startup also pass. Bottle pickup/return is accepted in step 28; step 29 detergent application is accepted; step 30 wet-sponge oil removal is accepted; step 31 attached foam is accepted; step 32 foam rinsing is next.

## Spray residue cleaning (step 26)

Step 26 was accepted by the user on 2026-12-01. The manual gameplay entry adds DishWashing using anonymous Scripts/Dishes/dish_washing.gd. Physics order is carry 0, hose 1, validated water 2, washing 3, original stain visuals 4. Consume the same frame's held flow and contact_region mapped from the original first-surface hit; never introduce a through-surface cleaning ray or separate progress copy.

Only HELD water, the actively used original sprayer, active contact, matching authoritative dish identity/type and a matching food-residue region may reduce remaining_amount. Initial tunable speed is 1.0 dirt units/second times delta, bounded at zero. Oil removal is always zero; keep other regions/dishes, initial amounts, foam, detergent and occupancy unchanged. Docked flow and sponge contact do not clean in this step. New pausable updates must stop with water/contact/input loss and preserve progress through F/rotation/pause/G/repick.

```powershell
& $godotExe --headless --path . --script Tools/verify_spray_cleaning.gd
& $godotExe --path . --script Tools/verify_spray_cleaning.gd -- --capture
```

Success is SPRAY_CLEANING_OK; headless/graphics and 12 related headless regressions, import and default startup passed. Fifteen captures are saved to ignored Temp, with six representative images archived in Docs/scenes/kitchen-game. The new check covers original plate/mug regions, actual cleaning and pixels, oil/adjacent-instance isolation, both modes/hands, 30/120 Hz actual time, supply/occlusion/range/state refusal, pause and lifecycle. Step 26 metadata: 27 verification scripts, 62 GDScript UIDs, 3 shader UIDs, 18 mappings. Earlier sections describing no washing retain their accepted-step history; current gameplay can spray-clean food residue, accepted in step 26. Step 27 has since added accepted wet-sponge residue cleaning; step 28 bottle pickup/return is accepted; step 29 detergent application is accepted; step 30 wet-sponge oil removal is accepted; step 31 attached foam is accepted; step 32 foam rinsing is next.

## Stain fading and cleanliness display (step 25)

Step 25 was accepted by the user on 2026-12-01. DishCarry creates independent dirty DishState objects from each original dish's production stain_config. Its dish_states dictionary is the shared authority for stain materials, HUD and rack authorization. dish_stains.bind_states retains that same dictionary reference and reads by region_id; remaining_fraction multiplies original patch opacity without changing geometry or configuration. Missing/mismatched identity or type retains full dirt; HUD reports unknown and rack rules reject. Visual reads clamp bounds without mutating state; zero initial dirt renders transparent.

GameHUD/Cleanliness shows the selected dish and a different world target, using the existing rounded percentage and separate actual 95% gate. It hides for menus and preserves the immersive foreground rules. Known-state fixtures verify fading; there are no player debug progress keys and no water/sponge dirt removal yet. Preserve initial dirt, independent instances, pause, F/rotation/G/repick and F6 isolation. OrderState integration must reuse or explicitly replace the same states and registry occupancy.

```powershell
& $godotExe --headless --path . --script Tools/verify_stain_fading.gd
& $godotExe --path . --script Tools/verify_stain_fading.gd -- --capture
```

Success is STAIN_FADING_OK and exit 0; graphics checks all 14 task-region full/half/zero native pixels and writes 13 previews to ignored Temp. The project now has 26 verification scripts, 60 GDScript UIDs, 3 shader UIDs and 18 input mappings. Headless/graphics fading, 14 related headless regressions, import/startup and whitespace checks passed; six representative captures are archived in Docs/scenes/kitchen-game. Step 24 and earlier sections below retain their historical acceptance scope; production cleanliness state and fading are now bound as described here, but actual washing starts in step 26.

## Stain surface regions (step 24)

```powershell
& $godotExe --headless --path . --script Tools/verify_stain_regions.gd
& $godotExe --path . --script Tools/verify_stain_regions.gd -- --capture
```

Step 24 was accepted on 2026-11-30. Manual plate/mug wrappers reference stain_config layouts in Resources/Dishes. Each plate has four front and four back regions, with both food residue and oil; the mug has two inner-bottom and four inner-wall regions. The original three dishes have 22 visible patches using 14 region configurations. StainRegionConfig adds surface_id, surface_mesh and dish-local surface_position/surface_normal/surface_radius. Configurations retain initial amounts and remain immutable; production DishState is still unbound.

DishBody explicitly preloads anonymous dish_stains.gd as Stains and creates its child after original Model query/motion geometry. Clip footprints onto the named original Plate_Surface or Mug_Body triangles, retain curved normals, and offset the visual mesh by 0.08 mm. Bind the source mesh explicitly so hidden mug-handle joints cannot receive interior stains. Each dish owns its patch meshes/materials and local surface_faces; the shader only draws fixed seeded residue/oil appearance, without collision or shadow.

DishTargeting.query_stain_region requeries the ordinary first solid hit and retains range/occlusion. DishCarry.contact_region only maps the same active contact_point/contact_normal via DishBody.get_stain_region. Local face distance (0.3 mm tolerance), direction and triangle barycentric coordinates identify the region; never cast through a front surface for a hidden stain. HandItem._physical_visual reads only Model for dish bounds and placement/drop geometry; visible overlays must not enlarge clearance or seal the cup. ImmersionFocus's original mesh traversal includes stains sharply and restores layers on exit. Rotation, F, pause and WORLD motion retain the original attached meshes.

Success prints STAIN_REGIONS_OK and exits 0 in headless/graphics. Coverage includes native support at every patch triangle, all 14 task-region cursor/tool hits and native pixels, ordinary range/foreground, hidden backs and cup walls, independent visuals, sharp layers, rotation/F/pause/G and F6 isolation. Nine related regressions, import/startup and an actual current-editor F5 load passed. Seven captures go to ignored Temp; five are archived. There are 25 verification scripts, 59 unique GDScript UIDs, 3 shader UIDs and 18 mappings. Source assets/generators and F6 remain unchanged. Step 24 implemented layout and mapping only. Step 25 has since bound authoritative per-dish state for fading and cleanliness display; missing-state rack authorization remains rejected. Step 26 water removal of food residue is accepted; step 27 wet-sponge residue cleaning is accepted; step 28 bottle pickup/return is accepted; step 29 detergent application is accepted; step 30 wet-sponge oil removal is accepted; next is step 31 attached foam, without writing progress into shared layouts.

## Held sprayer water (step 23)

```powershell
& $godotExe --headless --path . --script Tools/verify_held_sprayer.gd
& $godotExe --path . --script Tools/verify_held_sprayer.gd -- --capture
```

Step 23 was accepted on 2026-11-30. FaucetWater reuses the original sprayer/nozzle, FaucetSwitch.state, single water column and impact mesh with NONE/DOCKED/HELD modes. Held flow requires active use, open supply, camera within 1.5 m of sprayer.home_pose.origin, active contact with the current dish, a clear finite hose and a fresh nozzle-to-contact first hit. Ordinary use targets a placed dish; immersion targets the held dish. Trace mask 13 excludes only the sprayer; the first hit must be that dish within 2 mm of contact_point, preserving foreground/cup-wall occlusion. The wetting Area and touches_tool remain DOCKED-only.

DishCarry retains original tool pose ownership; candidate sprayer poses check near plane, space, water path and hose route. contact_changed, inventory, mode and switch signals refresh flow; physics order is carry 0, hose 1, water 2. Release, leaving the surface, rotation and F stop the held stream. Held intention may re-enter after an invalid surface; rotation, F, UI and focus interruption require a fresh press. Closed supply, range and blocked water/hose give feedback. Menus freeze the currently visible water and flow_time; explicit resume revalidates without replaying old use. Valid return restores docked flow according to the unchanged switch.

WorldCleaningTools keeps the original Hose_Exit/Hose_Attach and 16 visual cylinder links. Candidate Bezier routes have at most 2 m total segment length and use a 6.5 mm sphere sweep against real dish triangles. No safe route means no spray. limit_pose constrains the original sprayer without moving the player; full environment hose collision and rope dynamics are not implemented. ImmersionFocus includes the original held stream/impact with the sprayer and hose in the sharp foreground, restores layers on exit, and keeps docked water in the background when holding the sponge.

Use explicit preload aliases named WorldTools for the anonymous world_cleaning_tools.gd script; do not reintroduce a new global class dependency that the already-open editor fails to recognize. Keep the scene node name WorldCleaningTools. Success prints HELD_SPRAYER_OK and exits 0 in headless/graphics. Coverage includes plate/mug, both hand orders and modes, back/interior hits, native pixels, real water/hose paths, finite length, two-hand use, supply/range/occlusion, rotations/F, pause/focus/real resume and return. Nine related regressions, import/startup and the current editor's actual F5 passed. There are now 25 verification scripts, 59 unique GDScript UIDs, 3 shader UIDs and 18 mappings. Nineteen captures go to ignored Temp; six are archived. Water does not change dirt, foam, cleanliness or unknown-state rack authorization. Steps 24 and 25 surface stains, fading and cleanliness display are accepted; step 26 water removal of food residue is accepted; step 27 wet-sponge residue cleaning is accepted; step 28 bottle pickup/return is accepted; step 29 detergent application is accepted; step 30 wet-sponge oil removal is accepted; next is step 31 attached foam.

## Sponge wetting (step 22)

```powershell
& $godotExe --headless --path . --script Tools/verify_sponge_wetting.gd
& $godotExe --path . --script Tools/verify_sponge_wetting.gd -- --capture
```

Step 22 was accepted on 2026-11-30. FaucetWater adds a query-only Area3D matching the visible stream's tapered convex shape: physical layer 7 (64), mask 0, monitoring/monitorable false, layer disabled when not flowing. World target queries use 77 with areas and preserve first-hit occlusion/2 m range. Physical query_surface, G, ordinary tool use and solid clearance retain mask 13; water is not a solid obstacle or drop surface.

Only CARRYING with the actual sponge and WATER_STREAM routes held left to wet_sponge. DishCarry requeries the target, retains ownership of the original tool pose, checks real space/near plane/approach paths and puts the sponge top below the aimed water segment. Wetting must not also pick up a dish. Release/target/mode/UI interruption ends old wetting; pause keeps its current pose and resume requires a fresh press. Existing ordinary use_tool re-entry behavior remains unchanged.

FaucetWater.touches_tool refreshes the drawn clipped segment. The first actual recipient face certifies zero-depth centre-line contact (0.2 mm ray allowance); side contact uses the same convex water volume against real tool triangles (0.1 mm query margin). An Area target, switch, stale hit or broad AABB alone cannot authorize wetness. Active input plus actual contact sets the same FaucetSwitch.state.sponge_is_wet once and emits state_changed. HUD shows dry/wet without replacing meshes or changing shared materials. wetting_contact_active is separate from dish contact_active and does not authorize cleaning.

Wetness persists through return, tool changes, dish pickup, F and pause; a fresh gameplay instance starts dry. Coordinate the same ToolState when orders/reset are attached. Wetness does not grant dish cleanliness or rack authorization; production DishState is now bound by step 25, but wetting never grants cleaning progress. Build a local Array[RID] and assign PhysicsShapeQueryParameters3D.exclude once, retaining the recipient-dish exclusion for normal tool contact.

Success prints `SPONGE_WETTING_OK` in headless/graphics and exits 0. Coverage includes both hands at 30/120 Hz, original identity/source/other hand, native contact proof, dry negative cases, stale target without accidental pickup, wet-state retention, F/pause/focus/real resume, fresh state and viewer isolation. Ten related regressions, import/startup and whitespace checks passed; seven captures go to ignored Temp and four are archived under Docs/scenes/kitchen-game. Original assets/generators, F6, 18 input mappings and removed placement previews are preserved.

## Docked faucet water (step 21)

```powershell
& $godotExe --headless --path . --script Tools/verify_faucet_water.gd
& $godotExe --path . --script Tools/verify_faucet_water.gd -- --capture
```

Step 21 was accepted on 2026-11-30. `Scripts/Tools/faucet_water.gd` is instantiated after DishCarry in the manual gameplay entry. It reads the existing FaucetSwitch.state.faucet_is_on and original WorldCleaningTools sprayer/nozzle. Docking requires both home_parent and the full home_pose. On + docked gives continuous fixed water independently of left use; inventory_changed updates pickup/return immediately, including pickup just before pause. Taking the head stops fixed water without switching supply off; valid return restores water according to supply, rejected return does not.

Water starts at the original Spray_Nozzle_Point and follows its global +Y to the first real surface, mask 13 excluding the sprayer, maximum 1.5 m. Reuse one CylinderMesh and one impact PlaneMesh, with no collision or opaque shadows; scale cylinder local Y, retain its radius and update the actual endpoint every physics tick. The ripple is visual water impact, never foam or cleaning progress. Step 21 added no head clone, water query target, input or washing action; step 22 later adds a query-only Area for the visible stream.

`Shaders/faucet_water.gdshader` uses per-instance ShaderMaterials and the controller's pausable flow_time, advanced by physics delta modulo TAU. Do not use shader TIME for gameplay water animation: pause must freeze rendered water and impact rings, closing must stop them, and resume must retain supply. Fixed water remains world render layer 1 and blurs with the background in immersion, outside held foreground layer 20. Original assets, generators and F6 are unchanged.

Success prints `FAUCET_WATER_OK` and exits 0 in headless/graphics. Coverage includes actual nozzle/direction/first surface, occlusion, unique water/head identity, full docking, switch/hand-order pickup and return, rejected return, F, pause/focus/real resume-button events, fresh state and viewer isolation. Graphics checks actual native pixels for visibility, movement and zero pause difference, scaling logical projection to render pixels; eight captures go to ignored Temp, four archived in Docs/scenes/kitchen-game. Faucet, pause, world-tool and focus-state regressions plus import/startup passed. Actual sponge wetting was added in step 22; held sprayer water remains step 23. Wetting validates flowing, explicit use and actual contact with the visible water segment, never the switch alone.

## Faucet switch (step 20)

```powershell
& $godotExe --headless --path . --script Tools/verify_faucet_switch.gd
& $godotExe --path . --script Tools/verify_faucet_switch.gd -- --capture
```

Step 20 was accepted on 2026-11-30. `Scripts/Interaction/faucet_switch.gd` owns a fresh per-scene ToolState with faucet_is_on=false, wraps the original Handle_Assembly after surface/tool assembly, and removes every old handle shape from the environment snapshot. Keep the original meshes and fixed base; rotate only Handle_Pivot local X from 10 degrees closed to 45 degrees open over 0.18 seconds. Its physics Tween updates the exact query triangles and freezes with scene pause. F and resume retain switch state; a fresh gameplay instance starts closed. Original assets/generators and the F6 viewer are unchanged.

World targeting uses the existing first real surface, 2 m range, mask 13 and held exclusions. The HUD shows the next E action. Ordinary EMPTY/CARRYING E aimed at FAUCET takes priority over tool return, ends old use and retains inventory. The switch must requery the actual first surface before committing; stale targets, occlusion, range, UI, CLOSE_UP and TRANSITION cannot toggle. Held/echo E does not repeat; left click does not toggle. Immersive E remains dish rotation. No input mapping was added.

Success prints `FAUCET_SWITCH_OK` and exits 0 in headless and graphics modes. It covers fresh/held/reversing input, hints, animated triangles, phantom-shape removal, stale/occluded/out-of-range targets, dish/tool/hand combinations, F, pause/focus/real resume-button events, independent reload and viewer isolation. Six related regressions, import and default startup passed. Graphics saves four PNGs into ignored Temp; three are archived under Docs/scenes/kitchen-game. Docked water was added in step 21; all water consumers must use the same switch state and distinguish docked from actively used sprayers. Coordinate ToolState ownership explicitly when orders are attached.

## Physical tool and surface contact regression (step 19)

```powershell
& $godotExe --headless --path . --script Tools/verify_tool_contact.gd
& $godotExe --path . --script Tools/verify_tool_contact.gd -- --capture
```

Success prints `TOOL_CONTACT_OK` and exits 0. It covers eight plate/mug × sponge/sprayer × tool-hand cases through ordinary use, E pickup/return, F round trips, close front/back/interior contact, free movement and input interruption. An independent model-triangle ray calculation verifies the nearest point within 0.6 mm, normal dot >0.99 and actual nozzle aim dot >0.999. Fixtures explicitly place an original held tool across the ray to prove self-exclusion, and an unheld original tool/environment in front to prove occlusion. E return also checks range and line of sight. Graphics saves 25 contact/fixture PNGs into ignored Temp; four representative views are archived under Docs/scenes/kitchen-game. The new check plus eight related regressions, import and startup passed.

Immersive contact now uses QUERY_MASK=13, not dish-only collision. Retain the 1.5 m close-ray length and 0.1 mm footprint; copy the held-RID exclusions and remove only the current dish RID from that copy. Held tools must not occlude their own use, but unheld tools and environment must remain first-hit blockers. Never mutate the original world exclusion list. Ordinary targeting still uses its separate 2 m range. Future washing must consume the same contact_dish/point/normal only while contact_active, then validate water/wetness/detergent/region eligibility; stale inactive points cannot authorize cleaning. This step does not supply water, dirt removal or production cleanliness state.

## Pause and focus freezing (step 18)

```powershell
& $godotExe --headless --path . --script Tools/verify_game_pause.gd
& $godotExe --path . --script Tools/verify_game_pause.gd -- --capture
```

Success prints `GAME_PAUSE_OK` and exits 0. It loads the real gameplay scene and covers walking/zoom interruption, just-picked original dishes, both tools/hand orders, ordinary/immersive contact, middle/Q/E, both F and blur tween directions, G free-body motion/velocities, blocked input, actual Esc/resume-button events, focus notifications and paused scene teardown/F6 isolation. Graphics captures four pause views into ignored Temp. Step 18 ran this check plus 11 related regressions; after the tool/hose correction, pause (headless/graphics), carry, dual-wield and world-tool checks were rerun successfully.

GameInput clears old intentions and releases the cursor before GamePause synchronizes interface_open to SceneTree.paused. Focus return alone must not resume; physical Esc or the GUI button explicitly continues. Preserve in-flight F/blur progress and free-body velocities, without resetting dish identity, source, occupancy or cleaning data. Pausing stops tool use but keeps its current visual pose; WorldCleaningTools synchronizes the hose once on NOTIFICATION_PAUSED so its end matches the frozen sprayer, then stops updating. Scene signals can still run while paused: do not move held visuals in cancellation callbacks or let future gameplay updates bypass pause. Keep the generated F6 viewer independent.

## Immersive background blur (step 17)

```powershell
& $godotExe --headless --path . --script Tools/verify_immersion_focus.gd
& $godotExe --path . --script Tools/verify_immersion_focus.gd -- --capture
```

Success prints `IMMERSION_FOCUS_OK` and exits 0. Headless checks state/layer restoration, F transitions, original identity/view, tool contact, real resume-button events and focus interruptions; it explicitly skips graphics. Graphics adds 12 plate+sponge or mug+sprayer station/distance cases, two transparency/resize cases, native foreground-color comparisons and preliminary 1080p render timings. Captures and local timing JSON go to ignored Temp; archived samples and measurement context are in `Docs/scenes/kitchen-game/`.

ImmersionFocus is only in the manual gameplay entry. A CanvasLayer below HUD blends background screen-texture mips over 0.2 s; a transparent SubViewport shares the original World3D and draws the same original held meshes and sprayer hose sharply. Render layer 20 is foreground; layer 19 is temporarily added to original lights so both cameras retain their lighting. These are visual layers, never collision layers. Copy the source camera projection/transform/MSAA and actual render pixels, composite premultiplied alpha, and keep overlays non-interactive. Exit/cleanup restores every original layer and camera cull mask and disables the extra pass. Step 24 original stain meshes already join the sharp foreground; future foam must do the same. Stain fading and cleanliness display are accepted in step 25; spray and wet-sponge residue washing are accepted in steps 26–27; step 30 oil removal is accepted; attached foam is accepted in step 31; rinsing remains step 32. Since step 18, menus/focus freeze both F and blur at the current progress; explicit resume continues the same destination. Step 17 initial render timings are not full-MVP FPS or second-machine acceptance.

## Dish rotation and close distance (step 16)

```powershell
& $godotExe --headless --path . --script Tools/verify_dish_manipulation.gd
```

Success prints `DISH_MANIPULATION_OK` and exits 0. It checks ordinary selected-hand middle drag, unchanged camera/other hand, right-release isolation, ordinary wheel/Q inactivity, both dish types/tools/hand orders, real front/back/cup-interior hits, tilted tool contact, near-plane clearance, obstacle-limited rotation/translation, UI/focus interruption, F angle/distance/state retention and Q/E at 30/120 Hz.

`DishBody.close_min_distance` / `close_max_distance` default to plate limits 0.40–0.56 m; `Scenes/Dishes/mug.tscn` sets 0.36–0.52 m. `HandItem.close_distance` starts at 0.45 m and belongs to that pickup, retaining the chosen value across F. Only immersive wheel moves the dish, 0.02 m per pulse; ordinary/transition/UI wheel cannot. Rotation is split into at most 3-degree increments with radius-based arc clearance and a near + 0.015 m bound. Stop at unsafe geometry rather than preventing full face/back access. Wheel also checks the actual translation path; rejected input keeps the current distance. Both adjustments stop old tool use. Selection/G/UI/focus end old middle holds; right release does not. No new input mapping was added, and ordinary right rotation must not return.

## F transition scene coverage (step 15)

```powershell
& $godotExe --headless --path . --script Tools/verify_close_transition.gd
```

Success prints `CLOSE_TRANSITION_OK` and exits 0. It covers 40 plate/mug, sponge/sprayer, pickup-order/hand and station/heading round trips; original identity/RID, source, occupancy, held motion body, camera pose/FOV, approximately 0.2 s transitions, blocked WASD, Q/E rotation, fresh input after exit, real wall/destination/travel space, return obstruction, sprayer home range and entry/exit interruptions. Known DishState dirt/foam/detergent values are injected only by the fixture; production remains unbound.

F validates translation paths in both directions with the dish's current angle. Exit must first obtain a fresh safe carry pose; failure keeps immersion and both original items with feedback. During F, carry solving excludes both held RIDs so a freely positioned tool cannot block the other hand's return; ordinary carry still uses its existing item avoidance and environment clearance. A real rack may shorten carry distance. Repeated F/G/E during transition cannot switch, drop or return anything. Since step 18, Esc/focus clears old input and freezes the in-flight tween/world physics; explicit resume finishes the original destination. No unfinished F may steal the menu cursor. F5 verifies actual capture, tool movement to both sides, stable hand restoration and menu/focus recovery.

## G release, rack rules and removed previews (step 14)

Steps 1–29 and requested additions are accepted as of 2026-12-01. Step 28 exclusive soap-bottle pickup/return is accepted; step 29 detergent application is accepted; step 30 wet-sponge oil removal is accepted; step 31 attached foam is accepted; step 32 foam rinsing is next; do not restore the cancelled ordinary Q return or placement previews. G releases the selected 1/2 dish while retaining the other hand; ordinary left click picks up or uses a tool. Middle drag rotates dishes in both modes; Q/E remain immersive only. G is ignored in immersion, transitions and UI.

```powershell
& $godotExe --headless --path . --script Tools/verify_dish_drop.gd
& $godotExe --headless --path . --script Tools/verify_dish_placement.gd
& $godotExe --headless --path . --script Tools/verify_basin_stacking.gd
& $godotExe --headless --path . --script Tools/verify_placement_preview.gd
& $godotExe --headless --path . --script Tools/verify_placement_rules.gd
```

Success markers are DISH_DROP_OK, DISH_PLACEMENT_OK, BASIN_STACKING_OK, PLACEMENT_PREVIEW_OK and PLACEMENT_RULES_OK, all exit 0. There are 31 verification scripts, 68 unique GDScript UIDs, three shader UIDs and 18 input mappings. The old preview check now verifies that the ghost and green/red label are absent. PlacementPreview source/UID, its scene node and HUD bindings have been removed.

DishBody retains its original StaticBody3D query mesh and identity. A separate RigidBody3D with cached convex decomposition handles movement, with REGISTERED/HELD/WORLD locations. On release the motion body becomes a sibling of the original dish; the original query body follows its full pose. Pickup freezes and reparents the motion body back under the dish. Never create replacement dish identities or leave independent motion bodies behind during cleanup.

Jolt is enabled in project.godot with penetration_slop=0.0005 m, speculative_contact_distance=0.002 m and position_steps=4. Physical dishes use layer 6 (32), WORLD mask 46 (environment 4, tools 8, other physical dishes 32, player 2); held motion bodies are frozen with layer/mask 0. Registered bodies are frozen on layer 32. Do not include walk-blocker layer 16: its coarse cabinet box seals the sink. Convex pieces preserve the physical cup/handle openings; the interaction triangles remain exact. Cache only shared geometry, never decisions or mutable progress.

G first requeries an aimed rack slot. Only the rack snaps to fixed full poses after check_placement/evaluate authorizes type, dimensions, empty occupancy, released source, current range, frustum/occlusion, actual space and actual 95% cleanliness. Missing/mismatched state never defaults to clean; foam does not reject. DishCarry.dish_states now contains independent production dirty states; known-state fixtures and step 26 actual held-water residue removal both use those same authoritative states. Registry and future OrderState must share or explicitly replace the same occupancy ownership.

Other G releases use the current first surface normal and dish volume with about 6 cm release clearance, or a point 0.8 m ahead when no surface is hit. Check the release space, then let gravity determine the final position and angle on counters, tray, floor or basin. There is no surface-only basin authorization, final-pose solver, automatic basin search or origin return. Failure keeps holding with feedback; a same-physics-frame guard prevents releasing the other hand on duplicate input. Free motion has no SlotState or static supporting-dish dependency.

Use selected_dish, selected_dish_hand and get_selected_dish_item(); held_dish and origin_slot_id are first-dish compatibility getters. HandItem still records actual source kind/pose/optional slot, while initial_slot_id remains initialization only. The old check_surface_placement/evaluate_surface, bottom-ring/stack sampling and support_dish_ids were removed. Docked water, sponge wetting, held sprayer supply and spray residue removal are accepted; wet-sponge residue cleaning is accepted in step 27; step 29 detergent application is accepted; step 30 oil removal is accepted; foam and complete performance targets remain in later steps.

## Coding Style & Naming Conventions

Use tabs in GDScript and four spaces in Python/PowerShell. Prefer typed GDScript signatures, `snake_case` functions/scripts, and kebab-case asset filenames such as `plate-standard.glb`. Preserve exported node names, including `Rack_Slot_01`, and meter-based dimensions. Update the matching generator when changing procedural assets or scenes. No formatter/linter is configured; check whitespace with `git diff --check`.

## Testing Guidelines

No dedicated test framework or coverage threshold exists. Use generator assertions and the import/startup checks above. Name new standalone Godot checks `Tools/verify_<feature>.gd` and document their invocation. Visually inspect changed assets for intersections, materials, and camera clipping; verify viewer keys 1–4, R, right-drag, and focus release. `Tools/capture_kitchen_demo.gd` requires graphics mode, not `--headless`.

## Commit & Pull Request Guidelines

History uses `feat:` and `docs:` prefixes with concise Chinese summaries. Follow that pattern and keep commits focused. PRs should explain the change, link relevant issues, list validation commands/results, and include screenshots for visual changes. Update affected asset notes and previews. Commit `.blend`, `.glb`, `.uid`, and asset-side `.import` files; exclude `.godot/`, backups, logs, credentials, and build outputs.
