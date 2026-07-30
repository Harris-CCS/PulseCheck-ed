// Adds the required event handlers to all elements
// having 'picis_button' as class name. Call this
// function during the loading of the page.
// Requires the prototype.js library!


var buttonClass = 'picis_button';
var buttonNormal = '_normal';
var buttonPressed = '_pressed';
var sep = ' ';

function initPicisButtons() {
	var list = document.getElementsByClassName(buttonClass);

	for(var i=0;i<list.length;i++) {
		list[i].onmousedown=onMouseDown;
		list[i].onmouseup=onMouseUp;
		list[i].onmouseout=onMouseUp;
	}
}

function onMouseDown() {
	var arrOfCls = this.className.split(sep);
	for(var j=0;j<arrOfCls.length;j++) {
		arrOfCls[j]=arrOfCls[j].replace(buttonNormal,buttonPressed);
	}
	this.className=arrOfCls.join(sep);
}

function onMouseUp() {
	var arrOfCls = this.className.split(sep);	
	for(var j=0;j<arrOfCls.length;j++) {
		arrOfCls[j]=arrOfCls[j].replace(buttonPressed,buttonNormal);
	}
	this.className=arrOfCls.join(sep);
}