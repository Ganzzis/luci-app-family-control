import { connect } from 'ubus';
import * as loop from 'uloop';

loop.init();
const bus = connect();
bus.publish('system', {
	board: { call: () => ({
		hostname: 'OpenWrt',
		model: 'LuCI test fixture',
		release: { description: 'OpenWrt 25.12 test fixture' }
	}) },
	info: { call: () => ({ uptime: 60 }) }
});
loop.run();
