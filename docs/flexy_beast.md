# Flexy Beast — Integration Notes

This document explains how the Flexy Beast prosthetic hand design was integrated into the AI Parametric Prosthetic Hand Generator platform. It covers the source design, what was built, the anthropometric parameter mapping, and the conversion decisions made.

---

## 1. Source Design

The **Flexy Beast** is a wrist-powered prosthetic hand for the [e-NABLE Project](http://enablingthefuture.org), designed by [daprice](https://github.com/daprice/Flexy-Beast) and released under CC BY-SA 4.0. It is a mashup of the [Parametric Cyborg Beast](http://www.thingiverse.com/thing:320173) (MakerBlock) and the [Flexy Hand](http://www.thingiverse.com/thing:380665) (Steve Wood / Gyrobot).

Its key contribution over the Cyborg Beast is replacing Chicago screws and elastics with **flexible joints** (Filaflex inserts or cast silicone) that snap into slots cut into the knuckle blocks. This makes the hand lighter, cheaper, and easier to assemble. Optional silicone finger-pad hollows in the fingertips improve grip.

### Source files

The upstream [Flexy Beast repository](https://www.thingiverse.com/thing:380665) (by daprice) has the following structure:

```
src/
  config.scad                   — sizing variables and scale factors
  assembly.scad                 — hand layout (calls top-level modules)
  parts/
    palm.scad                   — palm body, knuckle blocks, wrist hinges
    thumb_tip.scad              — distal thumb phalanx
    finger_tip_mold.scad        — mold for casting silicone finger pads
    util/
      finger_base.scad          — proximal finger segment module
      finger_mid.scad           — middle finger segment module
      finger_tip.scad           — distal finger segment modules
      thermoform.scad           — thermoformable mesh for palm interior
stl/                            — pre-rendered STL exports (not used)
```

All geometry in `src/` is native OpenSCAD — no STL imports anywhere in the source tree.

---

## 2. Approach: Self-Contained Single File

The upstream source is split across seven SCAD files. Each non-assembly file begins with `include <path/to/config.scad>` to pull in the sizing variables, and each file also has a top-level geometry call (so it renders as a stand-alone part in OpenSCAD's customizer). This structure creates two problems for integration:

1. **Include path collision.** The WASM virtual filesystem is flat — all files end up at the root with no subdirectory structure. The relative `include <../../config.scad>` paths inside `src/parts/util/` would be unresolvable.

2. **Top-level calls.** Each source file renders geometry at the top level, so `use<>`ing them from a master file would silently inherit unwanted top-level renders.

Rather than patching all include paths and stripping all top-level calls across seven files, all geometry was consolidated into a **single self-contained file**:

```
models/active/flexy_beast/flexy_beast.scad
```

This file has no external dependencies and requires no entries in the `"dependencies"` array of `models-config.json`.

---

## 3. What Was Built

`flexy_beast.scad` inlines all module definitions from the upstream source files in the following order:

| Upstream file | Modules inlined |
|---|---|
| `assembly.scad` | `handlayout`, `fingerlayout`, `thumbmid` |
| `parts/palm.scad` | `cyborgbeastpalm`, `cyborgthumbsolid`, `cyborgbeast07palminsidespace`, `hardwarecutouts`, `knuckleblock`, `cyborgbeast07palm` |
| `parts/util/finger_base.scad` | `fingerbase`, `fingerhardwarecutouts`, `fingerbasesolid` |
| `parts/util/finger_mid.scad` | `fingermid` |
| `parts/util/finger_tip.scad` | `fingertip_curved_solid`, `fingertip_solid`, `fingertip_pad`, `fingertip` |
| `parts/thumb_tip.scad` | `thumbtip` |
| `parts/util/thermoform.scad` | `thermoform_mesh` |

`finger_tip_mold.scad` (the silicone casting mold) is not inlined — it is a separate print utility, not part of the hand assembly.

The top-level call is:

```openscad
mirror([mirrored ? 1 : 0, 0, 0])
    handlayout();
```

---

## 4. Conversion Patches

### 4.1 `fingerlayout` parameter-name bug

In the upstream `assembly.scad`, the assembly module passes a named argument `lengthMult` that does not match the module signature:

```openscad
// upstream — module signature and call site disagree
module fingerlayout(length=0) {
    fingertip_curved_solid(length = 17*lengthMult*fingerLength, ...);
    fingerbase(length = 20*lengthMult*fingerLength);
}

fingerlayout(lengthMult=indexProp*fingerLength);  // named arg ignored
```

In OpenSCAD, named arguments that do not match a parameter name are silently ignored. Inside the module body, `lengthMult` would resolve to an undefined variable (effectively `undef`), so the `length` expressions involving it would also be `undef`. The geometry still renders because OpenSCAD degrades gracefully on `undef` arithmetic, but all fingers are rendered at the same default size regardless of the `indexProp` / `ringProp` / `pinkyProp` values.

The fix renames the parameter to match what the body uses:

```openscad
// fixed
module fingerlayout(lengthMult = 1) {
    fingertip_curved_solid(length = 17*lengthMult, ...);
    fingerbase(length = 20*lengthMult);
}
```

Note that `fingerLength` is also removed from inside the expressions — it had been applied twice (once in the call site, once inside), which compounded the scaling. With the fix, the call site passes the already-multiplied value:

```openscad
fingerlayout(indexProp * fingerLength);
```

### 4.2 Deprecated `assign` construct

The upstream `fingertip_pad` module uses `assign($fn=16)` to temporarily override `$fn` for smoother cylinders:

```openscad
assign($fn=16) difference() { ... }   // assign removed in OpenSCAD 2019
```

Modern OpenSCAD (2019+) silently ignores unknown module calls, so `assign` is treated as a no-op. The `$fn` override is lost, but the geometry still renders. The conversion replaces `assign($fn=16) difference()` with a plain `difference()`. The affected cylinders are small silicone-pad attachment features where the resolution difference is not meaningful.

### 4.3 Stray `pad` named argument

Inside `fingertip_pad`, a call to `fingertip()` included `pad=false`:

```openscad
fingertip(length, pad=false, proximalHole=false, cutout=false);
```

The `fingertip` module does not declare a `pad` parameter, so the argument is silently ignored. The conversion removes it to eliminate the OpenSCAD customizer warning.

---

## 5. Anthropometric Parameter Mapping

### Scale factor derivation

The Flexy Beast inherits the Cyborg Beast sizing guide:

> Measure the knuckle width of the non-affected hand in mm. Add 5, then divide by 55.

In the upstream `config.scad`, the user sets `xScaleFactor`, `yScaleFactor`, and `zScaleFactor` manually to that computed value. In the platform integration, `palm_breadth_mm` is the input and the scale is derived automatically:

```openscad
xScaleFactor = (palm_breadth_mm + 5) / 55;
yScaleFactor = xScaleFactor;
zScaleFactor = xScaleFactor;
```

At the default `palm_breadth_mm = 83`, the scale is `(83 + 5) / 55 = 1.6`. The upstream defaults were 1.5 (x, y) and 1.6 (z); the platform uses a single isotropic scale because non-uniform scaling of the palm body distorts the cylindrical string-channel geometry.

The reference point for the formula is the **unscaled palm geometry**: the four finger positions in `hardwarecutouts` are at `i*7` for `i = [-3, -1, 1, 3]`, giving a knuckle span of 42 mm plus half a knuckle width on each side (`knuckleW/2 = 4.75` mm), for an unscaled total of ~51.5 mm. Multiplied by `xScaleFactor = 1.6`, this gives ~82.4 mm — approximately matching `palm_breadth_mm = 83`. The `+5` padding in the formula accounts for clearance so the user's hand fits inside the palm socket.

### Finger length derivation

Each finger is two printed segments joined to the palm and to each other by the TPU
flexy joints: the **base** `fingerbase(20·lm)` (proximal phalanx) and the **tip**
`fingertip_curved_solid(17·lm)` (middle + distal phalanx, ending in the curved
fingertip). Both are scaled by `s = xScaleFactor`; `lm` is the per-finger segment-length
lever. The input is the anatomical MCP-crease-to-tip length, so the model drives the
printed reach from the MCP joint (the middle of the MCP joint gap, where the finger
bends) to the fingertip, measured straight on the printed parts with OpenSCAD:

```
reach = h_gap/2 + 20·lm·s  (base)  + h_gap  (PIP gap)  + 17·lm·s + cap(s)  (tip)
      = 37·lm·s + cap(s) + 1.5·h_gap
cap(s) = 19.81·s − 0.29      (the curved fingertip: fixed length, scales with s only)
```

and inverts it per finger (`fl_lm()` in `flexy_beast.scad`). The measured reach matches
the input to within 0.2 mm.

**Until v18.1.0** the model used `fingerLength = middle / (37·s)` with per-finger
proportions `index / middle` etc., i.e. it took the reach as `37·lm·s` and left out the
fingertip and the joint gaps. Printed fingers were `20·s + 3` mm too long: a 65 mm
pinky on a 90 mm palm printed at 103 mm, a 84 mm middle finger at 122 mm.

**Minimum length.** The fingertip is fixed, so a finger can only be shortened through
its segments, and the base must still hold its two joint bores (bore centres
`jointDia + 2` mm apart): `20·lm·s ≥ 2·h_bore_x + jointDia + 2`. Shorter requests print
at that minimum, `finger_min_reach_mm` (≈ 30 + 20·s mm with 5 mm joints,
37 + 20·s with 7 mm joints; e.g. 71 mm on a 90 mm palm with 7 mm joints). The model
echoes the printed reach of every digit and the minimum.

**Thumb.** `fingerbase(20·lm)` + `thumbtip()`. The thumb tip is clipped by a fixed
cylinder in `fingertip()`, so its length is a measured table `FL_THUMB_CAP` over `s`
(22·s up to s ≈ 1.64, then flattening to 42.5 mm at s = 2.09), and the thumb reach is
`20·lm·s + thumb_cap(s) + 1.5·h_gap`, with the same minimum lever.

### Parameter table

| Platform parameter | Config variable | Derivation | Active / stored |
|---|---|---|---|
| `palm_breadth_mm` | `xScaleFactor` | `(palm_breadth_mm + 5) / 55` | Active — drives all dimensions uniformly |
| `middle_finger_length_mm` | `middleLM` | `fl_lm(middle)` — inverse of the measured reach | Active — printed middle finger reach |
| `index_finger_length_mm` | `indexLM` | `fl_lm(index)` | Active — printed index reach |
| `ring_finger_length_mm` | `ringLM` | `fl_lm(ring)` | Active — printed ring reach |
| `pinky_finger_length_mm` | `pinkyLM` | `fl_lm(pinky)` | Active — printed pinky reach |
| `thumb_length_mm` | `thumbLM` | `fl_thumb_lm(thumb)` | Active — printed thumb reach |
| `palm_length_mm` | — | Not used | Not mapped — palm must scale isotropically |
| `palm_thickness_mm` | — | Not used | Not mapped — palm must scale isotropically |

`palm_length_mm` and `palm_thickness_mm` are not represented as parameters because the Flexy Beast palm geometry is not designed for independent X/Y/Z scaling: the string channels, joint slots, and knuckle cutouts are routed at angles that assume isotropic scale. Separate length or thickness inputs would distort these features.

### Validation

An end-to-end simulation (real `/edit` flow: AI sizing → STL export, then `trimesh`
measurement of every exported part) confirms the mapping above holds in the produced
geometry. Across child/woman/man/default configs the palm length scales **linearly**
with `palm_breadth_mm` (length / breadth ≈ **1.49–1.52**, constant), and each finger
part scales with its `*_finger_length_mm` input. Sized to the same hand, the part
envelopes also match the daprice 160 % demo STLs to within ~1 % on the palm. Full
prompts, AI-applied parameters and per-part dimensions:
[`docs/flexy-beast-ai-sim/`](flexy-beast-ai-sim/flexy-beast_ai-sizing-dimensional-report_2026-06-28.md).

The same run surfaced (and the platform then fixed, v14.16.0) a grounding-matcher bug
that had been anchoring every patient on a male population profile regardless of the
described sex/age — see `docs/ai_anthropometric_validation.md` §2.4. Flexy Beast is a
consumer of that grounding path, so the fix improves its sizing for women and children.

---

## 6. Hardware Parameters

Two hardware parameters are exposed that have no analogue in the other platform models:

**`joint_dia`** (default 7 mm) — diameter of the cylindrical hole cut into each knuckle block and thumb joint to accept the flexy joint insert. The upstream documentation recommends reducing this to 5 mm for smaller children's hands to prevent the joint from tearing through the printed plastic.

**`joint_thick`** (default 4 mm) — thickness of the slot cut through the top of each knuckle block. This must match the thickness of the flexy joint material being used (Filaflex rod or cast silicone). Reducing to 2 mm is recommended alongside reducing `joint_dia` for small hands.

---

## 7. Finger Pad Hollows

The `finger_pads` parameter (default `true`) controls whether the fingertip modules hollow the dorsal face of each fingertip to accept a cast or printed flexible pad. When `true`, `fingertip_curved_solid` and `thumbtip` call `fingertip_pad()` internally to subtract the hollow shape.

The pad cavity includes two small cylindrical retention pegs and a groove around the perimeter that grip a flexible silicone pad by compression. Pads can be:
- Cast in silicone using `finger_tip_mold.scad` from the upstream source (not included in the platform model — render separately from the upstream files).
- Printed directly in flexible filament using the same mold with `padPositive = true`.

Setting `finger_pads = false` produces solid fingertips suitable for dry-finger use or when pads are not needed.

---

## 8. Thermoform Mesh

The `show_thermoform` parameter (default `true`) renders a perforated mesh inside the palm socket. The mesh is intended to be printed in PLA and then heat-formed directly to the patient's residual limb for a custom fit.

The mesh is generated by `thermoform_mesh()` clipped to the palm interior void (`cyborgbeast07palminsidespace()`). The hole pattern uses 1.75 × 5.5 mm oval cutouts on a staggered grid, leaving enough material for structural integrity while allowing air circulation.

For patients with sensitive skin or where a thermoformed fit is not needed, disabling `show_thermoform` renders a solid palm socket interior.

---

## 9. Flexy Joints (Finger Hinges)

The Flexy Beast's defining feature is that flexible connector pieces — the **flexy
joints** — replace the Cyborg Beast's Chicago screws and elastics. The upstream BOM
lists **10× Flexy Joint** (two per finger and two for the thumb: one at each MCP
knuckle and one at each base↔tip joint). A separate reconstruction,
`Finger_Hinge_Plate.scad`, held those connectors as a fixed print plate whose
dogbone/eyelet outlines were traced from an STL — geometry that could not follow the
hand's parameters.

That plate is now **generated parametrically inside `flexy_beast.scad`** instead of
imported. A single `flexy_joint()` module builds the solid dogbone — two lobes joined
by a thin flexing bar. Each joint hole in the hand is a bore (`jointDia`) crossed by a
slot (`jointThick`) that runs out through the end of the segment: a lobe slides
sideways into each bore and the bar sits in the two slots, so the joint alone holds the
segments together. There is no pin — the lobes are the pins.

```openscad
h_clear  = 0.1;                                    // fit clearance
h_gap    = 2.5;                                    // segment-end gap left to flex
h_bore_x = 7 - 15/jointDia - 0.25;                 // bore centre from the segment end
h_lobe_r = (jointDia*cos(180/(fn/2)) - h_clear)/2; // lobe = bore − clearance, to the
                                                   // flats of the 16-sided palm bores
h_web_t  = jointThick - h_clear;                   // bar = slot − clearance
h_len    = knuckleW * xScaleFactor;                // fills the slot width
h_span   = 2 * h_bore_x + h_gap;                   // lobe centre-to-centre = bore-to-bore
h_bore   = 0;                                      // solid lobes
```

For `joint_dia 5 / joint_thick 2` this gives lobes Ø4.80, bar 1.90 and 10 mm between
lobe centres — the original `Finger_Hinge_Plate` (Ø4.98, 1.98, 10 mm). The bores are
drilled unscaled, so the span does not follow the hand scale.

> **v17.8.0.** Earlier versions used ring-shaped lobes (Ø `jointDia + 2.4` with a
> `jointDia` bore) and a span of `8 × xScaleFactor`: the lobes were wider than the bore
> they had to enter, so the printed joints could not be fitted. Checked after the
> change: no interference in the finger bores, the palm MCP bores or the palm thumb
> bore, for `joint_dia` 5 and 7. The palm thumb bore was a fixed Ø7 and is now
> `joint_dia`. Known preview limitation: in the assembled view the thumb pose puts the
> thumb's MCP joint slightly off the palm thumb bore, and the thumb tip is placed at a
> fixed offset; the printed parts fit (lobe in bore, bar in slot: 0 mm³ interference).

**Placement.** The connectors are positioned at the exact bores drilled by
`fingerhardwarecutouts`, in the finger's own frame:

- Each finger emits its two joints from inside `fingerlayout(hinge=true)`, so they
  inherit the finger's assembled pose and length scaling (the PIP joint slides along
  the finger as `*_finger_length_mm` changes).
- The thumb emits its two from `thumb_hinges()` inside the thumb group frame.
- Each connector is oriented (`rotate([90,90,0])`) so its **lobe axis runs across the
  finger width** — coaxial with the bore the palm/finger knuckles are drilled with —
  its span runs along the finger length and its thin flexing web faces dorsally. One
  lobe is seated on the segment's own bore and the other reaches into the
  neighbouring segment (MCP → toward the palm knuckle, PIP → toward the fingertip),
  so the dogbone bridges the joint gap the way the printed flexible part does.
- In `print_layout`, `hinge_plate()` lays all ten connectors flat in a grid — a
  single printable unit for flexible filament (Filaflex/TPU).

**Controls.** `show_hinges` (default on) toggles the connectors; `color_hinge` sets
their preview/3MF colour. A dedicated **Flexy joints (plate)** part (`show_hinges`
toggle) exports the whole plate on its own; because it is one printable unit it emits
all ten connectors regardless of which finger toggles are set.

## 10. Attribution

Original design: **Flexy Beast** by daprice, https://github.com/daprice/Flexy-Beast, licensed CC BY-SA 4.0.

Based on:
- Parametric Cyborg Beast by MakerBlock, https://www.thingiverse.com/thing:320173
- Flexy Hand by Steve Wood / Gyrobot, https://www.thingiverse.com/thing:380665
