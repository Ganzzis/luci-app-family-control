// Disposable OpenWrt only. Use synthetic identities, temporary credentials and real ubus.
const fs = require('fs'), bus = require('ubus').connect(null, 15000);
function rpc(method, args) {
	return bus.call('family-telegram', method, args || {});
}
function check(value, label) { if (!value) die(label); }
check(!rpc('save', { enabled:true, token:'invalid' }).ok, 'bad token');
let fake = '123456:' + hexenc(fs.open('/dev/urandom').read(18));
check(rpc('save', { enabled:true, token:fake }).ok, 'save');
check(fs.stat('/etc/family-telegram/key').mode == 0600, 'file mode');
check(index(sprintf('%J', rpc('info')), fake) < 0, 'redaction');
let generation = json(fs.readfile('/etc/family-telegram/key')).generation, session;
function relay(data) {
	data.generation = generation;
	data.session = session;
	return rpc('worker', { data:sprintf('%J',data) });
}
function boot() {
	session = relay({ event:'boot' }).session;
	check(session, 'session');
	relay({ event:'link', name:'fixture_bot' });
}
let seq = 0, uid = 4000000000001;
function send(text, cb, who, chat, age) {
	let from = { id:who || uid };
	let msg = { date:time()-(age||0), message_id:1, chat:{ type:chat || 'private', id:uid }, from, text };
	let u = { update_id:++seq };
	if (cb != null) u.callback_query = { from, message:msg, data:cb };
	else u.message = msg;
	return relay({ update:u });
}
function key(r, i, j) { return r?.reply_markup?.inline_keyboard?.[i]?.[j || 0]?.callback_data; }
function tap(r, i, j) {
	let data = key(r,i,j);
	check(data, 'missing button ' + i);
	return send('',data);
}
boot();
check(!send('/start').text, 'first visitor');
let code = rpc('pair').code;
for (let i=0;i<5;i++) send('aaaaaaaaaaaa');
check(!send(code).text, 'attempts');
code = rpc('pair').code;
check(!send(code,null,null,'group').text, 'group pairing');
let response = send(code);
check(response.text && !send(code).text && !send('/menu').text, 'one time');
check(rpc('confirm',{code:substr(response.text,-8)}).ok, 'confirmation');
check(!send('/start',null,1).text && !send('/menu',null,null,'group').text && !send('/status',null,null,null,70).text, 'auth');
let list = send('/status');
check(key(list,0), 'list');
print(list.text, '\n');
let buttons = tap(list,0);
check(!send('',key(buttons,1),2).text, 'foreign callback');
check(send('', 'bad').alert, 'invalid');
let blocked = tap(buttons,1);
check(index(blocked.text,'Бессрочно') >= 0, 'permanent');
seq--;
check(!tap(buttons,1).text && tap(buttons,1).alert, 'duplicate');
list = tap(tap(blocked,0),0);
check(index(list.text,'Доступ открыт') >= 0, 'cancel');
for (let i=0;i<4;i++) {
	list = tap(tap(list,0),2,i);
	check(index(list.text,'' + [15,30,60,120][i] + ' мин') >= 0, 'timer');
}
tap(tap(list,0),3);
check(send('10081').text && !send('1;id').reply_markup, 'custom validation');
list = send('27');
check(list.message_id == 1 && index(list.text,'27 мин') >= 0, 'custom');
let confirm = tap(list,2);
check(index(confirm.text,'Снять') >= 0, 'confirm all');
list = tap(confirm,0);
check(index(list.text,'Доступ открыт') >= 0, 'all');
if (ARGV[0] == 'real') {
	let old = tap(list,0);
	check(bus.call('family-control','setBlocked',{mac:'02:00:00:00:00:01',blocked:true}).ok,'LuCI');
	check(index(tap(old,0).text,'изменилось') >= 0, 'stale state');
	check(bus.call('family-control','status',{}).devices[0].blocked, 'shared state');
}
boot();
check(tap(list,0).alert && send('/help').text, 'restart');
check(rpc('remove',{id:''+uid}).ok && !send('/menu').text, 'revocation');
print('Telegram broker tests passed\n');
