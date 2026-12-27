'use strict';
'require view';
'require rpc';
'require ui';
'require dom';

const api = {};
for (const [ method, params ] of Object.entries({
	status: [], discover: [], enroll: [ 'mac', 'alias', 'icon' ],
	setBlocked: [ 'mac', 'blocked' ], blockFor: [ 'mac', 'seconds' ], removeDevice: [ 'mac' ], unblockAll: []
}))
	api[method] = rpc.declare({ object: 'family-control', method, params });

const icons = {
	device: _('Other device'),
	phone: _('Phone'),
	tablet: _('Tablet'),
	laptop: _('Laptop'),
	desktop: _('Desktop'),
	tv: _('TV'),
	console: _('Game console')
};

const errors = {
	input: _('Check the name, device type or duration.'),
	config: _('Could not read or save Family Control settings.'),
	clock: _('The router clock could not be synchronized.'),
	offload: _('Flow offloading is enabled. Family Control cannot verify blocking.'),
	wan: _('No supported WAN interface was found in the wan firewall zone.'),
	lan: _('The lan firewall zone could not be read.'),
	firewall: _('Firewall4 is unavailable.'),
	apply: _('Could not apply the firewall rules.'),
	recovery: _('Could not remove the firewall rules.'),
	unapplied: _('The active firewall rules differ from the saved settings.'),
	disabled: _('The Family Control service is stopped.'),
	busy: _('Family Control is busy. Try again.'),
	unknown: _('This device is no longer enrolled.')
};

function message(code) {
	return Object.hasOwn(errors, code) ? errors[code] : _('Could not contact Family Control.');
}

async function safeCall(call) {
	try {
		return (await call()) || { ok: false };
	} catch {
		return { ok: false };
	}
}

function icon(name) {
	return E('span', { class: 'fc-icon fc-icon-' + name, 'aria-hidden': 'true' });
}

function button(label, handler, variant, symbol) {
	return E('button', {
		type: 'button',
		class: 'fc-button fc-' + (variant || 'secondary'),
		click: handler
	}, symbol ? [ icon(symbol), E('span', [ label ]) ] : [ label ]);
}

function mergeDevices(saved, observations, observedAt) {
	const devices = new Map(saved.map(item => [ item.mac, {
		...item, managed: true, addresses: new Set(),
		deadline: Number.isInteger(item.remaining) ? observedAt + item.remaining * 1000 : null
	} ]));
	for (const item of observations) {
		if (!devices.has(item.mac))
			devices.set(item.mac, { mac: item.mac, addresses: new Set() });

		const device = devices.get(item.mac);
		device.discovered = true;
		if (item.address)
			device.addresses.add(item.address);
		if (item.hostname)
			device.hostname = item.hostname;
		if (Number.isInteger(item.lastSeenAgo))
			device.lastSeenAgo = Math.min(device.lastSeenAgo ?? Infinity, item.lastSeenAgo);
	}
	for (const device of devices.values()) {
		device.title = device.alias || device.hostname || _('Unnamed device');
		device.icon = Object.hasOwn(icons, device.icon) ? device.icon : 'device';
		device.ipv4 = Array.from(device.addresses).find(address => !address.includes(':'));
	}
	return Array.from(devices.values()).sort((a, b) =>
		Number(!!b.managed) - Number(!!a.managed) || a.title.localeCompare(b.title) || a.mac.localeCompare(b.mac));
}

function matches(device, query) {
	return [ device.title, device.hostname, device.mac, ...device.addresses ]
		.some(value => value?.toLocaleLowerCase().includes(query));
}

function formatDate(timestamp) {
	return new Date(timestamp).toLocaleString(document.documentElement.lang || undefined, {
		month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit'
	});
}

function countdown(seconds) {
	return [ Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60 ]
		.map(value => String(value).padStart(2, '0')).join(':');
}

function modalActions(label, variant) {
	return E('div', { class: 'fc-modal-actions' }, [
		button(_('Cancel'), () => ui.hideModal()),
		E('button', { type: 'submit', class: 'fc-button fc-' + variant }, [ label ])
	]);
}

function modal(theme, title, content, actionLabel, onSubmit, variant) {
	const error = E('p', { class: 'fc-field-error', role: 'alert' });
	const form = E('form', {
		class: 'fc-modal', 'data-fc-theme': theme,
		submit: event => {
			event.preventDefault();
			error.textContent = onSubmit() || '';
		}
	}, [ ...content, error, modalActions(actionLabel, variant || 'primary') ]);
	ui.showModal(title, [ form ], 'fc-modal-shell').dataset.fcTheme = theme;
}

return view.extend({
	handleSaveApply: null,
	handleSave: null,
	handleReset: null,

	load() {
		return Promise.all([
			safeCall(api.status).then(state => [ state, performance.now() ]),
			safeCall(api.discover)
		]);
	},

	setData([ [ state, observedAt ], found ]) {
		this.state = state;
		this.found = found;
		this.devices = mergeDevices(state.devices || [], found.observations || [], observedAt);
		this.writable = !!L.hasViewPermission();
		this.nextClockCheck = this.devices.some(device => device.waitingForClock)
			? performance.now() + 15000 : Infinity;
	},

	notify(text, error = false) {
		window.clearTimeout(this.toastTimer);
		this.feedback.textContent = text;
		this.feedback.classList.toggle('fc-error', error);
		this.toastTimer = window.setTimeout(() => { this.feedback.textContent = ''; }, error ? 8000 : 4000);
	},

	async update(call, refresh = false) {
		if (this.pending)
			return false;
		const focused = document.activeElement?.closest('[data-fc-focus]')?.getAttribute('data-fc-focus');
		this.pending = true;
		this.root.setAttribute('aria-busy', 'true');
		this.root.querySelectorAll('button:not(:disabled), .fc-picker input:not(:disabled)').forEach(element => {
			element.disabled = true;
			element.setAttribute('data-fc-busy', '');
		});
		try {
			const result = refresh ? null : await safeCall(call);
			if (result && !result.ok) {
				this.notify(message(result.error), true);
				return false;
			}
			if (result)
				this.picker = null;
			this.setData(await this.load());
			this.draw();
			if (result)
				this.notify(_('Changes applied.'));
			return true;
		} finally {
			this.root.removeAttribute('aria-busy');
			this.root.querySelectorAll('[data-fc-busy]').forEach(element => {
				element.disabled = false;
				element.removeAttribute('data-fc-busy');
			});
			this.pending = false;
			if (focused)
				Array.from(this.root.querySelectorAll('[data-fc-focus]'))
					.find(element => element.getAttribute('data-fc-focus') === focused)?.focus();
		}
	},

	edit(device, mode) {
		const changeName = mode !== 'icon';
		const changeIcon = mode !== 'rename';
		const input = E('input', {
			id: 'fc-alias', type: 'text', class: 'fc-input',
			maxlength: 96, required: '', value: device.alias ?? device.hostname ?? ''
		});
		const choices = Object.entries(icons).map(([ key, label ]) =>
			E('label', { class: 'fc-choice fc-icon-choice' }, [
				E('input', { type: 'radio', name: 'fc-device-icon', value: key, checked: device.icon === key ? '' : null }),
				E('span', [ icon(key), E('span', [ label ]) ])
			]));
		const fields = [];
		if (changeName)
			fields.push(E('label', { class: 'fc-label', for: 'fc-alias' }, [ _('Device name') ]), input);
		const iconGrid = E('fieldset', [
			E('legend', [ _('Device icon') ]),
			E('div', { class: 'fc-choices fc-icon-choices' }, choices)
		]);
		if (changeIcon)
			fields.push(iconGrid);
		const title = mode === 'rename' ? _('Rename') : mode === 'icon' ? _('Change icon') : _('Add device');
		modal(this.root.dataset.fcTheme, title, fields, _('Save'), () => {
			const alias = changeName ? input.value.trim() : device.title;
			if (!alias || new TextEncoder().encode(alias).length > 96)
				return message('input');

			const choice = changeIcon ? iconGrid.querySelector('input:checked').value : device.icon;
			ui.hideModal();
			this.update(() => api.enroll(device.mac, alias, choice));
		});
		if (changeName)
			input.focus();
		else
			iconGrid.querySelector('input:checked')?.focus();
	},

	remove(device) {
		modal(this.root.dataset.fcTheme, _('Remove from controls?'), [
			E('p', [ device.title ]),
			E('p', [ _('This also clears any block on the device.') ])
		], _('Remove from controls'), () => {
			ui.hideModal();
			this.update(() => api.removeDevice(device.mac));
		}, 'danger');
	},

	toggleAccess(device) {
		if (this.pending)
			return;
		if (device.blocked || device.waitingForClock) {
			this.update(() => api.setBlocked(device.mac, false));
			return;
		}
		this.picker = this.picker?.mac === device.mac ? null : { mac: device.mac, value: '900', minutes: '' };
		this.drawManaged();
		this.lists.querySelector(this.picker ? '.fc-picker input:checked' : '.fc-access-switch[data-fc-focus="' +
			'switch-' + device.mac + '"]')?.focus();
	},

	durationPicker(device) {
		const picker = this.picker;
		const duration = E('input', {
			id: 'fc-minutes', type: 'number', class: 'fc-input', value: picker.minutes,
			min: 1, max: 10080, step: 1, inputmode: 'numeric', 'aria-describedby': 'fc-minutes-hint',
			input: () => { picker.minutes = duration.value; estimateTime(); }
		});
		const custom = E('div', { class: 'fc-custom' }, [
			E('label', { class: 'fc-label', for: 'fc-minutes' }, [ _('Custom duration') ]),
			E('div', { class: 'fc-custom-row' }, [ duration, E('span', [ _('min') ]) ]),
			E('small', { id: 'fc-minutes-hint' }, [ _('From 1 minute to 7 days') ])
		]);
		const estimate = E('p', { class: 'fc-estimate' });
		const seconds = () => picker.value === 'custom' ? duration.valueAsNumber * 60 : Number(picker.value);
		const estimateTime = () => {
			const time = seconds();
			estimate.textContent = time > 0 && time <= 604800
				? _('Estimated restore time') + ' · ' + formatDate(Date.now() + time * 1000)
				: picker.value === '0' ? _('Until turned on') : '';
		};
		const updateChoice = focus => {
			custom.hidden = picker.value !== 'custom';
			duration.disabled = custom.hidden;
			duration.required = !custom.hidden;
			estimateTime();
			if (!custom.hidden && focus)
				duration.focus();
		};
		const choices = [
			[ '900', _('15 minutes') ], [ '1800', _('30 minutes') ],
			[ '3600', _('1 hour') ], [ '7200', _('2 hours') ],
			[ 'custom', _('Custom duration') ], [ '0', _('Until turned on') ]
		].map(([ value, label ]) => E('label', { class: 'fc-choice' }, [
			E('input', {
				type: 'radio', name: 'fc-duration', value, checked: picker.value === value ? '' : null,
				change: () => { picker.value = value; updateChoice(true); }
			}),
			E('span', [ label ])
		]));
		updateChoice(false);
		return E('form', {
			class: 'fc-picker',
			submit: event => {
				event.preventDefault();
				const time = seconds();
				if (!Number.isInteger(time) || time > 604800 || time < (picker.value === 'custom' ? 60 : 0)) {
					this.notify(message('input'), true);
					return;
				}
				this.update(() => time ? api.blockFor(device.mac, time) : api.setBlocked(device.mac, true));
			}
		}, [
			E('fieldset', [
				E('legend', [ _('Block for') ]),
				E('div', { class: 'fc-choices' }, choices)
			]),
			custom,
			estimate,
			E('div', { class: 'fc-actions' }, [
				button(_('Cancel'), () => this.toggleAccess(device)),
				E('button', { type: 'submit', class: 'fc-button fc-danger' }, [ _('Turn off internet') ])
			])
		]);
	},

	details(device) {
		const fields = [ [ _('MAC address'), device.mac ] ];
		const addresses = Array.from(device.addresses).sort();
		for (const [ name, list ] of [
			[ _('IPv4 addresses'), addresses.filter(address => !address.includes(':')) ],
			[ _('IPv6 addresses'), addresses.filter(address => address.includes(':')) ]
		]) {
			if (list.length)
				fields.push([ name, list.join(', ') ]);
		}
		if (device.hostname)
			fields.push([ _('Network name'), device.hostname ]);
		if (device.lastSeenAgo != null)
			fields.push([ _('Last confirmed online'), formatDate(Date.now() - device.lastSeenAgo * 1000) ]);
		return E('dl', { class: 'fc-technical', hidden: this.openDetails.has(device.mac) ? null : '' },
			fields.flatMap(([ label, value ]) => [ E('dt', [ label ]), E('dd', [ value ]) ]));
	},

	actionMenu(device, technical) {
		const items = [];
		const menu = E('details', { class: 'fc-action-menu' });
		const trigger = E('summary', {
			class: 'fc-icon-button', 'aria-label': _('Device actions'), title: _('Device actions'),
			'data-fc-focus': 'menu-' + device.mac
		}, [ icon('more') ]);
		const action = (label, run, variant) => button(label, () => {
			menu.open = false;
			trigger.focus();
			run();
		}, variant);
		if (this.writable && this.state.ok) {
			items.push(action(_('Rename'), () => this.edit(device, 'rename')));
			items.push(action(_('Change icon'), () => this.edit(device, 'icon')));
		}
		items.push(action(_('Details'), () => {
			if (technical.hidden)
				this.openDetails.add(device.mac);
			else
				this.openDetails.delete(device.mac);
			technical.hidden = !technical.hidden;
		}));
		if (this.writable && this.state.ok)
			items.push(action(_('Remove from controls'), () => this.remove(device), 'text-danger'));
		dom.append(menu, [ trigger, E('div', { class: 'fc-menu-items' }, items) ]);
		menu.addEventListener('keydown', event => {
			if (event.key === 'Escape' && menu.open) {
				menu.open = false;
				trigger.focus();
			}
		});
		return menu;
	},

	card(device) {
		const hasPicker = this.picker?.mac === device.mac;
		const restore = device.blocked || device.waitingForClock;
		const healthy = !this.state.health;
		const state = device.waitingForClock ? _('Waiting for router time')
			: device.blocked ? healthy ? _('Internet blocked') : _('Block unverified') : _('Internet available');
		const stateClass = device.waitingForClock || (device.blocked && !healthy) ? 'neutral' : device.blocked ? 'off' : 'on';
		const technical = this.details(device);
		const accessLabel = restore ? _('Restore access') : _('Turn off internet');
		const switcher = this.writable && this.state.ok ? E('button', {
			type: 'button', role: 'switch', class: 'fc-access-switch',
			'aria-label': _('Internet access'), 'aria-checked': String(!restore),
			'data-fc-focus': 'switch-' + device.mac,
			click: () => this.toggleAccess(device)
		}, [ E('span') ]) : null;
		const timing = device.deadline != null ? E('div', { class: 'fc-time', 'data-fc-deadline': device.deadline }, [
			icon('clock'), E('div', [
				E('span', [ _('Time remaining'), ' ', E('strong', { class: 'fc-countdown' }) ]),
				E('span', [ _('Estimated restore time'), ' · ', formatDate(Date.now() + Math.max(0, device.deadline - performance.now())) ])
			])
		]) : device.blocked ? E('div', { class: 'fc-time' }, [ icon('clock'), _('Until turned on') ]) : null;
		const action = this.writable && this.state.ok && !hasPicker
			? button(accessLabel, () => this.toggleAccess(device), restore ? 'primary' : 'danger') : null;
		if (action)
			action.setAttribute('data-fc-focus', 'access-' + device.mac);
		return E('article', { class: 'fc-card', 'aria-label': device.title }, [
			E('div', { class: 'fc-card-head' }, [
				E('span', { class: 'fc-device-icon' }, [ icon(device.icon) ]),
				E('div', { class: 'fc-card-title' }, [
					E('h4', [ device.title ]),
					E('p', [ device.ipv4 || _('No IPv4 address') ])
				]),
				this.actionMenu(device, technical)
			]),
			E('div', { class: 'fc-status-line' }, [
				E('span', { class: 'fc-state fc-state-' + stateClass }, [ E('span'), state ]),
				switcher
			].filter(child => child != null)),
			timing,
			action,
			hasPicker ? this.durationPicker(device) : null,
			technical
		].filter(child => child != null));
	},

	row(device) {
		const address = device.ipv4 || Array.from(device.addresses)[0];
		const metadata = [ address, !device.hostname && device.mac ].filter(Boolean).join(' · ');
		return E('article', { class: 'fc-row', 'aria-label': device.title }, [
			E('span', { class: 'fc-device-icon' }, [ icon(device.icon) ]),
			E('div', { class: 'fc-card-title' }, [ E('h4', [ device.title ]), E('p', [ metadata ]) ]),
			this.writable && this.state.ok ? button(_('Add'), () => this.edit(device), null, 'plus') : null
		].filter(child => child != null));
	},

	drawManaged() {
		const query = this.managedSearch.value.trim().toLocaleLowerCase();
		const managed = this.devices.filter(device => device.managed && matches(device, query));
		dom.content(this.managedGrid, managed.length ? managed.map(device => this.card(device)) : [
			E('p', { class: 'fc-empty' }, [ query ? _('No managed devices match your search.')
				: _('Add a device from the discovered list to manage its internet access.') ])
		]);
		this.tick(false);
	},

	drawDiscovery() {
		const query = this.discoverySearch.value.trim().toLocaleLowerCase();
		const additional = this.devices.filter(device => !device.managed);
		const found = additional.filter(device => matches(device, query));
		this.discoveryCount.textContent = additional.length;
		dom.content(this.discoveredList, found.length ? found.map(device => this.row(device)) : [
			E('p', { class: 'fc-empty' }, [ query ? _('No discovered devices match your search.')
				: _('No additional devices found.') ])
		]);
	},

	draw() {
		for (const [ key, count ] of Object.entries({
			discovered: this.devices.filter(device => device.discovered).length,
			managed: this.devices.filter(device => device.managed).length,
			blocked: this.state.ok && !this.state.health ? this.devices.filter(device => device.blocked).length : '—'
		}))
			this.stats[key].textContent = count;

		const issues = [];
		if (!this.state.ok || this.state.health)
			issues.push(E('p', [ message(this.state.ok ? this.state.health : this.state.error) ]));
		if (!this.found.ok)
			issues.push(E('p', [ _('Discovery unavailable.'), ' ', message(this.found.error) ]));
		if (this.devices.some(device => device.waitingForClock))
			issues.push(E('p', [ _('Timed blocks from before the reboot resume after the router synchronizes its clock.') ]));
		dom.content(this.issues, issues);
		this.issues.hidden = !issues.length;
		this.version.textContent = this.state.version ? 'Family Control ' + this.state.version : '';
		this.drawManaged();
		this.drawDiscovery();
	},

	tick(refresh = true) {
		const now = performance.now();
		for (const element of this.lists.querySelectorAll('[data-fc-deadline]')) {
			const remaining = Math.ceil((Number(element.dataset.fcDeadline) - now) / 1000);
			element.querySelector('.fc-countdown').textContent = countdown(Math.max(0, remaining));
		}
		// Avoid replacing the active mobile input while another card expires.
		if (refresh && !this.pending && !document.activeElement?.closest('.fc-picker') &&
			(now >= this.nextClockCheck || this.devices.some(device => device.deadline != null && device.deadline <= now)))
			return this.update(null, true);
	},

	syncTheme() {
		const native = document.documentElement.dataset.darkmode;
		const theme = this.theme || (native == null ? this.scheme.matches : native === 'true');
		const chosen = theme === true || theme === 'dark' ? 'dark' : 'light';
		this.root.dataset.fcTheme = chosen;
		const label = chosen === 'dark' ? _('Switch to light theme') : _('Switch to dark theme');
		this.themeButton.setAttribute('aria-label', label);
		this.themeButton.title = label;
		dom.content(this.themeButton, [ icon(chosen === 'dark' ? 'sun' : 'moon') ]);
	},

	telegram() {
		const call = (method, params = []) => rpc.declare({ object: 'family-telegram', method, params, reject: true });
		const info = call('info'), save = call('save', ['token', 'enabled']);
		const input = (type, placeholder) => E('input', { class: 'fc-input', type, placeholder,
			'aria-label': placeholder, autocomplete: 'off', autocapitalize: 'none', spellcheck: 'false' });
		const token = input('password', _('BotFather token'));
		const pin = input('text', _('Confirmation code'));
		const enabled = E('input', { type: 'checkbox' });
		const status = E('strong', { role: 'status' }), last = E('p'), admins = E('div');
		const message = E('p', { role: 'alert', class: 'fc-error' });
		const code = E('strong'), candidate = E('p');
		const errors = {
			token: _('Token rejected. Check BotFather.'),
			conflict: _('Disable the webhook or other bot instance.'),
			limit: _('Telegram rate limit. Retrying later.'),
			dns: _('Cannot resolve api.telegram.org.'),
			tls: _('TLS failed. Check router time and certificates.'),
			timeout: _('Connection timed out. Check router proxy settings.'),
			network: _('Telegram is unreachable. Retrying.'),
			api: _('Telegram API error. Retrying.')
		};
		let pending = false, first = true;
		const run = async (fn) => {
			if (pending) return;
			pending = true;
			try {
				if (fn) {
					message.textContent = '';
					const response = await fn();
					if (!response.ok) throw new Error();
					code.textContent = response.code || '';
					pin.value = '';
					first = true;
				}
				const s = await info();
				if (!s.ok) throw new Error();
				if (first) enabled.checked = s.enabled;
				first = false;
				status.textContent = !s.enabled ? _('Disabled') : errors[s.error] ||
					(!s.last ? _('Connecting…') : Date.now()/1000 - s.last > 90 ? _('No recent heartbeat') : '@' + s.name);
				last.textContent = _('Last contact') + ' · ' + (s.last ? new Date(s.last*1000).toLocaleString() : '—');
				if (!s.pairing) code.textContent = '';
				pair.disabled = !s.enabled || !s.name || !!s.error || Date.now()/1000 - s.last > 90;
				confirm.hidden = !s.candidate;
				if (s.candidate) {
					code.textContent = '';
					candidate.textContent = _('Telegram ID') + ' · ' + s.candidate;
				}
				cancel.hidden = !s.candidate && !code.textContent;
				dom.content(admins, s.admins.map(id => E('div', { class: 'fc-section-bar' }, [
					E('strong', [ id ]), button(_('Revoke'), () => run(() => call('remove', ['id'])(id)))
				])));
			} catch {
				message.textContent = fn ? _('Check the token or pairing code and try again.') :
					_('Install family-control-telegram and check LuCI permissions.');
			} finally { pending = false; }
		};
		const pair = button(_('Create code'), () => run(call('pair')));
		const cancel = button(_('Cancel'), () => run(call('cancel')));
		const confirm = E('div', { class: 'fc-tg-stack', hidden: '' }, [ candidate, pin,
			button(_('Confirm administrator'), () => run(() => call('confirm', ['code'])(pin.value.trim())), 'primary') ]);
		const pane = E('section', { class: 'fc-tg', hidden: '' }, [
			E('div', { class: 'fc-tg-stack' }, [
				E('h3', [ _('Connection') ]), status, last,
				E('p', [ _('1. Create a dedicated bot with /newbot in @BotFather. Use HTTPS for LuCI.') ]),
				E('p', [ _('Telegram receives device names, IP addresses and access status. A new token removes all administrators.') ]),
				token, E('label', [ enabled, ' ', _('Enable Telegram') ]),
				button(_('Save and check connection'), () => run(() => {
					const value = token.value.trim();
					token.value = '';
					return save(value, enabled.checked);
				}), 'primary'), message
			]),
			E('div', { class: 'fc-tg-stack' }, [
				E('h3', [ _('Administrators') ]), admins,
				E('p', [ _('2. Send the code to your bot in a private chat within 3 minutes.') ]),
				pair, code,
				E('p', [ _('3. Check the Telegram ID and enter the reply code here.') ]),
				confirm, cancel
			])
		]);
		const children = [...this.root.children].filter(el => el.matches('.fc-stats,.fc-issues,.fc-footer,.fc-toast') || el === this.lists);
		const devices = button(_('Devices'), () => select(false)), telegram = button('Telegram', () => select(true));
		const select = active => {
			pane.hidden = !active;
			devices.setAttribute('aria-pressed', String(!active));
			telegram.setAttribute('aria-pressed', String(active));
			for (const el of children) el.hidden = active;
			if (!active) this.issues.hidden = !this.issues.childElementCount;
			if (active) run();
			else { token.value = pin.value = ''; this.update(null, true); }
		};
		devices.setAttribute('aria-pressed', 'true');
		this.root.querySelector('.fc-header').after(E('nav', { class: 'fc-tabs' }, [ devices, telegram ]), pane);
		const timer = setInterval(() => {
			if (!this.root.isConnected) clearInterval(timer);
			else if (!pane.hidden && !message.textContent) run();
		}, 5000);
	},

	render(data) {
		this.setData(data);
		this.openDetails = new Set();
		this.stats = {};
		try { this.theme = window.localStorage.getItem('family-control-theme'); } catch { /* Optional preference. */ }
		this.scheme = window.matchMedia('(prefers-color-scheme: dark)');
		this.themeButton = E('button', {
			type: 'button', class: 'fc-icon-button fc-theme-toggle',
			click: () => {
				this.theme = this.root.dataset.fcTheme === 'dark' ? 'light' : 'dark';
				try { window.localStorage.setItem('family-control-theme', this.theme); } catch { /* Optional preference. */ }
				this.syncTheme();
			}
		});
		this.managedSearch = E('input', {
			type: 'search', class: 'fc-input fc-managed-search',
			placeholder: _('Search devices'), 'aria-label': _('Search managed devices'),
			input: () => this.drawManaged()
		});
		this.discoverySearch = E('input', {
			type: 'search', class: 'fc-input fc-discovery-search',
			placeholder: _('Name, IP or MAC'), 'aria-label': _('Search discovered devices'),
			input: () => this.drawDiscovery()
		});
		this.feedback = E('p', { class: 'fc-toast', role: 'status' });
		this.issues = E('div', { class: 'fc-issues', role: 'alert', hidden: '' });
		this.managedGrid = E('div', { class: 'fc-grid' });
		this.discoveredList = E('div', { class: 'fc-discovered-list' });
		this.discoveryCount = E('span', { class: 'fc-count' });
		this.version = E('small', { class: 'fc-version' });
		const stats = [
			[ 'discovered', _('Discovered'), 'network' ],
			[ 'managed', _('Managed'), 'shield' ],
			[ 'blocked', _('Blocked'), 'pause' ]
		].map(([ key, label, symbol ]) => E('div', { class: 'fc-stat fc-stat-' + key }, [
			E('span', { class: 'fc-stat-icon' }, [ icon(symbol) ]),
			this.stats[key] = E('strong'),
			E('span', { class: 'fc-stat-label' }, [ label ])
		]));
		this.lists = E('div', [
			E('section', { class: 'fc-section', 'aria-labelledby': 'fc-managed' }, [
				E('div', { class: 'fc-section-bar' }, [
					E('h3', { id: 'fc-managed' }, [ _('My devices') ]),
					E('div', { class: 'fc-search' }, [ icon('search'), this.managedSearch ])
				]),
				this.managedGrid
			]),
			E('details', { class: 'fc-other' }, [
				E('summary', [
					E('span', { class: 'fc-discovery-label' }, [
						icon('network'), E('strong', [ _('Discovered devices') ]), this.discoveryCount
					]),
					icon('chevron')
				]),
				E('div', { class: 'fc-discovery-body' }, [
					E('div', { class: 'fc-search' }, [ icon('search'), this.discoverySearch ]),
					this.discoveredList
				])
			])
		]);
		const footer = [ this.version ];
		if (this.writable) {
			footer.unshift(button(_('Unblock all'), () => modal(this.root.dataset.fcTheme, _('Unblock all devices?'), [
				E('p', [ _('This restores internet access for all managed devices and cancels their timers.') ])
			], _('Unblock all'), () => {
				ui.hideModal();
				this.update(api.unblockAll);
			}, 'primary'), null, 'unlock'));
		}
		const reload = button(_('Refresh'), () => this.update(null, true), null, 'refresh');
		footer.splice(footer.length - 1, 0, reload);
		this.root = E('div', { class: 'fc-dashboard', click: event => {
			for (const menu of this.root.querySelectorAll('.fc-action-menu[open]')) {
				if (!menu.contains(event.target))
					menu.open = false;
			}
		} }, [
			E('link', { rel: 'stylesheet', href: L.resource('family-control/dashboard.css') + '?v=0.3.0' }),
			E('div', { class: 'fc-header' }, [
				E('div', { class: 'fc-brand' }, [
					E('span', { class: 'fc-brand-icon' }, [ icon('shield') ]),
					E('div', [
						E('h2', [ _('Family Control') ]),
						E('p', [ _('Internet access management') ])
					])
				]),
				this.themeButton
			]),
			E('div', { class: 'fc-stats', role: 'group', 'aria-label': _('Device statistics') }, stats),
			this.issues,
			this.lists,
			E('footer', { class: 'fc-footer' }, footer),
			this.feedback
		]);
		this.syncTheme();
		this.draw();
		if (this.writable) this.telegram();
		const updateTheme = () => { if (!this.theme) this.syncTheme(); };
		const observer = new MutationObserver(updateTheme);
		observer.observe(document.documentElement, { attributes: true, attributeFilter: [ 'data-darkmode' ] });
		this.scheme.addEventListener('change', updateTheme);
		const timer = window.setInterval(() => {
			if (this.root.isConnected) {
				this.tick();
				return;
			}
			window.clearInterval(timer);
			window.clearTimeout(this.toastTimer);
			observer.disconnect();
			this.scheme.removeEventListener('change', updateTheme);
		}, 1000);
		return this.root;
	}
});
