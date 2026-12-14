'use strict';

// v18.1.0: changing a user's role emails the user (new role) and the admin who made it.
// Runs the real users router on a throwaway database with nodemailer stubbed, so no
// mail leaves the machine.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'handfab-role-'));
process.env.HANDFAB_DB_PATH = path.join(tmp, 'app.db');
process.env.JWT_SECRET = 'x'.repeat(64);
process.env.SMTP_HOST = 'smtp.invalid';
process.env.SMTP_PORT = '2525';
process.env.MAIL_FROM = 'handfab@example.invalid';
process.env.APP_BASE_URL = 'https://handfab.example.invalid';

const sent = [];
const nodemailer = require('nodemailer');
nodemailer.createTransport = () => ({ sendMail: async (m) => { sent.push(m); return {}; } });

const express = require('express');
const db = require('../server/db');
const { signAccessToken } = require('../server/services/authService');

const app = express();
app.use(express.json());
app.use('/api/users', require('../server/routes/userRoutes'));

function addUser(username, role) {
    const info = db.prepare(`INSERT INTO users (username, email, password_hash, role, email_verified) VALUES (?, ?, 'x', ?, 1)`)
        .run(username, `${username}@example.invalid`, role);
    return { id: Number(info.lastInsertRowid), username, role };
}

let server, base, admin, token;
test.before(async () => {
    admin = addUser('boss', 'admin');
    token = signAccessToken(admin);
    server = http.createServer(app);
    await new Promise(r => server.listen(0, r));
    base = `http://127.0.0.1:${server.address().port}`;
});
test.after(() => { server.close(); fs.rmSync(tmp, { recursive: true, force: true }); });

async function patch(id, body, tok = token) {
    const r = await fetch(`${base}/api/users/${id}`, {
        method: 'PATCH', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${tok}` },
        body: JSON.stringify(body),
    });
    await new Promise(r => setImmediate(r)); // let the fire-and-forget mails run
    return r;
}

test('role change emails the user (new role) and the acting admin', async () => {
    const u = addUser('ana', 'user');
    sent.length = 0;
    const r = await patch(u.id, { role: 'admin' });
    assert.equal(r.status, 200);
    assert.equal((await r.json()).role, 'admin');
    assert.equal(sent.length, 2);

    const toUser = sent.find(m => m.to === 'ana@example.invalid');
    assert.ok(toUser, 'user email');
    assert.match(toUser.subject, /role is now Admin/);
    assert.match(toUser.text, /from User to Admin/);
    assert.match(toUser.html, /<strong>Admin<\/strong>/);
    assert.match(toUser.text, /https:\/\/handfab\.example\.invalid\//);

    const toAdmin = sent.find(m => m.to === 'boss@example.invalid');
    assert.ok(toAdmin, 'admin email');
    assert.match(toAdmin.subject, /ana is now Admin/);
    assert.match(toAdmin.text, /changed by boss: User → Admin/);
    assert.match(toAdmin.text, /ana@example\.invalid/);
});

test('no email when the role does not change or only other fields change', async () => {
    const u = addUser('rui', 'tech');
    sent.length = 0;
    assert.equal((await patch(u.id, { role: 'tech' })).status, 200);
    assert.equal((await patch(u.id, { is_active: false })).status, 200);
    assert.equal(sent.length, 0);
});

test('an admin changing their own role gets one email, not two', async () => {
    const me = addUser('self', 'admin');
    sent.length = 0;
    assert.equal((await patch(me.id, { role: 'tech' }, signAccessToken(me))).status, 200);
    assert.equal(sent.length, 1);
    assert.equal(sent[0].to, 'self@example.invalid');
    assert.match(sent[0].subject, /role is now Tech/);
});

test('usernames are escaped in the HTML', async () => {
    db.prepare(`INSERT INTO users (username, email, password_hash, role) VALUES ('x<b>y', 'xy@example.invalid', 'x', 'user')`).run();
    const id = db.prepare(`SELECT id FROM users WHERE email = 'xy@example.invalid'`).get().id;
    sent.length = 0;
    await patch(id, { role: 'tech' });
    for (const m of sent) assert.doesNotMatch(m.html, /x<b>y/);
});

test('a non-admin cannot change roles (no email)', async () => {
    const u = addUser('eva', 'user');
    sent.length = 0;
    const r = await patch(u.id, { role: 'admin' }, signAccessToken(u));
    assert.equal(r.status, 403);
    assert.equal(sent.length, 0);
});
