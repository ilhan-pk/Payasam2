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

One graphics mode, built to run smoothly on low-end phones.

- Vulkan (Godot Mobile renderer), falling back to OpenGL.
- No live lights, shadows or screen effects. A cheap shader gives warm sun and cool
  shade, and ground shadows are painted once (`scripts/baker.gd`).
- Still parts are merged into few meshes to keep draw calls low.
- Back-face, frustum and occlusion culling; 60 fps cap; 3D resolution adapts.
- Separate APKs for 32-bit ARM, 64-bit ARM, x86 and x86_64. Android 7 or newer.

## Town

The town (`scripts/city.gd`) grows with your shop: temple, church and mosque skyline,
then street lamps and a cinema, a clock tower and your own hoarding, then festival lights.

## Run it

**Godot editor:** import `project.godot` and press Play. The mouse works as a finger.

**APK without a PC:** push the whole folder (including `.github`) to GitHub, open the
Actions tab, and download one APK from the finished build: `payasam-64bit-arm` for most phones,
`payasam-32bit-arm` for older ones, `payasam-x86` / `payasam-x86_64` for emulators.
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
