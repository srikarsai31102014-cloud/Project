# Last Courier

**Last Courier** is a 3D post-apocalyptic courier chase game built in **Godot 4 / Xogot** using **GDScript**, designed for **iOS / iPadOS** in **landscape orientation** with multi-touch controls and the native **Mobile (Metal)** renderer.

## Story
Morning breaks over a flooded, abandoned brick city. You wake up inside your safehouse bedroom with a critical medicine package that must reach the **Safe Clinic** at the end of the avenue. Outside, scavengers on bicycles are hunting for the package.

## Gameplay Flow
1. **Morning Wake-Up (First Person):** Wake up in bed, stand up, pick up the **Medicine Package** from the nightstand (`Interact`), and open the bedroom door (`Interact`).
2. **Smooth First-to-Third-Person Transition:** Stepping outside onto the porch smoothly blends the camera from first-person into third-person over-the-shoulder view.
3. **Mount the Bicycle:** Walk up to your parked mountain bicycle outside to reveal the **Ride Bicycle** button.
4. **Flooded Street Chase:** Mounting the bicycle triggers **two scavengers on BMX bicycles** chasing you down the wet, flooded street filled with wrecked cars, concrete barriers, barrels, and standing floodwater.
5. **Ride, Dodge & Kick:** Use the left joystick to steer and pedal, drag the screen to look around, weave around obstacles, and press **Kick** when a scavenger gets close to shove them back.
6. **Win / Lose / Restart:** Reach the illuminated **Safe Clinic** at the end of the street to win. If your health reaches `0`, the run ends. Use the **Restart** button (on the end screen or top-right HUD) to start fresh anytime.

## Controls (Xogot on iOS — Landscape)
| Control | Action |
|---|---|
| **Left Virtual Joystick** | Walk/strafe on foot; push up/down to pedal/brake and left/right to steer on the bicycle |
| **Swipe / Drag Screen** | Look around (first-person look & third-person camera orbit) |
| **Interact Button** | Pick up the medicine package / open the bedroom door |
| **Ride Bicycle Button** | Mount your parked mountain bike when near it |
| **Kick Button** | Side-kick nearby scavengers off your flank while riding |
| **Restart Button** | Restart the run from the morning wake-up |

*(External keyboards also work: `WASD` / Arrow keys to move/steer, `E` to Interact/Ride, `Space` to Kick, Mouse drag to look.)*

## Graphics & iOS Performance
- **Morning Multi-Surface Lighting:** Poly Haven 2K misty morning pure-sky HDRI (`kloofendal_misty_morning_puresky`) drives physically based sky IBL lighting and reflections, paired with a low-angle morning `DirectionalLight3D` (4-split soft shadows), street-canyon & bedroom `ReflectionProbe`s (`UPDATE_ONCE` with box projection), and indirect warm-brick / cool-water bounce fill lights.
- **Wet Roads & Floodwater:** Custom `wet_asphalt.gdshader` blends Poly Haven 2K cracked asphalt PBR maps with world-space reflective puddles and rain/wind ripples; `flood_water.gdshader` renders animated standing floodwater along the curbs and flooded street crossings.
- **Adaptive Distant Detail:** Built for smooth play on iOS Metal (`rendering_method = "mobile"`, `import_etc2_astc = true`, automatic Mesh LODs). `GameState` monitors FPS and automatically lowers distant object visibility ranges and increases `mesh_lod_threshold` first if frame rate drops.

## Opening in Xogot ("project 14")
1. In **Xogot** on your iPhone/iPad, pull/sync this GitHub repository (`srikarsai31102014-cloud/Project`) into your **project 14** workspace (or import the repo directly — `project.godot` is in the repository root).
2. Let Xogot finish importing textures and `.glb`/`.gltf` assets on first open.
3. Press **Play** (main scene is set to `res://scenes/main.tscn`, locked to landscape orientation).

---

## Asset Credits & Licenses

All third-party 3D models, scanned 2K PBR textures, and HDRI sky maps used in this repository are **CC0 1.0 Universal (Public Domain)**, permitting free use in games and redistribution on GitHub.

> **Note on Poly Haven & Substitute CC0 Models:** Poly Haven does not currently offer a bicycle model or exposed rusted sedan models, so CC0 GLB models from **Grab3D** were used for the mountain bicycle, scavenger BMX bicycles, and abandoned rusted sedans. Poly Haven's `modular_urban_apartments_facade` kit and 2K scanned brick/plaster/concrete textures are used for the ruined city buildings.

### Rigged Humanoid Characters — [Grab3D](https://grab3d.com/) (CC0 1.0 Universal)
| File in Project | Source Model | License |
|---|---|---|
| `assets/models/characters/courier_hiker.glb` | [Hiker (Rigged)](https://grab3d.com/models/characters/hiker/) | CC0 1.0 |
| `assets/models/characters/scavenger_rogue.glb` | [Hooded Rogue (Rigged)](https://grab3d.com/models/characters/hooded-rogue/) | CC0 1.0 |
| `assets/models/characters/scavenger_mechanic.glb` | [Mechanic (Rigged)](https://grab3d.com/models/characters/mechanic/) | CC0 1.0 |

### Bicycles & Abandoned Vehicles — [Grab3D](https://grab3d.com/) (CC0 1.0 Universal)
| File in Project | Source Model | License |
|---|---|---|
| `assets/models/vehicles/mountain_bike.glb` | [Mountain Bike](https://grab3d.com/models/vehicles/mountain-bike/) | CC0 1.0 |
| `assets/models/vehicles/bmx_bike.glb` | [BMX Bike](https://grab3d.com/models/vehicles/bmx-bike/) | CC0 1.0 |
| `assets/models/vehicles/sedan_1980s.glb` | [1980s Sedan](https://grab3d.com/models/vehicles/1980s-sedan/) | CC0 1.0 |
| `assets/models/vehicles/sedan_1990s.glb` | [1990s Sedan](https://grab3d.com/models/vehicles/1990s-sedan/) | CC0 1.0 |

### 3D Props & Architectural Pieces — [Poly Haven](https://polyhaven.com/) (CC0 1.0 Universal)
| Folder in Project | Source Asset | License |
|---|---|---|
| `assets/models/polyhaven/medical_box/` | [Medical Box](https://polyhaven.com/a/medical_box) | CC0 1.0 |
| `assets/models/polyhaven/old_bed_frame/` | [Old Bed Frame](https://polyhaven.com/a/old_bed_frame) | CC0 1.0 |
| `assets/models/polyhaven/painted_wooden_nightstand/` | [Painted Wooden Nightstand](https://polyhaven.com/a/painted_wooden_nightstand) | CC0 1.0 |
| `assets/models/polyhaven/concrete_road_barrier/` | [Concrete Road Barrier](https://polyhaven.com/a/concrete_road_barrier) | CC0 1.0 |
| `assets/models/polyhaven/Barrel_01/` | [Barrel 01](https://polyhaven.com/a/Barrel_01) | CC0 1.0 |
| `assets/models/polyhaven/wooden_crate_01/` | [Wooden Crate 01](https://polyhaven.com/a/wooden_crate_01) | CC0 1.0 |
| `assets/models/polyhaven/street_lamp_01/` | [Street Lamp 01](https://polyhaven.com/a/street_lamp_01) | CC0 1.0 |
| `assets/models/polyhaven/trashbag/` | [Trashbag](https://polyhaven.com/a/trashbag) | CC0 1.0 |
| `assets/models/polyhaven/weed_plant_02/` | [Weed Plant 02](https://polyhaven.com/a/weed_plant_02) | CC0 1.0 |
| `assets/models/polyhaven/modular_urban_apartments_facade/` | [Modular Urban Apartments Facade](https://polyhaven.com/a/modular_urban_apartments_facade) | CC0 1.0 |

### 2K Scanned PBR Textures & Morning HDRI — [Poly Haven](https://polyhaven.com/) (CC0 1.0 Universal)
| Folder / File | Source Asset | Resolution | License |
|---|---|---|---|
| `assets/hdri/kloofendal_misty_morning_puresky_2k.hdr` | [Kloofendal Misty Morning (Pure Sky)](https://polyhaven.com/a/kloofendal_misty_morning_puresky) | 2K HDR | CC0 1.0 |
| `assets/textures/asphalt_02/` | [Asphalt 02](https://polyhaven.com/a/asphalt_02) | 2K | CC0 1.0 |
| `assets/textures/red_brick_03/` | [Red Brick 03](https://polyhaven.com/a/red_brick_03) | 2K | CC0 1.0 |
| `assets/textures/brick_moss_001/` | [Brick Moss 001](https://polyhaven.com/a/brick_moss_001) | 2K | CC0 1.0 |
| `assets/textures/rough_plaster_brick/` | [Rough Plaster Brick](https://polyhaven.com/a/rough_plaster_brick) | 2K | CC0 1.0 |
| `assets/textures/peeling_painted_wall/` | [Peeling Painted Wall](https://polyhaven.com/a/peeling_painted_wall) | 2K | CC0 1.0 |
| `assets/textures/old_wood_floor/` | [Old Wood Floor](https://polyhaven.com/a/old_wood_floor) | 2K | CC0 1.0 |
| `assets/textures/cracked_concrete/` | [Cracked Concrete](https://polyhaven.com/a/cracked_concrete) | 2K | CC0 1.0 |
| `assets/textures/corrugated_iron/` | [Corrugated Iron](https://polyhaven.com/a/corrugated_iron) | 2K | CC0 1.0 |
