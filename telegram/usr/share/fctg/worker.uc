// Runs as fctg. No token in argv, environment, ubus, error messages or URLs on disk.
const fs = require('fs'), bus = require('ubus').connect(null, 12000);
const key = json(fs.readfile('/etc/family-telegram/key'));
if (type(key.token) != "string" || !match(key.token, /^[0-9]{5,16}:[a-zA-Z0-9_-]{30,64}$/)) exit(1);
let session, offset, identity, retry = 2, paused = 0;
function broker(data) {
	data.generation = key.generation;
	data.session = session;
	let result = bus.call('family-telegram', 'worker', { data: sprintf('%J', data) });
	if (!result || result.stop || result.error) exit(1);
	return result;
}
function api(method, payload) {
	let dir = fs.mkdtemp('/var/run/fctg-http/request.XXXXXX');
	if (!dir || !match(dir, /^\/var\/run\/fctg-http\/request\.[A-Za-z0-9]+$/)) exit(1);
	let body = dir + '/body', out = dir + '/response';
	let data = sprintf('%J', payload);
	if (fs.writefile(body, data) != length(data)) exit(1);
	let curl = fs.popen("curl -q -s --proto '=https' --connect-timeout 8 --max-time " +
		(method == 'getUpdates' ? 42 : 12) + " --max-filesize 262144 -H 'Content-Type: application/json' --data-binary @" +
		body + ' -o ' + out + ' --config - 2>/dev/null', 'w');
	curl.write('url = "https://api.telegram.org/bot' + key.token + '/' + method + '"\n');
	let rc = curl.close(), raw = fs.readfile(out, 262144);
	fs.unlink(body);
	fs.unlink(out);
	fs.rmdir(dir);
	let reply;
	try { if (!rc) reply = json(raw); } catch (e) {}
	if (reply?.ok === true) return reply.result;
	let code = reply?.error_code;
	if (code == 400 && method == 'editMessageText' && index(reply.description, 'message is not modified') >= 0) return true;
	paused = code == 429 ? max(1, int(reply.parameters?.retry_after || 60)) : 0;
	die(code == 429 ? 'limit' : code == 401 || code == 404 ? 'token' :
		code == 409 ? 'conflict' : rc == 60 || rc == 35 ? 'tls' : rc == 6 ? 'dns' :
		rc == 28 ? 'timeout' : code ? 'api' : 'network');
}
function dispatch(u) {
	let cb = u.callback_query, msg = cb ? cb.message : u.message;
	if (msg?.chat?.type != 'private') return;
	let reply = broker({ update: u });
	if (cb && (reply.text || reply.alert))
		api('answerCallbackQuery', { callback_query_id: cb.id, text: reply.alert || '' });
	if (!reply.text) return;
	reply.chat_id = msg.chat.id;
	if (cb) reply.message_id = msg.message_id;
	if (!reply.message_id) delete reply.message_id;
	api(reply.message_id ? 'editMessageText' : 'sendMessage', reply);
}
function poll() {
	if (!identity) identity = api('getMe', {});
	let drain = offset == null;
	let batch = api('getUpdates', {
		offset: drain ? -1 : offset, limit: drain ? 1 : 5, timeout: drain ? 0 : 25,
		allowed_updates: ['message','callback_query']
	});
	if (type(batch) != 'array') die('api');
	broker({ event: 'link', name: identity.username });
	if (drain) offset = 0;
	for (let u in batch) {
		if (type(u.update_id) != 'int' || u.update_id < offset) continue;
		offset = u.update_id + 1;
		if (!drain) dispatch(u);
	}
	if (!drain) retry = 2;
}
session = broker({ event: 'boot' }).session;
while (true) {
	try { poll(); }
	catch (err) {
		let category = err.message;
		if (index(['token','limit','tls','dns','timeout','network','api','conflict'], category) < 0) category = 'network';
		broker({ event: 'link', error: category });
		sleep(1000 * max(paused, retry, category == 'token' ? 300 : 0));
		retry = min(300, retry * 2);
		identity = offset = null;
		paused = 0;
	}
}
