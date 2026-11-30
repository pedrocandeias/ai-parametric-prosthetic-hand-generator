'use strict';

/**
 * "Chat with this model": the system prompt that grounds the AI in one model definition
 * (from modelRegistry, never from the client), and the server-side check of the parameter
 * changes the AI proposes. The client only sends the current values and the last render
 * error; everything the AI may change is decided here.
 */

// The user's own choices (side, device variant) — the AI explains, never changes them.
const FIXED_ROLES = new Set(['laterality', 'variant']);
// Text that ends up inside a quoted OpenSCAD string must not be able to break out of it.
const SAFE_STRING = /^[^"\\\n\r]{0,200}$/;
const HEX_COLOUR = /^#[0-9a-fA-F]{6}$/;

function describeParam(p, value) {
    const d = { name: p.name, type: p.type, current: value };
    if (p.label) d.label = p.label;
    if (p.caption) d.caption = p.caption;
    if (p.help) d.help = p.help;
    if (p.group) d.group = p.group;
    if (p.min !== undefined) d.min = p.min;
    if (p.max !== undefined) d.max = p.max;
    if (p.step !== undefined) d.step = p.step;
    if (Array.isArray(p.options)) d.options = p.options.map(o => ({ value: o.value, label: o.label }));
    if (p.dependsOn) d.dependsOn = p.dependsOn;
    if (FIXED_ROLES.has(p.role)) d.fixed_by_user = true;
    return d;
}

/**
 * @param {object} model        definition from modelRegistry
 * @param {object} values       current parameter values from the client (unknown names ignored)
 * @param {string} renderError  last render/assert message shown to the user, if any
 * @param {string} lang         UI language ('pt' | 'en')
 */
function buildSystemPrompt(model, values = {}, renderError = '', lang = 'en') {
    const params = (model.parameters || []).map(p =>
        describeParam(p, Object.prototype.hasOwnProperty.call(values, p.name) ? values[p.name] : p.initial));
    const fixed = params.filter(p => p.fixed_by_user).map(p => p.name);
    const language = lang === 'pt' ? 'European Portuguese (pt-PT)' : 'English';
    return [
        `You are the assistant inside HandFab, a platform for configuring 3D-printable parametric prosthetic devices.`,
        `The user has the model "${model.name}"${model.limb ? ` (${model.limb})` : ''} open and is talking to you about it.`,
        model.description ? `\nAbout the model:\n${model.description}` : '',
        model.aiGuidance ? `\nModel-specific guidance:\n${model.aiGuidance}` : '',
        `\nThe model's parameters, with their current values:\n${JSON.stringify(params, null, 1)}`,
        renderError ? `\nThe last render failed with: ${renderError}\nIf the user asks why, explain it in plain words and propose values that fix it.` : '',
        `\nWhat you do:`,
        `- Answer questions about this model, its parameters, sizing, printing and assembly, using the information above. Say so when something is not in it; do not invent specifications.`,
        `- When the user asks for a change, propose new values for the parameters by their exact name, within min/max and, for options, one of the listed values. Keep the hand anatomically consistent and change only what the request needs.`,
        fixed.length ? `- ${fixed.join(', ')} ${fixed.length > 1 ? 'are' : 'is'} chosen by the user in the "${lang === 'pt' ? 'Sobre a prótese' : 'About the prosthesis'}" block at the top of the AI tab (side / device variant). Never change ${fixed.length > 1 ? 'them' : 'it'}; if asked, tell the user to change it there.` : '',
        `- Call the person who will wear the device "the user" (in Portuguese "o utilizador"), never "patient"/"paciente".`,
        `- Reply in ${language}, briefly and plainly; plain text, no markdown headings or tables.`,
        `\nRespond with ONLY a JSON object, no prose around it and no code fences:`,
        `{"reply": "<your answer to the user>", "changes": {"<parameter name>": <new value>, ...}}`,
        `Use "changes": {} when nothing should change.`,
    ].filter(Boolean).join('\n');
}

/** Pull {reply, changes} out of the model output; tolerate code fences or stray prose. */
function parseReply(text) {
    const raw = String(text || '').trim();
    const candidates = [raw, (raw.match(/```(?:json)?\s*([\s\S]*?)```/) || [])[1], (raw.match(/\{[\s\S]*\}/) || [])[0]];
    for (const c of candidates) {
        if (!c) continue;
        try {
            const j = JSON.parse(c);
            if (j && typeof j === 'object' && typeof j.reply === 'string') {
                const changes = j.changes && typeof j.changes === 'object' && !Array.isArray(j.changes) ? j.changes : {};
                return { reply: j.reply, changes };
            }
        } catch { /* try the next candidate */ }
    }
    return { reply: raw, changes: {} };
}

/**
 * Check proposed changes against the model definition.
 * @returns {{ changes: object, rejected: Array<{name: string, reason: string}> }}
 *   changes holds only accepted values that differ from the current ones (numbers clamped).
 */
function validateChanges(model, proposed = {}, values = {}) {
    const defs = new Map((model.parameters || []).map(p => [p.name, p]));
    const changes = {};
    const rejected = [];
    for (const [name, v] of Object.entries(proposed || {})) {
        const p = defs.get(name);
        if (!p) { rejected.push({ name, reason: 'unknown parameter' }); continue; }
        if (FIXED_ROLES.has(p.role)) { rejected.push({ name, reason: 'chosen by the user' }); continue; }
        let value;
        if (p.type === 'number') {
            const n = typeof v === 'number' ? v : Number(v);
            if (!Number.isFinite(n)) { rejected.push({ name, reason: 'not a number' }); continue; }
            value = n;
            if (p.min !== undefined) value = Math.max(p.min, value);
            if (p.max !== undefined) value = Math.min(p.max, value);
            value = Math.round(value * 1000) / 1000;
        } else if (p.type === 'boolean') {
            if (v === true || v === 'true') value = true;
            else if (v === false || v === 'false') value = false;
            else { rejected.push({ name, reason: 'not true/false' }); continue; }
        } else if (p.type === 'enum') {
            const opt = (p.options || []).find(o => String(o.value) === String(v));
            if (!opt) { rejected.push({ name, reason: 'not one of the options' }); continue; }
            value = opt.value;
        } else if (p.type === 'color') {
            if (typeof v !== 'string' || !HEX_COLOUR.test(v)) { rejected.push({ name, reason: 'not a #rrggbb colour' }); continue; }
            value = v.toLowerCase();
        } else {
            if (typeof v !== 'string' || !SAFE_STRING.test(v)) { rejected.push({ name, reason: 'invalid text' }); continue; }
            value = v;
        }
        const current = Object.prototype.hasOwnProperty.call(values, name) ? values[name] : p.initial;
        if (String(current).toLowerCase() === String(value).toLowerCase()) continue;
        changes[name] = value;
    }
    return { changes, rejected };
}

module.exports = { buildSystemPrompt, parseReply, validateChanges, FIXED_ROLES };
