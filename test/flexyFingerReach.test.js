'use strict';

// v18.2.0: Flexy Beast fingers print at the requested MCP-to-tip length (or at the
// shortest length the joints allow). Renders the printed base and tip of a digit with
// the OpenSCAD CLI and adds up the reach from the MCP joint gap to the fingertip:
//   reach = h_gap/2 + base + h_gap + tip      (h_gap = 2.5 mm)
// Skipped when `openscad` is not on the PATH.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFile, execFileSync } = require('child_process');

const MODEL_DIR = path.join(__dirname, '..', 'models', 'active', 'flexy_beast');
let hasOpenscad = true;
try { execFileSync('openscad', ['--version'], { stdio: 'ignore' }); } catch { hasOpenscad = false; }

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'flexy-reach-'));
test.after(() => fs.rmSync(tmp, { recursive: true, force: true }));

function setup() {
    for (const f of fs.readdirSync(MODEL_DIR)) if (f.endsWith('.scad')) fs.copyFileSync(path.join(MODEL_DIR, f), path.join(tmp, f));
    fs.writeFileSync(path.join(tmp, 'reach.scad'), `F = 0; PIECE = 0;
include <flexy_beast.scad>
show_palm=false; show_gauntlet=false; show_index=false; show_middle=false; show_ring=false; show_pinky=false; show_thumb=false; show_hinges=false;
_lm = [indexLM, middleLM, ringLM, pinkyLM, thumbLM][F];
if (PIECE == 0) { if (F < 4) fingertip_curved_solid(length = 17*_lm, pad = true); else thumbtip(); }
if (PIECE == 1) fingerbase(length = 20*_lm);
`);
}

// Max X of a rendered piece (ASCII STL), with the echoed reach line.
function render(defs, F, PIECE) {
    const out = path.join(tmp, `p_${Object.values(defs).join('_')}_${F}_${PIECE}.stl`);
    const args = ['--backend', 'manifold', '-o', out, '-D', `F=${F}`, '-D', `PIECE=${PIECE}`];
    for (const [k, v] of Object.entries(defs)) args.push('-D', `${k}=${v}`);
    args.push(path.join(tmp, 'reach.scad'));
    return new Promise((resolve, reject) => execFile('openscad', args, { cwd: tmp, maxBuffer: 1 << 24 }, (err, _o, stderr) => {
        if (err) return reject(new Error(stderr.slice(-800)));
        const txt = fs.readFileSync(out, 'utf8');
        let max = -Infinity;
        for (const m of txt.matchAll(/vertex\s+(\S+)\s/g)) max = Math.max(max, Number(m[1]));
        resolve({ max, echo: (stderr.match(/ECHO: "Flexy Beast printed reach[^"]*"/) || [''])[0] });
    }));
}

async function reach(defs, F) {
    const S = (defs.palm_breadth_mm + 5) / 55;
    const [tip, base] = await Promise.all([render(defs, F, 0), render(defs, F, 1)]);
    const baseLen = base.max - 4 * S; // the base's distal fork reaches 4·S past its end
    return { mm: 2.5 / 2 + baseLen + 2.5 + tip.max, echo: tip.echo };
}

const ADULT = { palm_breadth_mm: 90, middle_finger_length_mm: 84, index_finger_length_mm: 76,
    ring_finger_length_mm: 80, pinky_finger_length_mm: 65, thumb_length_mm: 71, joint_dia: 7, joint_thick: 4 };
const CHILD = { palm_breadth_mm: 64, middle_finger_length_mm: 60, index_finger_length_mm: 57,
    ring_finger_length_mm: 57, pinky_finger_length_mm: 46, thumb_length_mm: 50, joint_dia: 5, joint_thick: 2 };

test('Flexy Beast fingers print at the requested length', { skip: !hasOpenscad && 'openscad not on PATH' }, async () => {
    setup();
    // middle (F=1) and thumb (F=4) of the adult hand reach the input
    const mid = await reach(ADULT, 1);
    assert.ok(Math.abs(mid.mm - 84) < 0.5, `middle ${mid.mm}`);
    const thumb = await reach(ADULT, 4);
    assert.ok(Math.abs(thumb.mm - 71) < 0.5, `thumb ${thumb.mm}`);
    // Was 20·s + 3 mm too long before v18.2.0 (122 mm for the 84 mm middle finger).
    assert.match(mid.echo, /middle 84,/);
});

test('fingers shorter than the joints allow print at the echoed minimum', { skip: !hasOpenscad && 'openscad not on PATH' }, async () => {
    setup();
    // adult pinky 65 mm on a 90 mm palm with 7 mm joints: minimum ≈ 71.4 mm
    const pinky = await reach(ADULT, 3);
    const min = Number((pinky.echo.match(/shortest possible: finger ([\d.]+)/) || [])[1]);
    assert.ok(min > 65 && Math.abs(pinky.mm - min) < 0.5, `pinky ${pinky.mm}, minimum ${min}`);
    // child (64 mm palm, 5 mm joints): 46 mm pinky is below the minimum, middle finger 60 mm is not
    const cmid = await reach(CHILD, 1);
    assert.ok(Math.abs(cmid.mm - 60) < 0.5, `child middle ${cmid.mm}`);
});
