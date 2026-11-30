'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { buildSystemPrompt, parseReply, validateChanges } = require('../server/services/modelChat');

const model = {
    name: 'Test Hand',
    limb: 'hand',
    description: 'A test model.',
    aiGuidance: 'Keep the middle finger longest.',
    parameters: [
        { name: 'palm_breadth_mm', type: 'number', initial: 72, min: 60, max: 100, caption: 'Palm width' },
        { name: 'side', type: 'enum', role: 'laterality', initial: 'right', options: [{ value: 'right', label: 'Right' }, { value: 'left', label: 'Left' }] },
        { name: 'arm_style', type: 'enum', role: 'variant', initial: 'wrist', options: [{ value: 'wrist', label: 'Wrist' }, { value: 'elbow', label: 'Elbow' }] },
        { name: 'pin_style', type: 'enum', initial: 'snap', options: [{ value: 'snap', label: 'Snap' }, { value: 'rod', label: 'Rod' }] },
        { name: 'servo_drive', type: 'boolean', initial: false },
        { name: 'color_palm', type: 'color', initial: '#DEB887' },
        { name: 'label_text', type: 'string', initial: 'A' },
    ],
};

test('system prompt grounds the AI in the model and its current values', () => {
    const s = buildSystemPrompt(model, { palm_breadth_mm: 80 }, 'wrist travel too short', 'pt');
    assert.match(s, /Test Hand/);
    assert.match(s, /Keep the middle finger longest/);
    assert.match(s, /"current": 80/);
    assert.match(s, /wrist travel too short/);
    assert.match(s, /side, arm_style are chosen by the user/);
    assert.match(s, /European Portuguese/);
});

test('parseReply accepts plain JSON, fenced JSON and JSON inside prose', () => {
    assert.deepEqual(parseReply('{"reply":"ok","changes":{"a":1}}'), { reply: 'ok', changes: { a: 1 } });
    assert.deepEqual(parseReply('```json\n{"reply":"ok","changes":{}}\n```'), { reply: 'ok', changes: {} });
    assert.deepEqual(parseReply('Sure: {"reply":"ok","changes":{"b":2}} done'), { reply: 'ok', changes: { b: 2 } });
    assert.deepEqual(parseReply('just text'), { reply: 'just text', changes: {} });
});

test('validateChanges clamps numbers, checks types and never touches fixed choices', () => {
    const { changes, rejected } = validateChanges(model, {
        palm_breadth_mm: 140,          // clamped to max
        side: 'left',                  // user's choice
        arm_style: 'elbow',            // user's choice
        pin_style: 'rod',
        servo_drive: 'true',
        color_palm: '#FF0000',
        label_text: 'x"); evil(); ("',  // would break out of the SCAD string
        no_such_param: 3,
    }, { palm_breadth_mm: 72 });
    assert.deepEqual(changes, { palm_breadth_mm: 100, pin_style: 'rod', servo_drive: true, color_palm: '#ff0000' });
    assert.deepEqual(rejected.map(r => r.name).sort(), ['arm_style', 'label_text', 'no_such_param', 'side']);
});

test('validateChanges drops values equal to the current ones and bad enum values', () => {
    const { changes, rejected } = validateChanges(model, { palm_breadth_mm: 72, pin_style: 'glue' }, { palm_breadth_mm: 72 });
    assert.deepEqual(changes, {});
    assert.deepEqual(rejected, [{ name: 'pin_style', reason: 'not one of the options' }]);
});
