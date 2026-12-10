'use strict';

const assert = require('node:assert/strict');
const { mkdirSync, readFileSync } = require('node:fs');
const { createServer } = require('node:http');
const { join } = require('node:path');
const { chromium, webkit } = require('playwright');

const output = process.env.FC_SCREENSHOTS;
const viewports = [320, 360, 390, 430, 768, 1440];

async function layout(page, engine, url) {
	await page.goto(url);
	await page.getByRole('heading', { name: 'Мои устройства' }).waitFor();
	for (const width of viewports) {
		await page.setViewportSize({ width, height: 900 });
		for (const theme of ['light', 'dark']) {
			if (await page.locator('html').getAttribute('data-theme') !== theme)
				await page.getByRole('button', { name: 'Переключить тему' }).click();
			assert.equal(await page.locator('html').getAttribute('data-theme'), theme);
			const dimensions = await page.evaluate(() => ({
				overflow: document.documentElement.scrollWidth - innerWidth,
				columns: getComputedStyle(document.querySelector('.grid')).gridTemplateColumns.split(' ').length
			}));
			assert.ok(dimensions.overflow <= 0, `${engine} prototype overflows at ${width} px in ${theme}`);
			assert.equal(dimensions.columns, width <= 640 ? 1 : 2);
			assert.deepEqual(await page.locator('.stat strong').allTextContents(), ['6', '4', '2']);
			assert.equal(await page.locator('.discovery').evaluate(node => node.open), false);
			if (output && engine === 'webkit')
				await page.screenshot({ path: join(output, `prototype-${width}-${theme}.png`), fullPage: true });
		}
	}
	const neighbor = page.getByRole('article', { name: 'Телефон', exact: true });
	const initialHeight = (await neighbor.boundingBox()).height;
	const laptop = page.getByRole('article', { name: 'Домашний ноутбук', exact: true });
	await laptop.getByRole('switch').click();
	await laptop.getByRole('radio', { name: 'Своё время' }).check();
	const duration = laptop.getByRole('spinbutton');
	assert.equal(await duration.evaluate(node => node === document.activeElement), true);
	assert.equal((await neighbor.boundingBox()).height, initialHeight);
	await laptop.getByText('От 1 минуты до 7 суток').waitFor();
	await laptop.getByText(/Предполагаемое восстановление/).waitFor();
	const label = await laptop.locator('.custom label').boundingBox();
	assert.ok(label.y + label.height <= (await duration.boundingBox()).y);
	await duration.fill('0');
	await laptop.locator('.picker').getByRole('button', { name: 'Отключить интернет' }).click();
	assert.equal(await duration.evaluate(node => node.validity.rangeUnderflow), true);
	await duration.fill('1');
	await laptop.locator('.picker').getByRole('button', { name: 'Отключить интернет' }).click();
	await laptop.getByText('Интернет отключён', { exact: true }).waitFor();
	await laptop.getByRole('button', { name: 'Восстановить доступ' }).click();
	await laptop.getByText('Интернет доступен', { exact: true }).waitFor();
	await laptop.getByLabel('Действия устройства').click();
	await laptop.getByRole('button', { name: 'Подробности', exact: true }).click();
	await laptop.getByText('2001:db8:1::11', { exact: true }).waitFor();

	await page.locator('.discovery summary').click();
	const search = page.getByRole('searchbox', { name: 'Поиск обнаруженных устройств' });
	for (const query of ['колонка', '192.0.2.15', '2001:db8:1::15', '02:00:00:00:00:15']) {
		await search.fill(query);
		const rows = page.locator('.discovery-list article');
		assert.equal(await rows.count(), 1);
		await rows.getByText('Колонка', { exact: true }).waitFor();
	}
	await page.locator('#unblock-all').click();
	await page.getByRole('dialog').getByRole('button', { name: 'Снять блокировки' }).click();
	assert.equal(await page.locator('#blocked-count').textContent(), '0');
}

async function mobile(browser, url) {
	const page = await browser.newPage({ viewport: { width: 320, height: 660 }, isMobile: true, hasTouch: true });
	await page.goto(url);
	const laptop = page.getByRole('article', { name: 'Домашний ноутбук', exact: true });
	await laptop.getByRole('button', { name: 'Отключить интернет' }).tap();
	await laptop.getByRole('radio', { name: 'Своё время' }).tap();
	const duration = laptop.getByRole('spinbutton');
	assert.equal(await duration.getAttribute('inputmode'), 'numeric');
	assert.equal(await duration.evaluate(node => node === document.activeElement && getComputedStyle(node).fontSize === '16px'), true);
	await duration.fill('10080');
	await laptop.getByText(/Предполагаемое восстановление/).waitFor();
	await laptop.getByRole('button', { name: 'Отмена' }).tap();
	assert.equal(await laptop.locator('.picker').count(), 0);
	await page.close();
}

const files = new Map([
	['/', ['index.html', 'text/html']],
	['/prototype.css', ['prototype.css', 'text/css']],
	['/prototype.js', ['prototype.js', 'text/javascript']]
]);

(async () => {
	if (output)
		mkdirSync(output, { recursive: true });
	const server = createServer((request, response) => {
		const file = files.get(request.url);
		if (!file) {
			response.writeHead(404).end();
			return;
		}
		response.writeHead(200, { 'Content-Type': file[1] + '; charset=utf-8' });
		response.end(readFileSync(join(__dirname, '../design', file[0])));
	});
	await new Promise((resolve, reject) => {
		server.once('error', reject);
		server.listen(0, '127.0.0.1', resolve);
	});
	const url = 'http://127.0.0.1:' + server.address().port;
	try {
		for (const [engine, type] of [['chromium', chromium], ['webkit', webkit]]) {
			const browser = await type.launch(engine === 'chromium' && process.env.FC_CHROMIUM
				? { executablePath: process.env.FC_CHROMIUM } : {});
			try {
				const page = await browser.newPage({ viewport: { width: 390, height: 900 } });
				await layout(page, engine, url);
				await mobile(browser, url);
			} finally {
				await browser.close();
			}
			console.log(`${engine} prototype: 320, 360, 390, 430, 768, 1440 px, light and dark; touch and duration controls`);
		}
	} finally {
		server.close();
	}
})().catch(error => { console.error(error); process.exitCode = 1; });
