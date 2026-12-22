# Ocean

A Roblox ocean with waves that match on every client, objects that float on them, and a boat you can drive.

**[Play it on Roblox](https://www.roblox.com/games/130568570279728/Ocean-system-test)**

![Realistic ocean](docs/ocean.gif)

Full videos: [realistic](docs/realistic.mp4) · [cartoon](docs/cartoon.mp4)

| Boat and wake | Cartoon look |
|---|---|
| ![Boat with its wake](docs/boat.gif) | ![Boat in the cartoon look](docs/cartoon.gif) |

## Features
- **Synced waves without networking.** Server and clients calculate the same Gerstner waves from the server clock.
- **Detail where it matters.** An `EditableMesh` follows the camera, with small cells up close and larger ones further away that update less often.
- **Three quality levels**, picked from the measured frame time.
- **Buoyancy** for any tagged part or model, using the same wave function as the visible water.
- **Drivable boat**, simulated by its driver so steering has no input delay.
- **Foam wake** that bends with the boat and rides the waves.
- **Realistic and cartoon looks**, each one a settings file and its materials.

## How it works
**Finding the water height.** Gerstner waves push points sideways as well as up, so the height at a position can't be read directly. [`Waves`](src/replicatedstorage/Shared/World/Ocean/Waves.luau) searches for the point that ends up there. It matches the drawn surface to within 0.05 studs.

**Hiding the delay.** Players see objects moved by the server slightly late, which made them float on waves that had already passed. [`BuoyancyService`](src/server/Server/Services/World/Buoyancy/BuoyancyService.luau) floats them on the waves players will see by the time the movement arrives.

**Drawing the wake.** A `Trail` stays where it was drawn, so waves would cut through it. [`BoatWake`](src/replicatedstorage/Client/Vehicles/Helpers/BoatWake.luau) is a strip of mesh moved by the same waves as the water.

## Performance
Script time per frame, measured on a desktop PC:

| Part | Time |
|---|---|
| Ocean, High | 0.9 ms |
| Ocean, Medium | 0.65 ms |
| Ocean, Low | 0.2 ms |
| Each boat wake | 0.36 ms |

## Structure
```
src/replicatedfirst       client entry point
src/replicatedstorage
  Client/<Area>           controllers and their helpers
  Shared/<Area>           code used by both sides
  Shared/Definitions      settings for boats, floats, sea states, looks and qualities
src/server/Server
  Core                    server entry point
  Services/<Area>
```

## Setup
```
rokit install
rojo serve
```
The materials (`ReplicatedStorage.Assets.Ocean`), the boat model and the lighting are in the place file, which isn't in this repository. "Allow Mesh / Image APIs" has to be on in the game settings.

## Usage
Attributes on Workspace change the ocean while playing:

| Attribute | Values |
|---|---|
| `OceanLook` | `Realistic`, `Cartoon` |
| `OceanQuality` | `Auto`, `Low`, `Medium`, `High` |
| `OceanFaceted` | `true`, `false` |

The waves come from a sea state in `Definitions/World/SeaStates`, chosen in [`Ocean`](src/replicatedstorage/Shared/World/Ocean/Ocean.luau). The game uses `Moderate`, and the cartoon video was recorded with `Calm`.

To make something float, tag it `Floater` and set its `FloatId` attribute to a module in `Definitions/World/Floats`. Boats use `Boat` and `BoatId`.

## Lint
```
selene generate-roblox-std
selene src
```
