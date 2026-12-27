'use strict';

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { mkdirSync } = require('node:fs');
const { join } = require('node:path');
const { chromium, webkit } = require('playwright');

const container = process.env.FC_UI_CONTAINER || 'family-control-v02-ui';
const url = process.env.FC_UI_URL || 'http://127.0.0.1:18080/cgi-bin/luci/admin/services/family-control';
const output = process.env.FC_SCREENSHOTS;
const viewports = [320, 360, 390, 430, 768, 1440];
const fixture = (...args) => execFileSync('docker', [ 'exec', container, ...args ], { stdio: 'pipe' });

async function login(page) {
	await page.goto(url);
	await page.locator('#luci_password').fill(process.env.FC_TEST_PASSWORD || 'family-control-test-only');
	await page.locator('form').evaluate(form => form.requestSubmit());
	await page.getByRole('heading', { name: 'Family Control', exact: true }).waitFor();
}

function setLanguage(language) {
	fixture('uci', 'set', 'luci.main.lang=' + language);
	fixture('uci', 'commit', 'luci');
}

async function setTheme(page, theme) {
	await page.emulateMedia({ colorScheme: theme });
	await page.waitForFunction(
		dark => document.documentElement.dataset.darkmode === dark, String(theme === 'dark')
	);
	const panel = page.locator('.fc-dashboard');
	if (await panel.getAttribute('data-fc-theme') !== theme)
		await panel.locator('.fc-theme-toggle').click();
	await page.waitForFunction(t => document.querySelector('.fc-dashboard').dataset.fcTheme === t, theme);
}

async function dimensions(page) {
	return page.evaluate(() => ({
		documentOverflow: document.documentElement.scrollWidth - innerWidth,
		cardOverflow: Math.max(...Array.from(document.querySelectorAll('.fc-card'), card => card.scrollWidth - card.clientWidth)),
		columns: getComputedStyle(document.querySelector('.fc-grid')).gridTemplateColumns.split(' ').length
	}));
}

async function matrix(page, engine) {
	setLanguage('ru');
	await page.goto(url);
	const panel = page.locator('.fc-dashboard');
	await panel.getByRole('heading', { name: 'Мои устройства' }).waitFor();
	await panel.getByRole('heading', { name: 'Family Control', exact: true }).waitFor();
	await panel.getByText('Family Control 0.3.0-r1', { exact: true }).waitFor();
	for (const width of viewports) {
		await page.setViewportSize({ width, height: 900 });
		for (const theme of [ 'light', 'dark' ]) {
			await setTheme(page, theme);
			const button = panel.getByRole('button', { name: 'Отключить интернет', exact: true }).first();
			await page.waitForFunction(() => document.querySelector('.fc-card')?.getBoundingClientRect().width > 200);
			const layout = await dimensions(page);
			assert.ok(layout.documentOverflow <= 0, `${engine} ${width} px in ${theme} overflows document by ${layout.documentOverflow} px`);
			assert.ok(layout.cardOverflow <= 0, `${engine} ${width} px in ${theme} overflows card`);
			assert.equal(layout.columns, width <= 430 ? 1 : 2);
			assert.deepEqual(await panel.locator('.fc-stat strong').allTextContents(), [ '6', '4', '2' ]);
			assert.equal(await panel.locator('.fc-state-on').count(), 2);
			assert.equal(await panel.locator('.fc-state-off').count(), 2);
			assert.equal(await panel.locator('.fc-other').evaluate(node => node.open), false);
			assert.equal(await panel.locator('.fc-technical:not([hidden])').count(), 0);
			assert.doesNotMatch(await panel.innerText(), /\b(?:null|undefined)\b/);
			assert.ok((await button.boundingBox()).height >= 44);
			const surface = await panel.locator('.fc-card').first().evaluate(node => getComputedStyle(node).backgroundColor);
			assert.equal(surface, theme === 'dark' ? 'rgb(34, 35, 39)' : 'rgb(255, 255, 255)');
			if (output && engine === 'webkit')
				await page.screenshot({ path: join(output, `luci-${width}-${theme}.png`), fullPage: true });
			await panel.locator('.fc-tabs button').last().click();
			await panel.locator('.fc-tg').getByText('Отключено').waitFor();
			assert.equal(await panel.locator('.fc-tg input[type=password]').count(), 1);
			assert.ok((await dimensions(page)).documentOverflow <= 0);
			if (output && engine === 'webkit')
				await page.screenshot({ path: join(output, `telegram-${width}-${theme}.png`), fullPage: true });
			await panel.locator('.fc-tabs button').first().click();
			await page.waitForSelector('.fc-dashboard:not([aria-busy=true])');
		}
	}
	console.log(`${engine} LuCI: 320, 360, 390, 430, 768, 1440 px, light and dark`);
	setLanguage('en');
	await page.goto(url);
	await panel.getByRole('heading', { name: 'My devices' }).waitFor();
}

async function menu(card, action) {
	await card.getByLabel('Device actions').click();
	await card.getByRole('button', { name: action, exact: true }).click();
}

async function discovery(page) {
	const panel = page.locator('.fc-dashboard');
	const search = panel.getByRole('searchbox', { name: 'Search discovered devices' });
	const list = panel.locator('.fc-discovered-list');
	await panel.locator('.fc-other summary').click();
	for (const query of ['HomePod', '192.0.2.15', '02:00:00:00:00:15']) {
		await search.fill(query);
		assert.equal(await list.locator('.fc-row').count(), 1);
		await list.getByRole('article', { name: 'HomePod', exact: true }).waitFor();
	}
	await search.fill('');
	await list.getByRole('article', { name: 'HomePod', exact: true }).getByRole('button', { name: 'Add', exact: true }).click();
	const dialog = page.locator('.fc-modal');
	await dialog.getByLabel('Device name').fill('Managed discovery fixture');
	await dialog.getByRole('button', { name: 'Save' }).click();
	const added = panel.getByRole('article', { name: 'Managed discovery fixture', exact: true });
	await added.waitFor();
	await menu(added, 'Remove from controls');
	await dialog.getByRole('button', { name: 'Remove from controls' }).click();
	await list.getByRole('article', { name: 'HomePod', exact: true }).waitFor();

	fixture('ip', '-6', 'neigh', 'replace', '2001:db8:1::17', 'lladdr', '02:00:00:00:00:17', 'dev', 'fclan', 'nud', 'permanent');
	fixture('sh', '-ec', 'cp /tmp/dhcp.leases /tmp/fc-fixture-leases; for i in $(seq 100 149); do printf "0 02:00:00:00:01:%02x 192.0.2.%d Client-%d *\\n" "$i" "$i" "$i"; done >> /tmp/dhcp.leases');
	try {
		await panel.getByRole('button', { name: 'Refresh' }).click();
		await list.getByRole('article', { name: 'Client-149', exact: true }).waitFor();
		assert.equal(await list.locator('.fc-row').count(), 53);
		await search.fill('2001:db8:1::17');
		const unnamed = list.getByRole('article', { name: 'Unnamed device', exact: true });
		await unnamed.getByText(/02:00:00:00:00:17/).waitFor();
		assert.equal(await list.locator('.fc-row').count(), 1);
		await search.fill('Client-149');
		await list.getByRole('article', { name: 'Client-149', exact: true }).waitFor();
	} finally {
		fixture('ip', '-6', 'neigh', 'del', '2001:db8:1::17', 'dev', 'fclan');
		fixture('mv', '/tmp/fc-fixture-leases', '/tmp/dhcp.leases');
	}
	await search.fill('');
	await panel.getByRole('button', { name: 'Refresh' }).click();
}

async function actions(page) {
	const panel = page.locator('.fc-dashboard');
	const search = panel.getByRole('searchbox', { name: 'Search managed devices' });
	const phone = panel.getByRole('article', { name: 'Телефон', exact: true });
	const laptop = panel.getByRole('article', { name: 'Домашний ноутбук', exact: true });
	const dialog = page.locator('.fc-modal');
	for (const query of [ 'телефон', '192.0.2.12', '2001:db8:1::12', '02:00:00:00:00:12' ]) {
		await search.fill(query);
		await phone.waitFor();
		assert.equal(await panel.locator('.fc-grid article').count(), 1);
	}
	assert.equal(await phone.getByText('2001:db8:1::12', { exact: true }).isVisible(), false);
	await menu(phone, 'Details');
	await phone.getByText('2001:db8:1::12', { exact: true }).waitFor();
	await search.fill('');
	const neighbor = panel.getByRole('article', { name: 'Планшет', exact: true });
	const initialHeight = (await neighbor.boundingBox()).height;

	await menu(laptop, 'Rename');
	const longName = '<b>' + 'LongDevice'.repeat(7) + '</b>';
	await dialog.getByLabel('Device name').fill(longName);
	await dialog.getByRole('button', { name: 'Save' }).click();
	const renamed = panel.getByRole('article', { name: longName, exact: true });
	await renamed.waitFor();
	assert.equal(await renamed.locator('h4 b').count(), 0);
	await page.setViewportSize({ width: 320, height: 660 });
	const narrow = await dimensions(page);
	assert.ok(narrow.cardOverflow <= 0 && narrow.documentOverflow <= 0, 'long device name overflows 320 px viewport');
	await page.setViewportSize({ width: 1440, height: 900 });
	await menu(renamed, 'Change icon');
	await dialog.getByRole('radio', { name: 'Desktop', exact: true }).check();
	await dialog.getByRole('button', { name: 'Save' }).click();
	await renamed.locator('.fc-device-icon .fc-icon-desktop').waitFor();

	await renamed.getByRole('switch', { name: 'Internet access' }).click();
	const picker = renamed.locator('.fc-picker');
	for (const label of [ '15 minutes', '30 minutes', '1 hour', '2 hours', 'Custom duration', 'Until turned on' ])
		await picker.getByRole('radio', { name: label, exact: true }).waitFor();
	assert.equal(await renamed.getByRole('switch').getAttribute('aria-checked'), 'true');
	assert.equal((await neighbor.boundingBox()).height, initialHeight);
	await picker.getByRole('radio', { name: 'Custom duration' }).check();
	const duration = picker.getByRole('spinbutton');
	assert.equal(await duration.evaluate(node => node === document.activeElement), true);
	const label = await picker.locator('.fc-custom label').boundingBox();
	assert.ok(label.y + label.height <= (await duration.boundingBox()).y);
	await picker.getByText('From 1 minute to 7 days', { exact: true }).waitFor();
	await duration.fill('0');
	await picker.getByRole('button', { name: 'Turn off internet' }).click();
	assert.equal(await duration.evaluate(input => input.validity.rangeUnderflow), true);
	await duration.fill('1');
	await picker.getByText(/Estimated restore time/).waitFor();
	await picker.getByRole('button', { name: 'Turn off internet' }).click();
	await renamed.getByText('Internet blocked', { exact: true }).waitFor();
	await renamed.locator('.fc-countdown').waitFor();
	await renamed.getByText(/Estimated restore time/).waitFor();
	await renamed.getByRole('button', { name: 'Restore access' }).click();
	await renamed.getByText('Internet available', { exact: true }).waitFor();

	await discovery(page);
	fixture('family-control', 'block-for', '02:00:00:00:00:11', '7');
	await panel.getByRole('button', { name: 'Refresh' }).click();
	await renamed.getByText('Internet blocked', { exact: true }).waitFor();
	await renamed.getByText('Internet available', { exact: true }).waitFor({ timeout: 15000 });

	await menu(phone, 'Remove from controls');
	await dialog.getByRole('button', { name: 'Remove from controls' }).click();
	await phone.waitFor({ state: 'detached' });
	await panel.locator('.fc-discovered-list').getByRole('article', { name: 'phone', exact: true }).waitFor();
	const state = JSON.parse(fixture('family-control', 'status'));
	assert.equal(state.devices.some(device => device.mac === '02:00:00:00:00:12'), false);
	await panel.getByRole('button', { name: 'Unblock all', exact: true }).click();
	await dialog.getByRole('button', { name: 'Unblock all', exact: true }).click();
	await page.waitForFunction(() => document.querySelector('.fc-stat-blocked strong').textContent === '0');

	fixture('family-control', 'enroll', '02:00:00:00:00:11', 'Домашний ноутбук', 'laptop');
	fixture('family-control', 'enroll', '02:00:00:00:00:12', 'Телефон', 'phone');
	fixture('family-control', 'set-blocked', '02:00:00:00:00:13', '1');
	fixture('family-control', 'block-for', '02:00:00:00:00:12', '1664');
}

async function mobile(browser) {
	const page = await browser.newPage({ viewport: { width: 320, height: 660 }, isMobile: true, hasTouch: true });
	await login(page);
	const panel = page.locator('.fc-dashboard');
	const laptop = panel.getByRole('article', { name: 'Домашний ноутбук', exact: true });
	await laptop.getByRole('button', { name: 'Turn off internet', exact: true }).tap();
	await laptop.getByRole('radio', { name: 'Custom duration', exact: true }).tap();
	const duration = laptop.getByRole('spinbutton');
	assert.equal(await duration.getAttribute('inputmode'), 'numeric');
	assert.equal(await duration.evaluate(node => node === document.activeElement && parseInt(getComputedStyle(node).fontSize) >= 16), true);
	await duration.fill('10080');
	await laptop.locator('.fc-picker').getByText(/Estimated restore time/).waitFor();
	await laptop.getByRole('button', { name: 'Cancel', exact: true }).tap();
	assert.equal(await laptop.locator('.fc-picker').count(), 0);
	const appTheme = await panel.getAttribute('data-fc-theme');
	const nativeTheme = await page.locator('html').getAttribute('data-darkmode');
	await panel.locator('.fc-theme-toggle').tap();
	assert.notEqual(await panel.getAttribute('data-fc-theme'), appTheme);
	assert.equal(await page.locator('html').getAttribute('data-darkmode'), nativeTheme);
	await page.close();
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
			await mobile(browser);
		} finally {
			await browser.close();
		}
	}
	console.log('LuCI search, long names, lists, touch, editing, timer expiry, removal and emergency recovery passed.');
})().catch(error => { console.error(error); process.exitCode = 1; });
