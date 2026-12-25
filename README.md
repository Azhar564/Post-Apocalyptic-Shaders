# Post-Apocalyptic Shaders

*Made with Claude Opus 5.6*

Hand-written HLSL shaders for Unity's Universal Render Pipeline (URP). They turn a clean, lived-in city into a stylized overgrown ruin, and one slider controls all of it.

![The city being reclaimed](Documentation~/growth.gif)

| Clean city | Grown |
|---|---|
| ![Clean city](Documentation~/clean.jpg) | ![Reclaimed city](Documentation~/reclaimed.jpg) |
| ![Trail bike in the grass](Documentation~/bike.jpg) | ![Dusk](Documentation~/dusk.jpg) |

[Download the full demo video](https://github.com/Azhar564/Post-Apocalyptic-Shaders/raw/main/Documentation~/demo.mp4) (1080p, 30 MB)

## Install

You need **Unity 6.3** (6000.3) or newer, a project that uses **URP**, and [Git](https://git-scm.com) on your computer.

1. In Unity, open **Window > Package Management > Package Manager**.
2. Click **+** and choose **Install package from git URL**.
3. Paste this address and click **Install**:

```
https://github.com/Azhar564/Post-Apocalyptic-Shaders.git
```

## Samples

Select the package in the Package Manager, open the **Samples** tab and click **Import**. Unity copies the sample to `Assets/Samples`. Open its scene and press Play.

| Sample | What it shows |
|---|---|
| **Overgrown City** | The demo film. The camera flies through the city while plants grow and facades collapse. About 240 MB. |
| **Material Showcase** | Every material on a sphere, ageing from new to overgrown. |

The buttons in the top right corner switch between **Medium** and **High** quality. They use the URP assets from this package while you play, and give your project its own settings back afterwards.

![Material showcase](Documentation~/showcase.jpg)

## What is in the package

| Folder | Contents |
|---|---|
| `Shaders` | The shaders and their shared code |
| `Materials`, `Textures` | Ready-made materials: concrete, car paint, rust, ivy, leaves, grass, water, sky and more |
| `Runtime` | The scripts that drive the shaders |
| `Settings` | URP assets for High and Medium quality, their renderers and a post-processing profile |
| `Prefabs` | God rays and the quality buttons |

Packages are read-only. To change a material, copy it into your `Assets` folder first.

### Shaders

| Shader | What it does |
|---|---|
| `Ruin` | Buildings, vehicles, props and rubble. Peeling paint, rain streaks, rust, cracks and moss are painted from noise at world positions, so no extra textures or UVs are needed. Windows reflect the sky and shatter. |
| `Foliage` | Ivy, tree leaves and flowers. One quad per leaf clump that always faces the camera, with one light value per clump for a brush-dab look. |
| `Grass` | Blades that take their colour from the ground below them and sway in the wind. |
| `Ground` | Asphalt, road paint, cracks, moss, soil and wet areas. The road markings are drawn for the demo's crossing. |
| `Water` | Rising flood water with ripples and a planar mirror. |
| `Waterfall` | Water running out of broken buildings. |
| `Sky`, `Cloud` | Gradient sky and painted, relightable clouds. |
| `GodRays` | Screen-space light shafts, drawn only when the camera faces the sun. |
| `Motes` | Soft particles: pollen, mist, petals, dust and glass shards. |
| `Bird` | Birds that circle and flap in the vertex shader. |

| Shared code | Contents |
|---|---|
| `Overgrown.hlsl` | Toon lighting, tinted shadows, cloud shadows, aerial haze, wind and growth |
| `Weathering.hlsl` | Paint, streaks, rust, cracks and moss, one function each |
| `Glass.hlsl` | Window panes |
| `Detail.hlsl` | Thins plants out with distance, in step with their LOD Groups |

## Use it in your own scene

1. Add a **City Mood** component to an empty object. Give it your directional light as **Sun** and the package's `Noise` texture as **Noise**.
2. Put a material from the package on your model, or make a new one with the `Overgrown/Ruin` shader and set **Moss**, **Rust** and **Grime**.
3. Drag **Overgrowth** from 0 (still in use) to 1 (fully overgrown), and **Dusk** from 0 (blue noon) to 1 (pink dusk).

- The colours of both moods are in **Noon** and **Evening**. The samples have finished values you can copy.
- City Mood takes over the sun light. Change its angle, colour and brightness in **Noon** and **Evening**, not on the light itself.
- Add `WeatheringAnchor` to objects that move, so that their rust moves with them.
- `Foliage` and `Grass` need meshes built for them. The vertex data they expect is described at the top of `Foliage.hlsl` and `Grass.hlsl`.
- For the exact look of the samples outside Play mode and in your builds, assign `High_RPAsset` or `Medium_RPAsset` in **Project Settings > Quality**.

## What it can't do

- **Only the sun lights the scene.** Street lamps, torches and other lights you add don't light up these materials. Baked lighting and Unity's fog don't show on them either. The shaders have their own haze instead of fog.
- **It is not made for VR.** The picture can be wrong or missing in one eye.
- **It has only been tested on Linux.** It should also work on Windows, but this version has not been tried there yet. Please open an issue if something looks wrong.

## Quality

| | High | Medium |
|---|---|---|
| Resolution | 100% | 80%, upscaled with FSR |
| Edge smoothing | MSAA 2x | FXAA |
| Distant plants (LOD Bias) | 2 | 1.2 |

## Credits and licence

The code, shaders, city, plants and textures are released under the [MIT licence](LICENSE.md). The free vehicle models in the city sample are credited in [Third Party Notices](Third%20Party%20Notices.md).
