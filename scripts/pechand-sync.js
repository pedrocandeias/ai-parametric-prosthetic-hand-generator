#!/usr/bin/env node
'use strict';

/**
 * pechand-sync — keep models/active/pec_hand/pechand.scad in step with PEC HAND upstream.
 *
 *   node scripts/pechand-sync.js check            is there a newer pechand.scad upstream?
 *   node scripts/pechand-sync.js update           copy it in, then verify the wrapper
 *   node scripts/pechand-sync.js verify           verify the copy that is already here
 *
 *   node scripts/pechand-sync.js update --dry-run verify the upstream file, change nothing
 *
 * Model (default: pec_hand):
 *   --model pec_hand_v2   PEC HAND 2.0 (experimental): models/active/pec_hand_v2/pechandv2.scad
 *                         from upstream openscad/pechandv2.scad, wrapper pec_hand_v2.scad
 *
 * Source (default: GitHub main, i.e. what is published):
 *   --local [dir]    use a local clone instead (default ../pechand, or $PECHAND_DIR)
 *
 * `check` exits 0 when the platform copy is the upstream file, 1 when upstream differs.
 * `update` leaves the old file in place if the new one fails verification (use --force to
 * keep the new file anyway, e.g. to adapt the wrapper to it).
 *
 * Verification needs the OpenSCAD CLI (`openscad` on PATH, or $OPENSCAD) and checks that
 *   1. the wrapper at its defaults renders exactly what upstream renders at its defaults, in
 *      each arm variant and with the servo pod (catches changed upstream defaults or
 *      reference dimensions),
 *   2. every numeric parameter of the platform model builds at its minimum and maximum in
 *      all four arm variants (catches new or tightened upstream assert()s); a case stopped
 *      by one of the wrapper's own stated limits ("PEC HAND (platform): …") is listed, not
 *      counted as a problem,
 *   1a. the wrapper's print layout (all export groups on) places exactly the parts upstream's
 *      print_layout() places, in each variant (same volume, area, centre of mass, bounds),
 *   3. the upstream modules the wrapper replaces or relies on are unchanged
 *      (print_layout, part_print) — if they changed, the wrapper's layout needs a look.
 *
 * The state of the copy is recorded in models/active/pec_hand/upstream.json.
 */

const fs = require('fs');
const os = require('os');
const path = require('path');
const crypto = require('crypto');
const { execFileSync, spawnSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
// The platform models built on a PEC HAND upstream file: each one an unmodified copy of that
// file next to its own wrapper.
const TARGETS = {
    pec_hand: { copy: 'pechand.scad', wrapper: 'pec_hand.scad', upstream: 'openscad/pechand.scad' },
    pec_hand_v2: { copy: 'pechandv2.scad', wrapper: 'pec_hand_v2.scad', upstream: 'openscad/pechandv2.scad' },
};
const mi = process.argv.indexOf('--model');
const MODEL_ID = mi >= 0 ? process.argv[mi + 1] : 'pec_hand';
if (!TARGETS[MODEL_ID]) {
    console.error(`Unknown --model ${MODEL_ID} (known: ${Object.keys(TARGETS).join(', ')})`);
    process.exit(2);
}
const T = TARGETS[MODEL_ID];
// Measurement combinations the model's "limits" notes and aiGuidance state as inconsistent
// (both models): upstream refuses them with its own message, which is expected.
const STATED = [{
    rule: 'wrist variant: wrist circumference at least 150 mm and about 1.9 × the palm width',
    when: (v) => v.arm_style === 'wrist' && v.wrist_circumference_mm < Math.max(150, 1.9 * v.palm_breadth_mm),
    error: /wrist travel .* is below the required tendon travel/,
}];
const MODEL_DIR = path.join(ROOT, 'models/active', MODEL_ID);
const COPY_NAME = T.copy;
const WRAPPER_NAME = T.wrapper;
const COPY = path.join(MODEL_DIR, COPY_NAME);
const WRAPPER = path.join(MODEL_DIR, WRAPPER_NAME);
const STATE = path.join(MODEL_DIR, 'upstream.json');
const CONFIG = path.join(ROOT, 'models/models-config.json');
const REPO = 'pedrocandeias/pechand';
const UPSTREAM_PATH = T.upstream;
const WATCHED_MODULES = ['print_layout', 'part_print'];
const ARM_STYLES = ['wrist', 'elbow', 'humeral', 'shoulder'];
// [label, wrapper -D, upstream -D]: defaults compared in each variant and with the servo pod
const IDENTITY_CASES = [
    ...ARM_STYLES.map(s => [s, [`arm_style="${s}"`], [`arm_style="${s}"`]]),
    ['wrist + servo', ['servo_drive=true'], ['drive="servo"']],
];
// Assertion messages the wrapper itself raises for a known, explained limit.
const PLATFORM_LIMIT = 'PEC HAND (platform):';

const sha256 = (buf) => crypto.createHash('sha256').update(buf).digest('hex');
const readState = () => (fs.existsSync(STATE) ? JSON.parse(fs.readFileSync(STATE, 'utf8')) : {});

// Text of `module name(...) { ... }`, by brace matching from its header.
function moduleSource(scad, name) {
    const m = new RegExp(`^module ${name}\\s*\\(`, 'm').exec(scad);
    if (!m) return null;
    const open = scad.indexOf('{', m.index);
    let depth = 0;
    for (let i = open; i < scad.length; i++) {
        if (scad[i] === '{') depth++;
        else if (scad[i] === '}' && --depth === 0) return scad.slice(m.index, i + 1);
    }
    return null;
}
const moduleHashes = (scad) => Object.fromEntries(
    WATCHED_MODULES.map(n => [n, (s => (s ? sha256(s).slice(0, 16) : null))(moduleSource(scad, n))]));

// "## [0.41.0] - 2026-11-29" (upstream commit subjects and changelog headings)
const versionOf = (text) => (/\[(\d+\.\d+\.\d+)\]/.exec(text || '') || [])[1] || null;

async function fromGitHub() {
    const get = async (url, asJson) => {
        const r = await fetch(url, { headers: { 'User-Agent': 'pechand-sync', Accept: asJson ? 'application/vnd.github+json' : '*/*' } });
        if (!r.ok) throw new Error(`${url} → HTTP ${r.status}`);
        return asJson ? r.json() : Buffer.from(await r.arrayBuffer());
    };
    const commits = await get(`https://api.github.com/repos/${REPO}/commits?path=${UPSTREAM_PATH}&per_page=1`, true);
    const c = commits[0];
    // fetch the file at that exact commit, so content and commit always agree
    const content = await get(`https://raw.githubusercontent.com/${REPO}/${c.sha}/${UPSTREAM_PATH}`, false);
    return {
        content, source: `github:${REPO}@main`, commit: c.sha.slice(0, 7),
        version: versionOf(c.commit.message), date: c.commit.committer.date.slice(0, 10), dirty: false,
    };
}

function fromLocal(dir) {
    const file = path.join(dir, UPSTREAM_PATH);
    if (!fs.existsSync(file)) throw new Error(`No ${UPSTREAM_PATH} in ${dir}`);
    const git = (...a) => execFileSync('git', ['-C', dir, ...a], { encoding: 'utf8' }).trim();
    const [sha, subject, date] = git('log', '-1', '--format=%h%x00%s%x00%cs', '--', UPSTREAM_PATH).split('\0');
    const dirty = git('status', '--porcelain', '--', UPSTREAM_PATH) !== '';
    return { content: fs.readFileSync(file), source: `local:${dir}`, commit: sha, version: versionOf(subject), date, dirty };
}

function openscadBin() {
    const bin = process.env.OPENSCAD || 'openscad';
    const r = spawnSync(bin, ['--version'], { encoding: 'utf8' });
    return r.error ? null : bin;
}

function render(bin, file, out, defines = [], format) {
    const args = ['--backend', 'Manifold', '-o', out, ...(format ? ['--export-format', format] : []), file];
    for (const d of defines) args.push('-D', d);
    const r = spawnSync(bin, args, { encoding: 'utf8' });
    const errors = (r.stderr || '').split('\n').filter(l => l.startsWith('ERROR'));
    return { ok: r.status === 0 && !errors.length, error: errors[0] || (r.status ? `exit ${r.status}` : '') };
}

// Shape summary of a binary STL that does not depend on how the mesh is triangulated (the
// same parts merged in another order can triangulate slightly differently): volume, area,
// centre of mass and bounding box. A part added, removed or moved changes them.
function stlShape(file) {
    const buf = fs.readFileSync(file);
    const n = buf.readUInt32LE(80);
    let vol = 0, area = 0; const c = [0, 0, 0]; const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
    for (let i = 0; i < n; i++) {
        const o = 84 + i * 50 + 12;
        const p = [0, 1, 2].map(k => [0, 1, 2].map(j => buf.readFloatLE(o + k * 12 + j * 4)));
        for (const q of p) for (let j = 0; j < 3; j++) { lo[j] = Math.min(lo[j], q[j]); hi[j] = Math.max(hi[j], q[j]); }
        const [a, b, d] = p;
        const v = (a[0] * (b[1] * d[2] - b[2] * d[1]) - a[1] * (b[0] * d[2] - b[2] * d[0]) + a[2] * (b[0] * d[1] - b[1] * d[0])) / 6;
        vol += v;
        for (let j = 0; j < 3; j++) c[j] += v * (a[j] + b[j] + d[j]) / 4;
        const u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], w = [d[0] - a[0], d[1] - a[1], d[2] - a[2]];
        area += Math.hypot(u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]) / 2;
    }
    return { vol, area, com: c.map(x => x / vol), lo, hi };
}
function sameShape(x, y) {
    const rel = (a, b) => Math.abs(a - b) <= 1e-3 * Math.max(Math.abs(a), Math.abs(b), 1);
    const abs = (a, b) => Math.abs(a - b) <= 0.05;   // mm
    return rel(x.vol, y.vol) && rel(x.area, y.area)
        && [0, 1, 2].every(j => abs(x.com[j], y.com[j]) && abs(x.lo[j], y.lo[j]) && abs(x.hi[j], y.hi[j]));
}

// Verify a candidate upstream file (Buffer) against the wrapper, in a temporary copy of the
// model folder so nothing in the tree changes.
function verify(candidate, bin) {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'pechand-sync-'));
    const problems = [];
    try {
        fs.writeFileSync(path.join(tmp, COPY_NAME), candidate);
        for (const f of fs.readdirSync(MODEL_DIR)) {
            if (f.endsWith('.scad') && f !== COPY_NAME) fs.copyFileSync(path.join(MODEL_DIR, f), path.join(tmp, f));
        }
        const wrapper = path.join(tmp, WRAPPER_NAME);
        const upstream = path.join(tmp, COPY_NAME);

        // 1. identity at the defaults, in every variant (and with the servo pod): the wrapper's
        //    reference values and overrides must reproduce upstream exactly
        const same = [];
        for (const [label, wDefs, uDefs] of IDENTITY_CASES) {
            const a = path.join(tmp, 'wrapper.off'), b = path.join(tmp, 'upstream.off');
            const ra = render(bin, wrapper, a, wDefs), rb = render(bin, upstream, b, uDefs);
            if (!ra.ok || !rb.ok) problems.push(`default render failed (${label}): ${ra.error || rb.error}`);
            else if (!fs.readFileSync(a).equals(fs.readFileSync(b))) {
                problems.push(`wrapper defaults no longer reproduce upstream defaults (${label}) — an upstream default or reference dimension changed (compare the Customizer block with PW_REF_* and the overrides in ${WRAPPER_NAME})`);
            } else same.push(label);
        }
        console.log(`  defaults identical to upstream: ${same.length}/${IDENTITY_CASES.length} (${same.join(', ') || 'none'})`);

        // 1a. print layout: the wrapper's own print_layout() (all groups on) must place the same
        //     parts as upstream's, in every variant — the per-group export depends on it
        const sameLayout = [];
        for (const [label, wDefs, uDefs] of IDENTITY_CASES) {
            const a = path.join(tmp, 'wl.stl'), b = path.join(tmp, 'ul.stl');
            const ra = render(bin, wrapper, a, [...wDefs, 'print_layout=true'], 'binstl');
            const rb = render(bin, upstream, b, [...uDefs, 'view="print_layout"'], 'binstl');
            if (!ra.ok || !rb.ok) problems.push(`print layout render failed (${label}): ${ra.error || rb.error}`);
            else if (!sameShape(stlShape(a), stlShape(b))) {
                problems.push(`the wrapper's print_layout() no longer matches upstream's (${label}) — a part was added, removed or moved upstream; update print_layout() in ${WRAPPER_NAME} (and its export groups)`);
            } else sameLayout.push(label);
        }
        console.log(`  print layout identical to upstream: ${sameLayout.length}/${IDENTITY_CASES.length}`);

        // 1b. the colour names the wrapper remaps must still be the ones upstream paints with
        const mapped = [...fs.readFileSync(WRAPPER, 'utf8').matchAll(/c == "(\w+)" \? color_/g)].map(m => m[1]);
        const gone = mapped.filter(n => !candidate.toString('utf8').includes(`"${n}"`));
        if (gone.length) problems.push(`upstream no longer uses the colour(s) ${gone.join(', ')} — update pw_col() in ${WRAPPER_NAME} or the colour parameters stop working`);
        console.log(`  colour names still used upstream: ${mapped.length - gone.length}/${mapped.length}`);

        // 2. parameter ranges: only the pins are built, the assert()s run on everything
        const model = JSON.parse(fs.readFileSync(CONFIG, 'utf8')).models.find(m => m.id === MODEL_ID);
        const quick = ['print_layout=true', ...model.parts.filter(p => p.id !== 'pins').map(p => `${p.toggles[0]}=false`)];
        const numeric = model.parameters.filter(p => p.type === 'number' && p.name !== 'pose');
        let runs = 0; const failed = []; const limits = [];
        for (const style of ARM_STYLES) {
            const cases = [[]];
            for (const p of numeric) for (const v of [p.min, p.max]) cases.push([`${p.name}=${v}`]);
            for (const c of cases) {
                runs++;
                const r = render(bin, wrapper, path.join(tmp, 'q.stl'), [...quick, `arm_style="${style}"`, ...c], 'binstl');
                if (r.ok) continue;
                // the wrapper's own, stated limits ("PEC HAND (platform): …") are expected, and so
                // are measurement combinations the model's notes state as inconsistent
                const vals = Object.fromEntries(numeric.map(p => [p.name, p.initial]));
                vals.arm_style = style;
                for (const d of c) { const [k, v] = d.split('='); vals[k] = Number(v); }
                const rule = STATED.find(x => x.when(vals) && x.error.test(r.error));
                const msg = `${style} ${c[0] || '(defaults)'}: ${r.error.replace(/ in file.*/, '').slice(0, 200)}`;
                if (r.error.includes(PLATFORM_LIMIT)) limits.push(msg);
                else if (rule) limits.push(`${style} ${c[0]}: stated rule — ${rule.rule}`);
                else failed.push(msg);
            }
        }
        console.log(`  parameter limits: ${runs - failed.length - limits.length}/${runs} build, ${limits.length} stopped by a stated limit`);
        for (const l of limits) console.log(`    · ${l.replace(/ERROR: Assertion '.*?' failed: /, '')}`);
        for (const f of failed) problems.push(`range check — ${f}`);
    } finally {
        fs.rmSync(tmp, { recursive: true, force: true });
    }
    return problems;
}

async function main() {
    const argv = process.argv.slice(2);
    const cmd = argv[0];
    if (!['check', 'update', 'verify'].includes(cmd)) {
        console.log('Usage: node scripts/pechand-sync.js check|update|verify [--model pec_hand|pec_hand_v2] [--local [dir]] [--dry-run] [--force]');
        process.exit(2);
    }
    const force = argv.includes('--force');
    const dryRun = argv.includes('--dry-run');
    const li = argv.indexOf('--local');
    const localDir = li >= 0
        ? path.resolve(argv[li + 1] && !argv[li + 1].startsWith('--') ? argv[li + 1] : (process.env.PECHAND_DIR || path.join(ROOT, '../pechand')))
        : null;

    const state = readState();
    const current = fs.readFileSync(COPY);
    const currentSha = sha256(current);
    console.log(`Platform copy: ${state.version ? 'v' + state.version : 'version not recorded'}${state.commit ? ' (' + state.commit + ')' : ''}  sha256 ${currentSha.slice(0, 12)}`);
    if (state.sha256 && state.sha256 !== currentSha) {
        console.log(`  WARNING: ${COPY_NAME} differs from the recorded upstream copy — it was edited here. It must stay an unmodified copy.`);
    }

    if (cmd === 'verify') {
        const bin = openscadBin();
        if (!bin) { console.error('OpenSCAD not found (set $OPENSCAD).'); process.exit(2); }
        const problems = verify(current, bin);
        for (const p of problems) console.log('  ✗ ' + p);
        console.log(problems.length ? `${problems.length} problem(s).` : 'Wrapper and copy agree.');
        process.exit(problems.length ? 1 : 0);
    }

    const up = localDir ? fromLocal(localDir) : await fromGitHub();
    const upSha = sha256(up.content);
    console.log(`Upstream     : ${up.version ? 'v' + up.version : 'version unknown'} (${up.commit}, ${up.date})  sha256 ${upSha.slice(0, 12)}  [${up.source}]`);
    if (up.dirty) console.log(`  NOTE: the local ${UPSTREAM_PATH} has uncommitted changes; the version and commit above describe the last commit, not this content.`);

    const same = upSha === currentSha;
    const hashes = moduleHashes(up.content.toString('utf8'));
    const record = () => fs.writeFileSync(STATE, JSON.stringify({
        repository: `https://github.com/${REPO}`, path: UPSTREAM_PATH,
        version: up.version, commit: up.dirty ? `${up.commit}+uncommitted` : up.commit, date: up.date,
        sha256: upSha, watched_modules: hashes, synced_at: new Date().toISOString().slice(0, 10),
    }, null, 2) + '\n');

    if (same) {
        console.log('Up to date: the platform copy is the upstream file.');
        if (cmd === 'update' && (!state.sha256 || state.commit !== up.commit)) { record(); console.log('Recorded in upstream.json.'); }
        return;
    }

    const lines = (b) => b.toString('utf8').split('\n').length;
    console.log(`NEW VERSION upstream: ${lines(current)} → ${lines(up.content)} lines.`);
    const changed = WATCHED_MODULES.filter(n => state.watched_modules && state.watched_modules[n] !== hashes[n]);
    for (const n of changed) console.log(`  NOTE: upstream module ${n}() changed — compare it with the wrapper's print_layout() in ${WRAPPER_NAME}.`);

    if (cmd === 'check') {
        console.log('Run `npm run pechand:update` to bring it in.');
        process.exit(1);
    }

    // update
    const bin = openscadBin();
    let problems = [];
    if (!bin) console.log('  WARNING: OpenSCAD not found (set $OPENSCAD) — copying WITHOUT verification.');
    else {
        console.log('Verifying the new file against the wrapper…');
        problems = verify(up.content, bin);
        for (const p of problems) console.log('  ✗ ' + p);
    }
    if (problems.length && !force && !dryRun) {
        console.log(`\nNOT updated: ${problems.length} problem(s). The wrapper (${WRAPPER_NAME}) or the ranges in models-config.json need adapting.\nRe-run with --force to copy the new file anyway and work on the wrapper.`);
        process.exit(1);
    }
    if (dryRun) {
        console.log(`\nDry run: nothing changed. ${problems.length ? problems.length + ' problem(s) to solve first.' : 'The new file passes; run without --dry-run to copy it.'}`);
        process.exit(problems.length ? 1 : 0);
    }
    fs.writeFileSync(COPY, up.content);
    record();
    console.log(`\nUpdated ${COPY_NAME} to ${up.version ? 'v' + up.version : up.commit}${problems.length ? ' (FORCED, with problems above)' : ''}.`);
    console.log('Next: add a CHANGELOG entry, bump package.json and the ?v= cache-busters, then commit and deploy (/cpd).');
    process.exit(problems.length ? 1 : 0);
}

main().catch(e => { console.error('pechand-sync failed:', e.message); process.exit(2); });
