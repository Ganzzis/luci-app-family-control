'use strict';
'require view';
'require rpc';
'require ui';
'require dom';

const status = rpc.declare({ object: 'family-control', method: 'status' });
const discover = rpc.declare({ object: 'family-control', method: 'discover' });
const enroll = rpc.declare({ object: 'family-control', method: 'enroll', params: [ 'mac', 'alias' ] });
const setBlocked = rpc.declare({ object: 'family-control', method: 'setBlocked', params: [ 'mac', 'blocked' ] });
const unblockAll = rpc.declare({ object: 'family-control', method: 'unblockAll' });

const errors = {
	input: _('Enter a valid device MAC and a short name.'),
	config: _('Could not read or save Family Control settings.'),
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
	return errors[code] || _('Could not contact Family Control.');
}

function safeCall(call) {
	return call().catch(() => ({ ok: false }));
}

function button(label, handler, className) {
	return E('button', {
		type: 'button',
		class: 'btn cbi-button ' + (className || 'cbi-button-neutral'),
		click: handler
	}, [ label ]);
}

function mergeDevices(saved, observations) {
	const devices = new Map(saved.map(item => [ item.mac, {
		mac: item.mac, alias: item.alias, blocked: item.blocked, addresses: new Set()
	} ]));
	for (const item of observations) {
		if (!devices.has(item.mac))
			devices.set(item.mac, { mac: item.mac, addresses: new Set() });

		const device = devices.get(item.mac);
		if (item.address)
			device.addresses.add(item.address);
		if (item.hostname)
			device.hostname = item.hostname;
		if (Number.isInteger(item.lastSeenAgo))
			device.lastSeenAgo = Math.min(device.lastSeenAgo ?? Infinity, item.lastSeenAgo);
	}
	return Array.from(devices.values()).sort((a, b) => a.mac.localeCompare(b.mac));
}

return view.extend({
	handleSaveApply: null,
	handleSave: null,
	handleReset: null,

	load() {
		return Promise.all([ safeCall(status), safeCall(discover) ]);
	},

	async update(call) {
		if (this.pending)
			return;

		this.pending = true;
		this.panel.setAttribute('aria-busy', 'true');
		this.panel.querySelectorAll('button').forEach(element => { element.disabled = true; });
		try {
			const result = await safeCall(call);
			this.feedback.textContent = result.ok ? (result.refresh ? '' : _('Saved.')) : message(result.error);
			dom.content(this.panel, this.draw(await this.load()));
		} finally {
			this.panel.removeAttribute('aria-busy');
			this.pending = false;
		}
	},

	edit(device) {
		const input = E('input', {
			id: 'family-control-alias',
			type: 'text',
			class: 'cbi-input-text',
			maxlength: 96,
			value: device.alias ?? device.hostname ?? ''
		});
		const error = E('p', { role: 'alert' });
		ui.showModal(device.alias === undefined ? _('Enroll device') : _('Rename device'), [
			E('p', [ device.mac ]),
			E('label', { for: 'family-control-alias' }, [ _('Device name') ]),
			E('div', [ input ]),
			error,
			E('div', { class: 'right' }, [
				button(_('Cancel'), () => ui.hideModal()),
				button(_('Save'), () => {
					const alias = input.value.trim();
					if (!alias || new TextEncoder().encode(alias).length > 96) {
						error.textContent = message('input');
						return;
					}
					ui.hideModal();
					return this.update(() => enroll(device.mac, alias));
				}, 'cbi-button-positive')
			])
		]);
		input.focus();
	},

	draw(data) {
		const [ state, found ] = data;
		const canWrite = !!L.hasViewPermission();
		const health = state.ok ? state.health : state.error;
		const cards = mergeDevices(state.devices || [], found.observations || []).map(device => {
			const managed = device.alias !== undefined;
			const title = device.alias || device.hostname || device.mac;
			const controls = [];
			if (canWrite && state.ok) {
				controls.push(button(managed ? _('Rename') : _('Enroll'), () => this.edit(device)));
				if (managed)
					controls.push(button(device.blocked ? _('Restore internet') : _('Block internet'),
						() => this.update(() => setBlocked(device.mac, !device.blocked)),
						device.blocked ? 'cbi-button-positive' : 'cbi-button-negative'));
			}

			let access = _('Discovered');
			if (managed)
				access = device.blocked
					? (health ? _('Block saved, enforcement unverified') : _('WAN block active'))
					: _('No Family Control block');

			const lastSeen = device.lastSeenAgo == null ? '' : E('p', [
				_('Last confirmed online'), ' · ',
				new Date(Date.now() - device.lastSeenAgo * 1000).toLocaleString(document.documentElement.lang || undefined)
			]);

			return E('section', { class: 'cbi-section', style: 'min-width:0; overflow-wrap:anywhere' }, [
				E('h3', [ title ]),
				E('p', [ device.mac, device.hostname && device.hostname !== title ? ' · ' + device.hostname : '' ]),
				E('p', [ Array.from(device.addresses).join(', ') || _('No address observed') ]),
				lastSeen,
				E('p', [ access ]),
				E('div', { style: 'display:flex; flex-wrap:wrap; gap:.5rem' }, controls)
			]);
		});

		const actions = [ button(_('Refresh'), () => this.update(() => Promise.resolve({ ok: true, refresh: true }))) ];
		if (canWrite)
			actions.push(button(_('Unblock all'), () => this.update(unblockAll), 'cbi-button-positive'));

		return [
			E('div', { style: 'display:flex; flex-wrap:wrap; gap:.5rem' }, actions),
			health || !state.ok ? E('p', { role: 'alert' }, [ message(health) ]) : '',
			!found.ok ? E('p', [ _('Discovery unavailable.'), ' ', message(found.error) ]) : '',
			!cards.length && found.ok && state.ok ? E('p', [ _('No devices found.') ]) : '',
			E('div', { style: 'display:grid; grid-template-columns:repeat(auto-fit,minmax(min(100%,18rem),1fr)); gap:1rem' }, cards)
		];
	},

	render(data) {
		this.feedback = E('p', { role: 'status' });
		this.panel = E('div', this.draw(data));
		return E('div', [
			E('h2', [ _('Family Control') ]),
			E('p', [ _('Verify the device MAC before enrolling it. Private MAC changes and alternate routes can bypass blocking.') ]),
			this.feedback,
			this.panel
		]);
	}
});
