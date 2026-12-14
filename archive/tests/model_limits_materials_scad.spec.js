// @ts-check
// End-to-end checks for v17.15.0–v17.18.0:
//   v17.15.0  per-model "limits" notes (model info) + palm-range chip on the model cards
//   v17.16.0  "Download OpenSCAD (.zip)" in the export dialog
//   v17.17.0  recommended materials per part (Colours & materials tab, export dialog)
//   v17.18.0  Paraglider Hand: base-phalanx tab fits the palm slot at any finger length
// One login for the whole file (login is rate limited to 5 / 15 min per IP).
// The OpenSCAD CLI checks (render of the downloaded ZIP, tab measurement) are skipped
// when `openscad` is not on the PATH.
const { test, expect } = require('@playwright/test');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

const ADMIN = {
    username: process.env.TEST_ADMIN_USER || 'handadmin',
    password: process.env.TEST_ADMIN_PASSWORD || 'handfabin',
};
const MODELS = ['pec_hand', 'flexy_beast', 'unlimbed_phoenix_hand', 'paraglider_hand', 'cyborg_beast', 'pec_hand_v2'];

function hasOpenscad() {
    try { execFileSync('openscad', ['--version'], { stdio: 'ignore' }); return true; } catch { return false; }
}

test.describe.serial('limits, materials, OpenSCAD export, Paraglider tab fit', () => {
    /** @type {import('@playwright/test').Page} */
    let page;
    let models;          // /api/models as the app sees it
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'handfab-e2e-'));

    test.beforeAll(async ({ browser }) => {
        const ctx = await browser.newContext({ acceptDownloads: true });
        page = await ctx.newPage();
        await page.goto('/');
        await page.waitForSelector('#login-form', { timeout: 15000 });
        await page.fill('#login-username', ADMIN.username);
        await page.fill('#login-password', ADMIN.password);
        await page.click('#login-form button[type="submit"]');
        await page.waitForSelector('#selection-models-grid [data-model-id]', { timeout: 20000 });
        await page.evaluate(() => I18n.setLang('en'));
        models = await page.evaluate(async () => {
            const r = await Auth.fetchWithAuth('/api/models');
            const d = await r.json();
            return Array.isArray(d) ? d : d.models;
        });
    });

    test.afterAll(async () => {
        await page.context().close();
        fs.rmSync(tmp, { recursive: true, force: true });
    });

    const byId = id => models.find(m => m.id === id);

    // The first model is opened from its card (that also shows the customisation
    // screen); later ones are switched in place.
    async function openModel(id) {
        if (await page.locator('#screen-customization.active').count() === 0) {
            await page.click(`#selection-models-grid [data-model-id="${id}"]`);
            await page.waitForSelector('#screen-customization.active', { timeout: 15000 });
        } else {
            await page.evaluate(i => window.parameterEditor.loadModel(i), id);
        }
        await page.waitForFunction(i => window.parameterEditor?.currentModel?.id === i
            && document.getElementById('editor').value.length > 100, id, { timeout: 30000 });
    }

    // ── API ─────────────────────────────────────────────────────────────────
    test('API serves limits and materials for every repository model', async () => {
        for (const id of MODELS) {
            const m = byId(id);
            expect(m, id).toBeTruthy();
            expect(m.limits?.length, `${id} limits`).toBeGreaterThan(2);
            expect(m.limits_pt?.length, `${id} limits_pt`).toBe(m.limits.length);
            expect(m.materialsNote, `${id} materialsNote`).toBeTruthy();
            expect(m.materialsNote_pt, `${id} materialsNote_pt`).toBeTruthy();
            expect(m.materialsSources?.[0]?.url, `${id} source`).toMatch(/^https:\/\//);
            for (const p of m.parts.filter(p => p.material)) {
                expect(p.material_pt, `${id}/${p.id} material_pt`).toBeTruthy();
            }
            expect((m.hardware || []).length, `${id} hardware_pt`).toBe((m.hardware_pt || []).length);
        }
        // Only what the sources state: every PEC HAND part, two Flexy Beast parts.
        expect(byId('pec_hand').parts.every(p => p.material)).toBe(true);
        expect(byId('flexy_beast').parts.filter(p => p.material).map(p => p.id).sort())
            .toEqual(['grip_pads', 'hinges']);
    });

    // ── v17.15.0: cards + limits ───────────────────────────────────────────
    test('model cards show the palm range from each model\'s own bounds (EN and PT)', async () => {
        for (const lang of ['en', 'pt']) {
            await page.evaluate(l => I18n.setLang(l), lang);
            await page.waitForTimeout(300);
            for (const id of MODELS) {
                const p = byId(id).parameters.find(x => x.name === 'palm_breadth_mm');
                const chip = page.locator(`#selection-models-grid [data-model-id="${id}"] .sel-model-range`);
                const word = lang === 'pt' ? 'Palma' : 'Palm';
                await expect(chip, `${id} ${lang}`).toHaveText(`${word} ${p.min}–${p.max} mm`);
                const tip = await chip.getAttribute('title');
                const first = lang === 'pt' ? byId(id).limits_pt[0] : byId(id).limits[0];
                expect(tip, `${id} tooltip`).toContain(first);
            }
        }
        // Card description follows the UI language (was always English).
        const desc = await page.textContent('#selection-models-grid [data-model-id="flexy_beast"] .sel-model-body p');
        expect(desc).toContain(byId('flexy_beast').description_pt.slice(0, 40));
        await page.evaluate(() => I18n.setLang('en'));
    });

    test('model order (Flexy Beast fifth, PEC HAND 2.0 last) and the experimental badge (card and model name)', async () => {
        const ids = await page.$$eval('#selection-models-grid [data-model-id]', els => els.map(e => e.dataset.modelId));
        // v18.2.0: Flexy Beast moved to fifth place, between the Cyborg Beast and PEC HAND 2.0.
        expect(ids.slice(0, 6)).toEqual(['pec_hand', 'unlimbed_phoenix_hand', 'paraglider_hand', 'cyborg_beast', 'flexy_beast', 'pec_hand_v2']);
        await expect(page.locator('#selection-models-grid [data-model-id="pec_hand_v2"] .sel-exp-badge')).toHaveText('experimental');
        await expect(page.locator('#selection-models-grid .sel-exp-badge')).toHaveCount(1);
        await openModel('pec_hand_v2');
        await expect(page.locator('#model-experimental')).toBeVisible();
        await expect(page.locator('#model-limits-list li').first()).toContainText('Experimental');
        await openModel('pec_hand');
        await expect(page.locator('#model-experimental')).toBeHidden();
    });

    test('model info lists the limits, inside the section that starts closed', async () => {
        await openModel('unlimbed_phoenix_hand');
        await expect(page.locator('#model-info')).not.toHaveAttribute('open', '');
        const items = page.locator('#model-limits-list li');
        await expect(items).toHaveCount(byId('unlimbed_phoenix_hand').limits.length);
        await expect(items.first()).toContainText('82–131 mm');
        await page.evaluate(() => I18n.setLang('pt'));
        await expect(page.locator('#model-limits h4')).toHaveText('Limites e quando escolher este modelo');
        await expect(items.first()).toContainText('Largura da palma 82–131 mm');
        await page.evaluate(() => I18n.setLang('en'));
    });

    // ── v17.17.0: materials ────────────────────────────────────────────────
    test('Colours & materials tab lists stated materials, hardware and source', async () => {
        await openModel('flexy_beast');
        await page.click('.hf-tab-btn[data-tab="colors"]');
        await expect(page.locator('.hf-tab-btn[data-tab="colors"]')).toHaveText('Colours & materials');
        const panel = page.locator('#materials-panel');
        await expect(panel).toBeVisible();
        await expect(panel.locator('.materials-list li')).toHaveCount(2);
        await expect(panel).toContainText('Filaflex');
        await expect(panel).toContainText('Other parts: material not stated by the original source.');
        await expect(panel.locator('.hardware-list li')).toHaveCount(byId('flexy_beast').hardware.length);
        await expect(panel.locator('.mat-src a')).toHaveAttribute('href', 'https://github.com/daprice/Flexy-Beast');

        await openModel('pec_hand');
        await expect(panel.locator('.materials-list li')).toHaveCount(byId('pec_hand').parts.length);
        await expect(panel).not.toContainText('not stated');

        await page.evaluate(() => I18n.setLang('pt'));
        await expect(panel.locator('h4')).toHaveText('Materiais recomendados');
        await expect(panel.locator('.materials-list li').first()).toContainText('PETG');
        await page.evaluate(() => I18n.setLang('en'));
    });

    test('export dialog shows each part\'s material under it', async () => {
        await openModel('flexy_beast');
        await page.evaluate(() => window.parameterEditor.openExportModal());
        const mats = page.locator('#export-items .export-mat');
        await expect(mats).toHaveCount(2);
        await expect(mats.first()).toHaveText(/^Material: Flexible filament \(Filaflex\)/);
        await page.evaluate(() => window.parameterEditor.closeExportModal());
    });

    // ── v17.16.0 + v17.18.0: OpenSCAD ZIP of a Paraglider with a long index on a small palm
    test('OpenSCAD ZIP: Paraglider with 70 mm palm and 85 mm index downloads, renders, and the tab fits', async () => {
        await openModel('paraglider_hand');
        await page.evaluate(() => {
            const pe = window.parameterEditor;
            pe.setParameterValue('palm_breadth_mm', 70);
            pe.setParameterValue('index_finger_length_mm', 85);
            pe.updateEditor();
        });
        await page.evaluate(() => window.parameterEditor.openExportModal());
        const [dl] = await Promise.all([page.waitForEvent('download'), page.click('#export-scad-btn')]);
        expect(dl.suggestedFilename()).toBe('paraglider_hand_openscad.zip');
        const zip = path.join(tmp, dl.suggestedFilename());
        await dl.saveAs(zip);
        await page.evaluate(() => window.parameterEditor.closeExportModal());

        const dir = path.join(tmp, 'pg');
        execFileSync('unzip', ['-oq', zip, '-d', dir]);
        const files = fs.readdirSync(dir);
        for (const f of ['paraglider_hand.scad', 'fingerator.scad', 'palm_left_v2_nobox.stl', 'README.txt']) {
            expect(files, f).toContain(f);
        }
        const main = fs.readFileSync(path.join(dir, 'paraglider_hand.scad'), 'utf8');
        expect(main).toMatch(/^palm_breadth_mm = 70;/m);
        expect(main).toMatch(/^index_finger_length_mm = 85;/m);
        expect(main).toContain('prox_tab_thickness=prox_tab_local(fscale)');   // v17.18.0 shipped
        expect(fs.readFileSync(path.join(dir, 'fingerator.scad'), 'utf8')).toContain('module phalanx_tab(');
        expect(fs.readFileSync(path.join(dir, 'README.txt'), 'utf8')).toContain('index_finger_length_mm = 85');

        test.skip(!hasOpenscad(), 'openscad CLI not available');
        // The downloaded project renders on its own in OpenSCAD.
        const out = execFileSync('openscad', ['--backend', 'manifold', '-o', path.join(tmp, 'pg.stl'), 'paraglider_hand.scad'],
            { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 600000 }).toString();
        expect(fs.statSync(path.join(tmp, 'pg.stl')).size).toBeGreaterThan(10000);
        void out;

        // Measure the index base-phalanx tab at its palm pivot and at its fingertip pivot.
        const measure = (which) => {
            const harness = path.join(dir, `tab_${which}.scad`);
            fs.writeFileSync(harness, [
                'include <paraglider_hand.scad>',
                'show_palm=false; show_index=false; show_middle=false; show_ring=false; show_pinky=false; show_thumb=false; show_pins=false;',
                `Y = ${which === 'prox' ? -11.8 : 12.3} * index_scale;`,
                'intersection() { _finger_phalanx(index_scale); translate([-50, Y-0.25, -50]) cube([100, 0.5, 100]); }',
                'echo(SLOT = nominal_slotwidth * overall_scale, FORK = nominal_slotwidth * index_scale, CLR = nominal_clearance);',
            ].join('\n'));
            const stl = path.join(tmp, `tab_${which}.stl`);
            const log = execFileSync('openscad', ['--backend', 'manifold', '-o', stl, harness],
                { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 300000 });
            void log;
            const text = fs.readFileSync(stl, 'utf8');
            const xs = [...text.matchAll(/vertex\s+(\S+)\s+\S+\s+\S+/g)].map(m => parseFloat(m[1]));
            return Math.max(...xs) - Math.min(...xs);
        };
        const slot = 6 * 70 / 66.4;            // palm knuckle slot, mm
        const fork = 6 * 85 / 57.6;            // fingertip fork, mm
        const prox = measure('prox');
        const dist = measure('dist');
        console.log(`index 85 mm on a 70 mm palm: palm slot ${slot.toFixed(2)} / tab ${prox.toFixed(2)}; fork ${fork.toFixed(2)} / tab ${dist.toFixed(2)}`);
        expect(prox).toBeCloseTo(slot - 0.5, 1);   // was 8.26 mm before v17.18.0 (did not fit 6.33)
        expect(dist).toBeCloseTo(fork - 0.5, 1);
    });

    // ── v17.18.0 in the app: the real WASM render with the same measurements ────
    test('in-browser render of the Paraglider with 70 mm palm and 85 mm index succeeds', async () => {
        // Still the Paraglider with palm 70 / index 85 from the previous test.
        expect(await page.evaluate(() => window.parameterEditor.parameters.index_finger_length_mm)).toBe(85);
        // The status line clears 3 s after a success, so read it when it appears.
        const result = await page.evaluate(() => window.parameterEditor.renderPreview().then(() => ({
            status: document.getElementById('status').textContent,
            error: window.parameterEditor.lastRenderError,
            src: document.getElementById('viewer').src,
        })));
        console.log('in-browser render:', result.status);
        expect(result.error).toBe('');
        expect(result.status).toMatch(/Rendered in \d+ ms/);
        expect(result.src).toMatch(/^blob:/);
    });

    // ── v18.0.0: PEC HAND 0.66 and PEC HAND 2.0 render in the browser at their defaults;
    //    v18.2.0: Flexy Beast with the calibrated finger lengths ──
    for (const id of ['pec_hand', 'pec_hand_v2', 'flexy_beast']) {
        test(`in-browser render of ${id} at its defaults succeeds`, async () => {
            await openModel(id);
            const result = await page.evaluate(() => window.parameterEditor.renderPreview().then(() => ({
                status: document.getElementById('status').textContent,
                error: window.parameterEditor.lastRenderError,
            })));
            console.log(`${id}:`, result.status);
            expect(result.error).toBe('');
            expect(result.status).toMatch(/Rendered in \d+ ms/);
        });
    }
});
