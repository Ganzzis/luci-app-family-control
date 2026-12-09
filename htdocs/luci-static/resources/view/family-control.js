'use strict';
'require view';
'require rpc';
'require ui';
'require dom';

const api = {};
for (const [ method, params ] of Object.entries({
	status: [], discover: [], enroll: [ 'mac', 'alias', 'icon' ],
	setBlocked: [ 'mac', 'blocked' ], blockFor: [ 'mac', 'seconds' ], unblockAll: []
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
		class: 'btn fc-button fc-' + (variant || 'secondary'),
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
	}
	return Array.from(devices.values()).sort((a, b) =>
		Number(!!b.managed) - Number(!!a.managed) || a.title.localeCompare(b.title) || a.mac.localeCompare(b.mac));
}

function countdown(seconds) {
	return [ Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60 ]
		.map(value => String(value).padStart(2, '0')).join(':');
}

function modalActions(label, variant) {
	return E('div', { class: 'fc-modal-actions' }, [
		button(_('Cancel'), () => ui.hideModal()),
		E('button', { type: 'submit', class: 'btn fc-button fc-' + variant }, [ label ])
	]);
}

function modal(title, content, actionLabel, onSubmit, variant) {
	const error = E('p', { class: 'fc-field-error', role: 'alert' });
	const form = E('form', {
		class: 'fc-modal',
		submit: event => {
			event.preventDefault();
			error.textContent = onSubmit() || '';
		}
	}, [ ...content, error, modalActions(actionLabel, variant || 'primary') ]);
	ui.showModal(title, [ form ]);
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

	async update(call, refresh = false) {
		if (this.pending)
			return;
		const focused = document.activeElement?.closest('[data-fc-focus]')?.getAttribute('data-fc-focus');
		this.pending = true;
		this.root.setAttribute('aria-busy', 'true');
		this.root.querySelectorAll('button:not(:disabled)').forEach(element => {
			element.disabled = true;
			element.setAttribute('data-fc-busy', '');
		});
		try {
			const result = refresh ? null : await safeCall(call);
			this.feedback.textContent = !result ? '' : result.ok ? _('Saved.') : message(result.error);
			this.feedback.classList.toggle('fc-error', !!result && !result.ok);
			this.setData(await this.load());
			this.draw();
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

	edit(device) {
		const input = E('input', {
			id: 'fc-alias', type: 'text', class: 'cbi-input-text fc-input',
			maxlength: 96, required: '', value: device.alias ?? device.hostname ?? ''
		});
		const kinds = Object.entries(icons).map(([ key, label ]) =>
			E('label', { class: 'fc-choice fc-icon-choice' }, [
				E('input', { type: 'radio', name: 'fc-device-icon', value: key, checked: device.icon === key ? '' : null }),
				E('span', [ icon(key), E('span', [ label ]) ])
			]));
		modal(device.managed ? _('Edit device') : _('Add device to controls'), [
			E('label', { class: 'fc-label', for: 'fc-alias' }, [ _('Device name') ]),
			input,
			E('fieldset', [
				E('legend', [ _('Device icon') ]),
				E('div', { class: 'fc-choices fc-icon-choices' }, kinds)
			])
		], _('Save'), () => {
			const alias = input.value.trim();
			if (!alias || new TextEncoder().encode(alias).length > 96)
				return message('input');

			const choice = input.form.querySelector('input[name="fc-device-icon"]:checked');
			ui.hideModal();
			this.update(() => api.enroll(device.mac, alias, choice.value));
		});
		input.focus();
	},

	block(device) {
		const duration = E('input', {
			id: 'fc-minutes', type: 'number', class: 'cbi-input-text fc-input',
			min: 1, max: 10080, step: 1, inputmode: 'numeric', disabled: ''
		});
		const custom = E('div', { class: 'fc-custom', hidden: '' }, [
			E('label', { class: 'fc-label', for: 'fc-minutes' }, [ _('Minutes (1–10,080)') ]),
			duration
		]);
		const choices = [
			[ '900', _('15 minutes') ], [ '1800', _('30 minutes') ],
			[ '3600', _('1 hour') ], [ '7200', _('2 hours') ],
			[ 'custom', _('Custom duration') ], [ '0', _('Until turned on') ]
		].map(([ value, label ], index) =>
			E('label', { class: 'fc-choice' }, [
				E('input', {
					type: 'radio', name: 'fc-duration', value, checked: index === 0 ? '' : null,
					change: () => {
						custom.hidden = value !== 'custom';
						duration.disabled = custom.hidden;
						duration.required = !custom.hidden;
						if (!custom.hidden)
							duration.focus();
					}
				}),
				E('span', [ label ])
			]));
		modal(_('Turn off internet'), [
			E('p', { class: 'fc-modal-device' }, [ device.title ]),
			E('fieldset', [
				E('legend', [ _('Block for') ]),
				E('div', { class: 'fc-choices' }, choices),
				custom
			])
		], _('Turn off internet'), () => {
			const value = duration.form.querySelector('input[name="fc-duration"]:checked').value;
			const seconds = value === 'custom' ? duration.valueAsNumber * 60 : Number(value);
			if (!Number.isInteger(seconds) || seconds < 0 || seconds > 604800)
				return message('input');

			ui.hideModal();
			this.update(() => seconds ? api.blockFor(device.mac, seconds) : api.setBlocked(device.mac, true));
		}, 'danger');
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
		if (device.lastSeenAgo != null) {
			fields.push([ _('Last confirmed online'),
				new Date(Date.now() - device.lastSeenAgo * 1000).toLocaleString(document.documentElement.lang || undefined) ]);
		}
		return E('details', {
			class: 'fc-details',
			open: this.openDetails.has(device.mac) ? '' : null,
			toggle: event => {
				if (event.target.open)
					this.openDetails.add(device.mac);
				else
					this.openDetails.delete(device.mac);
			}
		}, [
			E('summary', [ icon('chevron'), _('Device details') ]),
			E('dl', fields.flatMap(([ label, value ]) => [ E('dt', [ label ]), E('dd', [ value ]) ]))
		]);
	},

	card(device) {
		let state = _('Discovered');
		let stateClass = 'neutral';
		if (device.waitingForClock) {
			state = _('Waiting for router time');
		} else if (device.blocked) {
			state = this.state.health ? _('Block unverified') : _('Internet off');
			stateClass = this.state.health ? 'neutral' : 'off';
		} else if (device.managed) {
			state = _('Internet on');
			stateClass = 'on';
		}
		const actions = [];
		if (this.writable && this.state.ok) {
			if (device.managed) {
				const restore = device.blocked || device.waitingForClock;
				const action = button(restore ? _('Turn on internet') : _('Turn off internet'),
					() => restore ? this.update(() => api.setBlocked(device.mac, false)) : this.block(device),
					restore ? 'allow' : 'danger', restore ? 'play' : 'pause');
				action.setAttribute('data-fc-focus', 'access-' + device.mac);
				actions.push(action);
				const edit = button(_('Edit'), () => this.edit(device), null, 'edit');
				edit.setAttribute('aria-label', _('Edit device'));
				edit.setAttribute('data-fc-focus', 'edit-' + device.mac);
				actions.push(edit);
			} else {
				actions.push(button(_('Add device'), () => this.edit(device), null, 'plus'));
			}
		}
		const timing = device.deadline != null ? E('div', { class: 'fc-time', 'data-fc-deadline': device.deadline }, [
			icon('clock'), E('span', [ _('Time remaining') ]), E('span', { class: 'fc-countdown' })
		]) : device.blocked ? E('div', { class: 'fc-time' }, [ icon('clock'), _('Until turned on') ]) : null;
		return E('article', { class: 'fc-card', 'aria-label': device.title }, [
			E('div', { class: 'fc-card-head' }, [
				E('span', { class: 'fc-device-icon' }, [ icon(device.icon) ]),
				E('div', { class: 'fc-card-title' }, [
					E('h4', [ device.title ]),
					E('span', { class: 'fc-state fc-state-' + stateClass }, [ E('span'), state ])
				])
			]),
			timing,
			actions.length ? E('div', { class: 'fc-card-actions' }, actions) : null,
			this.details(device)
		].filter(child => child != null));
	},

	drawLists() {
		const query = this.search.value.trim().toLocaleLowerCase();
		const visible = this.devices.filter(device => [
			device.title, device.hostname, device.mac, ...device.addresses
		].some(value => value?.toLocaleLowerCase().includes(query)));
		const managed = visible.filter(device => device.managed);
		const discovered = visible.filter(device => !device.managed);
		const cards = devices => E('div', { class: 'fc-grid' }, devices.map(device => this.card(device)));
		const managedSection = E('section', { class: 'fc-section', 'aria-labelledby': 'fc-managed' }, [
			E('h3', { id: 'fc-managed' }, [ _('Managed devices') ]),
			managed.length ? cards(managed) : E('p', { class: 'fc-empty' }, [
				query ? _('No managed devices match your search.') : _('Add a device from the discovered list to manage its internet access.')
			])
		]);
		const other = E('details', {
			class: 'fc-other',
			open: query || this.discoveryOpen ? '' : null,
			toggle: event => {
				if (!this.search.value.trim())
					this.discoveryOpen = event.target.open;
			}
		}, [
			E('summary', [
				E('span', [ E('span', [ _('Discovered devices') ]), E('span', { class: 'fc-count' }, [ discovered.length ]) ]),
				icon('chevron')
			]),
			discovered.length ? cards(discovered) : E('p', { class: 'fc-empty' }, [
				query ? _('No discovered devices match your search.') : _('No additional devices found.')
			])
		]);
		dom.content(this.lists, [ managedSection, other ]);
		this.tick(false);
	},

	draw() {
		for (const [ key, count ] of Object.entries({
			discovered: this.devices.filter(device => device.discovered).length,
			managed: this.devices.filter(device => device.managed).length,
			blocked: this.devices.filter(device => device.blocked).length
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
		this.drawLists();
	},

	tick(refresh = true) {
		const now = performance.now();
		for (const element of this.lists.querySelectorAll('[data-fc-deadline]')) {
			const remaining = Math.ceil((Number(element.dataset.fcDeadline) - now) / 1000);
			element.querySelector('.fc-countdown').textContent = countdown(Math.max(0, remaining));
		}
		if (refresh && !this.pending && (now >= this.nextClockCheck ||
			this.devices.some(device => device.deadline != null && device.deadline <= now)))
			return this.update(null, true);
	},

	render(data) {
		this.setData(data);
		this.openDetails = new Set();
		this.stats = {};
		this.search = E('input', {
			type: 'search', class: 'fc-input', placeholder: _('Search by name, IP or MAC'),
			'aria-label': _('Search devices'), input: () => this.drawLists()
		});
		this.feedback = E('p', { class: 'fc-feedback', role: 'status' });
		this.issues = E('div', { class: 'fc-issues', role: 'alert', hidden: '' });
		this.lists = E('div');
		const stats = [
			[ 'discovered', _('On the network'), 'network' ],
			[ 'managed', _('Managed'), 'shield' ],
			[ 'blocked', _('Blocked'), 'pause' ]
		].map(([ key, label, symbol ]) => E('div', { class: 'fc-stat fc-stat-' + key }, [
			E('span', { class: 'fc-stat-icon' }, [ icon(symbol) ]),
			E('div', [
				this.stats[key] = E('strong'),
				E('span', { class: 'fc-stat-label' }, [ label ])
			])
		]));
		const actions = [ button(_('Refresh'), () => this.update(null, true), null, 'refresh') ];
		if (this.writable) {
			actions.push(button(_('Unblock all'), () => modal(_('Unblock all devices?'), [
				E('p', [ _('This restores internet access for all managed devices and cancels their timers.') ])
			], _('Unblock all'), () => {
				ui.hideModal();
				this.update(api.unblockAll);
			}, 'allow'), 'emergency', 'unlock'));
		}
		this.root = E('div', { class: 'fc-dashboard' }, [
			E('link', { rel: 'stylesheet', href: L.resource('family-control/dashboard.css') }),
			E('div', { class: 'fc-header' }, [
				E('div', { class: 'fc-brand' }, [
					E('span', { class: 'fc-brand-icon' }, [ icon('shield') ]),
					E('div', [
						E('h2', [ _('Family Control') ]),
						E('p', [ _('Manage internet access for devices on your network.') ])
					])
				]),
				E('div', { class: 'fc-header-actions' }, actions)
			]),
			E('div', { class: 'fc-stats', role: 'group', 'aria-label': _('Device statistics') }, stats),
			this.issues,
			this.feedback,
			E('div', { class: 'fc-search' }, [ icon('search'), this.search ]),
			this.lists
		]);
		this.draw();
		const timer = window.setInterval(() => {
			if (this.root.isConnected)
				this.tick();
			else
				window.clearInterval(timer);
		}, 1000);
		return this.root;
	}
});
