# PEC HAND (platform copy)

- `pechand.scad` — **unmodified** copy of `openscad/pechand.scad` from
  <https://github.com/pedrocandeias/pechand>. Do not edit it here. Which upstream version it is
  (version, commit, SHA-256) is recorded in `upstream.json`, written by the sync script.
- `pec_hand.scad` — the platform wrapper: canonical anthropometric parameters, derivation of
  PEC HAND's native measurements, and a print layout whose part groups can be shown one by one.

## Checking for and bringing in a newer upstream version

```bash
npm run pechand:check                               # is GitHub main newer than this copy? (exit 1 = yes)
node scripts/pechand-sync.js check --local          # same, against a local clone (../pechand or $PECHAND_DIR)
node scripts/pechand-sync.js update --dry-run       # verify the new file, change nothing
npm run pechand:update                              # verify, copy, record in upstream.json
npm run pechand:verify                              # verify the copy that is already here
```

`update` only copies the new file if it passes (needs the OpenSCAD CLI: `openscad` on PATH or
`$OPENSCAD`):

1. the wrapper at its defaults renders exactly what upstream renders at its defaults;
2. every numeric parameter builds at its minimum and maximum in the four arm variants;
3. it reports when upstream `print_layout()` or `part_print()` changed, because the wrapper
   carries its own `print_layout()` with the same part positions.

If it fails, upstream changed a default, a reference dimension or an `assert()`: adapt the
`PW_REF_*` values, the overrides and the layout in the wrapper, and the `initial`/`min`/`max`
values in `models/models-config.json` (`update --force` copies the file anyway to work on it).
After an update: CHANGELOG entry, version bump, commit and deploy.

## What the wrapper derives

| Native variable | From |
|---|---|
| `palm_width` | `palm_breadth_mm` |
| `palm_len` | `palm_length_mm` |
| `finger_width`, `thumb_width` | native widths × `palm_breadth_mm / 72` |
| `finger_thick`, `thumb_thick`, `palm_thick` | native values × a factor between 0.98 and `palm_breadth_mm / 72`, limited by the shortest phalanx |
| `finger_prox_len`, `thumb_prox_len` | `*_base_length_mm`, or the native share of `*_finger_length_mm` when 0 |
| `finger_dist_len`, `thumb_dist_len` | total length minus the proximal length |
| `stump_len` | `residual_palm_length_mm`, limited by the palm length |
| `thumb_pos_x` | 38/90 of the palm length (upstream's own automatic fit), between the wrist lug and the knuckles |
| `thumb_standoff` | native 10 mm, or the thumb's hinge radius + 2 mm when larger (at most 18) |
| `wrist_width`, `wrist_thick`, `forearm_sections`, `elbow_width`, `upper_sections` | native values × `wrist_circumference_mm / 155` |
| section distances, `act_deck_offset`, `servo_tray_offset` | native values + 1.5 × the growth of the wrist lug radius |
| `shoulder_cap_ap`, `shoulder_cap_depth` | native values (180 / 147 mm) × the wrist factor, or the hand factor, when above 1 |
| `palm_cover_col` | `color_palm_cover` (upstream paints the two TPU plates with this value) |
| `elbow_dist` | `forearm_length_mm`, limited by the bed size |
| `build_volume` | `build_plate_mm` |
| `view`, `quality`, `drive` | `print_layout` / `exploded_view`, `export_quality`, `servo_drive` |

PEC HAND is an experimental bench prototype, not a medical device. Its repository has no
overall licence yet; it is included here by its author.

## Colours

Upstream colours its parts with fixed colour names (`color("BurlyWood")`…). The wrapper defines
its own `color()` module, which takes the place of the built-in one for every call in
`pec_hand.scad` and `pechand.scad`, and `pw_col()` maps those names to the `color_*` parameters;
other colours pass through. The built-in `color()` is reached through `pw_paint()` in
`pec_hand_paint.scad`, loaded with `use<>` (a used file still sees the built-in). Two upstream
parts that share a colour name share a parameter (e.g. all proximal segments). If upstream
renames a colour, `npm run pechand:verify` reports it; update `pw_col()`.

## Shoulder variant (since upstream 0.50)

The shoulder variant's forearm houses the servos, board and cell in one piece of fixed
size. The wrapper therefore keeps its forearm and upper arm at the native size (no residual
arm to fit; `wrist_circumference_mm` is not used), raises the forearm to at least 175 mm,
grows the cap depth with the hand, and stops on a bed under 218 mm with a plain
"PEC HAND (platform): …" message. `npm run pechand:verify` compares defaults and the print
layout with upstream in every variant (and with the servo pod).

## Wrist circumference (since upstream 0.66)

The 0.66 thumb needs more tendon travel (18.7 mm at the defaults), so in the wrist-powered
variant the wrist must be at least about 148 mm for the native hand, and more for a larger one
(170 mm for a 90–110 mm palm). The platform minimum is 150 mm, and the notes, help and AI
guidance state the rule "at least 150 mm and about 1.9 × the palm width". The range check in
`npm run pechand:verify` counts a refusal that breaks this stated rule as expected.

## PEC HAND 2.0

`models/active/pec_hand_v2/` holds the experimental PEC HAND 2.0: upstream `pechandv2.scad`
(unmodified) and `pec_hand_v2.scad`, a copy of this wrapper (include, knuckle sweep 5° and the
elastic-cord caps group differ). Update and check it with `npm run pechandv2:check`,
`pechandv2:update` and `pechandv2:verify`. A change to this wrapper's derivations belongs in both.
