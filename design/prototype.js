'use strict';

const $ = selector => document.querySelector(selector);
const iconTypes = new Map([
	['phone', 'Телефон'], ['laptop', 'Ноутбук'], ['tablet', 'Планшет'],
	['tv', 'Телевизор'], ['device', 'Другое устройство']
]);
const durations = [
	['15', '15 минут'], ['30', '30 минут'], ['60', '1 час'], ['120', '2 часа'],
	['custom', 'Своё время'], ['indefinite', 'Бессрочно']
];
const devices = [
	{ name: 'Домашний ноутбук', ip: '192.0.2.11', ipv6: '2001:db8:1::11', mac: '02:00:00:00:00:11', icon: 'laptop', managed: true },
	{ name: 'Телефон', ip: '192.0.2.12', ipv6: '2001:db8:1::12', mac: '02:00:00:00:00:12', icon: 'phone', managed: true, blocked: true, end: Date.now() + 1664000 },
	{ name: 'Планшет', ip: '192.0.2.13', ipv6: '2001:db8:1::13', mac: '02:00:00:00:00:13', icon: 'tablet', managed: true, blocked: true },
	{ name: 'Телевизор', ip: '192.0.2.14', ipv6: '2001:db8:1::14', mac: '02:00:00:00:00:14', icon: 'tv', managed: true },
	{ name: 'Колонка', ip: '192.0.2.15', ipv6: '2001:db8:1::15', mac: '02:00:00:00:00:15', icon: 'device' },
	{ name: '', ip: '192.0.2.16', ipv6: '2001:db8:1::16', mac: '02:00:00:00:00:16', icon: 'device' }
];
const localTime = new Intl.DateTimeFormat('ru', { dateStyle: 'short', timeStyle: 'short' });
const svgNS = 'http://www.w3.org/2000/svg';
let noticeTimer;
let submitDialog;

function el(tag, attrs, ...children) {
	const node = document.createElement(tag);
	for (const [name, value] of Object.entries(attrs))
		node.setAttribute(name, value);
	node.append(...children);
	return node;
}

function icon(name) {
	const svg = document.createElementNS(svgNS, 'svg');
	svg.setAttribute('class', 'icon');
	svg.setAttribute('aria-hidden', 'true');
	const use = document.createElementNS(svgNS, 'use');
	use.setAttribute('href', '#' + name);
	svg.append(use);
	return svg;
}

function button(label, type, callback) {
	const node = el('button', { type: 'button', class: type }, label);
	node.addEventListener('click', callback);
	return node;
}

function notify(message) {
	const toast = $('#notification');
	toast.textContent = message;
	toast.hidden = false;
	clearTimeout(noticeTimer);
	noticeTimer = setTimeout(() => { toast.hidden = true; }, 2500);
}

function showDialog(title, body, label, onSubmit) {
	$('#dialog-title').textContent = title;
	$('#dialog-content').replaceChildren(body);
	$('#dialog-submit').textContent = label;
	submitDialog = onSubmit;
	$('#dialog').showModal();
}

function confirm(title, message, label, callback) {
	showDialog(title, el('p', {}, message), label, callback);
}

function changeName(device, adding = false) {
	const name = el('input', { id: 'device-name', maxlength: '60', required: '' });
	name.value = device.name;
	showDialog(adding ? 'Добавить устройство' : 'Переименовать устройство',
		el('label', { class: 'dialog-field', for: name.id }, 'Название', name),
		adding ? 'Добавить' : 'Сохранить', () => {
			if (!name.value.trim()) {
				name.setCustomValidity('Введите название');
				name.reportValidity();
				return false;
			}
			device.name = name.value.trim();
			device.managed = true;
			render();
			notify(adding ? 'Устройство добавлено' : 'Название сохранено');
		});
	name.addEventListener('input', () => name.setCustomValidity(''));
	name.focus();
}

function changeIcon(device) {
	const select = el('select', { id: 'device-icon' }, ...Array.from(iconTypes, ([value, label]) => el('option', { value }, label)));
	select.value = device.icon;
	showDialog('Изменить иконку', el('label', { class: 'dialog-field', for: select.id }, 'Иконка', select), 'Сохранить', () => {
		device.icon = select.value;
		render();
		notify('Иконка сохранена');
	});
	select.focus();
}

function restore(device) {
	device.blocked = false;
	delete device.end;
}

function timeRemaining(end) {
	const remaining = Math.max(0, Math.ceil((end - Date.now()) / 1000));
	return [Math.floor(remaining / 3600), Math.floor(remaining / 60) % 60, remaining % 60]
		.map(value => String(value).padStart(2, '0')).join(':');
}

function picker(device, trigger) {
	const minutes = el('input', { id: 'minutes-' + device.mac, type: 'number', inputmode: 'numeric', min: '1', max: '10080', step: '1', value: '45' });
	const custom = el('div', { class: 'custom', hidden: '' },
		el('label', { for: minutes.id }, 'Продолжительность'),
		el('div', { class: 'custom-row' }, minutes, el('span', {}, 'мин')),
		el('small', {}, 'От 1 минуты до 7 суток'));
	minutes.disabled = true;
	const estimate = el('p', { class: 'estimate', 'aria-live': 'polite' });
	const radios = el('fieldset', {}, el('legend', {}, 'Продолжительность блокировки'),
		...durations.map(([value, label], index) => {
			const radio = el('input', { type: 'radio', name: 'duration', value });
			radio.checked = index === 0;
			return el('label', { class: 'choice' }, radio, el('span', {}, label));
		}));
	const form = el('form', { class: 'picker' }, radios, custom, estimate,
		el('div', { class: 'actions' }, button('Отмена', 'button secondary', () => {
			form.remove();
			trigger.focus();
		}), el('button', { type: 'submit', class: 'button danger' }, 'Отключить интернет')));

	function updateEstimate(focusCustom = false) {
		const value = form.elements.duration.value;
		const isCustom = value === 'custom';
		minutes.disabled = !isCustom;
		minutes.required = isCustom;
		custom.hidden = !isCustom;
		const amount = isCustom ? minutes.valueAsNumber : Number(value);
		if (value === 'indefinite')
			estimate.textContent = 'Доступ можно восстановить вручную.';
		else if (Number.isInteger(amount) && amount >= 1 && amount <= 10080)
			estimate.textContent = 'Предполагаемое восстановление ' + localTime.format(Date.now() + amount * 60000);
		else
			estimate.textContent = '';
		if (isCustom && focusCustom)
			minutes.focus();
	}

	radios.addEventListener('change', () => updateEstimate(true));
	minutes.addEventListener('input', () => updateEstimate());
	form.addEventListener('submit', event => {
		event.preventDefault();
		const value = form.elements.duration.value;
		device.blocked = true;
		if (value !== 'indefinite')
			device.end = Date.now() + (value === 'custom' ? minutes.valueAsNumber : Number(value)) * 60000;
		render();
		notify('Интернет отключён');
	});
	updateEstimate();
	return form;
}

function card(device) {
	const title = el('div', { class: 'card-title' }, el('h3', {}, device.name), el('p', {}, device.ip));
	const technical = el('div', { class: 'technical', hidden: '' }, el('dl', {},
		el('dt', {}, 'IPv4'), el('dd', {}, device.ip), el('dt', {}, 'IPv6'), el('dd', {}, device.ipv6),
		el('dt', {}, 'MAC'), el('dd', {}, device.mac)));
	const menu = el('details', { class: 'menu' }, el('summary', { class: 'icon-button', 'aria-label': 'Действия устройства' }, icon('more')),
		el('div', { class: 'menu-items' },
			button('Переименовать', '', () => { menu.open = false; changeName(device); }),
			button('Изменить иконку', '', () => { menu.open = false; changeIcon(device); }),
			button('Подробности', '', () => { menu.open = false; technical.hidden = !technical.hidden; }),
			button('Убрать из-под контроля', '', () => {
				menu.open = false;
				confirm('Убрать из-под контроля', 'Активная блокировка устройства будет снята.', 'Убрать', () => {
					restore(device);
					device.managed = false;
					render();
					notify('Устройство убрано из-под контроля');
				});
			})));
	const status = el('span', { class: 'status' + (device.blocked ? ' off' : '') },
		device.blocked ? 'Интернет отключён' : 'Интернет доступен');
	const toggle = button('', 'switch', () => activate(toggle));
	toggle.setAttribute('role', 'switch');
	toggle.setAttribute('aria-label', 'Доступ в интернет');
	toggle.setAttribute('aria-checked', String(!device.blocked));
	toggle.replaceChildren(el('span', { 'aria-hidden': 'true' }));
	const action = button(device.blocked ? 'Восстановить доступ' : 'Отключить интернет',
		'button ' + (device.blocked ? 'primary' : 'danger'), () => activate(action));
	const node = el('article', { class: 'card', 'aria-label': device.name },
		el('div', { class: 'card-top' }, el('span', { class: 'device-icon' }, icon(device.icon)), title, menu),
		el('div', { class: 'status-line' }, status, toggle));
	if (device.end) {
		node.append(el('div', { class: 'timing' }, icon('clock'), el('p', {},
			'Осталось ', el('strong', { 'data-end': device.end }, timeRemaining(device.end)),
			el('br', {}), 'Восстановление ' + localTime.format(device.end))));
	}
	node.append(action, technical);

	function activate(trigger) {
		if (device.blocked) {
			restore(device);
			render();
			notify('Доступ восстановлен');
			return;
		}
		const openPicker = node.querySelector('.picker');
		if (openPicker)
			openPicker.remove();
		else
			action.after(picker(device, trigger));
	}
	return node;
}

function row(device) {
	return el('article', { class: 'row', 'aria-label': device.name || device.mac },
		el('span', { class: 'device-icon' }, icon(device.icon)),
		el('div', { class: 'card-title' }, el('strong', {}, device.name || device.mac), el('p', {}, device.ip)),
		button('Добавить', 'button secondary', () => changeName(device, true)));
}

function renderList(selector, managed, search, renderDevice) {
	const query = $(search).value.trim().toLocaleLowerCase();
	const matches = devices.filter(device => Boolean(device.managed) === managed &&
		[device.name, device.ip, device.ipv6, device.mac].some(value => value.toLocaleLowerCase().includes(query)));
	$(selector).replaceChildren(...(matches.length ? matches.map(renderDevice) : [el('p', { class: 'empty' }, 'Устройства не найдены')]));
}

function render() {
	$('#discovered-count').textContent = devices.length;
	$('#managed-count').textContent = devices.filter(device => device.managed).length;
	$('#blocked-count').textContent = devices.filter(device => device.blocked).length;
	$('#unmanaged-count').textContent = devices.filter(device => !device.managed).length;
	renderList('#managed-grid', true, '#managed-search', card);
	renderList('#discovery-list', false, '#discovery-search', row);
}

function setTheme(theme) {
	document.documentElement.dataset.theme = theme;
	const toggle = $('.theme');
	toggle.replaceChildren(icon(theme === 'dark' ? 'sun' : 'moon'));
	toggle.setAttribute('aria-pressed', String(theme === 'dark'));
}

document.querySelectorAll('[data-icon]').forEach(node => node.append(icon(node.dataset.icon)));
setTheme(matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
$('.theme').addEventListener('click', () => setTheme(document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark'));
$('#managed-search').addEventListener('input', () => renderList('#managed-grid', true, '#managed-search', card));
$('#discovery-search').addEventListener('input', () => renderList('#discovery-list', false, '#discovery-search', row));
$('#dialog-cancel').addEventListener('click', () => $('#dialog').close());
$('#dialog-form').addEventListener('submit', event => {
	event.preventDefault();
	if (submitDialog() !== false)
		$('#dialog').close();
});
$('#unblock-all').addEventListener('click', () => confirm('Снять все блокировки', 'Доступ будет восстановлен для всех устройств.', 'Снять блокировки', () => {
	devices.forEach(restore);
	render();
	notify('Все блокировки сняты');
}));

render();
setInterval(() => {
	let expired = false;
	for (const device of devices) {
		if (device.end && device.end <= Date.now()) {
			restore(device);
			expired = true;
		}
	}
	if (expired)
		render();
	else
		document.querySelectorAll('[data-end]').forEach(node => { node.textContent = timeRemaining(Number(node.dataset.end)); });
}, 1000);
