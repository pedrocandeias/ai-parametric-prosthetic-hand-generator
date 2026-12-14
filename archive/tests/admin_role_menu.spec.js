// @ts-check
// v18.1.0: Admin › Users — "Role" opens a menu with the three roles; one choice sets it.
const { test, expect } = require('@playwright/test');

const ADMIN = {
    username: process.env.TEST_ADMIN_USER || 'handadmin',
    password: process.env.TEST_ADMIN_PASSWORD || 'handfabin',
};

test('role menu: User → Admin in one choice, current role marked, Escape closes', async ({ page }) => {
    await page.goto('/');
    await page.waitForSelector('#login-form', { timeout: 15000 });
    await page.fill('#login-username', ADMIN.username);
    await page.fill('#login-password', ADMIN.password);
    await page.click('#login-form button[type="submit"]');
    await page.waitForSelector('#selection-models-grid [data-model-id]', { timeout: 20000 });

    // A throwaway account to promote (soft-deleted at the end).
    const name = `rolemenu_${Date.now()}`;
    const created = await page.evaluate(async (n) => {
        const r = await Auth.fetchWithAuth('/api/users', { method: 'POST',
            body: JSON.stringify({ username: n, email: `${n}@example.invalid`, password: 'Rolemenu-test-123', role: 'user' }) });
        return { status: r.status, body: await r.json() };
    }, name);
    expect(created.status, JSON.stringify(created.body)).toBe(201);
    const id = created.body.id;

    try {
        await page.goto('/admin');
        await page.evaluate(() => I18n.setLang('en'));
        const btn = page.locator(`.btn-change-role[data-id="${id}"]`);
        await expect(btn).toBeVisible({ timeout: 20000 });

        // Opens with three roles, the current one (User) marked and disabled.
        await btn.click();
        const menu = page.locator('#role-menu');
        await expect(menu).toBeVisible();
        await expect(menu.locator('.role-menu-item')).toHaveCount(3);
        await expect(menu.locator('.role-menu-item[data-role="user"]')).toBeDisabled();
        await expect(btn).toHaveAttribute('aria-expanded', 'true');

        // Escape and outside click close it; clicking the button again toggles it.
        await page.keyboard.press('Escape');
        await expect(menu).toHaveCount(0);
        await btn.click();
        await page.mouse.click(5, 5);
        await expect(menu).toHaveCount(0);
        await btn.click();
        await btn.click();
        await expect(menu).toHaveCount(0);

        // One choice: User → Admin.
        let dialogMsg = '';
        page.once('dialog', d => { dialogMsg = d.message(); d.accept(); });
        await btn.click();
        await menu.locator('.role-menu-item[data-role="admin"]').click();
        await expect(page.locator(`.btn-change-role[data-id="${id}"]`)).toHaveAttribute('data-role', 'admin', { timeout: 10000 });
        expect(dialogMsg).toBe('Change role to "Admin"?');
        const role = await page.evaluate(async (i) => (await (await Auth.fetchWithAuth(`/api/users/${i}`)).json()).role, id);
        expect(role).toBe('admin');

        // Cancelling the confirmation changes nothing.
        page.once('dialog', d => d.dismiss());
        await page.locator(`.btn-change-role[data-id="${id}"]`).click();
        await page.locator('#role-menu .role-menu-item[data-role="tech"]').click();
        await page.waitForTimeout(500);
        const still = await page.evaluate(async (i) => (await (await Auth.fetchWithAuth(`/api/users/${i}`)).json()).role, id);
        expect(still).toBe('admin');
    } finally {
        await page.evaluate(async (i) => { await Auth.fetchWithAuth(`/api/users/${i}`, { method: 'DELETE' }); }, id);
    }
});
