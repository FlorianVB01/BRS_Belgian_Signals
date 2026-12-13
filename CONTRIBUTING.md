# Contributing / Bijdragen

**EN** — Changes are welcome as pull requests. Please keep these rules, they come from hard
lessons with Transport Fever 3:

- Never reorder or remove existing `values` of a param in `mod.json` or a construction script:
  the game stores the chosen index, so every placed signal would change.
- Never add or remove `edgeModels`/`models` of an existing construction: the game does not
  re-run `updateFn` for signals already placed. Change the *contents* of a model instead.
- Keep every material with both `_albedo` and `_mga` textures, power-of-two sizes, and the
  coarsest LOD of a model under 256 KB (mod.io validation rejects the upload otherwise).
- No globals in scripts (`local` everything); the game runs several copies of the engine script.
- Bump `revision` in `mod.json` and `VERSION` in `brs_engine.script.lua` together; a version
  change resets the saved per-signal state (see the version hook near the end of the engine).
- Strings go in `strings.json` in all three languages (en, nl, fr).
- Test in game with a save that already contains signals, not only with freshly placed ones.
- Do not publish your own build of the mod on mod.io or elsewhere; see `license.txt`.

**NL** — Wijzigingen zijn welkom als pull request. Hou je aan de regels hierboven: nooit
bestaande paramwaarden herordenen, nooit edgeModels van een bestaande constructie toevoegen of
verwijderen, texturen in machten van 2 met `_albedo` én `_mga`, geen globals, revisie en
VERSION samen verhogen, strings in en/nl/fr, testen met een bestaande savegame. Publiceer geen
eigen versie van de mod; zie `license.txt`.
