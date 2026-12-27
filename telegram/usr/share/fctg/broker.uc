// Serialized by the rpcd wrapper. Only the worker method is exposed to fctg.
const fs = require('fs'), dir = '/etc/family-telegram/', ram = '/var/run/fctg/';
const now = time(), tick = int(split(fs.readfile('/proc/uptime'), '.')[0]);
function read(path, fallback) {
	return fs.stat(path) ? json(fs.readfile(path)) : fallback;
}
function write(path, obj, key) {
	let buf = sprintf('%J', obj), tmp = path + '.new';
	fs.unlink(tmp);
	if (fs.writefile(tmp, buf) != length(buf) ||
	    (key && !fs.chown(tmp, 'fctg', 'fctg')) || !fs.rename(tmp, path))
		die('storage');
}
function nonce(n) {
	let f = fs.open('/dev/urandom'), bytes = f.read(n);
	f.close();
	if (length(bytes) != n) die('entropy');
	return hexenc(bytes);
}
let cfg = read(dir + 'config', { admins: [], enabled: false });
let state = read(ram + 'state', { menus: {} });
function persist() { write(ram + 'state', state); }
function commit() { write(dir + 'config', cfg); }
function pairing(id, text) {
	let p = state.pair;
	if (!p || tick >= p.until || p.id || !match(text, /^[a-f0-9]{12}$/)) return;
	if (p.code !== text) {
		if (--p.tries <= 0) delete state.pair;
		persist();
		return;
	}
	delete p.code;
	p.id = id;
	p.pin = nonce(4);
	persist();
	return { text: 'Введите этот код в LuCI для подтверждения: ' + p.pin };
}
function backend(args) {
	let pipe = fs.popen('/usr/sbin/family-control ' + args + ' 2>/dev/null');
	let out = pipe.read('all');
	pipe.close();
	return json(out);
}
function button(label, data) {
	return { text: label, callback_data: data };
}
function snapshot(devices) {
	// UCI replaces the file on commit. Avoid comparing a countdown across second boundaries.
	let file = fs.stat('/etc/config/family_control');
	return sprintf('%J', [ file?.inode, file?.mtime,
		map(devices, d => [d.mac, d.alias, d.blocked, !!d.remaining, d.waitingForClock]) ]);
}
function menu(id, text, cb, messageId) {
	let old = state.menus[id], action = 'list', index = 0, page = 0, minutes;
	let notice = '';
	if (cb != null) {
		let parts = split(cb, ':');
		if (!old || old.until <= tick || parts[0] !== old.key || global.index(old.allowed, cb) < 0)
			return { alert: 'Кнопка устарела. Отправьте /menu.' };
		action = parts[1];
		index = int(parts[2] || 0);
		page = old.page;
	}
	else if (text == '/help') notice = 'Выберите устройство для управления доступом. /menu — меню, /status — состояние.\n';
	else if (global.index(['/menu','/start','/status'], text) < 0) {
		if (!old?.custom || old.until <= tick) return;
		if (!match(text, /^[1-9][0-9]{0,4}$/) || int(text) > 10080)
			return { text: 'Введите от 1 до 10080 минут.' };
		index = old.custom.index;
		page = old.page;
		minutes = int(text);
		action = 'timer';
	}
	// Invalidate the entire keyboard before dispatch, including on uncertain outcomes.
	delete state.menus[id];
	persist();
	let status = backend('status'), devices = status.devices;
	if (!status.ok) die('status');
	if (action != 'list' && old.revision !== snapshot(devices)) {
		action = 'list';
		notice = 'Состояние изменилось. Выберите действие заново.\n';
	}
	let d = devices[index], cmd;
	if (action == 'all') cmd = 'unblock-all';
	else if (global.index(['on','off','timer','15','30','60','120'], action) >= 0) {
		if (length(d.mac) != 17 || !match(d.mac, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/)) die('mac');
		cmd = action == 'on' || action == 'off'
			? 'set-blocked ' + d.mac + (action == 'on' ? ' 0' : ' 1')
			: 'block-for ' + d.mac + ' ' + ((minutes || int(action)) * 60);
	}
	if (cmd) {
		let result = backend(cmd);
		status = backend('status');
		devices = status.devices;
		let current = filter(devices, v => v.mac == d?.mac)[0];
		let ok = action == 'all' ? !length(filter(devices, v => v.blocked))
			: current && current.blocked == (action != 'on');
		notice = result.ok && status.ok && !status.health && ok ? '✅ Готово\n' : '⚠️ Проверьте результат в LuCI.\n';
		action = 'list';
	}
	if (status.health) notice += '⚠️ Правила не подтверждены. Проверьте LuCI.\n';
	let m = { key: nonce(12), allowed: [], until: tick + 300, revision: snapshot(devices), page };
	function btn(label, op) {
		let data = m.key + ':' + op;
		push(m.allowed, data);
		return button(label, data);
	}
	let rows = [], body = '🛡 Family Control\n' + notice;
	if (action == 'ask') {
		body += 'Снять все блокировки и отменить таймеры?';
		push(rows, [btn('Да, снять все', 'all'), btn('Отмена', 'list')]);
	}
	else if (action == 'device' || action == 'custom') {
		body += d.alias || ('Устройство ' + (index + 1));
		if (action == 'custom') {
			m.custom = { index, messageId };
			body += '\nВведите время блокировки в минутах (1–10080).';
		}
		else {
			push(rows, [btn('🟢 Разблокировать', 'on:' + index)], [btn('🔴 Бессрочно', 'off:' + index)],
				map([15,30,60,120], n => btn(n + ' мин', n + ':' + index)),
				[btn('Другое время', 'custom:' + index)]);
		}
		push(rows, [btn('‹ К списку', 'list')]);
	}
	else {
		let observations = backend('discover').observations || [];
		m.page = min(action == 'page' ? index : page, max(0, int((length(devices)-1)/6)));
		if (!length(devices)) body += 'Добавьте устройства в LuCI.';
		for (let i = m.page*6; i < min(length(devices), m.page*6+6); i++) {
			let v = devices[i], label = v.alias || ('Устройство ' + (i+1));
			let ip = filter(observations, o => o.mac == v.mac)[0]?.address;
			let info = v.waitingForClock ? 'Ожидание часов' : !v.blocked ? '🟢 Доступ открыт'
				: v.remaining ? '🔴 ' + int((v.remaining+59)/60) + ' мин' : '🔴 Бессрочно';
			body += '\n' + label + (ip ? ' · ' + ip : '') + '\n' + info + '\n';
			push(rows, [btn(label, 'device:' + i)]);
		}
		let nav = [];
		if (m.page) push(nav, btn('‹', 'page:' + (m.page-1)));
		if (length(devices) > (m.page+1)*6) push(nav, btn('›', 'page:' + (m.page+1)));
		push(nav, btn('Обновить', 'list'));
		push(rows, nav, [btn('Снять все блокировки', 'ask')]);
	}
	state.menus[id] = m;
	persist();
	return { message_id: minutes ? old.custom.messageId : null, text: body, reply_markup: { inline_keyboard: rows } };
}
function relay(q) {
	if (!cfg.enabled || cfg.generation !== q.generation) return { stop: true };
	if (q.event == 'boot') {
		state = { menus: {}, session: nonce(16) };
		persist();
		return { session: state.session };
	}
	if (!state.session || q.session !== state.session) return { stop: true };
	if (q.event == 'link') {
		state.error = q.error;
		if (q.error) { state.menus = {}; delete state.pair; }
		else state.last = now;
		if (q.name && match(q.name, /^[A-Za-z0-9_]{1,64}$/)) state.name = q.name;
		persist();
		return {};
	}
	let u = q.update, cb = u.callback_query, msg = cb ? cb.message : u.message;
	let uid = (cb || msg)?.from?.id;
	if ((cb || msg)?.from?.is_bot || type(uid) != 'int' || uid <= 0 || msg?.chat?.type !== 'private' ||
	    uid !== msg.chat.id || type(u.update_id) != 'int' || u.update_id <= (state.seen ?? -1)) return {};
	state.seen = u.update_id;
	persist();
	let id = '' + uid, text = msg.text;
	if (cb) {
		if (type(cb.data) != 'string' || length(cb.data) > 64 || type(msg.message_id) != 'int' || cb.inline_message_id) return {};
	}
	else if (type(text) != 'string' || type(msg.date) != 'int' || now-msg.date > 60 || msg.date > now+5) return {};
	if (index(cfg.admins, id) < 0) return cb ? {} : pairing(id, text) || {};
	try { return menu(id, text, cb?.data, msg.message_id) || {}; }
	catch (err) { return { text: 'Не удалось прочитать состояние. Проверьте LuCI и отправьте /menu.' }; }
}
function handle(method, p) {
	switch (method) {
	case 'worker': return relay(json(p.data));
	case 'save':
		if (type(p.enabled) != 'bool' || type(p.token) != 'string') break;
		if (p.token) {
			if (!match(p.token, /^[0-9]{5,16}:[a-zA-Z0-9_-]{30,64}$/)) break;
			cfg.admins = [];
			cfg.generation = nonce(16);
			// A partial replacement must never inherit the previous allowlist.
			cfg.enabled = false;
			commit();
			write(dir+'key', { token: p.token, generation: cfg.generation }, true);
		}
		if (p.enabled && (!cfg.generation || read(dir+'key', {})?.generation !== cfg.generation)) break;
		cfg.enabled = p.enabled;
		commit();
		fs.unlink(ram+'state');
		if (system('/etc/init.d/family-telegram restart 9>&- >/dev/null 2>&1') != 0) return { error: 'service' };
		return { ok: true };
	case 'info':
		return { ok: true, enabled: cfg.enabled, admins: cfg.admins, name: state.name,
			pairing: state.pair?.until > tick, last: state.last, error: state.error, candidate: state.pair?.until > tick ? state.pair.id : null };
	case 'pair':
		if (!cfg.enabled || !state.name || state.error || now - state.last > 90 || length(cfg.admins) >= 16) break;
		state.pair = { code: nonce(6), until: tick+180, tries: 5 };
		persist();
		return { ok: true, code: state.pair.code };
	case 'cancel':
		delete state.pair;
		persist();
		return { ok: true };
	case 'confirm':
		let pair = state.pair;
		delete state.pair;
		persist();
		if (!pair?.id || tick >= pair.until || p.code !== pair.pin) break;
		push(cfg.admins, pair.id);
		commit();
		return { ok: true };
	case 'remove':
		if (index(cfg.admins, p.id) < 0) break;
		cfg.admins = filter(cfg.admins, id => id !== p.id);
		delete state.menus[p.id];
		persist();
		commit();
		return { ok: true };
	}
	return { error: 'input' };
}
try { print(sprintf('%J', handle(ARGV[0], json(fs.stdin.read('all') || '{}')))); }
catch (err) { print('{"error":"internal"}'); }
