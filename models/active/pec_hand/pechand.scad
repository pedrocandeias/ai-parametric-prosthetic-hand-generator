// pechand-version: 0.50.0 (2026-11-30)
// PEC HAND — pechand.scad
// Standalone, fully parametric reference prototype. No includes, no libraries.
//
// EXPERIMENTAL BENCH PROTOTYPE. Not a medical device. No fit, comfort or
// strength claim is made. Requires physical testing and professional
// assessment before any use on a person.
//
// Reference architecture: WRIST-POWERED, body-powered, tendon-driven.
//   Assumed anatomy: partial hand / transcarpal absence with a mobile wrist and
//   a residual palm that fits in the palm shell. Wrist flexion lengthens the
//   dorsal tendon path between the palm fairlead and the actuation module on
//   the forearm gauntlet, pulling five tendons that flex the digits. Dorsal
//   elastic cords return the digits to extension.
//   (An elbow-powered device is a different architecture and is not modelled.)
//
// Coordinates (right hand, palm frame): origin on the wrist hinge axis.
//   +X distal, +Y radial (thumb side), +Z dorsal. Units: mm and degrees.
//   Every joint axis is the local Y axis of its joint frame; flexion is a
//   positive rotation about +Y (moves +X towards -Z, i.e. palmar).
//   A left hand is the mirror image in the XZ plane.
//
// Variants (variable `arm_style`, see docs/pechand-variants.md): "wrist" is the wrist-powered
//   device; "elbow" adds the part `forearm`, fixed to the palm, and the `gauntlet` part becomes
//   the upper-arm cuff that carries the tensioner; "humeral" has an artificial elbow that is
//   pinned at an angle, and the tendons end in `tendon_carriage`, pulled by a control cable;
//   "shoulder" has a free shoulder hinge under `shoulder_cap`, the elbow pinned at an angle and the
//   hand closed by servos in a housing in the forearm part; its elbow and shoulder axes are turned so
//   that, with the arm hanging, the palm faces the body and the thumb points forward.
//
// Part identifiers (variable `part`): palm, gauntlet, forearm (not in the wrist variant),
//   tendon_carriage, cable_hanger (humeral variant), shoulder_cap, forearm_cover, elbow_pin
//   (shoulder variant), servo_tray, servo_cover (drive = "servo", wrist variant),
//   servo_drum (wrist variant with drive = "servo", and shoulder variant),
//   act_slider, act_cover, <digit>_prox, <digit>_dist, <digit>_pad,
//   <digit>_pin (middle joint), thumb_base_pin, knuckle_pin_r, knuckle_pin_u, wrist_pin,
//   palm_cover, palm_pad, coupon, coupon_lid   with <digit> = index | middle | ring | little | thumb
//
// Export one part (print orientation, resting on Z = 0):
//   openscad -o palm.stl -D 'view="part"' -D 'part="palm"' \
//            -D 'quality="export"' pechand.scad
//
// Clearance conventions used below: "diametral" = added to a diameter,
// "per side" = gap between two facing surfaces, measured on one side.

/* [1. View and export] */
// What to show
view = "assembled"; // [assembled, exploded, section, print_layout, part, interference, none]
// Limb-level variant (docs/pechand-variants.md): wrist = wrist-powered gauntlet; shoulder = shoulder cap on a free hinge, pinned elbow, hand closed by servos in the forearm, palm facing the body; humeral = as elbow but with an artificial elbow driven by a harness cable; elbow = forearm part fixed to the palm, upper-arm cuff, fingers driven by elbow flexion
arm_style = "wrist"; // [wrist, elbow, humeral, shoulder]
// Part shown when view = "part"
part = "palm"; // [palm, palm_cover, palm_pad, gauntlet, forearm, forearm_cover, elbow_pin, shoulder_cap, tendon_carriage, cable_hanger, servo_tray, servo_cover, servo_drum, act_slider, act_cover, index_prox, index_dist, middle_prox, middle_dist, ring_prox, ring_dist, little_prox, little_dist, thumb_prox, thumb_dist, index_pad, middle_pad, ring_pad, little_pad, thumb_pad, index_pin, middle_pin, ring_pin, little_pin, thumb_pin, thumb_base_pin, knuckle_pin_r, knuckle_pin_u, wrist_pin, coupon, coupon_lid]
// Hand closure: 0 = open, 1 = closed (all joints at their flexion stop)
pose = 0; // [0:0.05:1]
// Mesh resolution set
quality = "preview"; // [preview, export]
// Show tendons, elastics and pins (never exported with parts)
show_aids = true;
// Separation used by the exploded view
explode = 28;
// Digit whose mid-plane is used by the section view (0 = index ... 4 = thumb)
section_digit = 1; // [0:4]
// Print layout: -1 = all plates side by side; 0 = hand, 1 = arm shell and drive, 2 = pads and pins, 3 = forearm part, 4 = shoulder cap (that plate alone, at the origin)
layout_plate = -1; // [-1:1:4]
// Interference view: include the thumb/index pair (they meet by design at the pinch pose)
interference_pinch_pair = true;

/* [2. Hand — user measurements] */
// Automatic fit: true = the values that are not measurements follow the measured palm and wrist (see "Automatic fit" in docs/pechand-reference.md); false = every value is used as given
auto_fit = false;
// "right" or "left"
side = "right"; // [right, left]
// Wrist hinge axis to index/middle knuckle axis
palm_len = 90; // [70:1:120]
// Palm width at the knuckles
palm_width = 72; // [60:1:110]
// Palm thickness at the knuckle block
palm_thick = 16; // [12:0.5:40]
// Superellipse exponent of palm cross-sections (2 = ellipse, higher = squarer)
palm_exp = 3.0; // [2:0.1:5]
// Transverse arch: roll of the ring/little knuckle axis
palm_arch_angle = 3; // [0:1:15]
// Knuckle line break: sweep-back of the ring/little knuckle axis
knuckle_sweep_angle = 4; // [0:1:15]
// Knuckle axis height above the wrist axis
mcp_axis_z = -5; // [-12:0.5:16]
// Length of the dorsal ramp that drops from the back of the hand to the knuckles (mm)
knuckle_ramp_len = 24; // [10:1:40]
// Height of the back of the hand above the wrist axis where that ramp starts (mm)
palm_back_z = 13; // [5:0.5:30]
// Round-over radius of the palm's top edge above the knuckles (mm; it shortens the extension stop face)
knuckle_round = 2.5; // [0:0.1:3.5]
// Residual palm length distal of the wrist axis (cavity depth)
stump_len = 42; // [20:1:70]
// Proximal edge of the palm cover, distance from the wrist axis. Default 12 = whole palm, which assumes that no part of the limb lies under the cover. 0 = automatic: the cover starts at the end of the residual hand (stump_len); use 0 or a larger distance when a residual hand sits in the palm
palm_cover_start = 12; // [0:1:80]

/* [3. Fingers — user measurements, order: index, middle, ring, little] */
// Knuckle axis to middle joint axis
finger_prox_len = [42, 46, 43, 34];
// Middle joint axis to fingertip
finger_dist_len = [40, 44, 41, 32];
// Width at the knuckle
finger_width = [17, 18, 17, 15];
// Thickness (dorsal-palmar) at the knuckle
finger_thick = [14, 14.5, 14, 13];
// Gap between neighbouring fingers at the knuckles
finger_gap = 1.5; // [0.8:0.1:4]
// Tip width as a fraction of knuckle width
finger_taper = 0.72; // [0.5:0.01:1]
// Tip thickness (above the joint plane) as a fraction of knuckle thickness
finger_tip_thick = 0.55; // [0.3:0.01:1]
// Superellipse exponent of finger cross-sections
finger_exp = 2.6; // [2:0.1:4]

/* [4. Thumb] */
thumb_prox_len = 36; // [24:1:50]
thumb_dist_len = 32; // [20:1:45]
thumb_width = 19; // [14:0.5:26]
thumb_thick = 15; // [12:0.5:20]
// Thumb base position along the palm (must sit on the solid knuckle block)
thumb_pos_x = 60; // [40:1:90]
// Thumb base height relative to the wrist axis
thumb_pos_z = -4; // [-12:0.5:12]
// Stand-off of the thumb axis from the palm side
thumb_standoff = 9; // [4:0.5:12]
// Abduction: thumb swung away from the index in the palm plane
thumb_abduction = 30; // [10:1:70]
// Palmar tilt of the thumb
thumb_pitch = 30; // [-10:1:30]
// Opposition: roll of the thumb flexion plane towards the palm
thumb_opposition = 26; // [0:1:90]

/* [5. Rest posture and joint travel (degrees)] */
// Flexion of the knuckles at the extension stop (relaxed, slightly cupped hand)
mcp_rest_flex = 12; // [0:1:30]
// Flexion of the finger middle joints at the extension stop
pip_rest_flex = 18; // [0:1:35]
// Flexion of the thumb tip joint at the extension stop
thumb_ip_rest_flex = 15; // [0:1:35]
// Travel from the extension stop to the flexion stop
mcp_flex_max = 80; // [40:1:90]
pip_flex_max = 85; // [40:1:90]
thumb_mcp_flex_max = 45; // [20:1:90]
thumb_ip_flex_max = 50; // [20:1:90]
// Wrist flexion available to the user for actuation
wrist_flex_max = 48; // [20:1:70]

/* [6. Wrist and forearm — user measurements] */
// Limb width at the wrist hinge
wrist_width = 58; // [40:1:80]
// Limb thickness at the wrist hinge
wrist_thick = 40; // [28:1:60]
// Forearm limb cross-sections: [distance proximal of wrist axis, width, thickness, superellipse exponent]
forearm_sections = [[12, 58, 40, 2.8], [75, 68, 52, 2.6], [135, 80, 64, 2.5]];
// Elbow-powered variant only: distance from the wrist position of the hand to the elbow axis
elbow_dist = 175; // [150:1:260]
// Elbow-powered variant only: limb width at the elbow hinge
elbow_width = 84; // [60:1:110]
// Elbow-powered variant only: elbow flexion available to the user for actuation
elbow_flex_max = 60; // [20:1:110]
// Elbow-powered variant only: upper-arm cross-sections [distance proximal of the elbow axis, width, thickness, superellipse exponent]
upper_sections = [[22, 84, 70, 2.6], [70, 90, 84, 2.5], [120, 96, 92, 2.5]];
// Shoulder variant only: height of the shoulder cap above its floor, at the side of the trunk (assumed; to be set from measurements). Default: as low as keeps pad_t over the five generated MPFB bodies of tools/render/person.py; each mm lower lifts the arm by 1 mm
shoulder_cap_len = 65; // [60:1:140]
// Shoulder variant only: flexion of the free shoulder hinge shown in the assembly and used by the interference check
shoulder_flex = 0; // [0:1:50]
// Transhumeral and shoulder variants: angle at which the artificial elbow is shown and checked (lock positions every 30 deg)
elbow_angle = 0; // [0:30:90]
// Shoulder variant only: carrying angle. With the elbow straight the forearm angles outwards (laterally) by this much, so the hanging hand clears the hip; it vanishes towards 90 deg of flexion (the elbow axis is tilted in the upper-arm shell)
carry_angle = 12; // [0:1:15]
// Shoulder variant only: anterior-posterior size of the shoulder cap (assumed; to be set from measurements). Default: the wings clear five generated MPFB bodies of 1600-1800 mm by at least pad_t (tools/render/person.py)
shoulder_cap_ap = 180; // [80:1:200]
// Shoulder variant only: depth of the cap from its medial rim to its lateral wall (assumed; to be set from measurements). Default: the lateral end of the cap is flush with the upper-arm shell's lateral face, where no limb is (the assert allows down to about 129 mm)
shoulder_cap_depth = 130; // [120:1:240]
// Shoulder variant only: how far the cap reaches over the trunk, medial of the side of the trunk (assumed; to be set from measurements). Default: the body is deeper further medially, so a longer reach brings the wings into it
shoulder_cap_reach = 25; // [20:1:80]
// Shoulder variant only: rise of the top of the shoulder towards the neck (assumed; to be set from measurements). Default: the top band rises towards the neck; lateral of the side of the trunk the cap is a dome without this slope
shoulder_slope = 25; // [0:1:30]
// Shoulder variant only: superellipse exponent of the cap's sections and of its lateral end: 2 is elliptic (round), higher is squarer
shoulder_cap_exp = 2; // [2:0.1:4]
// Shoulder variant only: how far the anterior and posterior wings hang below the floor of the cap (assumed; to be set from measurements). Default: lower wings reach the deeper chest
shoulder_wing_drop = 25; // [0:1:80]
// Radial allowance for a foam liner between limb and shell
pad_t = 3; // [0:0.5:6]
// Outward flare of the proximal brim
brim_flare = 2; // [0:0.5:5]

/* [7. Shell and structure (independent of hand size)] */
// Side-wall thickness of palm and gauntlet
shell_t = 3; // [2:0.1:5]
// Palm dorsal wall (houses tendon grooves and cover pocket)
palm_dorsal_t = 4.6; // [4:0.1:8]
// Depth of the flat dorsal service facet below the organic crown
palm_facet_depth = 4; // [1:0.1:5]
// Rise of the arch across the back of the palm, at its centre line (0 = flat facet, palm_facet_depth = full arch like the gauntlet)
palm_crown = 4; // [0:0.1:5]
// Height over which the edge of the flat dorsal faces (palm facet) is rounded (mm)
edge_round = 1.5; // [0:0.1:3]
// Roll-over radius of the palm's proximal rim (mm)
rim_round = 1.5; // [0:0.1:2]
// Local reinforcement: wrist lug thickness
lug_t_ref = 4; // [3.5:0.5:10]
// Local reinforcement: wrist lug radius
lug_r_ref = 8; // [7:0.5:12]
// Gauntlet hinge arm thickness
arm_t = 5.5; // [3:0.5:8]
// Palm material kept above the largest knuckle
knuckle_cover = 1; // [0.5:0.1:3]
// Central hinge knuckle width as a fraction of digit width
tongue_ratio = 0.42; // [0.35:0.01:0.5]
// Flat palmar facet height as a fraction of the digit half-thickness
finger_flat_ratio = 0.88; // [0.8:0.01:0.95]
// Minimum printable wall used by the assertions
min_wall = 0.8; // [0.6:0.05:2]
// Strap slot length and height
strap_w = 20; // [15:1:40]
strap_t = 3.5; // [2:0.5:6]

/* [8. Hardware (independent of hand size, except the printed finger pins)] */
// Hinge pin diameter at the reference digit size (printed snap pin), or the rod stock diameter (rod style)
pin_d_ref = 3.5; // [2:0.5:4]
// Printed finger pins and their snap features follow the digit size, but only between these factors
pin_fit_min = 0.97; // [0.9:0.01:1]
pin_fit_max = 1.15; // [1:0.01:1.3]
// Pin type: "snap" = printed pin with a head and a split barbed tip, seated in counterbores; "rod" = plain rod held by a tight hole
pin_style = "snap"; // [snap, rod]
// Snap pin: radial overhang of head and barb beyond the pin (mm, per side, at the reference digit size)
snap_lip_ref = 0.4; // [0.3:0.05:0.8]
// Snap pin: axial length of the head (mm)
snap_head_ref = 1.0; // [0.8:0.1:2]
// Snap pin: axial length of the barb (mm)
snap_barb_ref = 1.2; // [0.8:0.1:2]
// Printed pin thickness as a fraction of pin_d (two flats, so it prints lying down)
pin_flat_ratio = 0.8; // [0.6:0.05:0.9]
// Printed wrist pivot pin (snap pin, larger than the finger pins): shank diameter
wrist_pin_d_ref = 6; // [5:0.5:8]
// The wrist lugs and the wrist pin follow the wrist size, but only between these factors
wrist_fit_min = 0.85; // [0.75:0.01:1]
wrist_fit_max = 1.2; // [1:0.01:1.4]
// Barb and head overhang of the wrist pin, radial
wrist_pin_lip_ref = 0.6; // [0.4:0.05:1]
// General screw (M3): module mounting, adjusters
screw_d = 3;
nut_af = 5.5;
nut_h = 2.4;
// Pilot hole for self-tapping the M3 cover screws
screw_pilot_d = 2.6; // [2.2:0.05:3]
// Tendon line diameter (braided line)
tendon_d = 0.8; // [0.4:0.1:1.5]
// Tendon passage diameter (large enough for an optional PTFE liner)
tendon_hole_d = 2.0; // [1.4:0.1:3]
// Tendon line distance below each pin axis
tendon_axis_offset = 3.8; // [3:0.1:6]
// Knot / crimp pocket diameter
knot_d = 4.5; // [3.5:0.1:6]
// Fingertip tendon anchor: width of the pocket = free span of the tie bar
anchor_d = 5; // [4.5:0.1:6]
// Tie bar across the fingertip pocket: width along the finger, and height
anchor_bar_w = 2.4; // [2:0.1:4]
anchor_bar_h = 2; // [1.6:0.1:3]
// Elastic return cord diameter
elastic_d = 2.0; // [1:0.1:3]
// Elastic groove width
elastic_w = 2.8; // [1.6:0.1:4]

/* [9. Manufacturing clearances (independent of hand size)] */
// Diametral compensation added to every printed hole
hole_comp = 0.2; // [0:0.05:0.5]
// Diametral clearance of a rotating pin fit (on top of hole_comp)
pin_run_clear = 0.25; // [0.05:0.05:0.6]
// Diametral allowance of a retaining pin fit (negative = interference)
pin_press_allow = -0.05; // [-0.2:0.05:0.2]
// Radial gap, per side, between swept hinge surfaces
joint_gap = 0.35; // [0.2:0.05:0.8]
// Axial gap, per side, between hinge knuckle and ears
side_gap = 0.3; // [0.15:0.05:0.6]
// Sliding clearance, per side (tensioner sliders)
slide_clear = 0.25; // [0.1:0.05:0.5]
// Cover fit clearance, per side
cover_fit = 0.2; // [0.05:0.05:0.5]

/* [10. Actuation module interface] */
// Distance from the wrist axis to the distal edge of the deck
act_deck_offset = 30; // [22:1:60]
act_len = 42; // [40:1:70]
act_width = 48.5; // [48.5:0.5:70]
// Tendon / slider pitch at the module
act_pitch = 9; // [8.5:0.5:12]
// Tendon pitch at the palm fairlead
fairlead_pitch = 6; // [4:0.5:8]

/* [11. Printer] */
build_volume = [220, 220, 250];
nozzle_d = 0.4;
layer_h = 0.2;
fn_preview = 20;
fn_export = 56;

/* [12. Servo drive (wrist variant pod, shoulder variant forearm; experimental)] */
// body = body-powered tensioner on the gauntlet; servo = covered pod for servos, board and battery instead (docs/pechand-electronics.md)
drive = "body"; // [body, servo]
// Input variant: button = the button in the cover operates the hand; wrist = cable exit at the distal end for a wrist-angle sensor; emg = cable exit at the proximal end for a muscle sensor (the button stays, to select grips)
servo_input = "button"; // [button, wrist, emg]
// Servos on the tray: 1 = all digits; 2 = thumb+index and middle+ring+little
servo_count = 2; // [1:1:2]
// Servo body: length, thickness, height from the bottom to the top face (assumed 9 g micro servo; measure the one used)
servo_body = [23, 12.5, 22.5];
// Servo mounting tabs: length over both tabs, tab thickness, height from the bottom to the underside of the tabs (assumed)
servo_tab = [32.5, 2.5, 16];
// Distance from the end of the servo body to the output shaft axis (assumed)
servo_shaft_x = 6; // [4:0.1:10]
// Distance between the two tab screw holes (assumed)
servo_tab_holes = 27.7; // [24:0.1:32]
// Servo rotation used for the full tendon stroke
servo_sweep = 120; // [60:5:180]
// Controller module of the earlier XIAO board: length, width, thickness with its components (Seeed XIAO; shoulder variant only)
board_size = [21, 17.8, 4.5];
// Battery: length and diameter of one 18650 lithium-ion cell, with its tags or protection board (assumed; measure the one used)
battery_size = [70, 18.6];
// Charger module for the cell: length, width, thickness with its USB-C socket (assumed TP4056-type module with protection)
charger_size = [28, 17.5, 4.8];
// Electronics board (electronics/kicad/pechand-board): length, height, thickness of the single-sided PCB that carries the
// ATtiny3224, the CH340N, the USB-C breakout, the charger module, the boost converter, the fuse and the connectors
// (FR-1/FR-2 or FR-4; it stands on edge along the side of the pod, copper face outwards)
pcb_size = [121.5, 21, 1.6];
// Height of the parts on each face of the board: outer (copper) face with the USB-C breakout and the connectors, inner face with the charger module
pcb_side_h = [6, 5];
// USB-C breakout on the outer face: length, width, height of its receptacle's top above the copper face (with foam tape; assumed, measure)
usb_breakout_size = [10, 12, 5.8];
// Plug of a servo lead as it comes (female, 2.54 mm pitch, three contacts): width, thickness, length (assumed; measure the servos used)
plug_size = [8.1, 3.2, 14];
// Main switch: length, depth and height of the body of a slide switch (assumed SS12D00 type)
switch_size = [8.6, 4.4, 4.7];
// Button: total height of the 6 x 6 mm tactile switch, body and actuator (assumed; measure the one used)
button_height = 7; // [5:0.5:13]
// Guard ring round the button: its rim stands this far above the top of the actuator, so that a flat surface cannot press it
button_recess = 1.5; // [1:0.5:4]
// Guard ring: inner diameter (room for a fingertip)
button_guard_d = 12; // [9:0.5:16]
// Distance from the wrist axis to the distal end of the pod's cavity
servo_tray_offset = 46; // [28:1:60]
// Assembly step shown in the assembled view: 0 = base, 1 = + servos, 2 = + drums and tendons, 3 = + board, charger module and cell, 4 = + cover
servo_step = 4; // [0:1:4]
// Clearance per side around the servo, board and battery
servo_fit = 0.2; // [0.1:0.05:0.5]

/* [Hidden] */
// version of this file: the newest changelog version that changed it (tools/version.py)
pechand_version = "0.50.0";
exporting = quality == "export";
$fn = exporting ? fn_export : fn_preview;
NR = exporting ? 64 : 28;          // points per loft ring
NS = exporting ? 16 : 8;           // loft stations per body
eps = 0.01;
digit_names = ["index", "middle", "ring", "little", "thumb"];

// ===========================================================================
//  DERIVED DIMENSIONS (do not edit; formulas only)
// ===========================================================================
dL1 = concat(finger_prox_len, [thumb_prox_len]);
dL2 = concat(finger_dist_len, [thumb_dist_len]);
// Automatic fit (auto_fit): the reference hand has a palm 72 mm wide and 90 mm long, 14.5 mm thick
// fingers and the reference wrist. Values that are not measurements are scaled from it.
// digit widths fill the knuckle row of the palm in the proportions given; a finger that would fall below 14 mm stays at 14
fit_w0 = (palm_width - 3 * finger_gap - 0.5) / (finger_width[0] + finger_width[1] + finger_width[2] + finger_width[3]);
fit_lo = [for (w = finger_width) if (w * fit_w0 < 14) w];
fit_w = !auto_fit ? 1 : (palm_width - 3 * finger_gap - 0.5 - 14 * len(fit_lo))
                        / (finger_width[0] + finger_width[1] + finger_width[2] + finger_width[3] - (len(fit_lo) > 0 ? fit_lo * [for (w = fit_lo) 1] : 0));
fit_l = auto_fit ? palm_len / 90 : 1;                    // thumb position follows the palm length
fit_t = auto_fit ? max(1, max(concat(finger_thick, [thumb_thick])) / 15) : 1;   // palm thickness follows the thickest digit
dW = [for (w = concat(finger_width, [thumb_width])) auto_fit ? max(14, w * fit_w) : w];
dT = concat(finger_thick, [thumb_thick]);
// Printed finger pins follow the digits: the factor is the smallest ratio of any digit's width or
// thickness to the reference digits, limited to pin_fit_min..pin_fit_max. Rod pins are stock
// sizes and do not scale; neither do clearances, the wrist pin or the tensioner cover snap.
snap = pin_style == "snap";
pin_ref_w = [17, 18, 17, 15, 19];                        // reference digit widths (index..thumb)
pin_ref_t = [14, 14.5, 14, 13, 15];                      // reference digit thicknesses
pin_fit_raw = min([for (i = [0:4]) min(dW[i] / pin_ref_w[i], dT[i] / pin_ref_t[i])]);
pin_fit = snap ? min(pin_fit_max, max(pin_fit_min, pin_fit_raw)) : 1;
pin_d = pin_d_ref * pin_fit;
snap_lip = snap_lip_ref * pin_fit;
snap_head_h = snap_head_ref * pin_fit;
snap_barb_len = snap_barb_ref * pin_fit;
// The wrist lugs and the printed wrist pin follow the wrist: the factor is the smaller ratio of
// wrist width or thickness to the reference wrist, limited to wrist_fit_min..wrist_fit_max.
wrist_ref = [58, 40];                                    // reference wrist width and thickness
wrist_fit_raw = min(wrist_width / wrist_ref[0], wrist_thick / wrist_ref[1]);
wrist_fit = min(wrist_fit_max, max(wrist_fit_min, wrist_fit_raw));
lug_r = lug_r_ref * wrist_fit;
lug_t = lug_t_ref * wrist_fit;
wrist_pin_d = wrist_pin_d_ref * wrist_fit;
wrist_pin_lip = wrist_pin_lip_ref * wrist_fit;
dFlex1 = [mcp_flex_max, mcp_flex_max, mcp_flex_max, mcp_flex_max, thumb_mcp_flex_max];
dFlex2 = [pip_flex_max, pip_flex_max, pip_flex_max, pip_flex_max, thumb_ip_flex_max];
dRest2 = [pip_rest_flex, pip_rest_flex, pip_rest_flex, pip_rest_flex, thumb_ip_rest_flex];
dRe = [for (t = dT) t / 2];                              // hinge / ear radius
dZb = [for (r = dRe) r * finger_flat_ratio];             // palmar flat below axis
dWp = [for (i = [0:4]) dW[i] * lerp(1, finger_taper, dL1[i] / (dL1[i] + dL2[i]))];
dWt1 = [for (w = dW) w * tongue_ratio];                  // knuckle width, base joint
dWt2 = [for (w = dWp) w * tongue_ratio];                 // knuckle width, middle joint

rt = tendon_axis_offset + (pin_d - pin_d_ref) / 2;        // the tendon line moves with the pin radius, keeping the wall between them
pin_run_d = pin_d + hole_comp + pin_run_clear;
pin_press_d = pin_d + hole_comp + pin_press_allow;
pin_hold_d = snap ? pin_run_d : pin_press_d;             // snap pins are held axially, not by a tight hole
snap_cb = max(snap_head_h, snap_barb_len) + 0.2;         // counterbore depth in the ear faces
snap_cb_d = pin_d + 2 * snap_lip + 0.6;                  // counterbore diameter (diametral clearance 0.6)
snap_slot_w = 2 * snap_lip + 0.2;                        // tip slot: lets both legs spring in by snap_lip
snap_play = 0.3;                                         // axial play between head and barb
pin_t = pin_d * pin_flat_ratio;                          // printed pin thickness across the flats
wrist_head_h = 1.5 * wrist_fit;                          // wrist pin head, proud of the palm lug
wrist_barb_len = 1.8 * wrist_fit;
wrist_cb = wrist_barb_len + 0.2;                         // counterbore for the barbs in the arm's inner face
wrist_cb_d = wrist_pin_d + 2 * wrist_pin_lip + 0.6;
wrist_hole_d = wrist_pin_d + hole_comp + pin_run_clear;  // running fit in arm and lug
screw_clear_d = screw_d + hole_comp + 0.2;
elastic_depth = elastic_d + 0.6;
// Covered elastic channel on the digits: the groove is closed along the body of each proximal phalanx
// and by a bridge next to the knot pocket of each distal phalanx, so the cord is threaded through
// tunnels and the distal knot cannot lift out of its pocket when the cord is slack.
elastic_bridge_t = 1.2;                                  // bridge thickness over the tunnel
elastic_bridge_len = 3;                                  // bridge length along the cord
elastic_tunnel_h = elastic_d + 0.3;                      // tunnel height
elastic_anchor_depth = elastic_bridge_t + elastic_tunnel_h + 0.3;   // knot pocket floor below the joint radius
tendon_slot_w = tendon_hole_d + 0.4;
tendon_mouth_w = max(tendon_d + 0.6, 3 * nozzle_d);      // palmar mouth of the knuckle slots: the tendon passes, a fingertip does not
tendon_lip = 0.8;                                        // thickness of the lips that narrow the slot to its mouth

Re_max = max([for (i = [0:3]) dRe[i]]);
zfA = wrist_thick / 2 + pad_t + palm_dorsal_t;           // facet height, wrist end
zfB = mcp_axis_z + Re_max + knuckle_cover;               // facet height, knuckles
palm_thick_e = palm_thick * fit_t;
z_cut = zfB - palm_thick_e;                              // palm bed plane
// wide wrist: the lugs grow, so the limb sections and what sits on the shell move proximally with them
sec_shift = auto_fit ? max(0, 1.5 * (lug_r - lug_r_ref)) : 0;
// Servo pod cavity (servo drive): two servo rows in tandem, lengthened to hold the electronics board
// with its ends 2 mm into the noses. With drive = "servo" the gauntlet grows to carry the pod: a
// station with the size of the last one is added where the pod needs it.
tr_wall = 2;                                             // pod wall
tr_nose = 16;                                            // length of each rounded end
tr_cell = servo_tab[0] + 2 * servo_fit;                  // length of one servo row
tr_len = max(2 * tr_cell + 3 * tr_wall, pcb_size[0] - 4);   // cavity
pod_g_end = servo_tray_offset + sec_shift + tr_len + tr_nose + 8;   // the gauntlet's distal end needed by the pod
fa_sections = let (S = [for (q = forearm_sections) [q[0] + sec_shift, q[1], q[2], q[3]]], L = S[len(S) - 1])
    drive == "servo" && arm_style == "wrist" && L[0] < pod_g_end ? concat(S, [[pod_g_end, L[1], L[2], L[3]]]) : S;
up_sections = [for (q = upper_sections) [q[0] + sec_shift, q[1], q[2], q[3]]];
act_off = act_deck_offset + sec_shift;
tray_off = servo_tray_offset + sec_shift;
// shoulder cap follows the upper arm (reference: last upper-arm section 92 mm thick)
fit_arm = auto_fit ? max(1, upper_sections[len(upper_sections) - 1][2] / 92) : 1;
sh_ap = shoulder_cap_ap * fit_arm;
sh_depth = min(shoulder_cap_depth * fit_arm, build_volume[2]);
palm_x0 = 7;                                             // palm shell starts here
palm_under = 8;                                          // virtual depth below z_cut
ramp_x0 = palm_len - knuckle_ramp_len;                    // the dorsal facet ends and the knuckle ramp starts here
facet_ang = atan((zfA - palm_back_z) / (ramp_x0 - palm_x0));
stump_e = stump_len;                                     // a measurement: never changed by the automatic fit
cav_end = stump_e + pad_t;
thumb_x_e = auto_fit ? max(cav_end + 12, min(palm_len - 20, thumb_pos_x * fit_l)) : thumb_pos_x;
edge_r = 1.2;                                            // rim radius on lugs and hinge arms (skin-facing edges)
lug_blend_len = 26;                                      // length over which the wrist lugs fade into the palm wall
thenar_r0 = 4;                                           // radius of the thumb mound at its proximal end
thenar_z0 = z_cut + 5 + strap_t + thenar_r0 + 1.5;          // proximal end passes above the strap slot
thenar_len = thumb_x_e + 6 - (palm_x0 + 20);            // mound runs back to just distal of the wrist lug
cover_pinch = 0.66;                                      // tendon exits under the cover are drawn in towards the centre line
palm_run = 12;                                           // level tendon run in block
palm_rise = 14;                                          // rising tendon run in block
cover_t = 1.6;
groove_depth = 2.4;
ch_depth = cover_t + groove_depth;                       // groove floor below facet
ch_ctr = ch_depth - tendon_hole_d / 2;
fl_rim = 5;                                              // fairlead rim length
fl_slot = [2, 0, -1, -2, 1];                             // lateral slot per digit

// Knuckle row layout
knuckle_row = (dW[0] + dW[1] + dW[2] + dW[3]) + 3 * finger_gap;
y_split = knuckle_row / 2 - dW[0] - finger_gap - dW[1] - finger_gap / 2;
dyl = [finger_gap / 2 + dW[1] + finger_gap + dW[0] / 2,
       finger_gap / 2 + dW[1] / 2,
       -(finger_gap / 2 + dW[2] / 2),
       -(finger_gap / 2 + dW[2] + finger_gap + dW[3] / 2)];
grp_len = [dW[0] + dW[1] + 2 * finger_gap, dW[2] + dW[3] + 2 * finger_gap];
// joint width spanned by each knuckle pin (index+middle, ring+little)
knuckle_span = [for (g = grp_len) g - finger_gap];

function lerp(a, b, t) = a + (b - a) * t;
function clamp01(t) = min(1, max(0, t));
function sstep(t) = let (c = clamp01(t)) c * c * (3 - 2 * c);
function spow(c, e) = (c < 0 ? -1 : 1) * pow(abs(c), e);
function sum(v, i = 0) = i >= len(v) ? 0 : v[i] + sum(v, i + 1);
function Tm(v) = [[1, 0, 0, v[0]], [0, 1, 0, v[1]], [0, 0, 1, v[2]], [0, 0, 0, 1]];
function Rxm(a) = [[1, 0, 0, 0], [0, cos(a), -sin(a), 0], [0, sin(a), cos(a), 0], [0, 0, 0, 1]];
function Rym(a) = [[cos(a), 0, sin(a), 0], [0, 1, 0, 0], [-sin(a), 0, cos(a), 0], [0, 0, 0, 1]];
function Rzm(a) = [[cos(a), -sin(a), 0, 0], [sin(a), cos(a), 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]];
function xf(M, p) = let (q = M * [p[0], p[1], p[2], 1]) [q[0], q[1], q[2]];

// Palm section functions
// Dorsal profile: facet over the limb, ramp down to finger-top height, a short level run, then
// a round-over that ends on the knuckle shoulder face (knuckle_x1).
knuckle_x1 = palm_len - (Re_max + joint_gap) * cos(mcp_rest_flex) + Re_max * sin(mcp_rest_flex);
knuckle_x0 = knuckle_x1 - knuckle_round;                 // round-over starts
ramp_x1 = knuckle_x0 - 2;                                // ramp ends
function zf(x) = x <= ramp_x0 ? lerp(zfA, palm_back_z, (x - palm_x0) / (ramp_x0 - palm_x0))
    : x <= ramp_x1 ? lerp(palm_back_z, zfB, (x - ramp_x0) / (ramp_x1 - ramp_x0))
    : let (d = min(knuckle_round, max(0, x - knuckle_x0)))
      zfB - (knuckle_round - sqrt(knuckle_round * knuckle_round - d * d));
// Half-width of the flat dorsal facet at x (where the organic crown rises above the facet plane).
function facet_half(x) = let (top = zf(x) + palm_facet_depth, vb = z_cut - palm_under, h = (top - vb) / 2,
                              q = 1 - palm_facet_depth / h) hyp(x) * pow(1 - pow(q, palm_exp), 1 / palm_exp);
y_arm0 = wrist_width / 2 + pad_t;                        // arm inner face: the gauntlet arms run inside the palm lugs
arm_gap = 0.5;
y_lug0 = y_arm0 + arm_t + arm_gap;                       // lug inner face
// Driving joint: the hinge of the shell that carries the tensioner. It is the wrist for the
// wrist-powered device and the elbow for the elbow-powered one, where that shell is the
// upper-arm cuff and the forearm part is fixed to the palm.
shoulder = arm_style == "shoulder";                      // shoulder cap hinged to an artificial upper arm
humeral = arm_style == "humeral" || shoulder;            // artificial elbow: no limb in the forearm part
carriage = arm_style == "humeral";                       // tendons pulled by a harness cable through a carriage on the forearm part
elbow = arm_style == "elbow" || humeral;                 // variants with a forearm part and an elbow hinge
cable_hole_d = 2.4;                                      // control cable passage (inner cable up to about 1.6 mm)
cable_housing_d = 5.4;                                   // seat for the cable housing (5 mm housing)
cable_nipple_d = 5;                                      // seat for the cable end in the carriage
lock_hole_d = 3.4;                                       // elbow lock: M3 screw or 3 mm pin
lock_r = 12;                                             // lock holes, distance from the elbow axis
lock_phi = 60;                                           // lock hole in the shell arm, angle above the proximal direction
lock_step = 30;
lock_n = 4;                                              // positions 0, 30, 60, 90 deg
lock_tab_r = 4;
// Shoulder hinge (shoulder variant): proximal of the upper-arm shell, axis parallel to the elbow axis.
// The cap's arms run inside the shell's lugs. The cap is a saddle over the shoulder: a closed lateral
// part with a floor that carries the arms, and a top band and two wings over the trunk.
// (ys_arm0, ys_lug0, sh_yw and the cap's extent follow the upper-arm shell: see SHOULDER VARIANT below.)
sh_n = len(up_sections);
sh_top = shoulder_cap_len + shoulder_cap_reach * tan(shoulder_slope);   // height of the top band at the medial rim
sh_Hz = sh_ap / 2;
sh_exp = 2.5;                                            // superellipse exponent of the servo pod's nose (pod_f); the cap uses shoulder_cap_exp
function sh_f(t) = pow(1 - pow(t, sh_exp), 1 / sh_exp);
// taper of the cap's sections lateral of the side of the trunk, for a surface that ends at Y = yl
function cap_f(t) = pow(1 - pow(t, shoulder_cap_exp), 1 / shoulder_cap_exp);
function sh_g(y, yl) = cap_f(min(0.985, max(0, (y + sh_yw) / (yl + sh_yw))));
drive_sections = elbow ? up_sections : fa_sections;
drive_flex_max = elbow ? elbow_flex_max : wrist_flex_max;
drive_name = elbow ? "elbow" : "wrist";
yd_arm0 = (elbow ? elbow_width : wrist_width) / 2 + pad_t;   // inner face of the driving shell's hinge arms
yd_lug0 = yd_arm0 + arm_t + arm_gap;                     // inner face of the lugs outside them
wrist_lock_x = 2 * lug_r + 2;                            // elbow variant: second pin that fixes the forearm part to the palm
sh_off = lug_r + 20;                                     // shoulder axis to the end of the shell and to the cap's end wall
// Forearm part of the elbow variant: a shell through forearm_sections, fixed to the palm
fa_n = len(fa_sections);
fa_d0 = fa_sections[0][0];
fa_d1 = fa_sections[fa_n - 1][0];
function secS(S, d) = let (n = len(S))
    d <= S[0][0] ? [S[0][1], S[0][2], S[0][3]] :
    d >= S[n - 1][0] ? [S[n - 1][1], S[n - 1][2], S[n - 1][3]] :
    let (k = max([for (j = [0:n - 2]) if (d >= S[j][0]) j]),
         t = sstep((d - S[k][0]) / (S[k + 1][0] - S[k][0])))
    [lerp(S[k][1], S[k + 1][1], t), lerp(S[k][2], S[k + 1][2], t), lerp(S[k][3], S[k + 1][3], t)];
fa_guide_d = fa_d1 - 4;                                  // its proximal face, distance from the wrist position
// Covered tendon duct along the crown of the forearm part: the tendons run fa_duct_rise above
// the shell, under fa_duct_cover of material, from the distal rim to the guide.
fa_duct_cover = 1.2;
fa_duct_d = tendon_hole_d + 0.4;                         // bore diameter
fa_duct_rise = fa_duct_d / 2 + 0.4;                      // bore centre above the shell crown
fa_duct_pitch = fairlead_pitch;                          // the tendons keep the palm fairlead pitch in the duct
fa_duct_w = 4 * fa_duct_pitch + 8;
function fa_tz(d) = secS(fa_sections, d)[1] / 2 + pad_t + shell_t + fa_duct_rise;
function fa_zo(d, y) = let (s = secS(fa_sections, d))   // outer shell surface at lateral position y
    (s[1] / 2 + pad_t + shell_t) * pow(1 - pow(y / (s[0] / 2 + pad_t + shell_t), s[2]), 1 / s[2]);
fa_duct_n = 24;
function fa_duct_s(k) = lerp(fa_d0 + 0.4, fa_duct_end, k / fa_duct_n);
fa_guide_z = fa_tz(fa_guide_d);                          // tendon height at the proximal end of the duct
wrist_flare_len = 14 + lug_blend_len;                    // length over which the palm widens towards the wrist lugs
// Palm half-width: wrist to knuckles, plus a flare at the wrist end out to the outer faces of the
// lugs, so that the lugs lie in the side walls instead of standing off them.
function hyp0(x) = lerp(wrist_width / 2 + pad_t + shell_t, palm_width / 2,
                        sstep((x - palm_x0) / (palm_len - palm_x0)));
function hyp(x) = hyp0(x) + max(0, y_lug0 + lug_t - hyp0(palm_x0)) * (1 - sstep((x - palm_x0) / wrist_flare_len));

// Joint frames
// (the knuckle frames are pitched by the rest flexion, so the fingers droop at rest)
M_knuckle = Tm([palm_len, y_split, mcp_axis_z]);
M_grp_r = M_knuckle * Rym(mcp_rest_flex);
M_grp_u = M_knuckle * Rzm(-knuckle_sweep_angle) * Rxm(palm_arch_angle) * Rym(mcp_rest_flex);
M_thumb = Tm([thumb_x_e, hyp(thumb_x_e) + thumb_standoff, thumb_pos_z])
          * Rzm(thumb_abduction) * Rym(thumb_pitch) * Rxm(-thumb_opposition);
M_D = Tm([palm_x0, 0, zfA]) * Rym(facet_ang);            // dorsal facet frame
function Mf(i) = i == 4 ? M_thumb : (i < 2 ? M_grp_r : M_grp_u) * Tm([0, dyl[i], 0]);
function Mp(i, c) = Mf(i) * Rym(c * dFlex1[i]);
function Md(i, c) = Mp(i, c) * Tm([dL1[i], 0, 0]) * Rym(dRest2[i] + c * dFlex2[i]);

// Tendon routing points on the dorsal facet (facet frame u, v)
function fu(x) = (x - palm_x0) / cos(facet_ang);
function p2uv(i) = i == 4
    ? [fu(thumb_x_e - 6), p2uv(0)[1] + 4.7]            // just radial of the index exit
    : let (g = xf(Mf(i), [-(dRe[i] + joint_gap + palm_run + palm_rise), 0, 0])) [fu(g[0]), g[1] * cover_pinch];
u_a = fl_rim;
u_fl = u_a + 1.5;
u_b = max([for (i = [0:3]) p2uv(i)[0]]) + 4;
w_a = 2 * fairlead_pitch + 4.5;
w_b = max([for (i = [0:4]) abs(p2uv(i)[1])]) + 4;
run_roof = 1.2;                                          // skin left over the closed dorsal tendon runs
run_depth = run_roof + tendon_hole_d;                    // floor of the dorsal runs below the facet
run_ctr = run_roof + tendon_hole_d / 2;
access_d = tendon_hole_d + 2;                            // access window at each dorsal tendon bend

// Forearm / gauntlet functions
g_n = len(drive_sections);
g_d0 = drive_sections[0][0];
g_d1 = drive_sections[g_n - 1][0];
// gauntlet rim: level with the palmar face of the palm (wrist straight); in the shoulder variant the
// upper-arm shell's bed is its medial elbow plate, which lies just medial of the forearm part's bed
g_zcut = shoulder ? z_cut - arm_gap - lug_t : z_cut;
function fsec(d) = let (S = drive_sections)
    d <= g_d0 ? [S[0][1], S[0][2], S[0][3]] :
    d >= g_d1 ? [S[g_n - 1][1], S[g_n - 1][2], S[g_n - 1][3]] :
    let (k = max([for (j = [0:g_n - 2]) if (d >= S[j][0]) j]),
         t = sstep((d - S[k][0]) / (S[k + 1][0] - S[k][0])))
    [lerp(S[k][1], S[k + 1][1], t), lerp(S[k][2], S[k + 1][2], t), lerp(S[k][3], S[k + 1][3], t)];
function g_hz(d) = fsec(d)[1] / 2 + pad_t + shell_t;         // crown height of the shell's outer skin
function g_flare(d) = brim_flare * sstep((d - (g_d1 - 12)) / 12);
// Side flare of the outer skin at the distal end: the shell widens (sideways only) to just outside
// the outer faces of the hinge arms, so the arms run out of the wall without a step.
function g_wide(d) = max(0, yd_arm0 + arm_t + 0.3 - (drive_sections[0][1] / 2 + pad_t + shell_t))
                     * (1 - sstep((d - g_d0) / arm_blend_len));
function g_top(d) = fsec(d)[1] / 2 + pad_t + shell_t + g_flare(d);
// The tensioner body is part of the gauntlet: its underside (deck frame origin) sits below the shell
// crown, so the slider channels are sunk into the shell wall instead of standing on a raised deck.
deck_sink = 1.5;
deck_raise = -deck_sink;
// The deck is tilted to follow the taper of the forearm, so it stands deck_raise above the shell
// crown along its whole length instead of only at its proximal end.
deck_ang = atan((g_top(act_off + act_len) - g_top(act_off)) / act_len);
function deck_chord(t) = lerp(g_top(act_off), g_top(act_off + act_len), t);
z_deck = deck_chord(0.5) + deck_raise                    // deck centre, top face
    + max([for (t = [0:0.25:1]) g_top(act_off + act_len * t) - deck_chord(t)]);
function deck_z(d) = z_deck + (min(d, act_off + act_len) - act_off - act_len / 2) * tan(deck_ang);
arm_blend_len = 48;                                      // length over which the hinge arms fade into the shell
arm_swing_r = lug_r + 1;                                 // pocket in the palm for each arm: arm half-height plus clearance
lug_swing_r = norm([lug_r, z_cut]) + 1;

// Actuation module (deck frame: origin at deck centre, top face, +X distal)
act_wall_end = 5;
act_floor = 1.2;
slider_w = 7.6;
slider_h = 7.0;
slider_len = 12.5;
act_chan_h = slider_h + 0.4;
act_h = act_floor + act_chan_h;
act_lip = 1.2;                                           // 45 deg retaining lip on each side of a slider channel
act_land = 0.4;                                          // vertical land at the lip tip (no knife edge)
act_window = slider_len + 0.5;                           // lip-free loading window at the proximal end of each channel
slider_cham = act_lip + act_land - slide_clear - (act_chan_h - slider_h) + 0.3;   // slider top chamfer: 0.3 mm lift play under the lips
act_axis_z = act_floor + slider_h / 2;
act_edge = 1.2;                                          // rounding of the tensioner block's top edge
act_foot = 1.5;                                          // how far the block's foot spreads on the shell at the front
act_flare = 8;                                           // how far each side of the block spreads on the shell (sloped sides)
act_tail = 14;                                           // how far the rear of the block runs down the shell (sloped rear)
// Tensioner cover: a flat lid that slides in from the rear between two 45 deg guides and lies
// flush with the top of the block. It rests on the channel lips and the walls between channels.
lid_t = 1.6;                                             // depth of the lid pocket; the block is this much taller than the channels
lid_guide = 2;                                           // width of each guide at the top of the block
lid_front = 2.5;                                         // block top left in front of the pocket (end stop)
lid_clear = 0.25;                                        // lid to guides (horizontal) and to the end stop, per side
lid_sink = 0.1;                                          // lid top below the block top
lid_catch = 0.35;                                        // height of the detent under the lid
act_top = act_h + lid_t;                                 // top of the block (deck frame)
lid_wb = act_width - 2 * act_edge - 2 * lid_guide + 2 * lid_t;   // pocket width at its floor
rib_round = 1.5;                                         // rounding of the front ramp ribs' top edges
adj_head_d = 6.5;                                        // clearance for an M3 adjuster screw head
act_adjust = act_len - 2 * act_wall_end - slider_len;    // tension adjustment range
M_deck = Tm([-(act_off + act_len / 2), 0, z_deck]) * Rym(deck_ang);

adj_access = 20;                                         // groove behind the block for the adjuster heads and the driver
// Front ramp: the block comes down on a diagonal to the distal rim of the gauntlet
ramp_d0 = g_d0 + rim_round + 1;                          // where the ramp meets the shell
ramp_w = act_width - 10;                                 // ramp width at the rim

// Grip metric: distance between the thumb pad and the index pad centres
function pad_point(i, c) = xf(Md(i, c), [dL2[i] * 0.75, 0, -dZb[i]]);
function grip_aperture(c) = norm(pad_point(4, c) - pad_point(0, c));
pinch_scan = [for (k = [0:50]) [grip_aperture(k / 50), k / 50]];
pinch_min = min([for (p = pinch_scan) p[0]]);
pinch_pose = [for (p = pinch_scan) if (p[0] == pinch_min) p[1]][0];

// ---------------------------------------------------------------------------
//  Tendon travel estimate
//  Assumption: at each joint the tendon is a straight chord between the end of
//  the closed bore in the proximal part and the start of the bore in the
//  distal part; contact with other surfaces, friction and stretch are ignored.
// ---------------------------------------------------------------------------
function bore_start(Re, a) = let (F0 = [sqrt(pow(Re + 1, 2) - rt * rt), -rt])
    [F0[0] * cos(a) + F0[1] * sin(a), -F0[0] * sin(a) + F0[1] * cos(a)];
// End of the closed bore in the proximal part (X relative to the joint axis). It runs into the
// knuckle as far as the tendon never has to turn back from it at the joint limit amax, and never
// further than the tendon offset behind the axis, so the lever arm is not shortened.
function bore_end_x(Re, amax) = max(-(Re + joint_gap), min(bore_start(Re, amax)[0], -rt) - 0.5);
function joint_travel(Re, a0, a1, amax) = let (E = [bore_end_x(Re, amax), -rt])
    norm(bore_start(Re, a0) - E) - norm(bore_start(Re, a1) - E);
function digit_travel(i, c = 1) = joint_travel(dRe[i], 0, c * dFlex1[i], dFlex1[i])
    + joint_travel(dRe[i], dRest2[i], dRest2[i] + c * dFlex2[i], dRest2[i] + dFlex2[i]);
travel_req = [for (i = [0:4]) digit_travel(i)];
travel_max = max(travel_req);

// Servo drive (wrist variant): a covered pod on the crown of the gauntlet, in place of the
// tensioner block, holds one or two servos on their sides, the board and the battery. The pod is
// a superelliptical loft with rounded ends, split on a flat plane through the servo shafts into
// `servo_tray` (base) and `servo_cover`. Each servo carries a stepped drum: the large step takes
// finger tendons, the small step the thumb tendon.
servo_on = drive == "servo";
noact = humeral || servo_on;                             // gauntlet without the tensioner block
drum_rf = max([for (i = [0:3]) travel_req[i]]) / (servo_sweep * PI / 180);   // large step: finger stroke over servo_sweep
drum_rt = travel_req[4] / (servo_sweep * PI / 180);                          // small step: thumb stroke
drum_gw = 2.4;                                           // width of the thumb groove
drum_nb = servo_count == 1 ? 4 : 3;                      // most finger tendons that share the large groove
drum_tp = tendon_d + 0.2;                                // pitch of the tendons lying side by side in it
drum_gb = drum_nb * drum_tp + 0.4;                       // width of the large groove
drum_ft = 1;                                             // flange thickness
drum_rim = 2;                                            // flange height above the groove
drum_w = 3 * drum_ft + drum_gb + drum_gw;
tr_floor = 1.6;                                          // pod floor over the gauntlet
tr_hb = servo_body[2] / 2;                               // servos are centred on the centre line, shafts sideways
tr_ytab = -tr_hb + servo_tab[2];                         // underside of the tabs (for the servo whose drum is on +Y)
tr_zf = max(4, drum_rf + drum_rim + 1.5 - servo_body[1] / 2);   // servo seat above the crown
tr_zax = tr_zf + servo_body[1] / 2;                      // servo shaft axis = split plane between base and cover
tr_yd = tr_hb + 1 + drum_w;                              // outer face of a drum
tr_zd = tr_zax + drum_rf + drum_rim + 0.8;               // top of a drum, with clearance
pod_drop = 6;                                            // the pod's widest level, below the crown
pod_n = 4;
tr_yb = tr_hb + servo_fit + 1.6;                         // side face of a servo cradle
// Electronics board on edge along +Y, outside the distal drum, its ends in grooves in the two noses.
// The places below are those of the KiCad layout (electronics/kicad/pechand-board): u from the
// board's proximal end, v up from its lower edge, on the outer (copper) face unless noted.
// Outer face: USB-C breakout and status LED at the proximal end, CH340N, ATtiny3224, the two servo
// plugs lying along the upper edge pointing distally, the upright headers along the lower edge, the
// 5 V boost at the distal end. Inner face (towards the servos): the charger module at the proximal end.
pcb_y0 = tr_yd + 1.5;                                    // inner face of the board
pcb_z0 = -1.5;                                           // lower edge, below the crown, in a shallow groove in the floor (the floor falls away at the side)
pcb_zt = pcb_z0 + pcb_size[1];                           // upper edge
pcb_x0 = -pcb_size[0] / 2;                               // proximal end
brd_y0 = pcb_y0 + pcb_size[2];                           // outer (copper) face
chg_y0 = pcb_y0 - charger_size[2];                       // charger module: its back on the inner face, components towards the servos
usb_uv = [0.5, 14.5];                                    // USB-C breakout: proximal end of the module, centre height
usb_z = pcb_z0 + usb_uv[1];                              // its receptacle's centre height
usb_y = brd_y0 + usb_breakout_size[2] - 1.6;             // its receptacle's centre (3.2 mm thick receptacle)
led_uv = [6.0, 3.2];                                     // status LED (1206, emitting outwards)
chg_uv = [14.5, 9.5];                                    // charger module centre (inner face; its USB-C at u = 0, unused, behind the end wall)
srv_plug_u = [36.0, 55.44];                              // servo headers: proximal end of the housing (3 pins, plugs pointing distally)
srv_plug_v = 16.46;                                      // their centre height
// upright headers (u of the centre, number of pins): cell, button, sensor [GND, SEN, VDD], main switch
conn_hdr = [[75.18, 2], [81.74, 2], [89.57, 3], [97.4, 2]];
conn_v0 = 3.1;                                           // lower end of their housings
conn_hh = 2.54;                                          // housing length, below the plug
function conn_w(n) = plug_size[0] - (3 - n) * 2.54;      // a 2-contact plug is one pitch narrower
conn_top = pcb_z0 + conn_v0 + conn_hh + plug_size[2];    // upper end of the upright plugs, where the leads leave
cell_r = battery_size[1] / 2 + servo_fit;                // radius of the cell's seat
cell_y = tr_yd + 1.2 + cell_r;                           // the cell lies along the pod on -Y, past the proximal drum
cell_z = tr_zax;                                         // its axis is on the split plane: it drops into the base
cell_sx = battery_size[0] / 2 - 10;                      // its two saddles
pod_ym = cell_y + cell_r + 2.5;                          // inner width on -Y (cell)
// inner width on +Y: the parts on the board's outer face under the curved wall, and 3 mm over the
// upright plugs for their leads (the width at which the inner surface clears point [y, z])
function pod_yp_for(y, z) = let (r = pow(1 - pow((z + pod_drop) / (tr_zd + 2.5 + pod_drop), pod_n), 1 / pod_n))
    (2 * y + pod_ym - r * pod_ym) / (1 + r);
pod_yp = max(brd_y0 + pcb_side_h[0] + 2 * servo_fit + 3.6, pod_yp_for(brd_y0 + plug_size[1] + 1, conn_top + 3),
             pod_yp_for(brd_y0 + usb_breakout_size[2] + servo_fit, usb_z + 4.5), pod_yp_for(brd_y0 + plug_size[1] + servo_fit, pcb_zt));
pod_hy = (pod_yp + pod_ym) / 2;                          // inner half-width
pod_yc = (pod_yp - pod_ym) / 2;                          // centre of the pod from the servo line; the pod is centred on the gauntlet
sens_y = pod_yc - 7.5;                                   // sensor cable exit
spine_y = 3.5;                                           // wire channel over the servos: notch in each cover rib
spine_w = 4;
spine_h = 3.5;
function pod_w(z) = pod_hy * pow(1 - pow((z + pod_drop) / (pod_zt + pod_drop), pod_n), 1 / pod_n);   // inner half-width at height z
pod_zt = tr_zd + 2.5;                                    // inner top above the crown
function pod_f(x, nose) = sh_f(min(0.985, max(0, (abs(x) - tr_len / 2) / nose)));
function pod_z(y) = (pod_zt + pod_drop) * pow(1 - pow(abs(y - pod_yc) / pod_hy, pod_n), 1 / pod_n) - pod_drop;   // inner surface in the cavity
tr_x1 = (tr_cell + tr_wall) / 2;                         // centre of the distal row
tr_xs = servo_body[0] / 2 - servo_shaft_x;               // shaft axis from the centre of a row (distal)
tr_cov = tr_len / 2 + 5;                                 // the two cover screws, in the ends
sw_x = -tr_x1 + 1.2 + 1.6 + switch_size[0] / 2 + 0.5;    // main switch under the roof, beside the rib of the proximal servo
tr_ang = atan((g_top(tray_off + tr_len) - g_top(tray_off)) / tr_len);
tr_zc = g_top(tray_off + tr_len / 2);
M_tray = Tm([-(tray_off + tr_len / 2), -pod_yc, tr_zc]) * Rym(tr_ang);
M_tray_inv = Rym(-tr_ang) * Tm([tray_off + tr_len / 2, pod_yc, -tr_zc]);
// One pod for both hands: on a left hand the pod is not mirrored with the rest (the top-level
// mirror is undone here), so the same board, tray and cover serve both; the tendons change drums.
M_pod = side == "left" ? [[1, 0, 0, 0], [0, -1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]] * M_tray : M_tray;
// groove centre (Y, in the pod frame) and row (X) for each digit's tendon
// (finger tendons that share a groove lie side by side in it, each with its own knot hole)
function drum_k(i) = servo_count == 1 ? i - 1.5 : i == 0 ? 0 : i - 2;   // place across the large groove
// servo row of each digit's tendon (0 = distal, drum on +Y, the board's side; 1 = proximal, drum on
// -Y): thumb and index on the drum on their own side of the pod, so the tendons do not cross. The pod
// is the same for both hands, so on a left hand thumb and index move to the other drum.
function drum_s(i) = servo_count == 1 ? 0 : (i == 4 || i == 0) == (side != "left") ? 0 : 1;
function drum_y(i) = (drum_s(i) == 0 ? 1 : -1) * (i == 4 ? tr_hb + 1 + 2 * drum_ft + drum_gb + drum_gw / 2
                                                        : tr_hb + 1 + drum_ft + drum_gb / 2 + drum_k(i) * drum_tp);
function drum_x(i) = (drum_s(i) == 0 ? tr_x1 : -tr_x1) + tr_xs;
// Driving joint: straight span from the last fixed tendon guide P to the module entry G, both
// relative to the joint axis. P is the palm fairlead mouth (wrist) or the guide at the proximal
// end of the forearm part (elbow).
P_fl = elbow ? [elbow_dist - fa_guide_d, fa_guide_z] : [palm_x0, zfA - run_ctr];
G_act = let (g = xf(M_deck, [act_len / 2, 0, act_axis_z])) [g[0], g[2]];
function wrist_travel(a) =
    let (P = [P_fl[0] * cos(a) + P_fl[1] * sin(a), -P_fl[0] * sin(a) + P_fl[1] * cos(a)])
    norm(P - G_act) - norm(P_fl - G_act);
function wrist_for(t, lo = 0, hi = 90, n = 24) =
    n == 0 ? (lo + hi) / 2 :
    wrist_travel((lo + hi) / 2) < t ? wrist_for(t, (lo + hi) / 2, hi, n - 1)
                                    : wrist_for(t, lo, (lo + hi) / 2, n - 1);
wrist_needed = wrist_for(travel_max);
// Tendon carriage (transhumeral and shoulder variants): the five tendons end in a carriage that
// slides in a dovetail track on the crown of the forearm part and is pulled by the control cable.
// The cable housing stops on the forearm part, so the hand is independent of the elbow angle.
// Track frame M_trk: origin at the distal end of the track on the tendon line, +X proximal along
// the crown, +Z away from the shell (the frame is mirrored; the track is symmetric).
car_len = 14;
car_w = 4 * fa_duct_pitch + 10;
trk_wall = 3;
trk_w0 = -(fa_duct_d / 2 + 0.3);                         // track floor
trk_top = 4.5;                                           // top of the dovetail
trk_in = 3.2;                                            // dovetail narrowing per side
trk_a0 = 1.5;                                            // end wall
trk_a1 = trk_a0 + travel_max + 4 + car_len;              // end of the working length
trk_a2 = trk_a1 + car_len + 1;                           // end of the entry pocket
trk_len = trk_a2 + 8;                                    // with the housing stop
trk_d0 = fa_guide_d - trk_len;
trk_ang = atan2(fa_tz(fa_guide_d) - fa_tz(trk_d0), trk_len);
M_trk = [[-cos(trk_ang), 0, sin(trk_ang), -trk_d0], [0, 1, 0, 0], [sin(trk_ang), 0, cos(trk_ang), fa_tz(trk_d0)], [0, 0, 0, 1]];
cable_w = cable_nipple_d / 2 + 2.1;                      // cable height above the tendon line
car_top = trk_top + 3;
fa_duct_end = humeral ? trk_d0 + 0.5 : fa_guide_d;
function car_u(c) = trk_a0 + 1 + c * travel_max;         // carriage position along the track

// ---------------------------------------------------------------------------
//  SHOULDER VARIANT (arm_style = "shoulder")
//  The palm frame is unchanged; the elbow and shoulder axes are its Z axis (lateral +Z, medial -Z)
//  instead of its Y axis. With the arm hanging the palm therefore faces the body, the thumb points
//  forward (+Y) and the elbow flexes forward. Assumed: no residual arm, so the shells hold no limb;
//  the hand is closed by servos in the forearm part, the elbow is pinned at an angle and the
//  shoulder hinge is free. The forearm part is a closed housing through forearm_sections, split on
//  the palm bed plane into the shell (`forearm`, open towards the body) and a flat tray
//  (`forearm_cover`) that carries the servos, the drums, the electronics board and the cell. Both
//  hinges are pairs of plates parallel to the beds of the parts.
// ---------------------------------------------------------------------------
sf_tray_t = 2.4;                                         // tray plate, medial of the forearm's rim (the palm bed plane)
sf_wall = shell_t;                                       // end walls of the housing
sf_end_r = 3;                                            // rounding of the housing's end edges
// Elbow: a solid tongue on the forearm part between a fork of two plates on the upper-arm shell.
su_hw = max([for (q = up_sections) q[1]]) / 2 + pad_t + shell_t;   // widest half of the upper-arm shell, front to back
sf_d0 = fa_d0;                                           // distal end of the housing
sf_d1 = elbow_dist - su_hw - 2;                          // proximal end: clear of the upper arm at 90 deg of elbow flexion
sf_ty = lug_r;                                           // front edge of the tongue (the upper arm folds in front of it)
su_zb = g_zcut;                                          // outer face of the fork's medial plate (bed of the upper-arm shell)
su_zt = g_hz(g_d0);                                      // outer face of the fork's lateral plate (crown of the upper arm at the elbow)
sf_zt = su_zt - lug_t - arm_gap;                         // lateral face of the tongue
sf_lock_a = 180 + lock_phi;                              // lock hole in the tongue: angle about the elbow axis, forearm frame
sf_lock_p = [-elbow_dist + lock_r * cos(sf_lock_a), lock_r * sin(sf_lock_a)];
// Carrying angle: the elbow axis is the forearm's Z axis, tilted by carry_angle in the upper-arm frame
// (direction sf_n). w = distance along the axis in the upper-arm frame = palm-frame z + sf_ct. The medial
// fork plate is a wedge flat on the bed whose inner face is perpendicular to the axis; it is lug_t thick at
// its root, so the forearm (and everything on it) sits sf_ct further along the axis.
sf_n = [-sin(carry_angle), 0, cos(carry_angle)];
sf_root_x = -g_d0 - 20;                                  // proximal end of the fork plates' root (band of the shell wall)
sf_win = (su_zb + lug_t) * cos(carry_angle) - sf_root_x * sin(carry_angle);   // inner face of the medial plate (w)
sf_ct = sf_win + arm_gap - z_cut;                        // forearm offset along the axis
su_wt = su_zt + sf_ct;                                   // outer face of the lateral plate (w)
sf_wcb = su_zb * cos(carry_angle) + wrist_cb + wrist_cb_d / 2 * tan(carry_angle);   // top of the barb counterbore in the bed face (w)
elbow_pin_len = su_wt - sf_wcb + snap_play;              // printed pin through the fork and the tongue, head on the lateral face
sf_lock_len = su_wt - (su_zb * cos(carry_angle) - (lock_r + lock_tab_r) * sin(carry_angle)) + nut_h + 2;   // lock screw, at least
// Shoulder: lugs at the bed and at the crown of the upper-arm shell, the cap's arms inside them
su_ztop = g_top(g_d1) - rim_round;                       // outer face of the lateral shoulder lug
sh_zc = (g_zcut + su_ztop) / 2;                          // middle of the shoulder hinge (origin of the cap frame)
ys_lug0 = (su_ztop - g_zcut) / 2 - lug_t;                // inner face of the shoulder lugs, from sh_zc
ys_arm0 = ys_lug0 - arm_gap - arm_t;                     // inner face of the cap arms
ys_cut = ys_arm0 + arm_t;                                // outer face of the cap arms
// assumed side of the trunk (cap frame): 3 mm medial of the most medial point of the arm, the
// fingertips of the open hand (rest posture, without the grip pads), so the hanging hand clears the hip
sh_med = min(concat([g_zcut, z_cut - sf_tray_t], [for (i = [0:4]) xf(Md(i, 0), [dL2[i], 0, -dZb[i]])[2]]));
sh_yw = sh_zc - sh_med + 3;
sh_ymed = sh_yw + shoulder_cap_reach;                    // medial rim of the cap (its bed face) at Y = -sh_ymed
sh_ylat = sh_depth - sh_ymed;                            // lateral end of the cap
// Servo housing. The servos stand on the tray with their shafts lateral, in two rows in tandem as
// in the pod; the drums lie above them, so the tendons run along the forearm. The board stands on
// edge in front of the servos (towards the thumb side), the cell lies behind them.
// The forearm housing still holds the envelope of the earlier XIAO board (74 x 19 mm); the
// 121.5 mm ATtiny board of the pod does not fit it yet (docs/pechand-variants.md).
sf_pcb_size = [74, 19, 1.6];
sf_pcb_side_h = [5.5, 5];
sb_hy = servo_body[1] / 2;                               // half thickness of a servo, front to back
sf_ys = drum_rim + 2;                                    // the proximal servo sits this much further back: its tendons pass the distal drum
function sf_sy_off(k) = k == 0 || servo_count == 1 ? 0 : -sf_ys;
sf_pcb_off = max(sb_hy + 0.5, sf_sy_off(1) + sb_hy + sf_pcb_side_h[1] + 2 * servo_fit);   // inner face of the board from the distal servo's centre line
sf_cell_off = sf_sy_off(1) - sb_hy - 0.5 - cell_r;       // axis of the cell from the distal servo's centre line
// centre the layout on the forearm, but keep the USB plugs in front of the tongue
sf_y0 = max(-(sf_pcb_off + sf_pcb_size[2] + sf_pcb_side_h[0] + servo_fit + sf_cell_off - cell_r) / 2,
            sf_ty + 2 + 1.5 + charger_size[2] - sf_pcb_off);
function sf_sy(k) = sf_y0 + sf_sy_off(k);                // centre line of servo k (0 = distal)
sf_pcb_y = sf_y0 + sf_pcb_off;                           // inner face of the board
sf_cell_y = sf_y0 + sf_cell_off;
sf_x1 = tr_x1;                                           // half the pitch of the two rows
sf_xc = -sf_d1 + sf_wall + 1 + sf_x1 + tr_cell / 2;      // between the rows (the proximal row ends 1 mm from the end wall)
function sf_sx(k) = sf_xc + (k == 0 ? sf_x1 : -sf_x1);   // middle of row k
function sf_dx(k) = sf_sx(k) + tr_xs;                    // shaft of servo k
sf_zd0 = z_cut + servo_body[2] + 1;                      // horn face of the drums (servos stand on the tray)
sf_zf = sf_zd0 + drum_ft + drum_gb / 2;                  // finger groove
sf_zth = sf_zd0 + 2 * drum_ft + drum_gb + drum_gw / 2;   // thumb groove
sf_zdt = sf_zd0 + drum_w;                                // top of the drums
// tendon leaving drum k: the distal drum on its front, the proximal drum on its back
function sf_tan(i) = let (k = i == 4 || i == 0 || servo_count == 1 ? 0 : 1, r = i == 4 ? drum_rt : drum_rf)
    [sf_dx(k), sf_sy(k) + (k == 0 ? r : -r), i == 4 ? sf_zth : sf_zf + drum_k(i) * drum_tp];
sf_mod_x0 = -sf_d1 + sf_wall + 0.3;                      // modules at the proximal end, USB sockets in the end wall
sf_pcb_x0 = sf_mod_x0 - 0.3 - 1.1;                       // board end, 1.1 mm into a groove in the end wall
sf_pcb_z0 = z_cut - 1;                                   // lower edge of the board, in a groove in the tray
sf_cell_x = -sf_d1 + sf_wall + 1 + battery_size[0] / 2 + servo_fit;
sf_cell_z = z_cut + cell_r + 0.4;
// tendon bores through the distal end wall, level, at the palm fairlead pitch
sf_bore_z = min([for (i = [0:4]) fa_zo(sf_d0 + sf_end_r, fl_slot[i] * fairlead_pitch)]) - tendon_hole_d / 2 - 1.6;
// main switch and button on the front wall (thumb side), at the widest level of the forearm
sf_sw_x = -(sf_d0 + sf_wall + 8);
sf_btn_x = sf_sw_x - 13;
function sf_yi(d, z) = let (s = secS(fa_sections, d))   // inner front-back half-width of the housing at height z
    (s[0] / 2 + pad_t) * pow(1 - pow(min(1, abs(z) / (s[1] / 2 + pad_t)), s[2]), 1 / s[2]);
function sf_zi(d, y) = let (s = secS(fa_sections, d))   // inner crown height of the housing at y
    (s[1] / 2 + pad_t) * pow(1 - pow(min(1, abs(y) / (s[0] / 2 + pad_t)), s[2]), 1 / s[2]);
sf_btn_y = sf_yi(-sf_btn_x, 0);                          // inner face of the front wall at the button
sf_sw_y = sf_yi(-sf_sw_x, 0);
// tray screws: two into bosses on the distal end wall, two into the underside of the tongue
sf_screws = [[-(sf_d0 + sf_wall + 3.4), 16], [-(sf_d0 + sf_wall + 3.4), -16], [-sf_d1 - 7, -6], [-sf_d1 - 7, -26]];

// ===========================================================================
//  PARAMETER CHECKS (dimensional relationships only — not mesh, interference,
//  mechanical or clinical validation)
// ===========================================================================
assert(side == "right" || side == "left", "side must be right or left");
assert(len(finger_prox_len) == 4 && len(finger_dist_len) == 4 && len(finger_width) == 4
       && len(finger_thick) == 4, "finger vectors need 4 entries: index, middle, ring, little");
assert(knuckle_row <= palm_width, str("fingers plus gaps (", knuckle_row, " mm) are wider than palm_width: reduce finger_width or set auto_fit"));
assert(layout_plate >= -1 && layout_plate <= 4, "layout_plate must be -1 (all plates) or 0..4");
assert(min(dT) >= 12.5, "digit thickness below 12.5 mm leaves no room for pin, tendon and elastic");
assert(min(dW) >= 14, "digit width below 14 mm leaves hinge ears too thin");
for (i = [0:4]) assert(dL1[i] >= 2.6 * dRe[i] && dL2[i] >= 3.4 * dRe[i],
    str(digit_names[i], ": a phalanx is too short for its hinges (proximal at least ", 2.6 * dRe[i], " mm, distal at least ", 3.4 * dRe[i], " mm for this thickness)"));
for (i = [0:4]) {
    assert(rt - tendon_hole_d / 2 - pin_run_d / 2 >= min_wall,
           "tendon passage too close to the hinge pin: raise tendon_axis_offset");
    assert(dZb[i] - rt - tendon_hole_d / 2 >= min_wall,
           str(digit_names[i], ": tendon passage too close to the palmar flat"));
    assert(dRe[i] - elastic_depth - pin_run_d / 2 >= 2 * min_wall,
           str(digit_names[i], ": elastic groove too close to the hinge pin"));
    assert((dWt2[i] - tendon_slot_w) / 2 >= 2 * nozzle_d,
           str(digit_names[i], ": hinge knuckle too narrow beside the tendon slot"));
    assert((dWp[i] - dWt2[i]) / 2 - side_gap >= 3 * nozzle_d,
           str(digit_names[i], ": hinge ears thinner than three perimeters"));
}
assert(joint_gap >= 0.2 && side_gap >= 0.15, "moving clearances below the printable range");
assert(shell_t >= 4 * nozzle_d, "shell_t must allow at least four perimeters");
assert(palm_dorsal_t >= run_depth + 3 * layer_h * 2, "palm_dorsal_t too thin for the dorsal tendon runs");
assert(z_cut < -lug_r + 3, "palm_thick too small: wrist lugs are not covered by the side walls");
assert(cav_end + 6 <= palm_len - Re_max - joint_gap - palm_run - palm_rise - grp_len[1] * sin(knuckle_sweep_angle),
       str("knuckle block too short: stump_len can be at most ",
           palm_len - Re_max - joint_gap - palm_run - palm_rise - grp_len[1] * sin(knuckle_sweep_angle) - 6 - pad_t, " mm for this palm_len"));
assert(thumb_x_e >= cav_end + 12, "thumb_pos_x must sit on the solid knuckle block");
assert(thumb_x_e <= palm_len - 20, "thumb_pos_x too close to the index knuckle");
assert(facet_half(palm_x0 + u_b * cos(facet_ang)) >= w_b + 0.5 && facet_half(palm_x0) >= w_a + 0.5,
       "dorsal tendon runs reach beyond the flat dorsal facet: raise palm_facet_depth, palm_exp or palm_width");
assert(knuckle_round >= 0 && knuckle_round <= Re_max - 3.5, "knuckle_round leaves less than 3.5 mm of extension stop face");
assert(ramp_x1 >= ramp_x0 + 8, "knuckle_ramp_len too short for the ramp and the knuckle round-over");
assert(fu(ramp_x0) >= u_b + 1, "knuckle_ramp_len too long: the ramp starts over the dorsal tendon runs");
assert(palm_back_z >= zfB && palm_back_z <= zfA, "palm_back_z must lie between the knuckle top and the wrist-end facet height");
assert(mcp_axis_z - max(dZb) >= z_cut - 0.01, "finger palmar flats would sit below the palm bed plane: raise mcp_axis_z or palm_thick");
assert(pin_style == "snap" || pin_style == "rod", "pin_style must be \"snap\" or \"rod\"");
assert(wrist_fit_min > 0.5 && wrist_fit_min <= 1 && wrist_fit_max >= 1 && wrist_fit_max <= 1.4, "wrist_fit_min / wrist_fit_max out of range");
assert(min(dZb) - rt - tendon_d / 2 >= tendon_lip, "tendon lips would touch the tendon line: raise finger thickness or lower tendon_axis_offset");
assert(tendon_mouth_w < tendon_slot_w, "tendon mouth is not narrower than the slot: tendon_d too large for tendon_hole_d");
assert(palm_cover_start == 0 || (palm_cover_start >= palm_x0 + rim_round + 2 && palm_cover_start <= cav_end),
       str("palm_cover_start must be 0 (automatic) or between ", palm_x0 + rim_round + 2, " and the end of the limb cavity (", cav_end, ")"));
assert(cover_lip > cover_fit + 0.1 && cover_lip_h < cover_seat_z && cover_seat_z < palm_cover_t, "palm cover lip or seat out of range");
for (i = [0:4], e = [-1, 1]) assert(2 * pad_hw(i, (knot_x(i) + e * anchor_len / 2) / dL2[i]) - anchor_d >= 2 * min_wall,
    str("anchor pocket too wide for the palmar flat of digit ", i, ": reduce anchor_d"));
for (i = [0:4]) assert(elastic_zs(i) - elastic_anchor_depth + dZb[i] - anchor_depth >= min_wall
                       && dist_top(i, (knot_x(i) + anchor_len / 2) / dL2[i]) + dZb[i] - anchor_depth >= 2 * min_wall
                       && knot_x(i) + anchor_len / 2 + 2 * min_wall <= dL2[i],
    str("anchor pocket of digit ", i, " too close to the elastic pocket, the back of the finger or the tip"));
for (i = [0:4]) assert(dL1[i] - 2 * elastic_cover_x0(i) - 0.5 >= 2 * elastic_bridge_len,
    str("proximal phalanx of digit ", i, " too short for a covered elastic channel"));
assert(elastic_bridge_t >= 5 * layer_h && elastic_w <= 4 && knot_d > elastic_w + 1 && knot_d > elastic_tunnel_h + 1,
       "elastic anchor: bridge of at least 5 layers over a span of at most 4 mm, and a knot at least 1 mm larger than the tunnel");
assert(anchor_bar_w >= 2 && anchor_bar_h >= 1.6 && anchor_d <= 6, "tie bar: at least 2 x 1.6 mm over a span of at most 6 mm");
assert(pin_fit_min > 0.5 && pin_fit_min <= 1 && pin_fit_max >= 1 && pin_fit_max <= 1.3, "pin_fit_min / pin_fit_max out of range");
assert(snap_lip >= 0.3 && snap_lip <= 0.8 && snap_head_h >= 0.8 && snap_barb_len >= 0.8, "snap pin head/barb out of range");
assert(pin_flat_ratio >= 0.6 && pin_flat_ratio <= 0.9, "pin_flat_ratio out of range");
assert(!snap || (pin_d - snap_slot_w) / 2 >= 3 * nozzle_d, "snap pin legs thinner than three extrusion widths: increase pin_d or reduce snap_lip");
for (i = [0:4]) assert(!snap || (dWp[i] - dWt2[i]) / 2 - side_gap - snap_cb >= 1.8,
    str(digit_names[i], ": less than 1.8 mm of ear left behind the snap pin counterbore"));
assert(edge_round >= 0 && edge_round <= min(palm_facet_depth, 3), "edge_round must not exceed palm_facet_depth (or 3 mm)");
assert(rim_round >= 0 && rim_round <= shell_t / 2, "rim_round must leave at least half the shell wall at the proximal rim");
assert(thenar_len >= 10, "thumb_pos_x too close to the wrist lug for the thumb base blend");
assert(w_a + 2 <= y_arm0, "fairlead wider than the wrist");
assert(g_n >= 2 && len(forearm_sections) >= 2, "forearm_sections and upper_sections need at least two stations");
for (j = [1:g_n - 1])
    assert(drive_sections[j][0] > drive_sections[j - 1][0], "limb sections must be ordered by distance");
// the palm lugs swing outside the gauntlet arms: the shell may start inside their swing radius
// only if the limb section there is no wider than the arms (the shell then flares out to them)
assert(g_d0 >= arm_swing_r + 2 && (g_d0 >= lug_swing_r + 2 || drive_sections[0][1] / 2 + pad_t + shell_t <= yd_arm0 + arm_t),
       str("first forearm section too close to the wrist hinge: it must be at least ", arm_swing_r + 2, " mm from the axis, and ",
           lug_swing_r + 2, " mm if the shell there is wider than the hinge arms"));
assert(g_d1 - g_d0 >= arm_blend_len + 20, "gauntlet too short for the hinge arm blend");
assert(act_off >= ramp_d0 + 4 && act_off + act_len + adj_access <= g_d1 - 2,
       "actuation deck does not fit on the gauntlet: move act_deck_offset or extend forearm_sections");
assert(lid_wb / 2 >= 2 * act_pitch + slider_w / 2 + slide_clear && (act_width - lid_wb) / 2 >= 3 * nozzle_d,
       "act_width too small: the lid pocket must span all five channels and leave a 3-line wall outside it");
assert(lid_t - lid_sink >= 1.2 && lid_catch <= act_chan_h - slider_h && lid_guide >= 3 * nozzle_d && lid_clear >= 0.15,
       "tensioner lid too thin, its detent would reach the sliders, or its guides are too narrow");
assert(g_zcut <= 0 && -g_zcut <= drive_sections[0][2] / 2,
       "palm bed plane must lie between the wrist axis and the palmar side of the first forearm section, because the gauntlet rim follows it");
assert(palm_crown >= 0 && palm_crown <= palm_facet_depth, "palm_crown must be between 0 and palm_facet_depth");
assert(act_tail <= adj_access && act_flare >= act_foot, "tensioner block rear slope longer than the adjuster access, or side slope smaller than the foot");
assert(act_pitch - adj_head_d >= 2 && act_pitch - tendon_hole_d - 0.4 - 2 * rib_round >= 3 * nozzle_d,
       "act_pitch too small for the ribs between the adjuster grooves or between the tendon slots");
assert(act_floor + shell_t - deck_sink >= 2, "less than 2 mm between the slider channels and the limb cavity");
assert(act_axis_z - deck_sink >= adj_head_d / 2 - 0.5, "adjuster screw heads would cut too deep into the shell");
assert(act_width / 2 - act_edge >= 2 * act_pitch + slider_w / 2 + slide_clear - act_lip + 3 * nozzle_d,
       "act_edge leaves too little material over the outer channel lips");
assert(lug_r - wrist_cb_d / 2 >= 3 && arm_t - wrist_cb >= 3 && lug_t >= 3 && (wrist_pin_d - 2 * wrist_pin_lip - 0.2) / 2 >= 4 * nozzle_d,
       "wrist pin does not fit the hinge arm: needs 3 mm around the counterbore, 3 mm of bearing and legs of 4 nozzle widths");
assert(act_lip >= 2 * nozzle_d && slider_w - 2 * slider_cham >= knot_d && slider_cham > 0, "slider channel lips out of range");
assert(act_adjust - act_window >= 5, "less than 5 mm of slider travel fully under the retaining lips");
assert(act_width >= 4 * act_pitch + slider_w + 2 * slide_clear + 4, "act_width too small for five sliders");
assert(act_pitch >= slider_w + 2 * slide_clear + 2 * nozzle_d, "act_pitch too small");
assert(act_width + 8 <= 2 * (fsec(act_off)[0] / 2 + pad_t + shell_t), "deck wider than the forearm shell");
assert(humeral || wrist_travel(drive_flex_max) >= travel_max,
       str(drive_name, " travel ", wrist_travel(drive_flex_max), " mm is below the required tendon travel ",
           travel_max, " mm: raise ", drive_name, "_flex_max or reduce the joint limits"));
assert(drive == "body" || (drive == "servo" && arm_style == "wrist"), "drive must be body or servo; the servo drive exists for the wrist variant only");
assert(!(servo_on || shoulder) || ((servo_count == 1 || servo_count == 2) && drum_rt >= 3 && servo_sweep >= 60 && servo_sweep <= 180
                     && servo_tab[0] > servo_body[0] && servo_tab[2] + servo_tab[1] < servo_body[2] && servo_tab_holes < servo_tab[0] - 3),
       "servo drive: servo_count must be 1 or 2, the thumb step of the drum must be at least 3 mm in radius, and the servo sizes must be consistent");
assert(!servo_on || (tray_off >= g_d0 + tr_nose && tray_off + tr_len + tr_nose <= g_d1
                     && pod_hy + tr_wall <= fsec(tray_off)[0] / 2 + pad_t + shell_t + 6),
       "servo pod does not fit on the gauntlet: change servo_tray_offset or use a longer or wider gauntlet");
assert(!servo_on || (pod_z(tr_yd) >= tr_zd && battery_size[0] + 2 * servo_fit <= tr_len
                     && min([for (a = [0:15:90]) pod_z(-cell_y - cell_r * sin(a)) - cell_z - cell_r * cos(a)]) >= 0.3
                     && servo_step >= 0 && servo_step <= 4 && pod_zt - btn_h >= tr_zf + servo_body[1] + 1
                     && (servo_input == "button" || servo_input == "wrist" || servo_input == "emg")
                     && pod_zt - switch_size[2] - 1.5 >= tr_zf + servo_body[1] && spine_y + spine_w + 1.5 <= tr_hb - 2),
       "servo pod: the drum, the cell, the switch or the button does not fit under the cover");
assert(!servo_on || (pcb_size[0] / 2 >= tr_len / 2 + 0.8 && pcb_size[0] / 2 <= tr_len / 2 + 4 && pcb_size[2] >= 0.8 && pcb_size[2] <= 2.4
                     && pcb_size[0] >= 121.5 && pcb_size[1] >= 21
                     && pcb_y0 >= tr_yd + 1 && chg_y0 - servo_fit >= tr_yb + 0.5
                     && charger_size[1] <= pcb_size[1] && charger_size[2] <= pcb_side_h[1]
                     && usb_breakout_size[2] <= pcb_side_h[0] && usb_uv[1] + usb_breakout_size[1] / 2 <= pcb_size[1] + 0.5
                     && pcb_zt + 0.5 <= pod_z(brd_y0)
                     && brd_y0 + plug_size[1] + servo_fit <= pod_yc + pod_w(pcb_zt)
                     && brd_y0 + usb_breakout_size[2] + servo_fit <= pod_yc + pod_w(usb_z + 4.5)
                     && pcb_x0 + led_uv[0] >= -tr_len / 2 + 1.5
                     && srv_plug_u[1] + conn_hh + plug_size[2] + 0.4 <= conn_hdr[0][0] - conn_w(conn_hdr[0][1]) / 2
                     && plug_size[1] + 1 <= pcb_side_h[0] && conn_top + 3 <= pod_z(brd_y0 + plug_size[1] + 1)),
       "electronics board: it must be the 121.5 x 21 mm board with its ends 0.8 to 4 mm into the noses, clear the distal drum, carry the charger module clear of the proximal servo, keep the USB-C breakout and the plugs within its face clearance, fit under the roof and inside the wall with room for the leads, and have its status LED inside the cavity");
assert(!servo_on || (button_height >= btn_h + tr_wall && button_recess >= 1 && button_guard_d >= 9
                     && min([for (y = [-1, 1] * (button_guard_d / 2 + btn_gw + btn_rim_z - pod_zt)) pod_z(y)]) + tr_wall >= pod_zt + 0.3),
       "button guard: the actuator must reach the outer face of the roof, the rim must stand at least 1 mm above it, and the ring must sit on the roof");
assert(arm_style == "wrist" || arm_style == "elbow" || arm_style == "humeral" || arm_style == "shoulder",
       "arm_style must be wrist, elbow, humeral or shoulder");
assert(!shoulder || (g_d1 + sh_off + lug_r + lock_r + lock_tab_r <= build_volume[0] && 2 * su_hw <= build_volume[1]
                     && su_ztop - g_zcut <= build_volume[2]
                     && sh_off + sh_top + max(lug_r, shoulder_wing_drop - sh_off) <= build_volume[0] && 2 * sh_Hz <= build_volume[1]
                     && sh_depth <= build_volume[2]),
       "shoulder variant: the upper-arm shell or the shoulder cap does not fit the build volume");
assert(carry_angle >= 0 && carry_angle <= 15 && (!shoulder || (sf_ct >= 0 && sf_ct <= 12)),
       "carry_angle must be 0 to 15 deg (the medial elbow plate is a wedge whose inner face rises with the angle; above 15 deg the forearm moves more than 12 mm along the elbow axis)");
assert(shoulder_flex >= 0 && shoulder_flex <= 50, "shoulder_flex out of range: the cap meets the upper-arm shell between 52 and 54 deg");
assert(!carriage || (trk_d0 >= fa_d0 + 20 && car_w / 2 + trk_wall + 4 < fa_sections[0][1] / 2 + pad_t),
       "tendon carriage track does not fit on the forearm part: extend forearm_sections");
assert(!carriage || (lock_r * sin(lock_phi - (lock_n - 1) * lock_step) - lock_tab_r >= z_cut + 0.5 && lock_r + lock_tab_r + 1 <= g_d0
                    && lock_r * 2 * sin(lock_step / 2) - lock_hole_d >= 2),
       "elbow lock: the hole sector must stay above the bed plane and clear of the upper-arm shell");
assert(!shoulder || (sh_Hz >= su_hw && sh_ylat >= ys_cut + shell_t + 2 && sh_Hz * sh_g(ys_cut, sh_ylat) >= lug_r + shell_t
                     && ys_arm0 >= lug_r && sh_yw >= ys_lug0 + lug_t + 3),
       "shoulder_cap_ap / shoulder_cap_depth too small for the upper-arm shell and the lateral arm of the cap");
// shoulder variant: elbow hinge, forearm housing and servo layout
assert(!shoulder || (lug_r + 2 <= g_d0 && lock_r + lock_tab_r + 1 <= g_d0 && sf_zt - z_cut >= 4 * lug_r
                     && elbow_pin_len <= 2 * build_volume[0] / 3 && sf_d1 - fa_d0 >= 2 * tr_cell + 3 * tr_wall + 2 * sf_wall + 24),
       "shoulder variant: the elbow fork or the forearm housing does not fit: the upper-arm sections must start at least lug_r + 2 and lock_r + lock_tab_r + 1 mm from the elbow axis, the tongue must be 4 lug_r thick, and the housing (elbow_dist minus the upper arm's half width) must hold the two servo rows and 24 mm for the button and switch");
assert(!shoulder || (servo_input == "button" && sf_ys - drum_rim >= 1
                     && min([for (k = [0:servo_count - 1], dx = [-1, 0, 1], dy = [-1, 1])
                             sf_zi(-(sf_dx(k) + dx * (drum_rf + drum_rim)), sf_sy(k) + dy * (drum_rf + drum_rim)) - sf_zdt]) >= 1
                     && min([for (z = [z_cut, sf_pcb_z0 + sf_pcb_size[1] + 1]) sf_yi(-(sf_pcb_x0 + sf_pcb_size[0]), z)])
                        - (sf_pcb_y + sf_pcb_size[2] + sf_pcb_side_h[0] + servo_fit) >= 1
                     && min([for (z = [z_cut, sf_cell_z + cell_r]) sf_yi(-(sf_cell_x + battery_size[0] / 2), z)]) + sf_cell_y - cell_r >= 1
                     && sf_pcb_z0 + 1 + 2.5 + plug_size[2] + 3 <= sf_zd0
                     && sf_pcb_y - charger_size[2] - 1.5 >= sf_ty + 2
                     && sf_pcb_x0 + sf_pcb_size[0] + 2 <= sf_btn_x - btn_w / 2 - 1.6
                     && sf_sx(0) + tr_cell / 2 <= -(sf_d0 + sf_wall) - 12),
       "shoulder variant: the servos, drums, board or cell do not fit the forearm housing (drums under the crown, board and cell inside the walls, room for the plugs under the distal drum, USB plugs in front of the elbow tongue, board clear of the main switch)");
assert(shoulder_cap_reach >= strap_t + 16 && shoulder_cap_reach <= 80 && shoulder_slope >= 0 && shoulder_slope <= 30
       && shoulder_wing_drop >= 0 && shoulder_wing_drop <= 80 && shoulder_cap_exp >= 2 && shoulder_cap_exp <= 4,
       "shoulder_cap_reach, shoulder_slope, shoulder_wing_drop or shoulder_cap_exp out of range");
assert(elbow_angle >= 0 && elbow_angle <= (lock_n - 1) * lock_step, "elbow_angle out of range");
assert(fa_duct_cover >= 5 * 0.2 && fa_duct_rise - fa_duct_d / 2 >= 0.3 && fa_duct_w / 2 + 4 < fa_sections[0][1] / 2 + pad_t,
       "forearm tendon duct: cover, floor or width out of range for the forearm sections");
assert(!elbow || (fa_d1 + lug_swing_r + 2 <= elbow_dist && elbow_dist + (humeral ? lock_r + lock_tab_r : lug_r) + wrist_lock_x + lug_r <= build_volume[0]),
       "elbow_dist: the forearm part must end clear of the elbow hinge and fit the build volume");
assert(!elbow || shoulder || fa_sections[len(fa_sections) - 1][1] / 2 + pad_t + shell_t <= yd_lug0,
       "elbow_width too small: the forearm part is wider than the gap between its elbow lugs");
// Bounding-size estimates against the build volume (print orientation)
assert(lug_r + palm_len + 2 <= build_volume[0] && palm_width + 2 * thumb_standoff + 30 <= build_volume[1]
       && zfA - z_cut <= build_volume[2], "palm does not fit the build volume");
assert(g_d1 + lug_r <= build_volume[0] && 2 * (max(y_lug0, yd_lug0) + lug_t) <= build_volume[1]
       && deck_z(act_off + act_len) - g_zcut <= build_volume[2], "gauntlet does not fit the build volume");

echo(str("PEC HAND reference prototype ", pechand_version, " — ", side, " hand, quality=", quality));
echo(str("Tendon travel required [index, middle, ring, little, thumb] mm: ", travel_req));
if (servo_on) echo(str("Servo drum radii for ", servo_sweep, " deg: fingers ", drum_rf, " mm, thumb ", drum_rt, " mm; pod ", tr_len + 2 * tr_nose, " x ", 2 * (pod_hy + tr_wall), " x ", pod_zt + tr_wall, " mm"));
if (shoulder) echo(str("Shoulder variant: elbow shown at ", elbow_angle, " deg, shoulder at ", shoulder_flex, " deg; servo drum radii for ", servo_sweep,
                       " deg: fingers ", drum_rf, " mm, thumb ", drum_rt, " mm; forearm housing ", sf_d1 - sf_d0, " mm long; elbow pin shank ",
                       elbow_pin_len, " mm; elbow lock screw at least ", sf_lock_len, " mm; carrying angle ", carry_angle, " deg, forearm offset along the elbow axis ", sf_ct, " mm"));
else if (humeral) echo(str("Control cable stroke for full closure: ", travel_max, " mm; elbow shown at ", elbow_angle, " deg"));
else echo(str(elbow ? "Elbow" : "Wrist", " travel available at ", drive_flex_max, " deg: ", wrist_travel(drive_flex_max),
         " mm; ", drive_name, " flexion needed for full closure: ", wrist_needed, " deg"));
echo(str("Printed finger pins: digit size factor ", pin_fit_raw, ", applied ", pin_fit, snap && pin_fit != pin_fit_raw ? " (limited)" : "",
         "; pin diameter ", pin_d, " mm, barb ", snap_lip, " mm"));
echo(str("Wrist lugs and pin: wrist size factor ", wrist_fit_raw, ", applied ", wrist_fit, wrist_fit != wrist_fit_raw ? " (limited)" : "",
         "; pin diameter ", wrist_pin_d, " mm, lug radius ", lug_r, " mm, lug thickness ", lug_t, " mm"));
echo(str("Closed tendon bore reaches into each knuckle by (mm): base joints ", [for (i = [0:4]) bore_end_x(dRe[i], dFlex1[i]) + dRe[i] + joint_gap],
         ", middle joints ", [for (i = [0:4]) bore_end_x(dRe[i], dRest2[i] + dFlex2[i]) + dRe[i] + joint_gap]));
echo(str("Palm cover starts ", cover_x0, " mm from the wrist axis", cover_x0 < cav_end ? str(": it covers ", cav_end - cover_x0, " mm of the limb cavity, which the model assumes to be filled by the residual hand down to ", palm_under, " mm below the cover") : " (end of the limb cavity)"));
echo(str("Actuator interface: stroke >= ", travel_max, " mm per tendon, tendon pitch ", act_pitch,
         " mm, tendon line ", act_axis_z, " mm above deck, slider adjustment ", act_adjust, " mm"));
echo(str("Grip aperture, thumb pad to index pad: ", grip_aperture(0), " mm open, ", grip_aperture(0.5),
         " mm at pose 0.5; pads meet (", pinch_min, " mm) at pose ", pinch_pose));
echo(str("Fingertip to palm underside at pose 1 [index..little] mm: ",
         [for (i = [0:3]) z_cut - xf(Md(i, 1), [dL2[i], 0, -dZb[i]])[2]]));
echo(str("Pin lengths mm: knuckle rods ", grp_len, ", middle joints ", dWp,
         ", thumb base ", dW[4]));

// ===========================================================================
//  GEOMETRY HELPERS
// ===========================================================================
// One superelliptical ring in the YZ plane at station x, with optional flats.
// soft > 0 rounds the edge left by the zmax clamp over that height (exactly flat beyond it)
function smin(a, b, k) = k <= 0 ? min(a, b)
    : let (h = clamp01(0.5 + 0.5 * (b - a) / k)) lerp(b, a, h) - k * h * (1 - h);
function ring(x, hy, zt, zb, n, zc = 0, zmin = -1e6, zmax = 1e6, soft = 0) =
    [for (i = [0:NR - 1]) let (a = 360 * i / NR, c = cos(a), s = sin(a))
        [x, hy * spow(c, 2 / n), max(zmin, smin(zmax, zc + (s >= 0 ? zt : zb) * spow(s, 2 / n), soft))]];

// Closed solid through a list of rings (stations in increasing X).
module loft(rings) {
    n = len(rings);
    N = len(rings[0]);
    pts = [for (r = rings) for (p = r) p];
    faces = concat(
        [[for (i = [0:N - 1]) i]],
        [[for (i = [N - 1:-1:0]) (n - 1) * N + i]],
        [for (k = [0:n - 2]) for (i = [0:N - 1])
            let (a = k * N + i, b = k * N + (i + 1) % N, c = (k + 1) * N + (i + 1) % N, d = (k + 1) * N + i)
            each [[a, d, c], [a, c, b]]]);
    polyhedron(pts, faces, convexity = 8);
}

// Extrude a 2D profile drawn in (x, z) symmetrically along Y.
module xz_extrude(w) { rotate([90, 0, 0]) linear_extrude(height = w, center = true) children(); }
module y_cyl(d, h) { rotate([90, 0, 0]) cylinder(d = d, h = h, center = true); }
// Disc on the Y axis with flat faces and rounded rims (radius re). ysides lists the faces
// (+1 = +Y, -1 = -Y) whose rim is rounded; the other rim stays square (for a face that is merged).
module pill_disc(R, t, re, ysides = [-1, 1]) {
    rotate([90, 0, 0]) rotate_extrude() hull() {
        translate([0, -t / 2]) square([R - re, t]);
        for (s = [-1, 1]) {
            if (len(search(-s, ysides)) > 0) translate([R - re, s * (t / 2 - re)]) circle(r = re, $fn = 16);
            else translate([R - re, s > 0 ? t / 2 - re : -t / 2]) square([re, re]);
        }
    }
}
module rbox(size, r) {
    hull() for (sx = [-1, 1], sy = [-1, 1])
        translate([sx * (size[0] / 2 - r), sy * (size[1] / 2 - r), 0]) cylinder(r = r, h = size[2]);
}
// Round passage through a list of points.
module channel(pts, d) {
    for (i = [0:len(pts) - 2]) hull() {
        translate(pts[i]) sphere(d = d, $fn = 12);
        translate(pts[i + 1]) sphere(d = d, $fn = 12);
    }
}

// ---------------------------------------------------------------------------
//  Hinge profiles (2D, in the joint's XZ plane; pivot at the origin)
//  The distal (moving) part carries two ears, the proximal part one knuckle.
//  Extension stop: the square dorsal heel of the ears meets the proximal
//  shoulder. Flexion stop: the palmar flat of the ears meets the chin left on
//  the proximal part by the swept cut.
// ---------------------------------------------------------------------------
module ear2d(Re, zb, xlen) {
    intersection() {
        union() {
            circle(r = Re);
            translate([-Re, 0]) square([Re, Re]);
            translate([0, -Re]) square([xlen, 2 * Re]);
        }
        translate([-2 * Re, -zb]) square([4 * Re + xlen, 4 * Re]);
    }
}
module tongue2d(Re, zb) {
    intersection() {
        // the root slopes down behind the round, so no square block stands above the palm edge
        hull() {
            circle(r = Re);
            translate([-(Re + joint_gap + 3), -Re]) square([1, 1.3 * Re]);
        }
        translate([-3 * Re, -zb]) square([6 * Re, 4 * Re]);
    }
}
// Material removed from the proximal part so the ears can swing 0..fmax.
module shoulder_cut(Re, zb, fmax, w, xlen = 0) {
    n = ceil(fmax / 5);
    // grow slightly more than needed and shrink back: closes the zero-width slits that can be left
    // between two sweep steps whose edges coincide (they would survive as zero-thickness sheets)
    xz_extrude(w) offset(delta = -0.02) offset(delta = joint_gap + 0.02)
        for (k = [0:n]) rotate(-fmax * k / n) ear2d(Re, zb, xlen > 0 ? xlen : Re + 8);
}
// Slot removed from the distal part so the knuckle can swing 0..fmax.
module slot_cut(Re, zb, fmax, wt) {
    n = ceil(fmax / 5);
    xz_extrude(wt + 2 * side_gap) {
        circle(r = Re + 1);
        translate([-3 * Re, -3 * Re]) square([3 * Re, 6 * Re]);
        offset(delta = -0.02) offset(delta = joint_gap + 0.02) for (k = [0:n]) rotate(fmax * k / n) tongue2d(Re, zb);
    }
}
module tongue(Re, zb, wt) { xz_extrude(wt) tongue2d(Re, zb); }
// Single planar cut that defines the palmar flat (print bed face) of a digit part.
module bed_cut(zb) { translate([-100, -100, -zb - 50]) cube([400, 200, 50]); }
// Tendon passage through a knuckle, in the frame of the part that carries it (joint axis at the
// origin). rest = pitch of the knuckle, amax = joint limit measured from this frame.
// The closed bore runs on to bore_end_x(); from there a slot lets the tendon move to the palmar
// side as the joint flexes. The slot is narrowed to tendon_mouth_w at the palmar face by two
// lips.
module tendon_slot(Re, zb, rest, amax) {
    xe = bore_end_x(Re, amax);
    x0 = -(Re + joint_gap + 0.5); len = 2 * Re + joint_gap + 1.5;
    zr = -rt + tendon_hole_d / 2 - tendon_slot_w / 2;   // axis of the half-tube roof: its crown meets the bore's
    translate([x0, 0, -rt]) rotate([0, 90, 0]) cylinder(d = tendon_hole_d, h = xe - x0 + 0.01, $fn = 16);
    // render(): the nested intersections would otherwise blow up the preview's CSG tree
    render(convexity = 4) intersection() {
        translate([xe, -50, -50]) cube([100, 100, 100]);
        union() {
            intersection() {
                // half-tube roof (an arch instead of a flat bridge) on straight walls
                rotate([0, rest, 0]) {
                    translate([x0, 0, zr]) rotate([0, 90, 0]) cylinder(d = tendon_slot_w, h = len, $fn = 24);
                    translate([x0, -tendon_slot_w / 2, -zb - Re]) cube([len, tendon_slot_w, zb + Re + zr]);
                }
                translate([-50, -50, -zb + tendon_lip]) cube([100, 100, 100]);
            }
            rotate([0, rest, 0]) translate([x0, -tendon_mouth_w / 2, -zb - Re])
                cube([len, tendon_mouth_w, zb + Re + zr]);
        }
    }
}

// ===========================================================================
//  DIGITS (joint frame: base pin at origin, +X distal, +Z dorsal)
// ===========================================================================
module digit_prox_make(i) {
    L = dL1[i]; W = dW[i]; Wp = dWp[i]; Re = dRe[i]; zb = dZb[i];
    zfl = Re - elastic_depth;
    xa = elastic_cover_x0(i); xb = dL1[i] - elastic_cover_x0(i) - 0.5;   // ends of the covered channel
    zt = Re - elastic_bridge_t - elastic_tunnel_h;
    difference() {
        union() {
            difference() {
                intersection() {
                    loft([for (k = [0:NS]) let (x = lerp(-Re, L, k / NS))
                        ring(x, lerp(W, Wp, max(0, x) / L) / 2, Re, Re, finger_exp, zmin = -zb - 0.5)]);
                    xz_extrude(W + 4) ear2d(Re, zb + 0.5, L + Re);
                }
                translate([L, 0, 0]) rotate([0, dRest2[i], 0]) shoulder_cut(Re, zb, dFlex2[i], Wp + 4);
                slot_cut(Re, zb, dFlex1[i], dWt1[i]);
            }
            // knuckle pitched by the rest flexion, kept below the dorsal surface
            intersection() {
                translate([L, 0, 0]) rotate([0, dRest2[i], 0]) tongue(Re, Re + 1, dWt2[i]);
                translate([0, -W, -2 * Re]) cube([L + 2 * Re, 2 * W, 3 * Re]);
            }
        }
        bed_cut(zb);
        y_cyl(pin_run_d, W + 4);
        translate([L, 0, 0]) y_cyl(pin_hold_d, W + 4);
        // snap pin seats: both faces on the thumb, only the outer face of each knuckle-rod pair
        if (snap) pin_seat_cut(W, i == 4 ? [-1, 1] : [i % 2 == 0 ? 1 : -1]);
        translate([0, 0, -rt]) rotate([0, 90, 0]) cylinder(d = tendon_hole_d, h = L - Re - joint_gap, $fn = 16);
        translate([L, 0, 0]) tendon_slot(Re, zb, dRest2[i], dRest2[i] + dFlex2[i]);
        // elastic channel: open groove over each joint, closed tunnel along the body between them.
        // The floor ramps down into the tunnel at both ends.
        for (e = [[-Re - 1, xa], [xb, L + Re + 1]]) translate([e[0], -elastic_w / 2, zfl]) cube([e[1] - e[0], elastic_w, Re]);
        translate([xa - 0.01, -elastic_w / 2, zt]) cube([xb - xa + 0.02, elastic_w, elastic_tunnel_h]);
        for (e = [[xa, -1], [xb, 1]]) hull() {
            translate([e[0], -elastic_w / 2, zt]) cube([0.01, elastic_w, elastic_tunnel_h]);
            translate([e[0] + 3 * e[1], -elastic_w / 2, zfl]) cube([0.01, elastic_w, elastic_tunnel_h]);
        }
    }
}

function nose(s) = let (s0 = 0.72) s < s0 ? 1 : sqrt(max(0, 1 - pow((s - s0) / (1 - s0), 2)));
function dist_hy(i, s) = lerp(dWp[i], dW[i] * finger_taper, s) / 2 * lerp(0.3, 1, nose(s));
// dorsal profile height above the joint plane; the nose rounds down to the pad
function dist_top(i, s) = lerp(-dZb[i] + 3, dRe[i] * lerp(1, finger_tip_thick, s), nose(s));
function dist_zc(i, s) = min(0, dist_top(i, s) - 2);
function knot_x(i) = dL2[i] * 0.55;
function elastic_x(i) = dRe[i] + 6.5;
function elastic_cover_x0(i) = dRe[i] + 1.5;                // the cover starts clear of the joint slot
function elastic_zs(i) = dist_top(i, elastic_x(i) / dL2[i]);   // back of the distal phalanx at the knot pocket
// Elastic anchor cut: knot pocket at the origin, cord leaving towards +X. z0 is the floor of the open
// groove and zs the surface the bridge is measured from. The groove floor ramps down into a tunnel
// under the bridge, which ends in the pocket; the open groove itself is cut by the caller up to the
// start of the bridge (elastic_anchor_x0 from the pocket centre).
elastic_anchor_x0 = (knot_d + 1) / 2 + elastic_bridge_len;
module elastic_anchor_cut(z0, zs, h) {
    zt = zs - elastic_bridge_t - elastic_tunnel_h;
    translate([0, 0, zs - elastic_anchor_depth]) cylinder(d = knot_d + 1, h = h);
    translate([0, -elastic_w / 2, zt]) cube([elastic_anchor_x0 + 0.01, elastic_w, elastic_tunnel_h]);
    hull() {
        translate([elastic_anchor_x0, -elastic_w / 2, zt]) cube([0.01, elastic_w, elastic_tunnel_h]);
        translate([elastic_anchor_x0 + 3, -elastic_w / 2, z0]) cube([0.01, elastic_w, elastic_tunnel_h]);
    }
}

module digit_dist_make(i) {
    L = dL2[i]; Re = dRe[i]; zb = dZb[i];
    zfl = Re - elastic_depth;
    ns = 2 * NS;
    difference() {
        intersection() {
            loft([for (k = [0:ns]) let (x = lerp(-Re, L, k / ns), s = max(0, x) / L)
                ring(x, dist_hy(i, s), dist_top(i, s) - dist_zc(i, s), Re, finger_exp,
                     zc = dist_zc(i, s), zmin = -zb - 0.5)]);
            xz_extrude(dWp[i] + 4) ear2d(Re, zb + 0.5, L + Re);
        }
        bed_cut(zb);
        slot_cut(Re, Re + 1, dFlex2[i], dWt2[i]);   // the mating knuckle is a full round
        y_cyl(pin_run_d, dWp[i] + 4);
        if (snap) pin_seat_cut(dWp[i], [-1, 1]);
        // tendon bore and palmar knot pocket (anchor)
        translate([0, 0, -rt]) rotate([0, 90, 0]) cylinder(d = tendon_hole_d, h = knot_x(i) - anchor_len / 2 + 0.5, $fn = 16);
        translate([knot_x(i), 0, -zb]) anchor_cut();
        // elastic groove and dorsal knot pocket (anchor)
        translate([-Re - 1, -elastic_w / 2, zfl]) cube([Re + 1 + elastic_x(i) - elastic_anchor_x0, elastic_w, Re]);
        translate([elastic_x(i), 0, 0]) mirror([1, 0, 0]) elastic_anchor_cut(zfl, elastic_zs(i), Re + 2);
    }
}

// ---------------------------------------------------------------------------
//  Printed hinge pins. Flat-printed (two flats, axis along X). In "snap" style a
//  head at one end and a split, barbed tip at the other sit in counterbores in
//  the outer ear faces (principle of the e-NABLE Phoenix snap pins; own geometry).
//  w = width of the joint the pin spans.
// ---------------------------------------------------------------------------
function pin_len(w) = snap ? w - 2 * snap_cb + snap_play : w;
module pin_seat_cut(w, sides) {
    for (sy = sides) translate([0, sy * (w / 2 - snap_cb + 5), 0]) y_cyl(snap_cb_d, 10);
}
// Flat-printed pin: head, shank with two flats, and (snap style) a split barbed tip.
module snap_pin(L, d, lip, head_h, barb_len, slot_w, t, barbed) {
    sl = min(L / 2, 10);
    translate([0, 0, t / 2]) intersection() {
        translate([-50, -50, -t / 2]) cube([L + 100, 100, t]);
        difference() {
            rotate([0, 90, 0]) union() {
                cylinder(d = d, h = L + (barbed ? 0.01 : 0));
                if (barbed) {
                    translate([0, 0, -head_h]) cylinder(d = d + 2 * lip, h = head_h + 0.01);
                    translate([0, 0, L]) cylinder(d1 = d + 2 * lip, d2 = d - 0.6, h = barb_len);
                }
            }
            if (barbed) {
                translate([L - sl, -slot_w / 2, -d]) cube([sl + barb_len + 1, slot_w, 2 * d]);
                translate([L - sl, 0, -d]) cylinder(d = slot_w, h = 2 * d, $fn = 16);
            }
        }
    }
}
module pin_make(w) {
    snap_pin(pin_len(w), pin_d, snap_lip, snap_head_h, snap_barb_len, snap_slot_w, pin_t, snap);
}
// Wrist pivot pin: head outside the gauntlet arm, barbs in the counterbore of the palm lug.
wrist_pin_len = arm_t + arm_gap + lug_t - wrist_cb + snap_play;
module wrist_pin_make() {
    snap_pin(wrist_pin_len, wrist_pin_d, wrist_pin_lip, wrist_head_h, wrist_barb_len,
             2 * wrist_pin_lip + 0.2, wrist_pin_d * pin_flat_ratio, true);
}

// ---------------------------------------------------------------------------
//  Tendon anchor: a tie bar printed in one piece with the distal phalanx. The pocket is a slot
//  along the finger, open to the palmar flat; the bar crosses it from wall to wall, lifted off
//  the flat so the tendon can pass under it and stay below the grip pad. The tendon comes out
//  of the bore into the proximal opening, is taken round the bar and tied to itself. The bar is
//  a short bridge in print orientation and its layers run along it.
// ---------------------------------------------------------------------------
anchor_open = 3;                                         // opening each side of the bar (along X)
anchor_under = tendon_d + 0.4;                           // bar underside above the palmar flat
anchor_over = tendon_d + 0.8;                            // room above the bar
anchor_len = anchor_bar_w + 2 * anchor_open;
anchor_depth = anchor_under + anchor_bar_h + anchor_over;
// Subtractive volume; origin on the palmar flat at the middle of the bar, +Z into the finger.
module anchor_cut() {
    w = anchor_bar_w / 2; h = anchor_bar_h; ct = 0.6; cb = 0.3;
    render(convexity = 4) difference() {
        translate([0, 0, -1]) hull() for (e = [-1, 1])
            translate([e * (anchor_len - anchor_d) / 2, 0, 0]) cylinder(d = anchor_d, h = 1 + anchor_depth);
        translate([0, anchor_d / 2 + 1, anchor_under]) rotate([90, 0, 0]) linear_extrude(height = anchor_d + 2)
            polygon([[-w + cb, 0], [w - cb, 0], [w, cb], [w, h - ct], [w - ct, h], [-w + ct, h], [-w, h - ct], [-w, cb]]);
    }
}
// Optional flexible grip pad bonded to the palmar flat of the distal phalanx.
pad_t_tpu = 1.6;
function flat_k() = pow(1 - pow(finger_flat_ratio, finger_exp), 1 / finger_exp);
// Half-width of the palmar flat of the distal phalanx at station s (0 = joint, 1 = tip).
function pad_hw(i, s) = let (u = min(1, (dZb[i] + dist_zc(i, s)) / dRe[i]))
    dist_hy(i, s) * pow(1 - pow(u, finger_exp), 1 / finger_exp);
pad_margin = 0.4;                                        // pad outline inside the flat's outline, per side
pad_corner = 1.5;                                        // corner radius of the pad outline
// The pad follows the outline of the palmar flat from behind the knot pocket to the fingertip.
module digit_pad_make(i) {
    L = dL2[i]; xa = knot_x(i) - anchor_len / 2 - 1.5; n = 24;
    pts = [for (k = [0:n]) let (x = lerp(xa, L, k / n)) [x, pad_hw(i, x / L)]];
    linear_extrude(height = pad_t_tpu)
        offset(r = pad_corner) offset(delta = -pad_corner - pad_margin)
            polygon(concat(pts, [for (k = [n:-1:0]) [pts[k][0], -pts[k][1]]]));
}

// ===========================================================================
//  PALM
// ===========================================================================
function palm_ring_o(x, inset = 0) =
    let (top = zf(x) + palm_facet_depth - inset, vb = z_cut - palm_under, h = (top - vb) / 2)
    // the back is arched like the gauntlet: the part of the superelliptical section above the facet
    // plane is kept, scaled to rise palm_crown at the centre line, and fades out over the knuckle
    // ramp (the tendon runs stay in the flat facet plane underneath)
    let (zm = zf(x) - inset, k = palm_crown / palm_facet_depth * (1 - sstep((x - ramp_x0) / (ramp_x1 - ramp_x0))))
    [for (q = ring(x, hyp(x) - inset, h, h, palm_exp, zc = (top + vb) / 2, zmin = z_cut))
        [q[0], q[1], max(z_cut, smin(zm + k * max(0, q[2] - zm), q[2], edge_round))]];
function palm_ring_c(x, k) =
    let (top = zf(x) + palm_facet_depth - palm_dorsal_t, vb = z_cut - palm_under, h = (top - vb) / 2,
         zm = zf(x) - palm_dorsal_t)
    ring(x, (hyp(x) - shell_t) * k, h, h, palm_exp, zc = (top + vb) / 2,
         zmin = z_cut - 1, zmax = z_cut + (zm - z_cut) * k);

// The proximal rim is rolled over by rim_round (quarter-circle inset of the first stations).
module palm_outer() {
    loft(concat(
        [for (u = [0, 0.3, 0.65]) palm_ring_o(palm_x0 + rim_round * u, rim_round * (1 - sqrt(1 - pow(1 - u, 2))))],
        [for (k = [0:NS]) palm_ring_o(lerp(palm_x0 + rim_round, ramp_x0, k / NS))],
        [for (k = [1:NS / 2]) palm_ring_o(lerp(ramp_x0, ramp_x1, k / (NS / 2)))],
        [for (u = [0, 0.35, 0.6, 0.8, 0.93, 1]) palm_ring_o(knuckle_x0 + knuckle_round * u)],
        [palm_ring_o(palm_len + 0.01)]));
}
module palm_cavity() {
    xa = palm_x0 - 1; xb = cav_end - 8;
    loft(concat(
        // the wrist-end section carried back through the lugs, so their inner faces follow it
        [[for (q = palm_ring_c(xa, 1)) [-lug_r - 2, q[1], q[2]]]],
        [for (k = [0:3]) palm_ring_c(lerp(xa, xb, k / 3), 1)],
        [for (u = [0.3, 0.55, 0.75, 0.9, 1]) palm_ring_c(xb + 8 * u, 0.45 + 0.55 * sqrt(1 - u * u))]));
}
// Lightening pocket: the limb cavity section carried on distally under the dorsal skin, open to
// the palmar (bed) side. Kept solid: the knuckle block with the level tendon runs, the thumb base,
// and a rib from each rising tendon passage up to the dorsal skin.
lighten_wall = 2;                                        // material kept around tendon passages and in front of the knuckle block
module palm_lighten() {
    keep_x = Re_max + joint_gap + palm_run + lighten_wall;
    dk = tendon_hole_d + 2 * lighten_wall;
    render(convexity = 4) difference() {
        loft([for (k = [0:4]) palm_ring_c(lerp(cav_end - 8, palm_len, k / 4), 1)]);
        multmatrix(M_grp_r) translate([-keep_x, -500, -500]) cube(1000);
        multmatrix(M_grp_u) translate([-keep_x, -500, -500]) cube(1000);
        multmatrix(M_thumb) y_cyl(2 * (dRe[4] + 10), dW[4] + 12);
        for (i = [0:4]) {
            p = p2uv(i);
            B = xf(Mf(i), [-(dRe[i] + joint_gap + (i == 4 ? 4 : palm_run)), 0, -rt]);
            C = xf(M_D, [p[0], p[1], -run_ctr]);
            hull() for (q = [B, C], dz = [0, 60]) translate(q + [0, 0, dz]) sphere(d = dk, $fn = 16);
        }
    }
}
// ---------------------------------------------------------------------------
//  Palm cover: a perforated plate that closes the lightening pocket on the palmar side.
//  Nothing is cut from the thin side walls. Inside the pocket mouth the palm carries a 45 deg
//  seat (it takes loads that push the cover in) and, at the bed face, a small lip along the
//  side walls and the distal edge; the cover's stepped edge snaps past the lip. The distal
//  edge goes in first, then the sides and the wrist-side edge are pressed home. A crossbar on
//  the bed face carries the seat and lip of the wrist-side edge.
//  By default the cover ends where the residual hand begins; palm_cover_start moves that edge
//  towards the wrist for a limb that does not fill the palm.
// ---------------------------------------------------------------------------
palm_cover_t = 2;                                        // plate thickness
cover_seat_w = 1;                                        // width of the 45 deg seat, per side
cover_seat_z = 1;                                        // the seat starts this far above the palmar face
cover_lip = 0.5;                                         // retaining lip, radial
cover_lip_h = 0.5;                                       // retaining lip height
cover_hex = 6;                                           // honeycomb opening across flats
cover_web = 1.6;                                         // web between openings
cover_border = 2.4;                                      // solid border inside the bevel
// Proximal edge of the cover: the end of the limb cavity, or palm_cover_start when that is set.
cover_x0 = palm_cover_start > 0 ? palm_cover_start : cav_end;
cover_bar_w = 3;                                         // crossbar on the wrist side of the cover
cover_bar_h = palm_cover_t + 1.2;
// Outline of the palmar opening distal of the crossbar (pocket, plus the limb cavity when the
// cover reaches back over it). All four edges are walled: sides, knuckle block, crossbar.
module pocket_mouth2d() {
    offset(r = 2) offset(r = -2) intersection() {
        projection(cut = true) translate([0, 0, -(z_cut + 1)]) { palm_lighten(); if (cover_x0 < cav_end) palm_cavity(); }
        translate([cover_x0 + cover_bar_w, -500]) square(1000);
    }
}
module mouth_in2d(a) { offset(delta = -a) pocket_mouth2d(); }
// Band of width a inside the edges of the mouth, rooted in the wall.
module mouth_ring2d(a, root = 0.4) {
    // shrink and grow: drops specks thinner than 0.1 mm left where the outline has a kink
    offset(delta = 0.05) offset(delta = -0.05) difference() {
        offset(delta = root) pocket_mouth2d();
        mouth_in2d(a);
    }
}
// Crossbar: a strip on the bed face from side wall to side wall, at the wrist-side edge of the
// cover. It gives that edge a seat and a lip and ties the two side walls together.
module cover_bar() {
    translate([0, 0, z_cut - 0.5]) linear_extrude(height = cover_bar_h + 0.5) intersection() {
        translate([cover_x0, -500]) square([cover_bar_w + 0.5, 1000]);
        offset(delta = -0.2) projection(cut = true) translate([0, 0, -(z_cut + 0.05)]) palm_outer();
    }
}
// Where the lip runs: within 5 mm of the outer skin (side walls), along the distal edge and
// along the crossbar.
module cover_lip_zone2d() {
    translate([cover_x0, -500]) square([cover_bar_w + 3, 1000]);
    difference() {
        projection(cut = true) translate([0, 0, -(z_cut + 0.3)]) palm_outer();
        offset(delta = -5) projection(cut = true) translate([0, 0, -(z_cut + 0.3)]) palm_outer();
    }
    kx = Re_max + joint_gap + palm_run + lighten_wall + 3;
    projection(cut = true) translate([0, 0, -(z_cut + 1)]) {
        multmatrix(M_grp_r) translate([-kx, -500, -500]) cube(1000);
        multmatrix(M_grp_u) translate([-kx, -500, -500]) cube(1000);
    }
}
// Seat and lip, added inside the pocket mouth (palm frame; the bed cut trims the underside).
module palm_cover_seat() {
    n = 4;
    render(convexity = 4) {
        cover_bar();
        // nested steps, each running up to the top of the seat; root depth, end face and top differ
        // from step to step so that no two steps share a face
        for (k = [1:n]) let (z0 = cover_seat_z + (k - 1) * (palm_cover_t - cover_seat_z) / n)
            translate([0, 0, z_cut + z0]) linear_extrude(height = palm_cover_t + 1 - z0 + 0.03 * k)
                mouth_ring2d(cover_seat_w * k / n, 0.4 - 0.03 * k);
        // square lip; the cover's bevelled inner edge is the lead-in
        translate([0, 0, z_cut - 0.5]) linear_extrude(height = cover_lip_h + 0.5)
            intersection() { mouth_ring2d(cover_lip, 0.45); cover_lip_zone2d(); }
    }
}
// Stepped body of the cover with edge clearance f, palmar face on Z = 0 (palm XY coordinates).
module cover_body(f, below = 0) {
    n = 4;
    module c2d(a) { mouth_in2d(a); }
    translate([0, 0, -below]) linear_extrude(height = below + cover_lip_h + 0.06) c2d(f + cover_lip + 0.05);
    translate([0, 0, cover_lip_h + 0.05]) linear_extrude(height = cover_seat_z - cover_lip_h - 0.04) c2d(f);
    for (k = [1:n]) translate([0, 0, cover_seat_z + (k - 1) * (palm_cover_t - cover_seat_z) / n])
        linear_extrude(height = (palm_cover_t - cover_seat_z) / n + (k == n ? 0 : 0.01)) c2d(f + cover_seat_w * k / n);
}
// The space the cover needs in the palm: whatever else reaches into the mouth (rib ends, the
// tilted face of the knuckle block) is trimmed to the cover outline with a small clearance.
module palm_cover_clear() { render(convexity = 4) translate([0, 0, z_cut]) cover_body(0.05, 1); }
// Honeycomb openings, shared by the cover and its pad so that their webs lie on each other.
module cover_holes2d() {
    p = cover_hex + cover_web;
    intersection() {
        mouth_in2d(cover_fit + cover_seat_w + cover_border);
        for (i = [0:ceil(palm_len / (p * 0.866))], j = [-ceil(palm_width / p):ceil(palm_width / p)])
            translate([cover_x0 + i * p * 0.866, (j + (i % 2) / 2) * p]) circle(d = cover_hex / cos(30), $fn = 6);
    }
}
module palm_cover_make() {
    render(convexity = 6) difference() {
        cover_body(cover_fit);
        translate([0, 0, -1]) linear_extrude(height = palm_cover_t + 2) cover_holes2d();
    }
}
// Optional flexible grip pad bonded to the palmar face of the (rigid) palm cover, with the same
// honeycomb openings.
module palm_pad_make() {
    render(convexity = 6) linear_extrude(height = pad_t_tpu) difference() {
        offset(r = pad_corner) offset(delta = -pad_corner - pad_margin) mouth_in2d(cover_fit + cover_lip + 0.05);
        cover_holes2d();
    }
}
// Shell band behind the wrist rim: the palm's wrist-end section carried back to the pivot inside
// the side outline of the lugs, so the curved lower lip of the shell runs on into the ears.
module palm_back_solid() {
    xr = palm_x0 + rim_round;
    loft([for (x = [-lug_r - 1, xr + 0.5]) [for (q = palm_ring_o(xr)) [x, q[1], q[2]]]]);
}
module palm_lug_band() {
    xr = palm_x0 + rim_round;
    intersection() {
        palm_back_solid();
        xz_extrude(1000) hull() {
            circle(r = lug_r - 0.05);                    // just inside the lug disc: coincident rims leave slivers
            translate([-lug_r / 3, z_cut]) square([1, 1]);
            translate([xr, z_cut]) square([1, lug_r + 4 - z_cut]);
        }
    }
}
// Wrist lug ("ear"): the palm side wall itself carried back to the pivot. It is the hull of
// the pivot disc (flat bearing faces, rounded rims) with a patch of the real wall surface, so
// its faces run tangentially out of the shell instead of sitting on it like an added plate.
module palm_lug(sy) {
    yc = sy * (y_lug0 + lug_t / 2);
    rf = 3;
    hull() {
        translate([0, yc, 0]) pill_disc(lug_r, lug_t, edge_r, [sy]);
        // bed foot (dips 1 mm under the bed plane; the final bed cut makes it flat)
        translate([-lug_r / 3 + rf, yc, z_cut + rf - 1]) pill_disc(rf, lug_t, edge_r, [sy]);
        // the wall patch: the near-vertical band of the side wall, lug_blend_len long
        intersection() {
            palm_outer();
            translate([palm_x0, sy > 0 ? y_arm0 : -y_arm0 - 500, z_cut]) cube([14 + lug_blend_len, 500, lug_r + 4 - z_cut]);
        }
        // the bed strip of the shell's lower lip, so lip and lug foot form one face (no groove)
        intersection() {
            union() { palm_outer(); palm_back_solid(); }
            translate([-lug_r / 3, sy > 0 ? y_arm0 - 8 : -y_arm0 - 492, z_cut]) cube([lug_r / 3 + palm_x0 + 14 + lug_blend_len, 500, 2]);
        }
    }
}
// Thumb base: the joint neck blended into the radial palm wall by a tapered mound
// (thenar-like), instead of a stub standing off the edge.
// Chin profile in the knuckle group frame (XZ): the chamfer passes chin_edge below the axis
// at the stop face and falls 45 deg proximally until it is under the bed plane.
chin_edge = Re_max + 5;                                  // depth of the chamfer start below the knuckle axis
chin_drop = mcp_axis_z - z_cut + 8;                      // reaches below the bed plane for any rest flexion
module chin2d() {
    polygon([[-(chin_drop + 6), -1], [0, -1], [0, -(chin_edge - 6)], [-(chin_drop + 6), -(chin_edge + chin_drop)]]);
}
module thumb_stub() {
    Re = dRe[4];
    hull() {
        multmatrix(M_thumb)
            loft([for (x = [-(Re + joint_gap + 9), 0]) ring(x, dW[4] / 2, Re, Re, finger_exp)]);
        for (t = [0, 0.5, 1]) let (x = thumb_x_e + 6 - thenar_len * t, r = lerp(Re, thenar_r0, t * t))
            translate([x, hyp(x) - r, lerp(thumb_pos_z + 2, thenar_z0, t)]) sphere(r = r);
    }
}
// Tendon passages for one digit (palm frame): knuckle block, closed dorsal run with an access
// window at its distal end, and the fairlead. There is no palm cover.
module palm_tendon_cut(i) {
    Re = dRe[i];
    run = i == 4 ? 4 : palm_run;
    p = p2uv(i);
    y_fl = fl_slot[i] * fairlead_pitch;
    // closed two-segment passage through the knuckle block
    channel([xf(Mf(i), [-(Re + joint_gap) + 0.5, 0, -rt]),
             xf(Mf(i), [-(Re + joint_gap + run), 0, -rt]),
             xf(M_D, [p[0], p[1], -run_ctr])], tendon_hole_d);
    multmatrix(Mf(i)) tendon_slot(Re, dZb[i], 0, dFlex1[i]);
    multmatrix(M_D) {
        // closed straight run under the dorsal skin, from the knuckle-block exit to the fairlead
        channel([[p[0], p[1], -run_ctr], [u_fl, y_fl, -run_ctr]], tendon_hole_d);
        // access window at the bend: threading, inspection and clearing with a wire
        translate([p[0], p[1], -run_depth]) cylinder(d = access_d, h = run_depth + 10, $fn = 20);
        // short closed fairlead through the proximal rim, flared at the mouth
        channel([[u_fl, y_fl, -run_ctr], [-3, y_fl, -run_ctr]], tendon_hole_d);
        hull() {
            translate([1.5, y_fl, -run_ctr]) sphere(d = tendon_hole_d, $fn = 12);
            translate([-1.5, y_fl, -run_ctr + 0.4]) sphere(d = tendon_hole_d * 1.8, $fn = 12);
        }
    }
}
module palm_make() {
    difference() {
        union() {
            difference() {
                union() {
                    difference() {
                        union() {
                            palm_outer();
                            palm_lug(1);
                            palm_lug(-1);
                            palm_lug_band();
                            thumb_stub();
                            // elbow variant: bosses for the pins that fix the forearm part to the palm
                            if (elbow) for (sy = [-1, 1])
                                translate([wrist_lock_x, sy * (y_lug0 + lug_t / 2), 0]) pill_disc(lug_r, lug_t, edge_r, [sy]);
                        }
                        palm_cavity();
                        palm_lighten();
                        // trim everything distal of the knuckle shoulders
                        multmatrix(M_grp_r) translate([-(min(dRe[0], dRe[1]) + joint_gap + 0.05), -500, -500]) cube(1000);
                        multmatrix(M_grp_u) translate([-(min(dRe[2], dRe[3]) + joint_gap + 0.05), -500, -500]) cube(1000);
                        translate([-500, -500, z_cut - 1000]) cube(1000);
                    }
                    // chins: become the knuckle flexion stops once swept. They follow the palm
                    // section and run down to the bed plane through a 45 deg chamfer (no ledge).
                    intersection() {
                        palm_outer();
                        union() {
                            multmatrix(M_grp_r) translate([0, grp_len[0] / 2, 0]) xz_extrude(grp_len[0] - 0.1) chin2d();
                            multmatrix(M_grp_u) translate([0, -grp_len[1] / 2, 0]) xz_extrude(grp_len[1] - 0.1) chin2d();
                        }
                    }
                }
                for (i = [0:3]) multmatrix(Mf(i))
                    shoulder_cut(dRe[i], dZb[i], dFlex1[i], dW[i] + finger_gap + 2 * eps, xlen = dRe[i] + chin_drop);
                // the thumb cut spans the whole proximal phalanx: relief in the palm side
                multmatrix(M_thumb)
                    shoulder_cut(dRe[4], dZb[4], dFlex1[4], dW[4] + 1.5, xlen = dL1[4] + dRe[4]);
            }
            for (i = [0:4]) multmatrix(Mf(i)) tongue(dRe[i], dZb[i], dWt1[i]);
            palm_cover_seat();
        }
        // knuckle rods (retaining fit in the palm) and thumb pin
        multmatrix(M_grp_r) translate([0, grp_len[0] / 2, 0]) y_cyl(pin_hold_d, grp_len[0] + 2);
        multmatrix(M_grp_u) translate([0, -grp_len[1] / 2, 0]) y_cyl(pin_hold_d, grp_len[1] + 2);
        multmatrix(M_thumb) y_cyl(pin_hold_d, dW[4] + 4);
        for (i = [0:4]) {
            palm_tendon_cut(i);
            // elastic groove over the knuckle and dorsal knot pocket (anchor)
            multmatrix(Mf(i)) {
                translate([-(dRe[i] + joint_gap + 8), -elastic_w / 2, dRe[i] - elastic_depth])
                    cube([2 * dRe[i] + joint_gap + 9, elastic_w, 30]);
                translate([-(dRe[i] + joint_gap + 8), 0, dRe[i] - elastic_depth - 0.5])
                    cylinder(d = knot_d + 1, h = 30);
            }
        }
        // wrist pivot: running holes for the printed pins
        y_cyl(wrist_hole_d, 4 * y_lug0);
        // elbow variant: lock pin holes, and room for the forearm part's arms between the two pins
        if (elbow) {
            translate([wrist_lock_x, 0, 0]) y_cyl(wrist_hole_d, 4 * y_lug0);
            intersection() {
                translate([-500, -y_lug0 - 0.02, -500]) cube([1000, 2 * y_lug0 + 0.04, 1000]);
                hull() for (x = [0, wrist_lock_x]) translate([x, 0, 0]) y_cyl(2 * arm_swing_r, 1000);
            }
        }
        // pockets for the gauntlet arms inside the lugs: between the lug faces (0.02 mm into the
        // lugs: no shared faces), the envelope of an arm from the straight wrist to full flexion
        intersection() {
            translate([-500, -y_lug0 - 0.02, -500]) cube([1000, 2 * y_lug0 + 0.04, 1000]);
            union() {
                y_cyl(2 * arm_swing_r, 1000);
                intersection() {
                    union() for (a = [0, wrist_flex_max + 2]) multmatrix(Rym(-a)) translate([-1000, -500, -500]) cube(1000);
                    translate([-500, -500, arm_swing_r - 1000]) cube(1000);
                    multmatrix(Rym(-wrist_flex_max - 2)) translate([-500, -500, -arm_swing_r]) cube(1000);
                }
            }
        }
        // nothing may reach below the bed plane (hinge knuckles pitched by the rest flexion)
        translate([-500, -500, z_cut - 1000]) cube(1000);
        palm_cover_clear();
        // palmar strap slots through both side walls (not in the elbow variant: no limb in the palm)
        if (!elbow) translate([palm_x0 + 15, -500, z_cut + 5]) cube([strap_w, 1000, strap_t]);
    }
}

// ===========================================================================
//  GAUNTLET (forearm shell) with actuation deck
// ===========================================================================
// rim > 0 opens the section at both ends (cavity), rim < 0 closes it (outer skin): a quarter-round
// of radius |rim| on each side of the wall, so the shell ends in a rolled rim instead of a cut edge.
function g_rim(d, rim) = let (r = abs(rim), u = r <= 0 ? 0 : clamp01(1 - min(d - g_d0, g_d1 - d) / r))
    sign(rim) * r * (1 - sqrt(1 - u * u));
function g_ring(d, off, zmin, rim = 0, wide = 1) = let (s = fsec(d), o = off + g_flare(d) + g_rim(d, rim))
    ring(-d, s[0] / 2 + o + wide * g_wide(d), s[1] / 2 + o, s[1] / 2 + o, s[2], zmin = zmin);
module g_loft(off, zmin, ext = 0, rim = 0, wide = 1) {
    n = 3 * NS;
    r = abs(rim);
    U = [0, 0.07, 0.2, 0.4, 0.7];
    ds = concat(ext > 0 ? [g_d1 + ext] : [], r > 0 ? [for (u = U) g_d1 - r * u] : [],
                [for (k = [0:n]) lerp(g_d1 - r, g_d0 + r, k / n)],
                r > 0 ? [for (j = [len(U) - 1:-1:0]) g_d0 + r * U[j]] : [], ext > 0 ? [g_d0 - ext] : []);
    loft([for (d = ds) g_ring(d, off, zmin, rim, wide)]);
}
module deck_solid(offset, l, w, zt) {
    xc = -(offset + l / 2);
    hull() {
        translate([xc, 0, zt - 1]) rbox([l, w, 1], 3);
        intersection() {
            g_loft(pad_t + shell_t, g_zcut);
            translate([xc - l / 2 - 4, -w / 2 - 4, 4]) cube([l + 8, w + 8, 200]);
        }
    }
}
// Shell with the tensioner block and its front ramp, optionally grown by a clearance.
// Tensioner block: one convex hull from the rounded top down to the shell. The sides and the rear
// slope down to a wider foot; the front comes down on a ramp to the distal rim of the gauntlet.
module act_block_hull() {
    hull() {
        // top edge rolled over with radius act_edge (three levels of a quarter-round)
        multmatrix(M_deck) for (a = [0, 45, 90]) let (i = act_edge * (1 - cos(a)), dz = act_edge * (1 - sin(a)))
            translate([0, 0, act_top - dz - 0.5])
                rbox([act_len - 2 * i, act_width - 2 * i, 0.5], 5 - i);
        // foot on the shell: act_flare wider on each side, act_tail longer at the rear
        intersection() {
            g_loft(pad_t + shell_t, g_zcut);
            translate([-(act_off + act_len + act_tail), -act_width / 2 - act_flare, 4])
                cube([act_len + act_tail + act_foot, act_width + 2 * act_flare, 200]);
        }
        // toe of the front ramp, on the shell at the distal rim
        intersection() {
            g_loft(pad_t + shell_t, g_zcut);
            translate([-act_off, -ramp_w / 2, 4]) cube([act_off - ramp_d0, ramp_w, 200]);
        }
    }
}
// One rib of the front ramp between y = y0 and y = y1 (deck frame), top edges rounded with
// rib_round on the sides marked in r (three levels of a quarter-round, as on the block top).
// Built 0.02 mm under the block surface so that its root overlaps the block without shared faces.
module ramp_rib(y0, y1, r) {
    hull() for (a = [0, 45, 90]) let (i = rib_round * (1 - cos(a)), dz = rib_round * (1 - sin(a)))
        intersection() {
            multmatrix(M_deck) translate([0, 0, -dz - 0.02]) multmatrix(Rym(-deck_ang) * Tm([act_off + act_len / 2, 0, -z_deck])) act_block_hull();
            multmatrix(M_deck) translate([act_len / 2 - 0.3, y0 + r[0] * i, -40]) cube([act_off, y1 - y0 - (r[0] + r[1]) * i, 80]);
        }
}
module gauntlet_solid() {
    sw = tendon_hole_d + 0.4;                              // tendon slot width
    g_loft(pad_t + shell_t, g_zcut, rim = -rim_round);
    // with an artificial elbow the tensioner is replaced by the carriage on the forearm part
    if (!noact) difference() {
        act_block_hull();
        multmatrix(M_deck) translate([act_len / 2, -200, -40]) cube([act_off, 400, 80]);
    }
    // front ramp: six ribs with five open slots between them. The tendons leave the block face
    // as before and stay free down to the shell when the wrist flexes.
    if (!noact) {
        for (j = [-2:1]) ramp_rib(j * act_pitch + sw / 2, (j + 1) * act_pitch - sw / 2, [1, 1]);
        ramp_rib(2 * act_pitch + sw / 2, 200, [1, 0]);
        ramp_rib(-200, -2 * act_pitch - sw / 2, [0, 1]);
    }
}
module gauntlet_make() {
    if (shoulder) upper_sh_make();
    else difference() {
        union() {
            gauntlet_solid();
            // artificial elbow: guide for the control cable housing on the crown
            if (humeral) hull() {
                translate([-g_d0 - 30, 0, g_hz(g_d0 + 30) + cable_housing_d / 2 + 1]) rotate([0, 90, 0])
                    cylinder(d = cable_housing_d + 5, h = 12, center = true);
                intersection() {
                    g_loft(pad_t + shell_t - 0.05, g_zcut, rim = -rim_round);
                    translate([-g_d0 - 40, -9, 4]) cube([20, 18, 200]);
                }
            }
            // hinge arms: flat plates inside the palm lugs, blended into the shell sides
            for (sy = [-1, 1]) {
                hull() for (x = [0, -g_d0 - 8])
                    translate([x, sy * (yd_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                // artificial elbow: lock tab on the arm, above and proximal of the pivot
                if (humeral) hull() {
                    translate([0, sy * (yd_arm0 + arm_t / 2), 0]) y_cyl(2 * lug_r - 1, arm_t - 0.6);
                    translate([-lock_r * cos(lock_phi), sy * (yd_arm0 + arm_t / 2), lock_r * sin(lock_phi)]) y_cyl(2 * lock_tab_r, arm_t - 0.6);
                }
                // root: the arm fades into the shell wall over arm_blend_len
                hull() {
                    translate([-g_d0 - 8, sy * (yd_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                    intersection() {
                        // slightly inside the shell skin, so the hull never shares a face with it
                        g_loft(pad_t + shell_t - 0.05, g_zcut, rim = -rim_round);
                        translate([-g_d0 - arm_blend_len, sy > 0 ? 18 : -118, g_zcut])
                            cube([arm_blend_len, 100, lug_r - g_zcut - 0.05]);   // just under the disc top: a shared tangent plane leaves degenerate faces
                    }
                }
            }
        }
        g_loft(pad_t, g_zcut - 1, ext = 1, rim = rim_round, wide = 0);
        // swing clearance for the palm lugs, and the bed plane
        y_cyl(2 * lug_swing_r, 2 * yd_arm0);
        // barb counterbores for the wrist pins, on the inner faces of the arms
        for (sy = [-1, 1]) translate([0, sy * yd_arm0, 0]) y_cyl(wrist_cb_d, 2 * wrist_cb);
        translate([-500, -500, g_zcut - 1000]) cube(1000);
        y_cyl(wrist_hole_d, 4 * yd_lug0);
        if (humeral) {
            translate([-lock_r * cos(lock_phi), 0, lock_r * sin(lock_phi)]) y_cyl(lock_hole_d, 4 * yd_lug0);
            translate([-g_d0 - 30, 0, g_hz(g_d0 + 30) + cable_housing_d / 2 + 1]) rotate([0, 90, 0])
                cylinder(d = cable_housing_d, h = 40, center = true, $fn = 24);
        }
        // integrated tensioner: slider channels, tendon holes, adjuster holes, lid pocket
        if (!noact) multmatrix(M_deck) { act_body_cut(); act_lid_cut(); }
        // servo drive: two M3 holes for the screws that hold the pod, under the servo seats
        if (servo_on) multmatrix(M_pod) for (sx = [-1, 1]) translate([sx * tr_x1, 0, -20]) cylinder(d = 3.4, h = 40, $fn = 24);
        // strap slots through both side walls
        for (f = [0.2, 0.86]) translate([-lerp(g_d0, g_d1, f) - strap_w / 2, -500, g_zcut + 5])
            cube([strap_w, 1000, strap_t]);
    }
}

// Pocket for the tensioner lid: dovetail section (45 deg guides, printable without support),
// open at the rear, closed at the front.
module act_lid_cut() {
    translate([-act_len / 2 - adj_access, 0, act_h]) rotate([90, 0, 90]) linear_extrude(height = adj_access + act_len - lid_front)
        polygon([[-lid_wb / 2, 0], [lid_wb / 2, 0], [lid_wb / 2 - lid_t, lid_t], [lid_wb / 2 - lid_t, lid_t + 10],
                 [-lid_wb / 2 + lid_t, lid_t + 10], [-lid_wb / 2 + lid_t, lid_t]]);
}
// Tensioner lid, deck frame with its underside on Z = 0. A detent under the rear end drops into the
// middle channel behind the block's proximal wall; a nail groove on top helps to push it back out.
module act_cover_make() {
    t = lid_t - lid_sink; hb = lid_wb / 2 - lid_clear - 0.3;   // 0.3 mm vertical land instead of a knife edge
    x0 = -act_len / 2 + 0.5; x1 = act_len / 2 - lid_front - lid_clear;
    xc = -act_len / 2 + act_wall_end + 0.4;
    difference() {
        translate([x0, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = x1 - x0)
            polygon([[-hb, 0], [hb, 0], [hb, 0.3], [hb - t + 0.3, t], [-hb + t - 0.3, t], [-hb, 0.3]]);
        translate([x0 + 3, -7, t - 0.6]) cube([1.5, 14, 1]);
    }
    translate([0, 2, 0]) rotate([90, 0, 0]) linear_extrude(height = 4)
        polygon([[xc - 0.3, 0.2], [xc, 0], [xc + 0.6, -lid_catch], [xc + 1.9, -lid_catch], [xc + 2.5, 0], [xc + 2.8, 0.2]]);
}

module act_body_cut() {
    cw = slider_w + 2 * slide_clear;
    L = act_len - 2 * act_wall_end;
    for (j = [-2:2]) translate([0, j * act_pitch, 0]) {
        // channel, with 45 deg retaining lips along its top edges (printable without support).
        // The lips stop act_window short of the proximal end: the slider drops in there and
        // slides forward under them. Lips are subtracted from one cutter so no faces coincide.
        translate([-L / 2, 0, act_floor]) difference() {
            translate([0, -cw / 2, 0]) cube([L, cw, act_h]);
            for (m = [0, 1]) mirror([0, m, 0]) translate([act_window, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = L)
                polygon([[cw / 2 - act_lip, act_chan_h - act_land], [cw / 2 + 1, act_chan_h - act_land - act_lip - 1],
                         [cw / 2 + 1, act_chan_h + 3], [cw / 2 - act_lip, act_chan_h + 3]]);
        }
        // tendon entry hole through the distal wall and the blend in front of it
        translate([L / 2 - 1, 0, act_axis_z]) rotate([0, 90, 0]) cylinder(d = tendon_hole_d, h = act_wall_end + 12, $fn = 12);
        // adjuster screw hole, and a channel behind it for the screw head and the driver
        translate([-act_len / 2 - 1, 0, act_axis_z]) rotate([0, 90, 0]) cylinder(d = screw_clear_d, h = act_wall_end + 2);
        // (open upwards: the rear of the block slopes down between the grooves)
        hull() for (z = [0, act_h]) translate([-act_len / 2 - adj_access, 0, act_axis_z + z]) rotate([0, 90, 0]) cylinder(d = adj_head_d, h = adj_access);
    }
}
// Slider: the tendon knots into the distal pocket; an M3 adjuster screw through
// the proximal wall of the body pulls the captive nut to set tendon tension.
module act_slider_make() {
    difference() {
        // top edges chamfered to pass under the channel lips
        translate([-slider_len / 2, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = slider_len)
            polygon([[-slider_w / 2, 0], [slider_w / 2, 0], [slider_w / 2, slider_h - slider_cham],
                     [slider_w / 2 - slider_cham, slider_h], [-(slider_w / 2 - slider_cham), slider_h],
                     [-slider_w / 2, slider_h - slider_cham]]);
        translate([-slider_len / 2 - 1, 0, slider_h / 2]) rotate([0, 90, 0])
            cylinder(d = screw_clear_d, h = 1 + slider_len - 1.6 - knot_d / 2);
        translate([-slider_len / 2 + 2.5, -(nut_af + 0.3) / 2, 0.6]) cube([nut_h + 0.3, nut_af + 0.3, slider_h]);
        translate([slider_len / 2 - 1.6 - knot_d / 2, 0, 1.2]) cylinder(d = knot_d, h = slider_h);
        translate([slider_len / 2 - 2.6, -tendon_hole_d / 2, slider_h / 2 - tendon_hole_d / 2])
            cube([4, tendon_hole_d, slider_h]);
    }
}

// ===========================================================================
//  CALIBRATION COUPON: five pin holes, a tendon passage, a cover interface
// ===========================================================================
cp_h = 12;
cp_w = 22;
cp_pin_steps = [-0.1, 0, 0.1, 0.2, 0.3];                 // added to pin_d + hole_comp
cp_lid = [20, 14];
module coupon_lid_shape(fit) {
    hull() {
        translate([-cover_t - fit, -cp_lid[1] / 2 - fit, 0]) cube([cp_lid[0] + cover_t + 2 * fit, cp_lid[1] + 2 * fit, eps]);
        translate([-fit, -cp_lid[1] / 2 - fit, cover_t - eps]) cube([cp_lid[0] + 2 * fit, cp_lid[1] + 2 * fit, eps]);
    }
}
module coupon_lid_make() {
    difference() {
        coupon_lid_shape(0);
        translate([cp_lid[0] - 4, 0, -1]) cylinder(d = screw_clear_d, h = cover_t + 2);
    }
}
module coupon_make() {
    difference() {
        translate([0, -cp_w / 2, 0]) cube([118, cp_w, cp_h]);
        // 1. pin holes in print orientation (horizontal); notches count the step
        for (k = [0:4]) translate([8 + 9 * k, 0, cp_h / 2]) {
            y_cyl(pin_d + hole_comp + cp_pin_steps[k], cp_w + 2);
            for (m = [0:k]) translate([-3 + 1.4 * m, -cp_w / 2 - 1, cp_h / 2 - 1]) cube([0.7, 4, 2]);
        }
        // 2. tendon passage: level run, then a rise to an open groove
        channel([[49, 0, cp_h / 2], [68, 0, cp_h / 2], [80, 0, cp_h - ch_ctr + cover_t]], tendon_hole_d);
        translate([80, -(tendon_hole_d + 0.2) / 2, cp_h - groove_depth]) cube([6, tendon_hole_d + 0.2, groove_depth + 1]);
        // 3. cover pocket with lip, groove beneath it, and a screw pilot
        translate([92, 0, cp_h - cover_t]) {
            coupon_lid_shape(cover_fit);
            translate([-cover_fit, -cp_lid[1] / 2 - cover_fit, cover_t - eps])
                cube([cp_lid[0] + 2 * cover_fit, cp_lid[1] + 2 * cover_fit, 5]);
            translate([-8, -(tendon_hole_d + 0.2) / 2, -groove_depth]) cube([20, tendon_hole_d + 0.2, groove_depth + eps]);
            translate([cp_lid[0] - 4, 0, -7]) cylinder(d = screw_pilot_d, h = 8);
        }
    }
}

// ===========================================================================
//  PART DISPATCH
// ===========================================================================
module handed() { if (side == "left") mirror([0, 1, 0]) children(); else children(); }

// A part in print orientation, with its bed face on Z = 0. Digit parts print on
// their palmar flat, the palm and gauntlet on their open rim, the rest as modelled.
module part_print(id) {
    handed() {
        if (id == "palm") translate([0, 0, -z_cut]) palm_make();
        if (id == "palm_cover") translate([-cover_x0, 0, 0]) palm_cover_make();
        if (id == "palm_pad") translate([-cover_x0, 0, 0]) palm_pad_make();
        if (id == "gauntlet") translate([0, 0, -g_zcut]) gauntlet_make();
        if (id == "forearm" && elbow) translate([0, 0, -z_cut]) forearm_make();
        if (id == "servo_tray" && servo_on) translate([0, 0, tr_zax]) rotate([180, 0, 0]) multmatrix(M_tray_inv) servo_tray_make();
        if (id == "servo_cover" && servo_on) translate([0, 0, -tr_zax]) multmatrix(M_tray_inv) servo_cover_make();
        if (id == "servo_drum" && (servo_on || shoulder)) servo_drum_make();
        if (id == "forearm_cover" && shoulder) translate([sf_d1 + 14, 0, sf_tray_t - z_cut]) forearm_cover_make();
        if (id == "elbow_pin" && shoulder) elbow_pin_make();
        if (id == "tendon_carriage" && carriage) translate([0, 0, -trk_w0 - 0.2]) tendon_carriage_make();
        if (id == "cable_hanger" && carriage) cable_hanger_make();
        if (id == "shoulder_cap" && shoulder) translate([0, 0, sh_ymed]) rotate([90, 0, 0]) shoulder_cap_make();
        if (id == "act_slider") act_slider_make();
        // the lid prints top face down, so the detent points up
        if (id == "act_cover") translate([0, 0, lid_t - lid_sink]) rotate([180, 0, 0]) act_cover_make();
        if (id == "coupon") coupon_make();
        if (id == "coupon_lid") coupon_lid_make();
        for (i = [0:4]) {
            if (id == str(digit_names[i], "_prox")) translate([0, 0, dZb[i]]) digit_prox_make(i);
            if (id == str(digit_names[i], "_dist")) translate([0, 0, dZb[i]]) digit_dist_make(i);
            if (id == str(digit_names[i], "_pad")) digit_pad_make(i);
            if (id == str(digit_names[i], "_pin")) pin_make(dWp[i]);
        }
        if (id == "thumb_base_pin") pin_make(dW[4]);
        if (id == "knuckle_pin_r") pin_make(knuckle_span[0]);
        if (id == "knuckle_pin_u") pin_make(knuckle_span[1]);
        if (id == "wrist_pin") wrist_pin_make();
    }
}

// ===========================================================================
//  FOREARM PART (elbow variant only): a shell over the residual forearm, fixed to the palm by two
//  pins per side, with lugs for the elbow hinge and a tendon guide at its proximal end.
//  Palm frame: the wrist position is the origin, the elbow axis is at X = -elbow_dist.
// ===========================================================================
module fa_loft(off, zmin, ext = 0) {
    n = 3 * NS;
    ds = concat(ext > 0 ? [fa_d1 + ext] : [], [for (k = [0:n]) lerp(fa_d1, fa_d0, k / n)], ext > 0 ? [fa_d0 - ext] : []);
    loft([for (d = ds) let (s = secS(fa_sections, d)) ring(-d, s[0] / 2 + off, s[1] / 2 + off, s[1] / 2 + off, s[2], zmin = zmin)]);
}
// Track for the tendon carriage, in the track frame: dovetail channel, entry pocket, cable bore
// and housing seat.
module dove(u0, u1, hb, w0, w1, top_extra = 0) {
    translate([u0, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = u1 - u0)
        polygon(concat([[-hb, w0], [hb, w0], [hb - trk_in, w1]], top_extra > 0 ? [[hb - trk_in, w1 + top_extra], [-hb + trk_in, w1 + top_extra]] : [], [[-hb + trk_in, w1]]));
}
module track_cut() {
    hb = car_w / 2 + slide_clear;
    dove(trk_a0, trk_a2, hb, trk_w0, trk_top, 20);
    translate([trk_a1, -hb, trk_w0]) cube([trk_a2 - trk_a1, 2 * hb, 40]);
    translate([trk_a2 - 1, 0, cable_w]) rotate([0, 90, 0]) cylinder(d = cable_hole_d, h = trk_len, $fn = 16);
    translate([trk_len - 5, 0, cable_w]) rotate([0, 90, 0]) cylinder(d = cable_housing_d, h = 20, $fn = 24);
}
// Tendon carriage, in the track frame with its distal face at X = 0. Printed on its wide face.
module tendon_carriage_make() {
    difference() {
        dove(0, car_len, car_w / 2, trk_w0 + 0.2, trk_top, car_top - trk_top);
        for (j = [-2:2]) translate([-1, j * fa_duct_pitch, 0.4]) rotate([0, 90, 0]) {
            cylinder(d = tendon_hole_d, h = car_len + 2, $fn = 16);
            translate([0, 0, car_len - 2]) cylinder(d = knot_d, h = 4, $fn = 20);   // knot pockets on the proximal face
        }
        // control cable: drop-in slot, with the seat for the cable end on the distal face
        translate([-1, -cable_hole_d / 2, cable_w]) cube([car_len + 2, cable_hole_d, 20]);
        translate([-1, 0, cable_w]) rotate([0, 90, 0]) cylinder(d = cable_hole_d, h = car_len + 2, $fn = 16);
        hull() for (z = [cable_w, cable_w + 20]) translate([-1, 0, z]) rotate([0, 90, 0]) cylinder(d = cable_nipple_d, h = 5, $fn = 24);
    }
}
// Hanger that joins the control cable to the harness strap.
module cable_hanger_make() {
    difference() {
        hull() for (sx = [-1, 1], sy = [-1, 1]) translate([sx * 20, sy * 8, 0]) cylinder(r = 4, h = 4);
        translate([-8, -strap_t / 2 - 4, -1]) cube([27, strap_t + 0.5, 6]);            // strap slot (25 mm webbing)
        translate([-17, 0, -1]) cylinder(d = cable_nipple_d + 0.4, h = 6, $fn = 24);     // cable end, keyhole
        translate([-17 - cable_hole_d / 2, 0, -1]) cube([cable_hole_d, 20, 6]);
    }
}
module forearm_make() {
    off = pad_t + shell_t;
    module duct_slab(d) hull() {
        translate([-d, 0, fa_tz(d) + fa_duct_d / 2 + fa_duct_cover - 0.15]) cube([0.4, fa_duct_w - 6, 0.3], center = true);
        translate([-d, 0, fa_tz(d)]) cube([0.4, fa_duct_w, 0.3], center = true);
        translate([-d, 0, fa_zo(d, fa_duct_w / 2 + 4) - 1]) cube([0.4, fa_duct_w + 8, 0.3], center = true);
    }
    module wall_patch(x0, sy) intersection() {
        fa_loft(off - 0.05, z_cut);                        // just inside the skin: no shared faces
        translate([x0, sy > 0 ? 18 : -118, z_cut]) cube([arm_blend_len, 100, lug_r - z_cut - 0.05]);
    }
    if (shoulder) forearm_sh_make();
    else difference() {
        union() {
            fa_loft(off, z_cut);
            for (sy = [-1, 1]) {
                // wrist arms: inside the palm lugs, reaching past the pivot to the lock pin
                hull() for (x = [wrist_lock_x, -fa_d0 - 8])
                    translate([x, sy * (y_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                hull() {
                    translate([-fa_d0 - 8, sy * (y_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                    wall_patch(-fa_d0 - arm_blend_len, sy);
                }
                // elbow lugs: outside the cuff's hinge arms
                hull() for (x = [-elbow_dist, -fa_d1 + 8])
                    translate([x, sy * (yd_lug0 + lug_t / 2), 0]) pill_disc(lug_r, lug_t, edge_r, [sy]);
                hull() {
                    translate([-fa_d1 + 8, sy * (yd_lug0 + lug_t / 2), 0]) pill_disc(lug_r, lug_t, edge_r, [sy]);
                    wall_patch(-fa_d1, sy);
                }
            }
            if (humeral) {
                // elbow lock: a sector on each lug with one hole per position
                for (sy = [-1, 1]) hull() {
                    translate([-elbow_dist, sy * (yd_lug0 + lug_t / 2), 0]) y_cyl(2 * lug_r - 1, lug_t - 0.6);
                    for (k = [0:lock_n - 1]) translate([-elbow_dist - lock_r * cos(lock_phi - k * lock_step), sy * (yd_lug0 + lug_t / 2),
                                                        lock_r * sin(lock_phi - k * lock_step)]) y_cyl(2 * lock_tab_r, lug_t - 0.6);
                }
                // carriage track block, sloping down to the shell
                multmatrix(M_trk) {
                    hb = car_w / 2 + slide_clear;
                    hull() {
                        translate([0, -(hb - trk_in + trk_wall), trk_top - 0.3]) cube([trk_len, 2 * (hb - trk_in + trk_wall), 0.3]);
                        translate([0, -(hb + trk_wall), trk_w0]) cube([trk_len, 2 * (hb + trk_wall), 0.3]);
                        translate([-3, -(hb + trk_wall + 4), -7]) cube([trk_len + 6, 2 * (hb + trk_wall + 4), 0.3]);
                    }
                    hull() {
                        translate([trk_a2, -(cable_housing_d / 2 + 2.5), 0]) cube([trk_len - trk_a2, cable_housing_d + 5, cable_w + cable_housing_d / 2 + 1.5]);
                        translate([trk_a2 - 3, -(cable_housing_d / 2 + 5), 0]) cube([trk_len - trk_a2 + 3, cable_housing_d + 10, 0.3]);
                    }
                }
            }
            // covered tendon duct on the crown
            for (k = [0:fa_duct_n - 1]) hull() { duct_slab(fa_duct_s(k)); duct_slab(fa_duct_s(k + 1)); }
        }
        fa_loft(pad_t, z_cut - 1, ext = 1);
        translate([-500, -500, z_cut - 1000]) cube(1000);
        // wrist pivot and lock pins, with barb counterbores on the inner faces of the arms
        for (x = [0, wrist_lock_x]) translate([x, 0, 0]) {
            y_cyl(wrist_hole_d, 4 * y_lug0);
            for (sy = [-1, 1]) translate([0, sy * y_arm0, 0]) y_cyl(wrist_cb_d, 2 * wrist_cb);
        }
        // elbow pivot
        translate([-elbow_dist, 0, 0]) y_cyl(wrist_hole_d, 4 * yd_lug0);
        // five tendon bores through the duct
        for (j = [-2:2]) channel(concat([[-fa_d0 + 4, j * fa_duct_pitch, fa_tz(fa_d0)]],
            [for (k = [0:fa_duct_n]) [-fa_duct_s(k), j * fa_duct_pitch, fa_tz(fa_duct_s(k))]],
            [[-fa_duct_end - (humeral ? 2 : 6), j * fa_duct_pitch, fa_tz(fa_duct_end)]]), fa_duct_d);
        if (humeral) {
            for (sy = [-1, 1], k = [0:lock_n - 1])
                translate([-elbow_dist - lock_r * cos(lock_phi - k * lock_step), sy * (yd_lug0 + lug_t / 2), lock_r * sin(lock_phi - k * lock_step)])
                    y_cyl(lock_hole_d, lug_t + 2);
            multmatrix(M_trk) track_cut();
        }
        // strap slots through both side walls (not with an artificial elbow: no limb in the forearm part)
        if (!humeral) for (f = [0.25, 0.8]) translate([-lerp(fa_d0, fa_d1, f) - strap_w / 2, -500, z_cut + 5])
            cube([strap_w, 1000, strap_t]);
    }
}

// ===========================================================================
//  SHOULDER CAP (shoulder variant only), in the shoulder hinge frame: the axis is the local Y axis,
//  -X is proximal (up with the arm hanging), -Y is medial. A saddle over an assumed shoulder:
//  lateral of the side of the trunk (Y = -sh_yw) it is a closed cap with a floor that carries the
//  two arms; medial of it a top band and an anterior and a posterior wing lie over the trunk,
//  which passes through the open underside. The flat medial rim is the bed face.
// ===========================================================================
// Solid through sections in planes of constant Y (lofted along Y, then turned into the hinge frame).
module cap_loft(inset, y0, y1) {
    n = 3 * NS;
    yl = sh_ylat - inset;
    rs = [for (k = [0:n]) let (y = lerp(y0, y1, k / n), g = sh_g(y, yl),
                               hz = sh_Hz * g - inset,
                               zt = (shoulder_cap_len - min(0, y + sh_yw) * tan(shoulder_slope)) * g - inset,   // slope over the trunk only: a dome lateral of it
                               zb = (shoulder_wing_drop + 60) * g)
        if (min(hz, zt) > 2) ring(y, hz, zt, zb, shoulder_cap_exp, sh_off)];
    multmatrix([[0, 0, -1, 0], [1, 0, 0, 0], [0, -1, 0, 0], [0, 0, 0, 1]]) loft(rs);
}
module shoulder_cap_make() {
    difference() {
        union() {
            intersection() {
                cap_loft(0, -sh_ymed, sh_ylat);
                union() {
                    translate([-1000 - sh_off, -500, -500]) cube(1000);                                   // above the floor
                    translate([-1000 - sh_off + shoulder_wing_drop, -1000 - sh_yw, -500]) cube(1000);     // wings
                }
            }
            for (sy = [-1, 1]) hull() for (x = [0, -sh_off - shell_t / 2])
                translate([x, sy * (ys_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
        }
        // inside: closed by the floor lateral of the trunk, open underneath medial of it
        intersection() {
            cap_loft(shell_t, -sh_ymed - 1, sh_ylat - shell_t);
            union() {
                translate([-1000 - sh_off - shell_t, -500, -500]) cube(1000);
                translate([-500, -1000 - sh_yw, -500]) cube(1000);
            }
        }
        // pivot holes, with barb counterbores on the inner faces of the arms
        y_cyl(wrist_hole_d, 4 * ys_lug0);
        for (sy = [-1, 1]) translate([0, sy * ys_arm0, 0]) y_cyl(wrist_cb_d, 2 * wrist_cb);
        // harness strap slots through both wings, near the medial rim
        for (k = [0, 1]) translate([-sh_off + shoulder_wing_drop - 8 - strap_w - k * (strap_w + 12), -sh_ymed + 8, -500])
            cube([strap_w, strap_t, 1000]);
    }
}
// In the upper-arm shell's frame: the cap's hinge axis (its Y axis) is the shell's Z axis, its medial
// side (-Y) is the shell's medial side (-Z), and shoulder_flex swings the arm forward (+Y).
function M_cap() = Tm([-g_d1 - sh_off, 0, sh_zc]) * Rxm(90) * Rym(-shoulder_flex);

// ===========================================================================
//  SHOULDER VARIANT: forearm housing for the servo drive and its tray, elbow pin, upper-arm shell
//  (palm frame for the forearm parts, upper-arm frame for the shell; see SHOULDER VARIANT above)
// ===========================================================================
// Disc on the Z axis: a pill_disc turned upright. zsides lists the faces (+1 = +Z) with a rounded rim.
module z_disc(R, t, re, zsides = [-1, 1]) { rotate([-90, 0, 0]) pill_disc(R, t, re, [for (s = zsides) -s]); }
// Housing solid through forearm_sections from sf_d0 to sf_d1, grown by off; its end edges are
// rounded with radius sf_end_r (the sections shrink by a quarter-round at both ends).
function sf_rim(d) = let (u = clamp01(1 - min(d - sf_d0, sf_d1 - d) / sf_end_r)) -sf_end_r * (1 - sqrt(1 - u * u));
module sf_loft(off, zmin) {
    U = [0, 0.07, 0.2, 0.4, 0.7];
    ds = concat([for (u = U) sf_d1 - sf_end_r * u], [for (k = [0:3 * NS]) lerp(sf_d1 - sf_end_r, sf_d0 + sf_end_r, k / (3 * NS))],
                [for (j = [len(U) - 1:-1:0]) sf_d0 + sf_end_r * U[j]]);
    loft([for (d = ds) let (s = secS(fa_sections, d), o = off + sf_rim(d)) ring(-d, s[0] / 2 + o, s[1] / 2 + o, s[1] / 2 + o, s[2], zmin = zmin)]);
}
// Inside of the housing between the end walls, open on the medial side.
module sf_cavity() {
    n = 3 * NS;
    loft([for (k = [0:n]) let (d = lerp(sf_d1 - sf_wall, sf_d0 + sf_wall, k / n), s = secS(fa_sections, d))
        ring(-d, s[0] / 2 + pad_t, s[1] / 2 + pad_t, s[1] / 2 + pad_t, s[2], zmin = z_cut - 1)]);
}
// Elbow tongue: from the proximal end wall to the elbow axis, behind the line y = sf_ty, tapering
// from the housing's last section to the pivot and the lock hole, from the bed plane to sf_zt.
module sf_tongue() {
    off = pad_t + shell_t;
    s = secS(fa_sections, sf_d1);
    intersection() {
        loft([for (d = [elbow_dist + lug_r + lock_r + 4, sf_d1 - 2]) ring(-d, s[0] / 2 + off, s[1] / 2 + off, s[1] / 2 + off, s[2], zmin = z_cut)]);
        translate([0, 0, z_cut - 1]) linear_extrude(height = sf_zt - z_cut + 1) hull() {
            translate([-elbow_dist, 0]) circle(r = lug_r);
            translate(sf_lock_p) circle(r = lock_tab_r);
            translate([-sf_d1 + 2 - 1, -(s[0] / 2 + off)]) square([1, s[0] / 2 + off + sf_ty]);
        }
    }
}
// Seat of a part that pushes against the inside of the front wall at (x, z): two cheeks and a roof
// on the wall, from the bed plane up, open towards the bed and the cavity (the part goes in from the
// medial side; a post on the tray holds it up, and its legs leave at the back).
// size = [along x, through the wall, along z] of the part; y_in = inner face of the wall.
module sf_seat(x, z, size, y_in, cut) {
    w = 1.6;
    if (!cut) intersection() {
        sf_loft(pad_t + shell_t - 0.05, z_cut);
        translate([x - size[0] / 2 - w, y_in - size[1] - w, z_cut]) cube([size[0] + 2 * w, 60, z + size[2] / 2 + w - z_cut]);
    }
    else translate([x - size[0] / 2 - 0.15, y_in - size[1] - 10, z_cut - 1]) cube([size[0] + 0.3, size[1] + 10.3, z + size[2] / 2 + 0.15 - z_cut + 1]);
}
// The post on the tray under such a part.
module sf_seat_post(x, z, size, y_in) {
    translate([x - size[0] / 2 + 0.5, y_in - size[1] + 0.3, z_cut - 0.5]) cube([size[0] - 1, size[1] - 0.8, z - size[2] / 2 - 0.2 - z_cut + 0.5]);
}
module forearm_sh_make() {
    off = pad_t + shell_t;
    module wall_patch(x0, sy) intersection() {
        sf_loft(off - 0.05, z_cut);                        // just inside the skin: no shared faces
        translate([x0, sy > 0 ? 18 : -118, z_cut]) cube([arm_blend_len, 100, lug_r - z_cut - 0.05]);
    }
    hg = button_recess + (button_height - btn_h) - shell_t;   // guard ring height above the wall
    difference() {
        union() {
            difference() { sf_loft(off, z_cut); sf_cavity(); }
            // wrist arms: inside the palm lugs, reaching past the pivot to the lock pin (as in the elbow variant)
            for (sy = [-1, 1]) {
                hull() for (x = [wrist_lock_x, -fa_d0 - 8])
                    translate([x, sy * (y_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                difference() {
                    hull() {
                        translate([-fa_d0 - 8, sy * (y_arm0 + arm_t / 2), 0]) pill_disc(lug_r, arm_t, edge_r);
                        wall_patch(-fa_d0 - arm_blend_len, sy);
                    }
                    sf_cavity();
                }
            }
            sf_tongue();
            // bosses on the distal end wall for the tray screws
            intersection() {
                sf_loft(off - 0.05, z_cut);
                for (p = [sf_screws[0], sf_screws[1]]) hull() {
                    translate([p[0], p[1], z_cut]) cylinder(d = 7, h = 10);
                    translate([-(sf_d0 + sf_wall) + 0.5, p[1] - 3.5, z_cut]) cube([1, 7, 10]);
                }
            }
            // seats of the button and the main switch, and the guard ring round the button
            sf_seat(sf_btn_x, 0, [btn_w, btn_h, btn_w], sf_btn_y, false);
            sf_seat(sf_sw_x, 0, [switch_size[0], switch_size[2], switch_size[1]], sf_sw_y, false);
            translate([sf_btn_x, sf_btn_y + shell_t - 2, 0]) rotate([-90, 0, 0]) difference() {
                cylinder(d1 = button_guard_d + 2 * btn_gw + 2 * (hg + 2), d2 = button_guard_d + 2 * btn_gw, h = hg + 2, $fn = 48);
                translate([0, 0, 1.5]) cylinder(d = button_guard_d, h = hg + 1, $fn = 48);
            }
        }
        translate([-500, -500, z_cut - 1000]) cube(1000);
        // wrist pivot and lock pins, with barb counterbores on the inner faces of the arms
        for (x = [0, wrist_lock_x]) translate([x, 0, 0]) {
            y_cyl(wrist_hole_d, 4 * y_lug0);
            for (sy = [-1, 1]) translate([0, sy * y_arm0, 0]) y_cyl(wrist_cb_d, 2 * wrist_cb);
        }
        // elbow pivot and lock hole through the tongue
        translate([-elbow_dist, 0, 0]) cylinder(d = wrist_hole_d, h = 400, center = true);
        translate(sf_lock_p) cylinder(d = lock_hole_d, h = 400, center = true, $fn = 24);
        // tendon bores through the distal end wall, at the fairlead pitch
        for (i = [0:4]) let (y = fl_slot[i] * fairlead_pitch)
            channel([[-(sf_d0 + sf_wall) - 2, y, sf_bore_z], [-sf_d0 + 2, y, sf_bore_z]], tendon_hole_d);
        // USB plugs of the board and of the charger module through the proximal end wall
        translate([-sf_d1 - 5, sf_pcb_y - charger_size[2] - 1.5, sf_pcb_z0 + sf_pcb_size[1] / 2 - 6.5])
            cube([sf_wall + 6, sf_pcb_size[2] + charger_size[2] + board_size[2] + 3, 13]);
        // groove in the proximal end wall for the end of the board
        translate([-sf_d1 + sf_wall - 1.5, sf_pcb_y - 0.2, z_cut - 1]) cube([1.6, sf_pcb_size[2] + 0.4, sf_pcb_size[1] + 1]);
        // button: pocket and actuator hole; main switch: pocket and lever slot
        sf_seat(sf_btn_x, 0, [btn_w, btn_h, btn_w], sf_btn_y, true);
        translate([sf_btn_x, 0, 0]) rotate([-90, 0, 0]) cylinder(d = 3.8, h = 100, $fn = 20);
        sf_seat(sf_sw_x, 0, [switch_size[0], switch_size[2], switch_size[1]], sf_sw_y, true);
        translate([sf_sw_x - 3.4, 0, -1.3]) cube([6.8, 100, 2.6]);
        // pilot holes for the tray screws
        for (p = sf_screws) translate([p[0], p[1], z_cut - 1]) cylinder(d = screw_pilot_d, h = 10, $fn = 16);
    }
}
// Tray: the medial face of the housing, printed on its outer face. It carries the servos on posts
// under their tabs, the drums on the servo horns, two saddles for the cell and a groove and a slot
// post for the electronics board; a flange under the tongue takes two of the four screws.
module forearm_cover_make() {
    bl = servo_body[0] + 2 * servo_fit;
    xe = sf_pcb_x0 + sf_pcb_size[0];                       // distal end of the board
    difference() {
        union() {
            intersection() {
                sf_loft(pad_t + shell_t, z_cut - sf_tray_t);
                translate([-500, -500, z_cut - sf_tray_t]) cube([1000, 1000, sf_tray_t]);
            }
            hull() {
                for (p = [sf_screws[2], sf_screws[3]]) translate([p[0], p[1], z_cut - sf_tray_t]) cylinder(r = 5, h = sf_tray_t);
                translate([-sf_d1 + 4, sf_screws[3][1] - 5, z_cut - sf_tray_t]) cube([1, sf_screws[2][1] - sf_screws[3][1] + 10, sf_tray_t]);
            }
            // posts under the servo tabs
            for (k = [0:servo_count - 1], sx = [-1, 1]) translate([sf_sx(k) + sx * (bl / 2 + servo_tab[0] / 2 + 0.5) / 2, sf_sy(k), z_cut])
                translate([-(servo_tab[0] / 2 + 0.5 - bl / 2) / 2, -sb_hy, -0.5]) cube([servo_tab[0] / 2 + 0.5 - bl / 2, 2 * sb_hy, servo_tab[2] + 0.5]);
            // saddles for the cell
            for (sx = [-1, 1]) let (y0 = sf_cell_y - cell_r - 2, y1 = min(sf_cell_y + cell_r + 2, sf_sy(1) - sb_hy - 0.3))
                translate([sf_cell_x + sx * cell_sx - 1.5, y0, z_cut - 0.5]) cube([3, y1 - y0, cell_r + 0.9]);
            // post with a slot for the distal end of the board
            translate([xe - 4, sf_pcb_y - 2.2, z_cut - 0.5]) cube([6, sf_pcb_size[2] + 4.4, 12.5]);
            // posts under the button and the main switch
            sf_seat_post(sf_btn_x, 0, [btn_w, btn_h, btn_w], sf_btn_y);
            sf_seat_post(sf_sw_x, 0, [switch_size[0], switch_size[2], switch_size[1]], sf_sw_y);
        }
        translate([sf_cell_x, sf_cell_y, sf_cell_z]) rotate([0, 90, 0]) cylinder(r = cell_r, h = battery_size[0] + 2 * servo_fit, center = true);
        // the servos' own screws into the posts
        for (k = [0:servo_count - 1], sx = [-1, 1]) translate([sf_sx(k) + sx * servo_tab_holes / 2, sf_sy(k), z_cut + servo_tab[2] - 8])
            cylinder(d = 1.6, h = 10, $fn = 12);
        // groove and slot for the board, and a recess under the controller and the charger module
        translate([sf_pcb_x0 - 1, sf_pcb_y - 0.2, sf_pcb_z0]) cube([sf_pcb_size[0] + 1.3, sf_pcb_size[2] + 0.4, 20]);
        translate([sf_pcb_x0 - 1, sf_pcb_y - charger_size[2] - 0.3, sf_pcb_z0]) cube([1.4 + max(board_size[0], charger_size[0]) + 1, charger_size[2] + sf_pcb_size[2] + board_size[2] + 0.6, 2]);
        // countersunk M3 screws from the outer face
        for (p = sf_screws) translate([p[0], p[1], z_cut - sf_tray_t - 0.01]) {
            cylinder(d = screw_clear_d, h = 10, $fn = 20);
            cylinder(d1 = 6, d2 = screw_clear_d, h = (6 - screw_clear_d) / 2, $fn = 24);
        }
    }
}
// The servo drums on the servo horns, in the palm frame (shoulder variant).
module sf_drums_place() { for (k = [0:servo_count - 1]) translate([sf_dx(k), sf_sy(k), sf_zd0]) servo_drum_make(); }
// Elbow pin: a printed snap pin through the fork and the tongue.
module elbow_pin_make() {
    snap_pin(elbow_pin_len, wrist_pin_d, wrist_pin_lip, wrist_head_h, wrist_barb_len, 2 * wrist_pin_lip + 0.2, wrist_pin_d * pin_flat_ratio, true);
}
// Upper-arm shell of the shoulder variant, in its own frame (elbow axis = Z axis through the origin):
// a C-shell through upper_sections, open on the medial side, with the elbow fork at its distal end and
// the shoulder lugs at its proximal end. Each plate fades into a band of the shell wall at its level.
module upper_sh_make() {
    off = pad_t + shell_t;
    module band(x0, z0, t) intersection() {
        difference() { g_loft(off - 0.05, g_zcut, rim = -rim_round, wide = 0); g_loft(pad_t + 0.05, g_zcut - 1, ext = 1, rim = rim_round, wide = 0); }
        translate([x0, -500, z0]) cube([20, 1000, t]);
    }
    // plate of thickness t from z0, rounded on its outer face zs: the hull of the discs in ends
    // ([x, y, r]), and from the disc at x = root to a band of the shell wall from x = bx
    module plate(z0, t, zs, ends, root, bx) {
        hull() for (p = ends) translate([p[0], p[1], z0 + t / 2]) z_disc(p[2], t, edge_r, [zs]);
        hull() { translate([root, 0, z0 + t / 2]) z_disc(lug_r, t, edge_r, [zs]); band(bx, z0, t); }
    }
    fork = concat([[0, 0, lug_r], [-g_d0 - 8, 0, lug_r]], [for (k = [0:lock_n - 1]) let (a = sf_lock_a + k * lock_step) [lock_r * cos(a), lock_r * sin(a), lock_tab_r]]);
    lugs = [[-g_d1 - sh_off, 0, lug_r], [-g_d1 + 8, 0, lug_r]];
    difference() {
        union() {
            difference() {
                g_loft(off, g_zcut, rim = -rim_round, wide = 0);
                g_loft(pad_t, g_zcut - 1, ext = 1, rim = rim_round, wide = 0);
            }
            // elbow fork, perpendicular to the tilted elbow axis: the medial plate a wedge on the bed, the lateral plate
            intersection() {
                union() {
                    multmatrix(Rym(-carry_angle)) hull() for (p = fork) translate([p[0], p[1], sf_win - 15]) z_disc(p[2], 30, edge_r, [1]);
                    hull() { multmatrix(Rym(-carry_angle)) translate([-g_d0 - 8, 0, sf_win - 15]) z_disc(lug_r, 30, edge_r, [1]); band(sf_root_x, su_zb, lug_t); }
                }
                translate([-500, -500, su_zb]) cube(1000);
                multmatrix(Rym(-carry_angle)) translate([-500, -500, sf_win - 1000]) cube(1000);
            }
            multmatrix(Rym(-carry_angle)) hull() for (p = fork) translate([p[0], p[1], su_wt - lug_t / 2]) z_disc(p[2], lug_t, edge_r, [1]);
            hull() {
                multmatrix(Rym(-carry_angle)) translate([-g_d0 - 8, 0, su_wt - lug_t / 2]) z_disc(lug_r, lug_t, edge_r, [1]);
                band(sf_root_x, (su_wt - lug_t + (-g_d0 - 8) * sin(carry_angle)) / cos(carry_angle), lug_t);
            }
            plate(su_zb, lug_t, -1, lugs, -g_d1 + 8, -g_d1);
            plate(su_ztop - lug_t, lug_t, 1, lugs, -g_d1 + 8, -g_d1);
        }
        translate([-500, -500, g_zcut - 1000]) cube(1000);
        // elbow pivot along the tilted axis, with the counterbore for the barbs of the elbow pin in the bed face
        multmatrix(Rym(-carry_angle)) {
            cylinder(d = wrist_hole_d, h = 400, center = true);
            translate([0, 0, sf_wcb - 30]) cylinder(d = wrist_cb_d, h = 30);
            for (k = [0:lock_n - 1]) let (a = sf_lock_a + k * lock_step) translate([lock_r * cos(a), lock_r * sin(a), 0])
                cylinder(d = lock_hole_d, h = 400, center = true, $fn = 24);
        }
        translate([-g_d1 - sh_off, 0, 0]) cylinder(d = wrist_hole_d, h = 400, center = true);
    }
}

// ===========================================================================
//  ASSEMBLY, AIDS AND VIEWS
// ===========================================================================
// ===========================================================================
//  SERVO DRIVE (wrist variant, drive = "servo")
// ===========================================================================
// Pod solid in its own frame (X along the gauntlet, Z = 0 on the crown), shrunk by `inset`.
module pod_loft(inset) {
    n = 6 * NS;
    xe = tr_len / 2 + tr_nose - inset;
    rs = [for (k = [0:n]) let (x = lerp(-xe, xe, k / n), f = pod_f(x, tr_nose - inset),
                               hy = (pod_hy + tr_wall) * f - inset, zt = (pod_zt + pod_drop + tr_wall) * f - inset)
        if (min(hy, zt) > 2) ring(x, hy, zt, 10, pod_n, -pod_drop)];
    translate([0, pod_yc, 0]) loft(rs);
}
module pod_half(upper) { translate([-200, -200, upper ? tr_zax : tr_zax - 100]) cube([400, 400, 100]); }
// the two servos: k = 0 distal (drum on +Y), k = 1 proximal (drum on -Y); children are drawn for the first
module servo_rows() { for (k = [0:servo_count - 1]) translate([k == 0 ? tr_x1 : -tr_x1, 0, 0]) mirror([0, k, 0]) children(); }
// button in the cover: a 6 x 6 mm tactile switch under the roof, between the two servos, its actuator through the roof
btn_w = 6.3;
btn_h = 3.6;
btn_act_z = pod_zt - btn_h + button_height;              // top of the actuator
btn_rim_z = btn_act_z + button_recess;                   // rim of the guard ring
btn_gw = 2;                                              // guard ring wall at the rim
// guard ring: a short cone that widens down to the roof, so it prints without overhang
module button_guard() {
    hg = btn_rim_z - pod_zt;
    difference() {
        translate([0, 0, pod_zt]) cylinder(d1 = button_guard_d + 2 * btn_gw + 2 * hg, d2 = button_guard_d + 2 * btn_gw, h = hg, $fn = 48);
        translate([0, 0, pod_zt + tr_wall - 0.5]) cylinder(d = button_guard_d, h = hg + 1, $fn = 48);
    }
}
// exit for the sensor cable on the split plane (wrist sensor: distal end; muscle sensor: proximal end)
module sensor_cut() {
    if (servo_input != "button") translate([(servo_input == "wrist" ? 1 : -1) * (tr_len / 2 + tr_nose / 2), sens_y, tr_zax])
        rotate([0, 90, 0]) cylinder(d = 4, h = tr_nose + 12, center = true, $fn = 20);
}
// one opening through the proximal end for a USB-C plug into the breakout's receptacle (the charger
// module's own USB-C stays behind the end wall), and a light hole in the outer wall over the status LED
module usb_cut() {
    translate([-tr_len / 2 - tr_nose - 5, usb_y - 3.75, usb_z - 6.5]) cube([tr_nose + 5.5, 7.5, 13]);
    translate([pcb_x0 + led_uv[0], brd_y0 + 0.5, pcb_z0 + led_uv[1]]) rotate([-90, 0, 0]) cylinder(d = 2.4, h = 40, $fn = 16);
}
// grooves in the two noses that hold the ends of the electronics board (cut in base and cover)
module pcb_groove_cut() {
    for (sx = [-1, 1]) translate([sx > 0 ? tr_len / 2 - 0.5 : -pcb_size[0] / 2 - 0.4, pcb_y0 - 0.2, pcb_z0 - 0.5])
        cube([pcb_size[0] / 2 - tr_len / 2 + 0.9, pcb_size[2] + 0.4, pcb_size[1] + 1]);
    // where the floor rises over the crown of the gauntlet, the lower edge sits in a shallow groove,
    // and the charger module on the inner face in a recess
    translate([-tr_len / 2 - 0.1, pcb_y0 - 0.2, pcb_z0 - 0.3]) cube([tr_len + 0.2, pcb_size[2] + 0.4, 4]);
    translate([-tr_len / 2 - 0.1, chg_y0 - 0.4, pcb_z0 + chg_uv[1] - charger_size[1] / 2 - 0.5])
        cube([pcb_x0 + charger_size[0] + tr_len / 2 + 0.6, charger_size[2] + 0.6, 4]);
    // the proximal end of the board's two modules (both receptacles) reaches into the proximal nose
    translate([pcb_x0 - 0.4, chg_y0 - 0.4, pcb_z0 + chg_uv[1] - charger_size[1] / 2 - 0.5])
        cube([-pcb_x0 - tr_len / 2 + 0.6, charger_size[2] + 0.6, charger_size[1] + 1]);
}
// the cell, along the pod
module cell_cut(grow = 0) { translate([0, -cell_y, cell_z]) rotate([0, 90, 0]) cylinder(r = cell_r + grow, h = battery_size[0] + 2 * servo_fit, center = true); }
// Base of the pod, in the gauntlet frame; printed upside down on the split plane.
module servo_tray_make() {
    bl = servo_body[0] + 2 * servo_fit;
    difference() {
        union() {
            difference() {
                multmatrix(M_pod) intersection() { pod_loft(0); pod_half(false); }
                difference() {
                    multmatrix(M_pod) intersection() { pod_loft(tr_wall); translate([-tr_len / 2, -200, -100]) cube([tr_len, 400, 200]); }
                    g_loft(pad_t + shell_t + 0.15 + tr_floor, g_zcut);
                }
            }
            multmatrix(M_pod) intersection() {
                pod_loft(tr_wall / 2);
                pod_half(false);
                union() {
                    // seats under both rows (they hold the nuts), cradles behind the tabs of each servo
                    for (sx = [-1, 1]) translate([sx * tr_x1 - tr_cell / 2 - 1, -tr_yb, -40]) cube([tr_cell + 2, 2 * tr_yb, 40 + tr_zf]);
                    servo_rows() translate([-tr_cell / 2 - 1, -tr_yb, -40]) cube([tr_cell + 2, tr_yb + tr_ytab - servo_fit, 140]);
                    // two saddles for the cell
                    for (x = [-cell_sx, cell_sx]) translate([x - 1.5, -cell_y - cell_r - 3, -40]) cube([3, 2 * cell_r + 3.6, 40 + cell_z]);
                }
            }
        }
        multmatrix(M_pod) {
            servo_rows() {
                translate([-bl / 2, -tr_hb - servo_fit, tr_zf]) cube([bl, 60, 40]);                    // servo body
                for (sx = [-1, 1]) translate([sx * servo_tab_holes / 2, tr_ytab - 4, tr_zax]) y_cyl(1.6, 10, $fn = 12);   // its own screws
                translate([tr_xs, tr_hb + 0.5 + drum_w / 2, tr_zax]) y_cyl(2 * (drum_rf + drum_rim + 1), drum_w + 1);   // room for the drum beside the seat
            }
            // M3 nuts under the servo seats, screws from inside the gauntlet
            for (sx = [-1, 1]) translate([sx * tr_x1, 0, 0]) {
                translate([0, 0, -40]) cylinder(d = 3.4, h = 80, $fn = 24);
                translate([0, 0, tr_zf - 2.6]) cylinder(d = 5.7 / cos(30), h = 40, $fn = 6);
            }
            // pilot holes for the cover screws
            for (sx = [-1, 1]) translate([sx * tr_cov, pod_yc, tr_zax - 8]) cylinder(d = 2.7, h = 20, $fn = 16);
            cell_cut();
            usb_cut();
            sensor_cut();
            pcb_groove_cut();
        }
        g_loft(pad_t + shell_t + 0.15, g_zcut);
    }
}
// Cover of the pod, in the gauntlet frame; printed on the split plane.
module servo_cover_make() {
    multmatrix(M_pod) difference() {
        union() {
            difference() {
                intersection() { pod_loft(0); pod_half(true); }
                intersection() { pod_loft(tr_wall); translate([-tr_len / 2, -200, tr_zax - 1]) cube([tr_len, 400, 200]); }
            }
            // a rib over each servo keeps it on its seat when the cover is closed
            intersection() {
                pod_loft(tr_wall / 2);
                servo_rows() translate([-1.2, -tr_hb + 2, tr_zf + servo_body[1] + 0.3]) cube([2.4, 2 * tr_hb - 4, 60]);
            }
            // two ribs over the cell keep it in its saddles
            intersection() { pod_loft(tr_wall / 2); for (x = [-cell_sx, cell_sx]) translate([x - 1.2, -cell_y - cell_r, cell_z + 2]) cube([2.4, 2 * cell_r, 60]); }
            // guard ring round the button
            button_guard();
            // seat for the button
            intersection() { pod_loft(tr_wall / 2); translate([-btn_w / 2 - 1.6, -btn_w / 2 - 1.6, pod_zt - btn_h]) cube([btn_w + 3.2, btn_w + 3.2, 60]); }
            // seat for the main switch
            intersection() { pod_loft(tr_wall / 2); translate([sw_x - switch_size[0] / 2 - 1.75, -switch_size[1] / 2 - 1.75, pod_zt - switch_size[2]]) cube([switch_size[0] + 3.5, switch_size[1] + 3.5, 60]); }
        }
        // tendon exits through the distal end
        for (sy = servo_count == 2 ? [-1, 1] : [1]) translate([tr_len / 2 - 1, sy > 0 ? tr_hb + 1.3 : -tr_yd + 0.3, tr_zax - 1])
            cube([tr_nose + 6, drum_w - 0.6, drum_rf + 2.6]);
        // screws into the base, heads sunk in the ends
        cell_cut(0.1);
        for (sx = [-1, 1]) translate([sx * tr_cov, pod_yc, 0]) {
            translate([0, 0, tr_zax - 1]) cylinder(d = 3.4, h = 60, $fn = 24);
            translate([0, 0, tr_zax + 3]) cylinder(d = 6.4, h = 60, $fn = 32);
        }
        usb_cut();
        sensor_cut();
        pcb_groove_cut();
        translate([-btn_w / 2, -btn_w / 2, pod_zt - btn_h - 1]) cube([btn_w, btn_w, btn_h + 1]);
        translate([0, 0, pod_zt - 1]) cylinder(d = 3.8, h = 20, $fn = 20);
        // main switch: body under the roof, lever through a slot
        translate([sw_x - switch_size[0] / 2 - 0.15, -switch_size[1] / 2 - 0.15, pod_zt - switch_size[2] - 1]) cube([switch_size[0] + 0.3, switch_size[1] + 0.3, switch_size[2] + 1]);
        translate([sw_x - 3.4, -1.3, pod_zt - 1]) cube([6.8, 2.6, 20]);
        // wire channel over the servos: a notch in each servo rib
        for (sx = [-1, 1]) translate([sx * tr_x1 - 2, spine_y, tr_zf + servo_body[1]]) cube([4, spine_w, 0.3 + spine_h]);
    }
}
// Stepped drum, printed on the face that meets the servo horn (Z = 0): large step for the finger
// tendons, small step for the thumb tendon. Each tendon passes a hole in a flange and is knotted.
module servo_drum_make() {
    z1 = drum_ft + drum_gb;
    difference() {
        union() {
            cylinder(r = drum_rf + drum_rim, h = drum_ft);
            cylinder(r = drum_rf, h = z1 + 0.01);
            translate([0, 0, z1]) cylinder(r = drum_rf + drum_rim, h = drum_ft);
            translate([0, 0, z1 + drum_ft - 0.01]) cylinder(r = drum_rt, h = drum_gw + 0.02);
            translate([0, 0, z1 + drum_ft + drum_gw]) cylinder(r = drum_rt + drum_rim, h = drum_ft);
        }
        translate([0, 0, -1]) cylinder(d = 2.6, h = drum_w + 2, $fn = 16);                      // horn screw
        translate([0, 0, -0.01]) cylinder(d = 7.2, h = 2.4, $fn = 32);                          // horn hub
        translate([-2.8, -0.5, -0.01]) cube([5.6, drum_rf - 0.5, 1.8]);                         // single-arm horn
        for (k = [0:drum_nb - 1]) rotate([0, 0, (k - (drum_nb - 1) / 2) * 26])                  // one knot hole per finger tendon
            translate([0, -drum_rf + 0.3, z1 - 0.5]) cylinder(d = 1.6, h = drum_ft + 1, $fn = 12);
        translate([0, -drum_rt + 0.3, drum_w - drum_ft - 0.5]) cylinder(d = 1.6, h = drum_ft + 1, $fn = 12);   // thumb tendon knot hole
    }
}
module servo_drums_place() {
    multmatrix(M_pod) servo_rows() translate([tr_xs, tr_hb + 1, tr_zax]) rotate([-90, 0, 0]) servo_drum_make();
}
// Visual aids only: the purchased servos, board and battery (never exported).
module servo_parts_aid(step, what = "all") {
    function on(w) = what == "all" || what == w;
    multmatrix(M_pod) {
        if (step >= 1) servo_rows() {
            if (on("servo")) color("RoyalBlue") {
                translate([-servo_body[0] / 2, -tr_hb, tr_zf]) cube(servo_body + [0, servo_body[2] - servo_body[1], servo_body[1] - servo_body[2]]);
                translate([-servo_tab[0] / 2, tr_ytab, tr_zf]) cube([servo_tab[0], servo_tab[1], servo_body[1]]);
            }
            if (on("shaft")) color("Gainsboro") translate([tr_xs, tr_hb, tr_zax]) rotate([-90, 0, 0]) cylinder(d = 4.8, h = 2.2, $fn = 20);
        }
        if (step >= 3) {
            pcb_parts_aid(what);
            translate([0, -cell_y, cell_z]) cell_aid(what);
        }
    }
}
// The electronics board with its modules and connectors, in the pod frame (visual aid only).
module pcb_parts_aid(what = "all") {
    function on(w) = what == "all" || what == w;
    function at(uv) = [pcb_x0 + uv[0], brd_y0, pcb_z0 + uv[1]];   // a place on the outer face
    // electronics board on edge
    if (on("pcb")) color("DarkGreen") translate([pcb_x0, pcb_y0, pcb_z0]) cube([pcb_size[0], pcb_size[2], pcb_size[1]]);
    // USB-C breakout on foam tape at the proximal end, and the status LED below it
    if (on("board")) {
        color("SeaGreen") translate([pcb_x0 + usb_uv[0], brd_y0 + 1, usb_z - usb_breakout_size[1] / 2])
            cube([usb_breakout_size[0], 1.6, usb_breakout_size[1]]);
        color("White") translate(at(led_uv) - [1.6, 0, 0.8]) cube([3.2, 0.8, 1.6]);
    }
    if (on("metal")) color("Silver") {
        translate([pcb_x0 + usb_uv[0] - 0.5, usb_y - 1.6, usb_z - 4.5]) cube([7.4, 3.2, 9]);             // breakout's receptacle
        translate([pcb_x0, pcb_y0 - 1.2 - 3.2, pcb_z0 + chg_uv[1] - 4.5]) cube([7.4, 3.2, 9]);         // charger's own receptacle (unused)
    }
    // the larger parts: CH340N, ATtiny3224, boost inductor and diode, the 470 uF capacitor
    if (on("pads")) color("Black") for (p = [[14.465, 11.0, 4.9, 3.9, 1.75], [27.5, 8.6, 8.7, 3.9, 1.75], [111.4, 5.3, 6, 6, 4.5],
                                              [116.5, 11.5, 2.6, 4.3, 2.3], [104.4, 16.0, 4.3, 7.3, 3.1]])
        translate(at(p) - [p[2] / 2, 0, p[3] / 2]) cube([p[2], p[4], p[3]]);
    // charger module on the inner face, its USB-C socket at the proximal end
    if (on("charger")) color("MidnightBlue") translate([pcb_x0 + 1.5, pcb_y0 - 1.2, pcb_z0 + chg_uv[1] - charger_size[1] / 2])
        cube([charger_size[0] - 2, 1.2, charger_size[1]]);
    // connectors: the servo headers along the upper edge with the servo plugs pointing distally (dark),
    // the upright headers along the lower edge with the plugs of the cell, button, sensor and switch (white)
    if (on("connectors")) {
        for (u = srv_plug_u) {
            color("Black") translate(at([u, srv_plug_v - 3.81])) cube([conn_hh, 2.54, 7.62]);
            color("DimGray") translate(at([u + conn_hh, srv_plug_v - plug_size[0] / 2])) cube([plug_size[2], plug_size[1], plug_size[0]]);
        }
        for (h = conn_hdr) let (w = conn_w(h[1])) {
            color("Black") translate(at([h[0] - w / 2, conn_v0])) cube([w, 2.54, conn_hh]);
            color("WhiteSmoke") translate(at([h[0] - w / 2, conn_v0 + conn_hh])) cube([w, plug_size[1], plug_size[2]]);
        }
    }
}
// Shoulder variant: the earlier XIAO board's envelope, as drawn before, in the palm frame (visual aid only).
module sf_pcb_aid(what = "all") {
    function on(w) = what == "all" || what == w;
    n = [3, 3, 2, 2, 2, 3];
    function w(k) = plug_size[0] - (3 - n[k]) * 2.54;
    function x(k) = 23.9 + k + (k == 0 ? 0 : [for (j = [0:k - 1]) w(j)] * [for (j = [0:k - 1]) 1]);
    translate([sf_pcb_x0, sf_pcb_y, sf_pcb_z0]) {
        if (on("pcb")) color("DarkGreen") cube([sf_pcb_size[0], sf_pcb_size[2], sf_pcb_size[1]]);
        translate([1.4, sf_pcb_size[2], sf_pcb_size[1] / 2 - board_size[1] / 2]) {
            if (on("board")) color("SeaGreen") cube([board_size[0], 1.2, board_size[1]]);
            if (on("metal")) color("Silver") {
                translate([-1.2, 1.2, board_size[1] / 2 - 4.5]) cube([7.4, 3.2, 9]);
                translate([8.5, 1.2, 3]) cube([11.5, 2.4, 11.5]);
            }
            if (on("pads")) color("Gold") for (z = [0.4, board_size[1] - 1.4], k = [0:6])
                translate([1.5 + k * 2.54, -0.1, z]) cube([1.5, 1.4, 1]);
        }
        translate([1.4, -1.2, sf_pcb_size[1] / 2 - charger_size[1] / 2]) {
            if (on("charger")) color("MidnightBlue") cube([charger_size[0], 1.2, charger_size[1]]);
            if (on("metal")) color("Silver") translate([-1.2, -3.2, charger_size[1] / 2 - 4.5]) cube([7.4, 3.2, 9]);
        }
        if (on("connectors")) for (k = [0:5]) translate([x(k), sf_pcb_size[2], 1]) {
            color("Black") cube([w(k), 2.5, 2.5]);
            color(k < 2 ? "DimGray" : "WhiteSmoke") translate([0, 0, 2.5]) cube([w(k), plug_size[1], plug_size[2]]);
        }
    }
}
// 18650 cell, centred on its axis along X: can, a tag at each end, and two leads (visual aid only).
module cell_aid(what = "all") {
    function on(w) = what == "all" || what == w;
    if (on("battery")) color("LightSlateGray") rotate([0, 90, 0]) cylinder(d = battery_size[1], h = battery_size[0] - 3, center = true);
    if (on("tape")) color("Gold") for (sx = [-1, 1]) translate([sx * (battery_size[0] / 2 - 0.75), 0, 0]) rotate([0, 90, 0]) cylinder(d = 10, h = 1.5, center = true, $fn = 24);
    if (on("leadp")) color("Crimson") translate([battery_size[0] / 2 - 0.75, 2, 2]) rotate([-90, 0, 0]) cylinder(d = 1.4, h = 6, $fn = 10);
    if (on("leadn")) color("Black") translate([-battery_size[0] / 2 + 0.75, 2, 2]) rotate([-90, 0, 0]) cylinder(d = 1.4, h = 6, $fn = 10);
}
// Shoulder variant: the servos standing on the tray, the board, the cell, the button and the main
// switch, in the palm frame (visual aids only, never exported).
module sf_parts_aid(step, what = "all") {
    function on(w) = what == "all" || what == w;
    if (step >= 1) for (k = [0:servo_count - 1]) translate([sf_sx(k), sf_sy(k), z_cut]) {
        if (on("servo")) color("RoyalBlue") {
            translate([-servo_body[0] / 2, -sb_hy, 0]) cube([servo_body[0], servo_body[1], servo_body[2]]);
            translate([-servo_tab[0] / 2, -sb_hy, servo_tab[2]]) cube([servo_tab[0], servo_body[1], servo_tab[1]]);
        }
        if (on("shaft")) color("Gainsboro") translate([tr_xs, 0, servo_body[2]]) cylinder(d = 4.8, h = 2.2, $fn = 20);
    }
    if (step >= 3) {
        sf_pcb_aid(what);
        translate([sf_cell_x, sf_cell_y, sf_cell_z]) cell_aid(what);
        if (on("button")) color("Black") {
            translate([sf_btn_x - 3, sf_btn_y - btn_h, -3]) cube([6, btn_h, 6]);
            translate([sf_btn_x, sf_btn_y - 0.5, 0]) rotate([-90, 0, 0]) cylinder(d = 3.4, h = button_height - btn_h + 0.5, $fn = 16);
        }
        if (on("switch")) color("Black") {
            translate([sf_sw_x - switch_size[0] / 2, sf_sw_y - switch_size[2], -switch_size[1] / 2]) cube([switch_size[0], switch_size[2], switch_size[1]]);
            translate([sf_sw_x - 2.8, sf_sw_y - 0.5, -1]) cube([2.4, shell_t + 2.5, 2]);
        }
    }
}
function M_gauntlet(c) = shoulder ? Tm([-elbow_dist, 0, -sf_ct]) * Rzm(-elbow_angle) * Rym(carry_angle)
    : Tm([elbow ? -elbow_dist : 0, 0, 0]) * Rym(-(humeral ? elbow_angle : wrist_for(c * travel_max)));

// Half-space removed by the section view. The finger pads are also cut one by one as real
// meshes (render): seen from the cut side, the preview does not subtract the half-space from
// these thin plates.
module section_half() { translate([-500, xf(Mf(section_digit), [0, 0, 0])[1], -500]) cube(1000); }
module section_cut() { if (view == "section") render() difference() { children(); section_half(); } else children(); }
module hand_assembly(c = 0, e = 0) {
    color("BurlyWood") palm_make();
    color("DimGray") translate([0, 0, z_cut - 1.5 * e]) palm_cover_make();
    color("DarkSlateGray") translate([0, 0, z_cut - pad_t_tpu - 2 * e]) palm_pad_make();
    for (i = [0:4]) {
        ex = i == 4 ? xf(M_thumb, [1, 0, 0]) - xf(M_thumb, [0, 0, 0]) : [1, 0, 0];
        translate(e * ex) color("Wheat") multmatrix(Mp(i, c)) digit_prox_make(i);
        translate(2 * e * ex) {
            color("Tan") multmatrix(Md(i, c)) digit_dist_make(i);
            color("DimGray") section_cut() translate(-0.4 * e * (xf(Md(i, c), [0, 0, 1]) - xf(Md(i, c), [0, 0, 0])))
                multmatrix(Md(i, c)) translate([0, 0, -dZb[i] - pad_t_tpu]) digit_pad_make(i);
        }
    }
    if (elbow) color("CadetBlue") translate([-0.75 * e, 0, 0]) forearm_make();
    if (shoulder) translate([-0.75 * e, 0, -e]) {
        color("LightSteelBlue") forearm_cover_make();
        sf_parts_aid(servo_step);
        if (servo_step >= 2) color("Orange") sf_drums_place();
    }
    if (carriage) color("Orange") translate([-0.75 * e, 0, e]) multmatrix(M_trk) translate([car_u(c), 0, 0]) tendon_carriage_make();
    translate([-1.5 * e, 0, 0]) multmatrix(M_gauntlet(c)) {
        color("SteelBlue") gauntlet_make();
        if (shoulder) color("SlateBlue") translate([-0.75 * e, 0, 0]) multmatrix(M_cap()) shoulder_cap_make();
        if (servo_on) translate([0, 0, e]) {
            color("SteelBlue") servo_tray_make();
            servo_parts_aid(servo_step);
            if (servo_step >= 2) color("Orange") translate([0, 0, e]) servo_drums_place();
            if (servo_step >= 4) color("LightSteelBlue") translate([0, 0, 2 * e]) servo_cover_make();
        }
        if (!noact) translate([0, 0, e]) multmatrix(M_deck) {
            for (j = [-2:2]) color("Orange") translate([4, j * act_pitch, act_floor + 0.5 * e]) act_slider_make();
            color("LightSteelBlue") translate([0, 0, act_h + 1.6 * e]) act_cover_make();
        }
    }
}

// Visual aids only: tendons, elastics, pins.
module aids(c = 0) {
    MG = M_gauntlet(c);
    for (i = [0:4]) {
        Re = dRe[i]; p = p2uv(i); y_fl = fl_slot[i] * fairlead_pitch;
        fx = sqrt(pow(Re + 1, 2) - rt * rt);
        color("Red") channel(concat([
            xf(Md(i, c), [knot_x(i), 0, -rt]), xf(Md(i, c), [fx, 0, -rt]),
            xf(Mp(i, c), [dL1[i] + bore_end_x(Re, dRest2[i] + dFlex2[i]), 0, -rt]), xf(Mp(i, c), [fx, 0, -rt]),
            xf(Mf(i), [bore_end_x(Re, dFlex1[i]), 0, -rt]), xf(Mf(i), [-(Re + joint_gap + (i == 4 ? 4 : palm_run)), 0, -rt]),
            xf(M_D, [p[0], p[1], -run_ctr]), xf(M_D, [u_fl, y_fl, -run_ctr]), xf(M_D, [0, y_fl, -run_ctr])],
            shoulder ? (servo_step < 2 ? [] : [[-sf_d0 + 2, y_fl, sf_bore_z], [-(sf_d0 + sf_wall) - 2, y_fl, sf_bore_z], sf_tan(i)]) :
            elbow ? [for (k = [0:4:fa_duct_n]) [-fa_duct_s(k), fl_slot[i] * fa_duct_pitch, fa_tz(fa_duct_s(k))]] : [],
            shoulder ? [] :
            servo_on ? let (r = i == 4 ? drum_rt : drum_rf) (servo_step < 2 ? [] :
                       [xf(MG * M_pod, [tr_len / 2 + tr_nose - 2, drum_y(i), tr_zax + r]), xf(MG * M_pod, [drum_x(i), drum_y(i), tr_zax + r])]) :
            carriage ? [xf(M_trk, [car_u(c) + car_len, fl_slot[i] * fa_duct_pitch, 0.4])]
                    : [xf(MG * M_deck, [act_len / 2, fl_slot[i] * act_pitch, act_axis_z]),
                       xf(MG * M_deck, [8, fl_slot[i] * act_pitch, act_axis_z])]), tendon_d);
        color("RoyalBlue") channel([
            xf(Mf(i), [-(Re + joint_gap + 8), 0, Re - 1]), xf(Mf(i), [0, 0, Re - 1]),
            xf(Mp(i, c), [dL1[i], 0, Re - 1]), xf(Md(i, c), [elastic_x(i), 0, Re - 1])], elastic_d);
        color("Silver") {
            if (i == 4) multmatrix(M_thumb) y_cyl(pin_d, dW[4]);
            multmatrix(Mp(i, c)) translate([dL1[i], 0, 0]) y_cyl(pin_d, dWp[i]);
        }
    }
    color("Silver") {
        multmatrix(M_grp_r) translate([0, grp_len[0] / 2, 0]) y_cyl(pin_d, grp_len[0]);
        multmatrix(M_grp_u) translate([0, -grp_len[1] / 2, 0]) y_cyl(pin_d, grp_len[1]);
        for (sy = [-1, 1], x = elbow ? [0, wrist_lock_x] : [0]) translate([x, sy * (y_arm0 + (lug_t + arm_gap + arm_t) / 2), 0])
            y_cyl(wrist_pin_d, lug_t + arm_gap + arm_t + 2);
        if (elbow && !shoulder) for (sy = [-1, 1]) translate([-elbow_dist, sy * (yd_arm0 + (lug_t + arm_gap + arm_t) / 2), 0])
            y_cyl(wrist_pin_d, lug_t + arm_gap + arm_t + 2);
        if (shoulder) {
            translate([-elbow_dist, 0, sf_wcb - sf_ct - 1]) cylinder(d = wrist_pin_d, h = su_wt - sf_wcb + 2);
            multmatrix(MG) for (sy = [-1, 1]) translate([-g_d1 - sh_off, 0, sh_zc + sy * (ys_arm0 + (lug_t + arm_gap + arm_t) / 2)])
                cylinder(d = wrist_pin_d, h = lug_t + arm_gap + arm_t + 2, center = true);
        }
    }
}

// Pairwise overlaps between neighbouring parts at the current pose. An empty
// result means no modelled interference between the listed pairs.
module interference(c) {
    module dp(i) { multmatrix(Mp(i, c)) digit_prox_make(i); }
    module dd(i) { multmatrix(Md(i, c)) digit_dist_make(i); }
    for (i = [0:4]) {
        intersection() { palm_make(); dp(i); }
        intersection() { palm_make(); dd(i); }
        intersection() { dp(i); dd(i); }
    }
    for (i = [0:2]) intersection() { union() { dp(i); dd(i); } union() { dp(i + 1); dd(i + 1); } }
    if (interference_pinch_pair) intersection() { union() { dp(4); dd(4); } union() { dp(0); dd(0); } }
    intersection() { palm_make(); multmatrix(M_gauntlet(c)) gauntlet_make(); }
    if (elbow) {
        intersection() { palm_make(); forearm_make(); }
        intersection() { forearm_make(); multmatrix(M_gauntlet(c)) gauntlet_make(); }
        if (shoulder) {
            intersection() { gauntlet_make(); multmatrix(M_cap()) shoulder_cap_make(); }
            intersection() { forearm_make(); forearm_cover_make(); }
            intersection() { palm_make(); forearm_cover_make(); }
            intersection() { forearm_cover_make(); multmatrix(M_gauntlet(c)) gauntlet_make(); }
            intersection() { union() { forearm_make(); forearm_cover_make(); } sf_drums_place(); }
        }
    }
    intersection() { palm_make(); translate([0, 0, z_cut]) palm_cover_make(); }
    for (i = [0:4]) intersection() { translate([0, 0, z_cut - pad_t_tpu]) palm_pad_make(); union() { dp(i); dd(i); } }
    // carriage in its track (lifted 0.05 mm off the floor)
    if (carriage) intersection() { forearm_make(); multmatrix(M_trk) translate([car_u(c), 0, 0.05]) tendon_carriage_make(); }
    // sliders in their channels (lifted 0.05 mm off the floor), under the retaining lips
    if (servo_on) multmatrix(M_gauntlet(c)) {
        intersection() { gauntlet_make(); servo_tray_make(); }
        intersection() { union() { servo_tray_make(); servo_cover_make(); } servo_drums_place(); }
        intersection() { servo_tray_make(); translate(xf(M_tray, [0, 0, 0.05]) - xf(M_tray, [0, 0, 0])) servo_cover_make(); }
        intersection() { gauntlet_make(); servo_cover_make(); }
    }
    if (!noact) multmatrix(M_gauntlet(c)) intersection() {
        gauntlet_make();
        multmatrix(M_deck) for (j = [-2:2]) translate([4, j * act_pitch, act_floor + 0.05]) act_slider_make();
    }
    // lid in its pocket (lifted 0.05 mm off the pocket floor), against the block and the sliders
    if (!noact) multmatrix(M_gauntlet(c)) intersection() {
        union() { gauntlet_make(); multmatrix(M_deck) for (j = [-2:2]) translate([4, j * act_pitch, act_floor + 0.05]) act_slider_make(); }
        multmatrix(M_deck) translate([0, 0, act_h + 0.05]) act_cover_make();
    }
}

// All parts in print orientation on illustrative plates (rigid, rigid, flexible).
module plate(n) { %translate([n * (build_volume[0] + 20), 0, -0.6]) cube([build_volume[0], build_volume[1], 0.4]); }
// Colour of a part in the print layout: the colours of the assembled view.
function ends(id, x) = let (n = len(id), m = len(x)) n >= m && [for (k = [0:m - 1]) id[n - m + k]] == [for (ch = x) ch];
function part_col(id) = id == "palm" ? "BurlyWood" : id == "palm_cover" ? "DimGray" : id == "palm_pad" ? "DarkSlateGray"
    : id == "gauntlet" || id == "servo_tray" ? "SteelBlue" : id == "forearm" ? "CadetBlue" : id == "shoulder_cap" ? "SlateBlue"
    : id == "servo_cover" || id == "act_cover" || id == "forearm_cover" ? "LightSteelBlue"
    : id == "servo_drum" || id == "act_slider" || id == "tendon_carriage" || id == "cable_hanger" ? "Orange"
    : ends(id, "_prox") ? "Wheat" : ends(id, "_dist") ? "Tan" : ends(id, "_pad") ? "DimGray"
    : id == "coupon" || id == "coupon_lid" ? "Gainsboro" : "Silver";
module lp(id) { color(part_col(id)) part_print(id); }
// One plate of the layout: all plates side by side, or the plate chosen by layout_plate alone at the origin.
module on_plate(n) {
    if (layout_plate < 0 || layout_plate == n) translate([(layout_plate < 0 ? n : 0) * (build_volume[0] + 20), 0, 0]) { plate(0); children(); }
}
module print_layout() {
    on_plate(0) {
        translate([lug_r + 6, 62, 0]) lp("palm");
        translate([lug_r + 6, 150, 0]) lp("palm_cover");
        translate([lug_r + 70, 150, 0]) lp("palm_pad");
        for (i = [0:4]) {
            translate([18 + 26 * i, 132, 0]) rotate(90) lp(str(digit_names[i], "_prox"));
            translate([134, 14 + 23 * i, 0]) lp(str(digit_names[i], "_dist"));
        }
    }
    on_plate(1) {
        translate([shoulder ? g_d1 + sh_off + lug_r + 4 : g_d1 + 8, shoulder ? 60 : 52, 0]) lp("gauntlet");
        if (servo_on) {
            translate([150, 130, 0]) rotate(90) lp("servo_tray");
            translate([80, 130, 0]) rotate(90) lp("servo_cover");
            for (k = [0:servo_count - 1]) translate([150 + 26 * k, 196, 0]) lp("servo_drum");
        } else if (!humeral) {
            for (j = [0:4]) translate([130 + 16 * (j % 3), 126 + 14 * floor(j / 3), 0]) lp("act_slider");
            translate([190, 150, 0]) rotate(90) lp("act_cover");
        } else if (carriage) {
            translate([140, 130, 0]) lp("tendon_carriage");
            translate([150, 160, 0]) lp("cable_hanger");
        }
        translate([8, 190, 0]) lp("coupon");
        translate([140, 190, 0]) lp("coupon_lid");
    }
    if (shoulder) on_plate(4) translate([sh_off + sh_top + 8, 70, 0]) lp("shoulder_cap");
    if (elbow) on_plate(3) {
        translate([shoulder ? elbow_dist + lock_r + lock_tab_r + 2 : elbow_dist + lug_r + 4, 62, 0]) lp("forearm");
        if (shoulder) translate([4, 168, 0]) lp("forearm_cover");
    }
    on_plate(2) {
        for (i = [0:4]) translate([10, 15 + 22 * i, 0]) lp(str(digit_names[i], "_pad"));
        for (i = [0:4]) translate([70, 15 + 12 * i, 0]) lp(str(digit_names[i], "_pin"));
        translate([70, 80, 0]) lp("thumb_base_pin");
        translate([70, 92, 0]) lp("knuckle_pin_r");
        translate([70, 104, 0]) lp("knuckle_pin_u");
        for (k = [0, 1]) translate([70, 116 + 12 * k, 0]) lp("wrist_pin");
        if (shoulder) {
            translate([10, 140, 0]) lp("elbow_pin");
            for (k = [0:servo_count - 1]) translate([120 + 26 * k, 30, 0]) lp("servo_drum");
        }
    }
}

if (view == "part") part_print(part);
else if (view == "print_layout") print_layout();
else if (view == "interference") handed() interference(pose);
else if (view == "none") { }
else if (view == "exploded") handed() { hand_assembly(pose, explode); }
else if (view == "section") handed() difference() {
    hand_assembly(pose);
    section_half();
}
else handed() { hand_assembly(pose); if (show_aids) aids(pose); }
