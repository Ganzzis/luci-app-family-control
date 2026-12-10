'use strict';

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { mkdirSync } = require('node:fs');
const { join } = require('node:path');
const { chromium, webkit } = require('playwright');

const container = process.env.FC_UI_CONTAINER || 'family-control-v02-ui';
const url = process.env.FC_UI_URL || 'http://127.0.0.1:18080/cgi-bin/luci/admin/services/family-control';
const output = process.env.FC_SCREENSHOTS;
const fixture = (...args) => execFileSync('docker', [ 'exec', container, ...args ], { stdio: 'pipe' });

async function login(page) {
	await page.goto(url);
	await page.locator('#luci_password').fill(process.env.FC_TEST_PASSWORD || 'family-control-test-only');
	await page.locator('form').evaluate(form => form.requestSubmit());
	await page.getByRole('heading', { name: 'Family Control', exact: true }).waitFor();
}

async function matrix(page, engine) {
	fixture('uci', 'set', 'luci.main.lang=ru');
	fixture('uci', 'commit', 'luci');
	await page.goto(url);
	await page.getByRole('heading', { name: 'Устройства под контролем' }).waitFor();
	await page.locator('.fc-dashboard').getByRole('heading', { name: 'Family Control', exact: true }).waitFor({ timeout: 5000 });
	for (const width of [ 360, 390, 768, 1440 ]) {
		for (const theme of [ 'light', 'dark' ]) {
			await page.setViewportSize({ width, height: 900 });
			await page.emulateMedia({ colorScheme: theme });
			await page.waitForFunction(
				dark => document.documentElement.dataset.darkmode === dark, String(theme === 'dark')
			);
			const expectedSurface = theme === 'dark' ? 'rgb(29, 39, 55)' : 'rgb(255, 255, 255)';
			await page.waitForFunction(color => getComputedStyle(document.querySelector('.fc-card')).backgroundColor === color, expectedSurface);
			assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true, `${engine} ${width} ${theme} viewport overflows`);
			const panel = page.locator('.fc-dashboard');
			const stats = await panel.locator('.fc-stat strong').allTextContents();
			assert.deepEqual(stats, [ '6', '4', '2' ]);
			assert.equal(await panel.locator('.fc-state-on').count(), 2);
			assert.equal(await panel.locator('.fc-state-off').count(), 2);
			assert.equal(await panel.locator('.fc-details[open], .fc-other[open]').count(), 0);
			assert.doesNotMatch(await panel.innerText(), /\b(?:null|undefined)\b/);
			const button = panel.getByRole('button', { name: 'Отключить интернет' }).first();
			assert.ok((await button.boundingBox()).height >= 44);
			if (output && engine === 'webkit')
				await page.screenshot({ path: join(output, `${width}-${theme}.png`), fullPage: true });
		}
	}
	console.log(`${engine}: 360, 390, 768, 1440 px, light and dark`);
	fixture('uci', 'set', 'luci.main.lang=en');
	fixture('uci', 'commit', 'luci');
	await page.goto(url);
	await page.getByRole('heading', { name: 'Managed devices' }).waitFor();
}

async function actions(page) {
	const panel = page.locator('.fc-dashboard');
	const search = panel.getByRole('searchbox');
	const phone = panel.getByRole('article', { name: 'Телефон', exact: true });
	const laptop = panel.getByRole('article', { name: 'Домашний ноутбук', exact: true });
	const dialog = page.locator('.fc-modal');
	for (const query of [ 'телефон', '192.0.2.12', '2001:db8:1::12', '02:00:00:00:00:12' ]) {
		await search.fill(query);
		await phone.waitFor();
		assert.equal(await panel.locator('.fc-section article').count(), 1);
	}
	assert.equal(await phone.getByText('2001:db8:1::12', { exact: true }).isVisible(), false);
	await phone.locator('summary').click();
	await phone.getByText('2001:db8:1::12', { exact: true }).waitFor();
	await search.fill('HomePod');
	await panel.getByRole('article', { name: 'HomePod', exact: true }).waitFor();
	await search.fill('');

	fixture('ip', 'neigh', 'replace', '192.0.2.17', 'lladdr', '02:00:00:00:00:17', 'dev', 'fclan', 'nud', 'permanent');
	await panel.getByRole('button', { name: 'Refresh' }).click();
	await search.fill('02:00:00:00:00:17');
	const unnamed = panel.getByRole('article', { name: 'Unnamed device', exact: true });
	await unnamed.waitFor();
	assert.doesNotMatch(await unnamed.innerText(), /02:00:00:00:00:17|192\.0\.2\.17/);
	await unnamed.locator('summary').click();
	await unnamed.getByText('02:00:00:00:00:17', { exact: true }).waitFor();
	fixture('ip', 'neigh', 'del', '192.0.2.17', 'dev', 'fclan');
	await search.fill('');
	await panel.getByRole('button', { name: 'Refresh' }).click();

	await laptop.getByRole('button', { name: 'Edit device' }).click();
	await dialog.getByLabel('Device name').fill('<b>Laptop fixture</b>');
	await dialog.getByRole('radio', { name: 'Desktop', exact: true }).check();
	await dialog.getByRole('button', { name: 'Save' }).click();
	const renamed = panel.getByRole('article', { name: '<b>Laptop fixture</b>', exact: true });
	await renamed.waitFor();
	assert.equal(await renamed.locator('h4 b').count(), 0);
	assert.equal(await renamed.locator('.fc-device-icon .fc-icon-desktop').count(), 1);

	await renamed.getByRole('button', { name: 'Turn off internet' }).click();
	for (const label of [ '15 minutes', '30 minutes', '1 hour', '2 hours', 'Custom duration', 'Until turned on' ])
		await dialog.getByRole('radio', { name: label, exact: true }).waitFor();
	await dialog.getByRole('radio', { name: 'Custom duration' }).check();
	const duration = dialog.getByRole('spinbutton');
	await duration.fill('0');
	await dialog.getByRole('button', { name: 'Turn off internet' }).click();
	await duration.waitFor();
	assert.equal(await duration.evaluate(input => input.validity.rangeUnderflow), true);
	await duration.fill('1');
	await dialog.getByRole('button', { name: 'Turn off internet' }).click();
	await renamed.getByText('Internet off', { exact: true }).waitFor();
	await renamed.locator('.fc-countdown').waitFor();
	await renamed.getByRole('button', { name: 'Turn on internet' }).click();
	await renamed.getByText('Internet on', { exact: true }).waitFor();

	fixture('family-control', 'block-for', '02:00:00:00:00:11', '7');
	await panel.getByRole('button', { name: 'Refresh' }).click();
	await renamed.getByText('Internet off', { exact: true }).waitFor();
	await renamed.locator('.fc-countdown').waitFor();
	try {
		await renamed.getByText('Internet on', { exact: true }).waitFor({ timeout: 15000 });
	} catch (error) {
		throw new Error(`Timer status did not refresh: ${await renamed.innerText()}`, { cause: error });
	}

	await panel.getByRole('button', { name: 'Unblock all' }).click();
	await dialog.getByRole('button', { name: 'Unblock all' }).click();
	await page.waitForFunction(() => document.querySelector('.fc-stat-blocked strong').textContent === '0');

	// Restore fixture state for the next browser.
	fixture('family-control', 'enroll', '02:00:00:00:00:11', 'Домашний ноутбук', 'laptop');
	fixture('family-control', 'set-blocked', '02:00:00:00:00:13', '1');
	fixture('family-control', 'block-for', '02:00:00:00:00:12', '1664');
}

(async () => {
	if (output)
		mkdirSync(output, { recursive: true });
	for (const [ engine, type ] of [ [ 'chromium', chromium ], [ 'webkit', webkit ] ]) {
		const browser = await type.launch(engine === 'chromium' && process.env.FC_CHROMIUM
			? { executablePath: process.env.FC_CHROMIUM } : {});
		try {
			const page = await browser.newPage({ viewport: { width: 390, height: 900 } });
			await login(page);
			await matrix(page, engine);
			await actions(page);
		} finally {
			await browser.close();
		}
	}
	console.log('LuCI search, editing, timer expiry and emergency recovery passed.');
})().catch(error => { console.error(error); process.exitCode = 1; });
