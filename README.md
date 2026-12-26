# Payasam Simulator 2 (പായസം Simulator)

A first person, 3D Kerala payasam shop game for Android, made with Godot 4 (4.4 or newer). Landscape.

## Controls

| Action | How |
|---|---|
| Walk | Drag on the lower left of the screen |
| Look around | Drag anywhere else |
| Cook or stir | Tap a pot, or its button at the bottom |
| Serve | Tap a customer or their order bubble |
| Banana / pappadam order | Tap പഴം or പപ്പടം first, then the customer |
| Crow or cow | Tap it |

## The game

- Six payasams and four shop sizes, from under the bridge to the Payasam Kottaram.
- Each day has a serving goal with a bonus. Every 5th day is Onam, and Maveli visits.
- Events: KSRTC bus rush, crow, cow, elephant, rain, power cut, wedding orders.

## Graphics

- Vulkan (Godot Mobile renderer), falling back to OpenGL on phones without it.
- Procedural dirt, rust, tar and normal maps (`scripts/kit.gd`, `shaders/surface.gdshader`).
- Low golden-hour sun made from a spotlight, filtered soft shadows, wet road,
  ACES tone mapping, colour grade, vignette and film grain.
- Ambient occlusion is painted by the shader and contact shadows, because the
  Mobile renderer has no screen-space AO.
- Baked lighting (`scripts/baker.gd`): ground shadows and dark corners are computed
  once when the town is built. Fast mode shows the baked sun shadows.
- Culling: back faces, frustum (the town is merged per map cell) and occlusion
  (64-bit ARM phones).
- 60 fps cap, and the 3D resolution drops a little when the phone struggles.
- The **HD / Fast** button turns off shadows, glow and reflections for slower phones.

## Town

The town (`scripts/city.gd`) grows with your shop: temple, church and mosque skyline,
then street lamps and a cinema, a clock tower and your own hoarding, then festival lights.

## Run it

**Godot editor:** import `project.godot` and press Play. The mouse works as a finger.

**APK without a PC:** push the whole folder (including `.github`) to GitHub, open the
Actions tab, and download `payasam-simulator-apk` from the finished build.
Uninstall any earlier APK first. Builds are signed with a new key each time unless
you add the keystore secrets described in `.github/workflows/android.yml`.

## Edit it

- `scripts/data.gd`: prices, costs, customers, dialogue
- `scripts/game.gd`: rules, days, events, saving
- `scripts/world.gd`: street, shop, camera
- `scripts/models.gd`: people, animals, vehicles
- `scripts/overlay.gd`: touch controls and order bubbles
- `scripts/main.gd`: HUD and menus
- `tests/smoke.gd`: headless run through every stage and event

Font: GNU FreeFont (see `assets/FONT_LICENSE.txt`).
