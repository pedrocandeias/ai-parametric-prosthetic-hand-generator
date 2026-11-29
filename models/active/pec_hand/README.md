# PEC HAND (platform copy)

- `pechand.scad` — **unmodified** copy of `openscad/pechand.scad` from
  <https://github.com/pedrocandeias/pechand> (v0.40.1, commit `941e03b`). Do not edit it here.
- `pec_hand.scad` — the platform wrapper: canonical anthropometric parameters, derivation of
  PEC HAND's native measurements, and a print layout whose part groups can be shown one by one.

## Updating to a newer upstream version

1. Copy the new `openscad/pechand.scad` over `pechand.scad`.
2. Check that the wrapper still renders the same as upstream at the defaults
   (`openscad --backend Manifold -o a.off pec_hand.scad` against `pechand.scad`: the files
   must be identical).
3. If upstream changed a default, a reference dimension, `print_layout()` or the build-volume
   sum in its `assert()`s, update the `PW_REF_*` values, the overrides and the layout in the
   wrapper, and the `initial`/`min`/`max` values in `models/models-config.json`.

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
| `thumb_pos_x` | 2/3 of the palm length, kept on the knuckle block |
| `wrist_width`, `wrist_thick`, `forearm_sections`, `elbow_width`, `upper_sections` | native values × `wrist_circumference_mm / 155` |
| section distances, `act_deck_offset`, `servo_tray_offset` | native values + 1.5 × the growth of the wrist lug radius |
| `shoulder_cap_ap`, `shoulder_cap_depth` | native values × the wrist factor when it is above 1 |
| `elbow_dist` | `forearm_length_mm`, limited by the bed size |
| `build_volume` | `build_plate_mm` |
| `view`, `quality`, `drive` | `print_layout` / `exploded_view`, `export_quality`, `servo_drive` |

PEC HAND is an experimental bench prototype, not a medical device. Its repository has no
overall licence yet; it is included here by its author.
