# Belgian Signals – Belgische seinen (Transport Fever 3)

Source of the mod **brs_belgian_signals** (repository `BRS_Belgian_Signals`), published on mod.io:
https://mod.io/g/transportfever3/m/belgian-signals

Belgian railway signals (Infrabel style) for Transport Fever 3: main stop signal, distant
signal, small stop signal and simplified stop signal, with automatic Belgian aspects (red at
rest, double yellow, green, green-yellow with speed figure, dead-end U, red + white), a lamp
engine that follows the game's own train routing, and a 40/100 km/h enforcement where the
Belgian rules ask for it. Full description, in Dutch, in [`readme.md`](readme.md).

## Layout

| Path | What |
|---|---|
| `mod.json`, `strings.json`, `_metadata/` | mod definition, texts (en/nl/fr), mod.io metadata |
| `content/infrastructure/brs_signal/` | the four signal constructions: `con/` (construction scripts), `mdl/`, `msh/`, `mtl/`, `tex/` |
| `content/game_mechanics/brs_engine/brs_engine.script.lua` | the engine: reads train paths, works out every aspect, drives the lamps, holds trains to 40/100 km/h |
| `readme.md` | player documentation (Dutch) |
| `license.txt` | licence |

## Installing from source

Copy the repository folder as `brs_belgian_signals` into your Transport Fever 3 mods folder
(Steam: `...\Transport Fever 3\mods\`) or the staging area of the mod uploader. The `revision`
in `mod.json` must be higher than the mod.io version if you want the game to prefer it.

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md). Changes are welcome as pull requests; the author
alone publishes the mod. The rules of the Belgian signalling were supplied by Alex – thanks.

## Licence

See [`license.txt`](license.txt): all rights reserved, with permission to modify the source for
pull requests to this repository.
