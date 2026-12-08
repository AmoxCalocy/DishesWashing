# Repository Guidelines

## Documentation Responsibilities

Keep this file focused on durable repository conventions. Do not add step-by-step progress, acceptance dates, test results, screenshot inventories or script/UID counts here.

- `Docs/memory-bank/progress.md`: current progress, user acceptance, actual validation results and next steps. Read it before starting development; older entries retain their historical scope.
- `Docs/memory-bank/architecture.md`: current file responsibilities, state ownership, interfaces, collision layers and implementation details.
- `Docs/memory-bank/game-design-document.md`: gameplay rules and MVP requirements.
- `Docs/memory-bank/implementation-plan.md`: implementation order and per-step validation criteria.
- `Docs/memory-bank/tech-stack.md`: toolchain and engineering constraints.

Implement and verify each step before user acceptance. After acceptance, normally update only progress and architecture; revise the design, plan or technical specifications when the corresponding requirements change. Keep automated checks, graphics checks, player acceptance and hardware measurements distinct.

## Project Structure & Toolchain

Use Godot 4.7.2, GDScript, Compatibility rendering, Blender 5.3.0 and Godot's built-in Jolt backend. Evaluate toolchain changes separately; do not silently change versions or renderer. MVP scope is plates and mugs; additional dish types and classification/storage belong to later expansion.

- `project.godot` starts the hand-authored `Scenes/main-menu.tscn`; starting an order loads `Scenes/kitchen-game.tscn`, which inherits the kitchen layout and isolates the viewer controls. Both entries must be protected from generators.
- `Scenes/kitchen-demo.tscn` is the generated viewer scene; open it separately with F6. F5 starts the main menu.
- Generators must not overwrite the hand-authored gameplay entry, HUD, player, walk-collision scene, dish wrappers, slot registry or formal kitchen-layout resource. Preserve manual edits before rebuilding generated outputs.
- `Scripts/`: input intentions in `Input/`, player movement/look in `Player/`, dish identity/carry/washing in `Dishes/`, targeting/collision in `Interaction/`, slot rules in `Slots/`, physical tools/water in `Tools/`, UI in `UI/` and visual composition in `Rendering/`.
- `Scripts/Data/` contains shared Resource configurations; `Scripts/State/` contains independent runtime state. `Scripts/Orders/` owns order preparation and lifecycle.
- `Resources/Orders/` contains formal orders; `Resources/Examples/` contains verification fixtures. Production stain layouts are in `Resources/Dishes/`.
- `Tools/` contains Blender generators, Godot assembly/verification scripts and PowerShell texture tooling. `Assets/` contains editable `.blend` sources, exported `.glb` models and textures.
- `Docs/assets/` and `Docs/scenes/` contain delivery notes and previews; `Docs/references/` contains visual references.

## Gameplay & Architecture Boundaries

- Reuse the original dish/tool nodes, meshes, animations, nozzles and instance identities. Do not clone held items or leave phantom collision at a picked-up tool's home.
- Shared configurations are read-only. Cleaning, visuals, HUD and placement must consume the same authoritative dish/region state. The order session, carry layer, slot registry and faucet share the same runtime dishes, slots and tools; do not create parallel progress or occupancy records.
- `DishCarry` owns two stable hand slots and held-item poses. Preserve the other hand when returning or releasing an item. Use `selected_dish`, `selected_dish_hand` and `get_selected_dish_item()` for the selected recipient; `initial_slot_id` is initialization data, not a current location or return target.
- Ordinary 1/2 selects a dish; middle drag rotates it in both modes. Only F enters/exits immersion for a dish/tool pair; immersive Q/E rotates and the wheel adjusts the type-specific distance. Keep free immersive tool movement and background blur with sharp held items/UI. Do not restore ordinary Q return, placement previews or fixed basin slots.
- G releases the selected original dish into gravity outside immersion. Only the rack uses fixed complete poses. Requery type, dimensions including handles, occupancy, range, occlusion, space and actual cleanliness before rack placement. Use `DishState.meets_cleanliness_requirement()` for the actual 95% gate; rounded percentages and unknown state cannot authorize it. Foam does not block placement or completion.
- A dish's exact query body follows its separate `motion_body` in free motion. Cleanup/restart must remove both. Keep player walk blockers separate from precise interaction and dish-motion geometry; coarse cabinet boxes must not seal the sink or cup openings.
- `GameInput` dispatches intentions through unhandled events; executors requery the current first real surface. Keep held-RID exclusions local, preserve foreground/rim/back-face occlusion and never use overlays as collision. Washing consumes the same frame's validated contact, water/wetness, motion and matching detergent eligibility; input intention or visible water alone is insufficient.
- Preserve the sponge's visible-surface assistance and fresh-motion rules. Assistance cannot bypass foreground geometry or apply to the sprayer; idle/off-surface time grants no cleaning. Mode/tool changes, rotation, wheel, F, UI and focus interruptions require fresh input, while the documented off-surface re-entry exceptions remain supported.
- Keep foam independent from dirt and cleanliness, using the single `StainRegionState.FOAM_CAPACITY` authority. Visual coverage must leave observation gaps even at full foam. Overlays stay outside `HandItem` physical geometry, follow the original surface and join the sharp foreground; rates and detailed rules belong in the design/architecture documents.
- `GamePause` owns SceneTree pause. Freeze physics, transitions, water, tools and gameplay clocks; keep the interface responsive. Cancellation callbacks must not move frozen visuals. Explicit resume discards old input while preserving existing progress. Use pausable clocks rather than shader `TIME` for animated gameplay effects.
- Keep render layers separate from physical layers; share the original world and lighting, and restore layers/camera masks on exit. Preserve the independent F6 viewer.

## Build & Verification

Run PowerShell from the repository root. Adjust local executable paths as needed:

```powershell
$godotExe = 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe'
$blenderExe = 'D:\Blender\blender.exe'
& $godotExe --headless --editor --path . --quit
& $godotExe --headless --path . --quit-after 60
& $godotExe --headless --path . --script Tools/verify_runtime_state.gd
& $godotExe --headless --path . --script Tools/verify_cleanliness.gd
```

Run generators only when their outputs need rebuilding, after protecting manual edits. Run Python model generators through Blender, not standalone Python:

```powershell
& $blenderExe --background --factory-startup --python-exit-code 1 --python Tools/build_kitchen_scene.py
& $godotExe --headless --editor --path . --quit
& $godotExe --headless --path . --script Tools/build_kitchen_demo.gd
```

- Choose relevant `Tools/verify_<feature>.gd` checks using architecture and progress; a successful check requires its expected marker, exit code 0 and no script errors. Do not copy historical passing results into a new validation claim.
- Run desktop graphics fixtures sequentially: simultaneous Godot windows can compete for global mouse capture. Use graphics mode for native pixels and actual input/capture checks; `Tools/capture_kitchen_demo.gd` cannot run headless. Check each fixture's documented capture options.
- Cover state/configuration isolation, real first-surface contact, relevant dish types/modes/hands, pause/input interruption and lifecycle. Time-sensitive cleaning changes must remain consistent at 30/120 Hz and relevant mouse-event rates. Explicit known-state rule fixtures and real gameplay-path verification serve different purposes; do not describe injected progress as actual cleaning.
- After cross-script interface changes, verify the already-open editor's reload and actual F5 startup as well as fresh-process checks. Use explicit preloads where needed to avoid stale global/inheritance caches; keep one source of truth rather than fallback constants or cache-deletion workarounds.
- Visually inspect changed assets for intersections, materials, surface access and camera clipping. Preserve viewer keys 1–4, R, right-drag and focus release. Startup success does not establish full-MVP performance or second-machine acceptance.
- No dedicated test framework, coverage threshold or formatter/linter is configured. Use standalone checks and `git diff --check`; verify local documentation links when editing docs.

## Coding Style & Naming Conventions

Use tabs in GDScript and four spaces in Python/PowerShell. Prefer typed GDScript signatures, `snake_case` functions/scripts and kebab-case asset filenames such as `plate-standard.glb`. Preserve exported node names, including `Rack_Slot_01`, and meter-based dimensions. Update the matching generator when changing procedural assets or scenes.

## Commit & Pull Request Guidelines

History uses `feat:` and `docs:` prefixes with concise Chinese summaries. Follow that pattern and keep commits focused. Preserve unrelated user changes. PRs should explain the change, link relevant issues, list validation commands/results and include screenshots for visual changes. Update affected asset notes and previews.

Commit `.blend`, `.glb`, `.uid` and asset-side `.import` files; exclude `.godot/`, backups, logs, credentials and build outputs.
