/*
 * PEC HAND 2.0 (in development) — platform wrapper
 *
 * PEC HAND (Pedro Candeias, https://github.com/pedrocandeias/pechand) is a
 * parametric, body-powered, tendon-driven upper-limb prosthesis prototype
 * written from scratch in OpenSCAD. PEC HAND 2.0 keeps the mechanics of the
 * reference model and changes what the hand looks like (no openings, covered
 * joints, nails, rounded fingers, turned thumb). Upstream calls it work in
 * progress: its parameters and parts may still change.
 * `pechandv2.scad` next to this file is an UNMODIFIED copy of the upstream
 * file; this wrapper (a copy of the PEC HAND wrapper, models/active/pec_hand)
 * only
 *   1. exposes the platform's canonical anthropometric parameters
 *      (palm_breadth_mm, *_finger_length_mm, wrist_circumference_mm, ...),
 *   2. derives PEC HAND's native measurements from them, keeping the
 *      dimensional relationships its assert()s require, and
 *   3. replaces the print layout by one that can show a single group of parts
 *      (per-part export).
 *
 * EXPERIMENTAL BENCH PROTOTYPE. Not a medical device. Nothing here has been
 * fitted, load-tested or clinically assessed.
 *
 * How the override works: canonical parameters and everything derived from
 * them (pw_*) are defined BEFORE the include. Native variables are re-assigned
 * AFTER the include; OpenSCAD keeps the last value but evaluates it at the
 * variable's original position inside pechandv2.scad, where the pw_* values
 * already exist. Modules defined after the include replace those of the same
 * name. To update the model, run
 * `node scripts/pechand-sync.js update --model pec_hand_v2`.
 *
 * All dimensions in millimetres, angles in degrees.
 */

/* [Anthropometric] */

// Knuckle-to-knuckle breadth (metacarpal). Sets the palm width; finger and thumb widths follow it (mm)
palm_breadth_mm = 72; // [70:1:110]

// Wrist hinge axis to the index/middle knuckle line (mm)
palm_length_mm = 90; // [80:1:120]

// Index finger, knuckle (MCP) to tip (mm)
index_finger_length_mm = 82; // [56:1:110]

// Middle finger, knuckle (MCP) to tip (mm)
middle_finger_length_mm = 90; // [60:1:115]

// Ring finger, knuckle (MCP) to tip (mm)
ring_finger_length_mm = 84; // [56:1:110]

// Little finger, knuckle (MCP) to tip (mm)
pinky_finger_length_mm = 66; // [52:1:85]

// Thumb, knuckle (MCP) to tip (mm)
thumb_length_mm = 60; // [54:1:90]

// Circumference of the limb at the wrist. Sets wrist and forearm width and thickness (mm)
wrist_circumference_mm = 155; // [135:1:260]

// Length of the residual palm distal of the wrist axis = depth of the palm cavity (mm)
residual_palm_length_mm = 42; // [20:1:70]

// Elbow, transhumeral and shoulder variants: wrist position of the hand to the elbow axis. The forearm part prints in one piece, so the length is limited to about the printer bed size minus 45 mm (mm)
forearm_length_mm = 175; // [160:1:260]

/* [Segment split] */

// Proximal segment length, knuckle to middle joint. 0 = automatic (PEC HAND's
// native proportion of the finger length). A value is limited to 40-60 % of
// the finger length and to the shortest phalanx the hinges allow.
index_base_length_mm = 0; // [0:1:60]
middle_base_length_mm = 0; // [0:1:65]
ring_base_length_mm = 0; // [0:1:60]
pinky_base_length_mm = 0; // [0:1:50]
thumb_base_length_mm = 0; // [0:1:50]

/* [Options] */

// Motorised pod (servos, board, battery) instead of the body-powered tensioner. Wrist variant only; experimental
servo_drive = false;

// Exploded view of the assembly
exploded_view = false;

// All parts flat on the print bed instead of the assembled device
print_layout = false;

// Export mesh resolution (slower)
export_quality = false;

// Printer bed size, X and Y. Every part must fit on it (mm)
build_plate_mm = 220; // [200:10:400]

/* [Colors] */
// Palm body
color_palm = "#DEB887";
// Palmar plates (palm cover and palm plate, TPU)
color_palm_cover = "#E2B296";
// Fingertip grip pads (TPU)
color_pads = "#696969";
// Proximal segments of the five digits
color_finger_base = "#F5DEB3";
// Distal segments of the five digits
color_finger_tip = "#D2B48C";
// Gauntlet / arm socket and the servo tray
color_socket = "#4682B4";
// Forearm part of the elbow, upper-arm and shoulder variants
color_forearm = "#5F9EA0";
// Shoulder cap of the shoulder variant
color_shoulder_cap = "#6A5ACD";
// Tensioner cover and servo cover
color_covers = "#B0C4DE";
// Tensioner sliders, servo drums, tendon carriage and cable hanger
color_mechanism = "#FFA500";
// Hinge and wrist pins
color_pins = "#C0C0C0";

/* [Print layout groups] */

// Part groups shown in the print layout (used by the per-part export)
export_palm = true;
export_palm_cover = true;
export_thumb_swivel = true;
export_index_prox = true;
export_index_dist = true;
export_middle_prox = true;
export_middle_dist = true;
export_ring_prox = true;
export_ring_dist = true;
export_little_prox = true;
export_little_dist = true;
export_thumb_prox = true;
export_thumb_dist = true;
export_arm = true;
export_actuation = true;
export_pins = true;
export_caps = true;
export_pads = true;
export_coupon = true;

/* [Hidden] */

// ---------------------------------------------------------------------------
//  Derivation of PEC HAND's native measurements (reference hand = its defaults)
// ---------------------------------------------------------------------------
function pw_clamp(v, lo, hi) = min(hi, max(lo, v));

PW_REF_BREADTH = 72;                         // native palm_width
PW_REF_WRIST_CIRC = 155;                     // circumference of the native 58 x 40 mm wrist section
PW_REF_W = [17, 18, 17, 15, 19];             // native digit widths (index..thumb)
PW_REF_T = [14, 14.5, 14, 13, 15];           // native digit thicknesses
PW_REF_L1 = [42, 46, 43, 34, 32];            // native proximal lengths
PW_REF_L = [82, 90, 84, 66, 60];             // native total lengths
PW_REF_RE = max(PW_REF_T) / 2;               // largest native hinge radius
PW_JOINT_GAP = 0.35;                         // native joint_gap (not exposed)

pw_k = palm_breadth_mm / PW_REF_BREADTH;     // width factor
pw_kw = wrist_circumference_mm / PW_REF_WRIST_CIRC;   // wrist / forearm factor

pw_tot = [index_finger_length_mm, middle_finger_length_mm, ring_finger_length_mm,
          pinky_finger_length_mm, thumb_length_mm];
pw_base = [index_base_length_mm, middle_base_length_mm, ring_base_length_mm,
           pinky_base_length_mm, thumb_base_length_mm];
// Shortest phalanges PEC HAND can build at its smallest digit thickness.
PW_MIN_L1 = 24.5;
PW_MIN_L2 = 25.3;
pw_L1 = [for (i = [0:4]) pw_clamp(
            pw_base[i] > 0 ? pw_base[i] : pw_tot[i] * PW_REF_L1[i] / PW_REF_L[i],
            max(0.40 * pw_tot[i], PW_MIN_L1), min(0.60 * pw_tot[i], pw_tot[i] - PW_MIN_L2))];
pw_L2 = [for (i = [0:4]) pw_tot[i] - pw_L1[i]];
// Shoulder cap: its lateral arm must clear a larger hand's upper-arm shell, so its depth
// grows with the hand (palm breadth or the longest digit relative to the native hand).
// (Defined before the include: the native variable it drives is evaluated there.)
pw_hand_f = max(1, pw_k, max([for (i = [0:4]) pw_tot[i] / PW_REF_L[i]]));

// Digit thickness follows the palm breadth, but no further than the shortest
// phalanx allows: PEC HAND needs L1 >= 2.6 Re, L2 >= 3.4 Re and room for the
// elastic bridges (L1 >= 2 Re + 9.5), with Re = half the digit thickness.
// It cannot go below 0.98 of the native thickness either: the tendon bore
// needs its wall above the palmar flat.
pw_kt = max(0.98, min(pw_k,
            0.99 * min(pw_L1) / (2.6 * PW_REF_RE),
            0.99 * min(pw_L2) / (3.4 * PW_REF_RE),
            0.99 * (min(pw_L1) - 9.5) / (2 * PW_REF_RE)));
pw_W = [for (w = PW_REF_W) max(14, w * pw_k)];
pw_T = [for (t = PW_REF_T) t * pw_kt];
pw_re_max = max([for (i = [0:3]) pw_T[i]]) / 2;

// The residual palm cannot reach into the solid knuckle block, and the thumb
// base must sit on that block.
pw_pad_t = 3;                                // native liner allowance
PW_KNUCKLE_SWEEP = 5;                        // native knuckle_sweep_angle (2.0)
pw_stump = min(residual_palm_length_mm,
               palm_length_mm - 35 - pw_pad_t,
               palm_length_mm - pw_re_max - 33.5 - pw_pad_t
                   - (pw_W[2] + pw_W[3] + 3) * sin(PW_KNUCKLE_SWEEP));
// The thumb's swivel pin sits on the palm's radial wall, 38 mm from the wrist axis on the
// native 90 mm palm; it follows the palm length (as PEC HAND's own automatic fit does) and
// must stay between the wrist lug (palm_x0 + 20 = 27 mm) and the knuckles.
pw_thumb_x = pw_clamp(palm_length_mm * 38 / 90, 27, palm_length_mm - pw_T[4] / 2 - 2);
// The swivel boss stands outside the palm wall by at least its radius + 2 mm (native 10 mm,
// at most 18): a thicker thumb on a large hand moves it out.
pw_thumb_standoff = min(18, max(10, pw_T[4] / 2 + 2));

// The shoulder variant has no residual arm to fit: its forearm and upper arm keep
// PEC HAND's native size, which its forearm housing (servos, board and cell, fixed
// size since 0.50) is designed for, and the housing needs a forearm of at least
// PW_SH_MIN_FOREARM. Functions, because arm_style is only known inside the include.
PW_SH_MIN_FOREARM = 175;
function pw_shoulder() = arm_style == "shoulder";
function pw_kwv() = pw_shoulder() ? 1 : pw_kw;

// Wrist lugs follow the wrist between PEC HAND's wrist_fit limits; the first
// limb section must stay clear of their swing.
function pw_lugr() = 8 * pw_clamp(pw_kwv(), 0.85, 1.2);
function pw_sh() = 1.5 * max(0, pw_lugr() - 8);   // moves the limb sections and the tensioner deck proximally
function pw_forearm() = pw_shoulder() ? max(forearm_length_mm, PW_SH_MIN_FOREARM) : forearm_length_mm;
// longest forearm part that fits the bed (same sum as PEC HAND's build-volume assert)
function pw_bed_forearm() = build_plate_mm - 3 * pw_lugr() - 2.1
                            - (arm_style == "humeral" || pw_shoulder() ? 16 : pw_lugr());

// Platform limit, stated plainly before PEC HAND's own (more technical) assertion.
assert(!pw_shoulder() || pw_bed_forearm() >= PW_SH_MIN_FOREARM,
       str("PEC HAND (platform): the shoulder variant needs a build plate of at least ",
           ceil(PW_SH_MIN_FOREARM + 3 * 8 + 2.1 + 16), " mm — its forearm holds the servos and electronics in one piece."));

if (pw_stump < residual_palm_length_mm)
    echo(str("PEC HAND: residual palm length limited to ", pw_stump, " mm by the palm length"));

use <pec_hand_paint.scad>
include <pechandv2.scad>

/* [Device] */

// Side of the body
side = "right"; // [right, left]

// Limb-level variant: wrist = wrist-powered gauntlet; elbow = forearm shell and upper-arm cuff, driven by elbow flexion; humeral = artificial elbow, harness cable; shoulder = as humeral, with a shoulder cap
arm_style = "wrist"; // [wrist, elbow, humeral, shoulder]

// Hand closure in the assembled view: 0 = open, 1 = closed
pose = 0; // [0:0.05:1]

// Hinge pins: snap = printed snap pins; rod = metal rods
pin_style = "snap"; // [snap, rod]

// Wrist variant with the body-powered tensioner: print the gauntlet as a flat sheet, to be thermoformed over the forearm; its tensioner block is then a separate part, screwed on
gauntlet_flat = true;

// Show tendons, elastics and pins in the assembled view
show_aids = true;

/* [Hidden] */

// ---- native variables driven by the parameters above ----------------------
view = print_layout ? "print_layout" : exploded_view ? "exploded" : "assembled";
quality = export_quality ? "export" : "preview";
drive = servo_drive && arm_style == "wrist" ? "servo" : "body";

palm_width = palm_breadth_mm;
palm_len = palm_length_mm;
palm_thick = max(12, 16 * pw_kt);
stump_len = pw_stump;

finger_prox_len = [for (i = [0:3]) pw_L1[i]];
finger_dist_len = [for (i = [0:3]) pw_L2[i]];
finger_width = [for (i = [0:3]) pw_W[i]];
finger_thick = [for (i = [0:3]) pw_T[i]];
thumb_prox_len = pw_L1[4];
thumb_dist_len = pw_L2[4];
thumb_width = pw_W[4];
thumb_thick = pw_T[4];
// The thumb's base joint must clear the swivel's fork: upstream asserts
// thumb_link_len >= 2 Re + joint_gap + 2 with Re = thumb_thick / 2. The native 20 mm
// link holds a thumb up to 17.65 mm thick (palm breadth about 85 mm); a thicker thumb
// on a larger hand gets a link just long enough (upstream range 14-30 mm).
thumb_link_len = max(20, pw_T[4] + PW_JOINT_GAP + 2 + 0.05);
thumb_pos_x = pw_thumb_x;
thumb_standoff = pw_thumb_standoff;

wrist_width = 58 * pw_kwv();
wrist_thick = 40 * pw_kwv();
forearm_sections = [[12 + pw_sh(), 58 * pw_kwv(), 40 * pw_kwv(), 2.8], [75 + pw_sh(), 68 * pw_kwv(), 52 * pw_kwv(), 2.6],
                    [135 + pw_sh(), 80 * pw_kwv(), 64 * pw_kwv(), 2.5]];
elbow_dist = min(pw_forearm(), pw_bed_forearm());
build_volume = [build_plate_mm, build_plate_mm, 250];
// upstream defaults 180 / 147 (0.66), within its ranges (up to 200 / 240) and the bed
shoulder_cap_ap = min(build_plate_mm, 200, 180 * max(1, pw_kwv()));
shoulder_cap_depth = min(240, 147 * pw_hand_f);
elbow_width = 84 * pw_kwv();
act_deck_offset = 30 + pw_sh();
servo_tray_offset = 46 + pw_sh();            // upstream default 46 since 0.50
upper_sections = [[22 + pw_sh(), 84 * pw_kwv(), 70 * pw_kwv(), 2.6], [70 + pw_sh(), 90 * pw_kwv(), 84 * pw_kwv(), 2.5],
                  [120 + pw_sh(), 96 * pw_kwv(), 92 * pw_kwv(), 2.5]];

if (pw_shoulder() && wrist_circumference_mm != PW_REF_WRIST_CIRC)
    echo("PEC HAND: the shoulder variant keeps the native forearm size (no residual arm to fit); wrist_circumference_mm is not used");
if (pw_shoulder() && forearm_length_mm < PW_SH_MIN_FOREARM)
    echo(str("PEC HAND: shoulder variant forearm raised to ", PW_SH_MIN_FOREARM, " mm to hold its servo housing"));

// ---- print layout with selectable groups ----------------------------------
// Same plates and positions as the upstream print_layout() (on_plate, lp), so that the
// groups exported one by one still make up the complete plates. Every group contains at
// least one part in every variant.
palm_cover_col = color_palm_cover;          // upstream paints the TPU plates with this value
module print_layout() {
    digit_on = [[export_index_prox, export_index_dist], [export_middle_prox, export_middle_dist],
                [export_ring_prox, export_ring_dist], [export_little_prox, export_little_dist],
                [export_thumb_prox, export_thumb_dist]];
    on_plate(0) {
        if (export_palm) translate([lug_r + 6, 62, 0]) lp("palm");
        for (i = [0:4]) {
            if (digit_on[i][0]) translate([18 + 26 * i, 132, 0]) rotate(90) lp(str(digit_names[i], "_prox"));
            if (digit_on[i][1]) translate([134, 14 + 23 * i, 0]) lp(str(digit_names[i], "_dist"));
        }
        if (export_thumb_swivel) translate([150, 132, 0]) lp("thumb_swivel");
    }
    on_plate(1) {
        // a flat gauntlet (gauntlet_flat) fills plate 3 on its own; its tensioner block takes its place here
        if (export_arm && !g_flat) translate([shoulder ? g_d1 + sh_off + lug_r + 4 : g_d1 + 8, shoulder ? 60 : 52, 0]) lp("gauntlet");
        if (export_actuation && g_flat) translate([50, 60, 0]) lp("act_block");
        if (export_actuation) {
            if (servo_on) {
                translate([150, 130, 0]) rotate(90) lp("servo_tray");
                translate([80, 130, 0]) rotate(90) lp("servo_cover");
                translate([150 + 26 * servo_count, 196, 0]) lp("button_cap");
                translate([110, 204, 0]) rotate(90) lp("tendon_comb");
                for (k = [0:servo_count - 1]) translate([150 + 26 * k, 196, 0]) lp("servo_drum");
            } else if (!humeral) {
                for (j = [0:4]) translate([130 + 16 * (j % 3), 126 + 14 * floor(j / 3), 0]) lp("act_slider");
                translate([192, 152, 0]) rotate(90) lp("act_cover");   // 2 mm clear of the third slider (they overlapped by 0.3 mm before 0.67.0)
            } else if (carriage) {
                translate([140, 130, 0]) lp("tendon_carriage");
                translate([150, 160, 0]) lp("cable_hanger");
            }
        }
        // shoulder variant: the upper arm's lid takes this place; the coupon moves to plate 2
        if (shoulder) { if (export_arm) translate([4, 122, 0]) lp("upper_cover"); }
        else if (export_coupon) {
            translate([8, 190, 0]) lp("coupon");
            translate([140, 190, 0]) lp("coupon_lid");
        }
    }
    if (shoulder && export_arm) on_plate(4) translate([sh_off + sh_top + 8, 70, 0]) lp("shoulder_cap");
    if (g_flat && export_arm) on_plate(3) translate([g_d1 + 4, build_volume[1] / 2, 0]) lp("gauntlet");
    if (elbow && export_arm) on_plate(3) {
        translate([shoulder ? elbow_dist + lock_r + lock_tab_r + 2 : elbow_dist + lug_r + 4, 62, 0]) lp("forearm");
        if (shoulder) translate([4, 168, 0]) lp("forearm_cover");
    }
    on_plate(2) {
        if (export_pads) for (i = [0:4]) translate([10, 15 + 22 * i, 0]) lp(str(digit_names[i], "_pad"));
        if (export_palm_cover) {
            translate([130, 140, 0]) lp("palm_cover");                 // TPU, on the flexible plate
            translate([165, 55, 0]) lp("palm_plate");
        }
        if (export_pins) {
            for (i = [0:4]) translate([70, 15 + 12 * i, 0]) lp(str(digit_names[i], "_pin"));
            translate([70, 80, 0]) lp("thumb_base_pin");
            translate([100, 80, 0]) lp("thumb_swivel_pin");
            translate([70, 92, 0]) lp("knuckle_pin_r");
            translate([70, 104, 0]) lp("knuckle_pin_u");
            for (k = [0, 1]) translate([70, 116 + 12 * k, 0]) lp("wrist_pin");
        }
        // 2.0: the ten caps that close the elastic cord's knot pockets
        if (export_caps) for (k = [0:9]) translate([110 + 8 * (k % 5), 150 + 8 * floor(k / 5), 0]) lp("elastic_cap");
        if (shoulder) {
            if (export_pins) translate([10, 140, 0]) lp("elbow_pin");
            if (export_coupon) {
                translate([8, 190, 0]) lp("coupon");
                translate([140, 190, 0]) lp("coupon_lid");
            }
            if (export_actuation) for (k = [0:servo_count - 1]) translate([120 + 26 * k, 30, 0]) lp("servo_drum");
        }
    }
}

// ---- adjustable colours ----------------------------------------------------
// pechandv2.scad colours its parts with fixed colour names. This color() replaces the built-in
// one for every call in this file and in pechandv2.scad, and maps those names to the colour
// parameters above; any other colour (tendons, electronics, aids) passes through unchanged.
function pw_col(c) = c == "BurlyWood" ? color_palm
    : c == "DimGray" ? color_pads
    : c == "Wheat" ? color_finger_base
    : c == "Tan" ? color_finger_tip
    : c == "SteelBlue" ? color_socket
    : c == "CadetBlue" ? color_forearm
    : c == "SlateBlue" ? color_shoulder_cap
    : c == "LightSteelBlue" ? color_covers
    : c == "Orange" ? color_mechanism
    : c == "Silver" ? color_pins
    : c;
module color(c, alpha = 1.0) { pw_paint(pw_col(c), alpha) children(); }
