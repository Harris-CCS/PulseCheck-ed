function startMeter() {
	(new Image()).src = '/pm.x?t0=' + _getCurrTime();
}

function stopMeter(r0) {
	(new Image()).src = '/pm.x?t1=' + _getCurrTime() + '&r0=' + r0 / 1000;
}

function _getCurrTime(){
	return (new Date()).getTime() / 1000;
}