// Purpose: load.js is used to load javascript and css files.
//            It will ensure that each file loaded with these methods will load only once.
// Functions: loadJS
//            loadCSS
//            queueJS
//            queueOnload
//            loadJSfiles
//            globalEval
//            _loadFile
//            _header
//            _setParam
//            _scriptState
//            _scriptLoaded

// _load_data is used to hold the data for load.js
var _load_data = {
	'files'   : {},
	'myOnload': [],
	'loaded'  : false,
  'param'   : '',
	'headElem': null,
	'prototype': {
		'js' : {
			'tag'  : 'script',
			'close': true,
			'state': 'requested',
			'set'  : {
				'name': 'file',
				'type': 'text/javascript',
				'src' : 'file',
				'charset' : 'utf-8'
			}
		},
		'css': {
			'tag'  : 'link',
			'state': 'loaded',
			'set'  : {
				'name': 'file',
				'type': 'text/css',
				'href': 'file',
				'rel' : 'stylesheet'
			}
		}
	}
};


// Function: loadJS
// Purpose:  Load a javascript file
// Params:   file: filename
//           async: asyncronous call or not (default: false)
function loadJS(file,async) {
	_loadFile(file,'js',async);
}

// Function: loadCSS
// Purpose:  Load a css file
// Params:   file: filename
function loadCSS(file) {
	_loadFile(file,'css');
}

// Function: queueJS
// Purpose:  Queue a js file to load after page has loaded
// Params:   file: filename
function queueJS(file) {
	file = "/"+file.replace(/^\//,'');
	if (typeof _load_data.files[file] == "undefined") {
		_load_data.files[file] = 'queued';
	}
}

// Function: queueOnload
// Purpose:  Queue javascript to run after page and queued js files are loaded
// Params:   script: javascript as text
function queueOnload(script) {
	_load_data.myOnload.push(script);
}

// Function: loadJSfiles
// Purpose:  Load all javascript files that have been queued for load
// Params:   None
function loadJSfiles() {
	for (var file in _load_data.files) {
		if (file.match(/\.js$/)) {
			loadJS(file,true);
		}
	}
	_scriptLoaded('default');
}

// Function: globalEval
// Purpose:  Eval does not run on the global context, this function will
// Params:   jsText: text to be executed
function globalEval(jsText) {
	if (window.execScript) {
		window.execScript(jsText);
		return;
	}
	var fn = function() {
		window.eval.call(window,jsText);
	};
	fn();
}

// Function: _loadFile
// Purpose:  Load a javascript or css file
// Params:   file: filename
//           type: js or css
//           async: asyncronous call or not (default: false)
function _loadFile(file,type,async) {
	file = "/"+file.replace(/^\//,'');
	if (typeof _load_data.files[file] == 'undefined' || _load_data.files[file] == 'queued') {
		var prototype = _load_data.prototype[type];
		if (prototype) {
			if (type == 'js' && _load_data.loaded && typeof sendRequest == 'function') {
				sendRequest(file+"?"+_load_data.param,{async:false,handler:globalEval,type:'javascript'});
				_load_data.files[file] = 'loaded';
			}
			else {
				if (_load_data.loaded || type == 'css') {
					async = true;
				}
				var elem = (async) ? document.createElement(prototype.tag) : ['<'+prototype.tag];
				for (var att in prototype.set) {
					var val = prototype.set[att];
					if (val == 'file') {
            val = file+"?"+_load_data.param;
          }
					if (async) {
						elem[att] = val;
					}
					else if (typeof val == 'string') {
						elem.push(att+'="'+val+'"');
					}
				}
				if (async) {
					_load_data.files[file] = prototype.state;
					_header().appendChild(elem);
				}
				else {
					elem.push((prototype.close) ? '></'+prototype.tag+'>' : '>');
					document.write(elem.join(' '));
					_load_data.files[file] = 'loaded';
				}
			}
		}
	}
}

// Function: _header
// Purpose:  retrieve, store and return the html head
// Params:   none
// Returns:  head dom element
function _header() {
	if (!_load_data.headElem) {
		_load_data.headElem = document.getElementsByTagName("head")[0];
	}
	return _load_data.headElem;
}

// Function: _setParam
// Purpose:  set param value to bust cache
// Params:   none
function _setParam() {
  var scripts = document.getElementsByTagName('script');
  var thisScript = scripts[scripts.length-1];
  _load_data.param = thisScript.src.replace(/^[^\?]+\??/,'');
}

// Function: _scriptState
// Purpose:  Used to check if the script has finished loading
// Params:   none ('this' refers to the script dom element)
function _scriptState() {
	if (this.readyState == 'complete' || this.readyState == 'loaded') {
		_scriptLoaded(this.name);
	}
}
_load_data.prototype.js.set.onreadystatechange = _scriptState;

// Function: _scriptLoaded
// Purpose:  Flags the file as loaded and runs the onload functions if all js files have been loaded
// Params:   name: javascript filename (only if called as a function)
//           or 'this' if attached to the script dom element
function _scriptLoaded(name) {
	if (typeof name != 'string') {
		var file = /https?:\/\/[^\/]+\/(.*)$/.exec(name.target.src);
		name = file[1];
	}
  name = "/"+name.replace(/^\//, "").replace(/\?.*$/, "");
	_load_data.files[name] = 'loaded';
	for (var file in _load_data.files) {
		if (file.match(/\.js$/) && _load_data.files[file] != 'loaded') {
			return;
		}
	}
	_load_data.loaded = true;
	var runme = new Function(_load_data.myOnload.join(';'));
	_load_data.myOnload = [];
	runme();
}

_setParam();
_load_data.prototype.js.set.onload = _scriptLoaded;
