function btnMouseDown(btn) {
  if (btn.className && btn.className.match(/normal$/)) {
    btn.className = btn.className.replace(/normal$/,'pressed');
  } else if (btn.src) {
    btn.src = btn.src.replace(/1\.gif/,'2.gif');
  }
  if (!btn.onmouseup) {
    btn.onmouseup = btnMouseUp;
    btn.onmouseout = btnMouseUp;
  }
}

function btnMouseUp(btn) {
  if (!btn) {btn=this};
  //this may be the mouse event, so we want the target
  if (btn.target)
    btn = btn.target;

  if (btn.className && btn.className.match(/pressed$/)) {
    btn.className = btn.className.replace(/pressed$/,'normal');
  }
  else if (btn.src) {
    btn.src = btn.src.replace(/2\.gif/,'1.gif');
  }
}

// Toolbar/patient data update
var all_links = [];
var ajax_links = [];
var swappable_links = [];
var patientInfo = {};
var re_ibex = /\$\$([\w\.]+)\$\$/g;
var last_ibex;

// Set the current patient info using an ibex number
function updateCurrentPatient(ibex) {
  if (!patientInfo[ibex]) {
    sendRequest("ibex6z.ibx?mode=replace&p="+ibex, _replaceCurrentPatient);
  } else {
    updatePatient(patientInfo[ibex]);
  }
}

// Set the current patient info using some kind of a hash, and make
// toolbar links patient-specific
function updatePatient(patientData) {
  if (!patientData['IBEX']) {
    return;
  }
  currentPatient = patientData;
  patientInfo[currentPatient['IBEX']] = currentPatient;
  if (!ajax_links.length) {
    _load_links(currentPatient['IBEX']);
  }
  swap_links(ajax_links, currentPatient);
  swap_links(swappable_links, currentPatient);
}

// Set a link to be patient-specific or non-patient specific.
function _linkClass(link, make_patient_specific) {
  var className = link.className;
  if (make_patient_specific) {
    link.className = className.replace(/toolbar_nonpat/, 'toolbar');
  } else {
    link.className = className.replace(/toolbar/, 'toolbar_nonpat');
  }
}

// Store the toolbar links if they have not already been stored
function _load_links(ibex) {
  if (all_links.length) {
    return;
  }

  var tb = document.getElementById('pulsecheck_top_toolbar');
  if(typeof(tb) == "undefined") {
    return false;
  }
  all_links = tb.getElementsByTagName("a");
  for(var i = 0; i < all_links.length; i++) {
    if (typeof(all_links[i].name) == "undefined") {
      continue;
    }
    var orig_url = all_links[i].name;
    if (orig_url == "") {
      orig_url = "" + all_links[i].onclick;
      if (orig_url == "") {
        continue;
      }
      all_links[i].do_onclick = true;
    }
    if (orig_url == "null") {
      continue;
    }
    all_links[i].orig_url = orig_url;

    var var_list = orig_url.match(re_ibex);
    var ajax_needed = false;
    if (var_list) {
      for (var j = 0; j < var_list.length; j++) {
        if (!var_list[j].match(/\$\$IBEX\$\$/)) {
          ajax_needed = true;
          break;
        }
      }
    }
    if (ajax_needed) {
      ajax_links.push(all_links[i]);
    } else {
      swappable_links.push(all_links[i]);
    }
  }
}

// Response handler for patient information request
function _replaceCurrentPatient(data) {
  try {
    var newPatient = eval('(' + data.responseText + ')');
    if (newPatient["IBEX"] == currentPatient["IBEX"]) {
      return;
    }
    updatePatient(newPatient);
  }
  catch (e)  { }
}

// Actually handle the changing of toolbar links for patients
function swap_links(links,hash) {
  last_ibex = hash['IBEX'];
  var rex = {};
  for (var x in hash) {
    rex[x] = new RegExp('\\$\\$' + x.replace(/\./g,'\.') + '\\$\\$','g');
  }
  for (var i = 0; i < links.length; i++) {
    var link = links[i];

    var url = link.orig_url;
    for (var j in hash) {
      url = url.replace(rex[j], hash[j]);
    }
    url = url.replace(re_ibex,"");

    if (link.do_onclick) {
      url = url.replace(/function (anonymous|onclick)?\((event)?\)[\n\s]?\{/g,"").replace(/\}$/,"");
      eval('link.onclick = function(){'+url+'};');
    } else {
      link.href = url;
    }
    if (/^\d+$/.test(last_ibex)) {
      _linkClass(link, true);
    } else {
      _linkClass(link, false);
    }
  }
}

/* Cross-browser "click" event firing
   If toggle is set, will flip checkbox checked/unchecked state,
   otherwise will just check the checkbox. */
function fireClick(elem, toggle) {
  if (typeof(elem) != "object") {
    elem = document.getElementById(elem);
  }
  if (!elem) {
    return;
  }
  if (elem.type && elem.type.toLowerCase() == 'checkbox') {
    elem.checked = (toggle) ? !elem.checked : true;
  }
  if (document.all) {
    elem.fireEvent('onclick');
  } else {
    var changeEvent = document.createEvent("HTMLEvents");
    changeEvent.initEvent("click", false, true);
    elem.dispatchEvent(changeEvent);
  }
}

function maxLength(field, maxChars) {
  if(field.value.length >= maxChars) {
    return false;
  }
}

function maxLengthPaste(field,maxChars) {
  var value = field.value + window.clipboardData.getData('Text');
  if (value.length > maxChars) {
    field.value = value.substr(0, maxChars);
    alert('Text has been truncated to display only '+maxChars+' characters');
    return false;
  }
}

function setTitle(title) {
  document.title = "Picis "+title;
  jQuery("#page_title").html(title);
}

// AJAX functions
// Purpose: Ajax sender function and handler for IBEX::RenderObject.
// Functions: sendRequest
//            ajaxJsonHandler
//            _setAttrib
//            renderObject
//            _getPID
//            _zeroPad
//            _createRequestObject
//            _findElementBy
//            _findElementByClass
//            _getText
var isMSie = /*@cc_on!@*/false;
var ieVersion = !isMSie ? 0 : typeof window.XMLHttpRequest == 'undefined' ? 6 : typeof window.external.AddService == 'undefined' ? 7 : 8;
var ajaxRequests = typeof ajaxRequests != 'undefined' ? ajaxRequests : {};

// Function: sendRequest
// Purpose:  Send an ajax request
// Params:   url: url:
//           opts: handler function
//              or json object containing optional params
//             handler - return and timeout handler (default:ajaxJsonHandler)
//             type - return type expected by handler (default:request object)
//             async - asyncronous call or not (default: true)
//             error - parameter sent to handler when timeout occurs (default:none)
//             timeout - ms to wait before handling error (default:7000ms)
//             method - GET or POST (default:GET unless url length > 1024)
//             content - POST data (only used with method = POST)
//             indicator - updates to run before ajax call (default:none)
// Returns:  none
function sendRequest(url,opts) {
  var pid = _getPID();
  while (ajaxRequests[pid]) {
    pid += 1;
  }

    // defaults
  ajaxRequests[pid] = {
    handler:   ajaxJsonHandler,
    type:      'json',
    async:     true,
    error:     null,
    timeout:   7000,
    method:    'GET',
    content:   null,
    indicator: null
  };
  if (typeof opts == "object") {
    for (var opt in opts) {
      ajaxRequests[pid][opt] = opts[opt];
    }
    if (opts.handler && !opts.type) {
      ajaxRequests[pid].type = null;
    }
  }
  else if (typeof opts != "undefined") {
    ajaxRequests[pid].handler = opts;
    ajaxRequests[pid].type = null;
  }

  ajaxRequests[pid].request = _createRequestObject();

  if (ajaxRequests[pid].request != null) {
    // display to the user something is happening
    if (ajaxRequests[pid].indicator) {
        ajaxJsonHandler(ajaxRequests[pid].indicator);
    }

    // Run this when the ajax request returns
    ajaxRequests[pid].request.onreadystatechange = function() {
        // Don't run if request is not complete
        if (ajaxRequests[pid].request.readyState != 4) {
          return;
        }
        // Don't run if error occurred but timeout error already displayed
        if (ajaxRequests[pid].request.status != 200 && ajaxRequests[pid].error && !ajaxRequests[pid].tPID) {
          delete(ajaxRequests[pid]);
          return;
        }
        // Cancel the timeout error
        if (ajaxRequests[pid].tPID) {
          clearTimeout(ajaxRequests[pid].tPID);
        }

        var data = 'default';
        var type = ajaxRequests[pid].request.getResponseHeader("Content-Type");

        // Status ok and returned type matches what we expected
        if (ajaxRequests[pid].request.status == 200) {
          if (ajaxRequests[pid].type == null) {
            data = ajaxRequests[pid].request;
          }
          else if (type.match(ajaxRequests[pid].type)) {
            switch (ajaxRequests[pid].type) {
              case 'json':
                try {
                  data = eval('('+ajaxRequests[pid].request.responseText+')');
                }
                catch(e) {
                  data = { fatal: ajaxRequests[pid].request.responseText }
                }
                break;
              case 'xml':
                data = ajaxRequests[pid].request.responseXML.documentElement;
                break;
              default:
                data = ajaxRequests[pid].request.responseText;
            }
          }
        }
        // Either status was not ok or returned something unexpected
        if (typeof data == 'string' && data == 'default') {
          var status = ajaxRequests[pid].request.status;
          var msgs = ['Unknown Error occurred! (error ' + status + ')'];
          if (status >= 500) {
            msgs = ['Unable to connect to server (error ' + status + ').'];
          }
          else if (status >= 400) {
            msgs = ['Server could not process the request (error ' + status + ').'];
          }

          // Parse out edit check messages
          if (type != undefined && type.match('html')) {
            var html = document.createElement('div');
            html.innerHTML = ajaxRequests[pid].request.responseText;
            var content = _findElementByClass(html,'edit_check_message');
            if (content) {
              msgs = _getText(content);
            }
          }
          if (ajaxRequests[pid].error) {
            data = ajaxRequests[pid].error;
            data.messages = data.messages.concat(msgs);
          }
          else {
            data = {messages:msgs};
          }
          // Must use ajaxJsonHandler for errors
          ajaxRequests[pid].handler = ajaxJsonHandler;
        }
        ajaxRequests[pid].handler(data);
        delete(ajaxRequests[pid]);
    };
    // Setup a timeout error
    if (ajaxRequests[pid].error) {
      ajaxRequests[pid].tPID = setTimeout(function(){ajaxRequests[pid].tPID=false;ajaxJsonHandler(ajaxRequests[pid].error);},ajaxRequests[pid].timeout);
    }
    // Make sure we don't exceed the GET limit
    if (url.length > 1024) {
      ajaxRequests[pid].method = "POST";
      var urllist = url.split('?');
      url = urllist[0];
      ajaxRequests[pid].content = urllist[1];
    }
    ajaxRequests[pid].request.open(ajaxRequests[pid].method, url, ajaxRequests[pid].async);
    ajaxRequests[pid].request.send(ajaxRequests[pid].content);
  }
}

// Function: ajaxJsonHandler
// Purpose:  Default handler for sendRequest
// Params:   data: json object with optional params
//             status - return status
//             actions - action to take on DOM
//             messages - list of messages to display with alert
//
function ajaxJsonHandler(data) {
  var element;
  if (data.actions) {
    for (var i=0; i<data.actions.length; i++) {
      var action = data.actions[i];
      element = document.getElementById(action.id);
      if (!element) {
        element = document.getElementsByName(action.id).item(0);
        if(!element) {
          element = document.getElementsByTagName(action.id).item(0);
        }
      }
      if (element) {
        switch (action.action) {
          case 'update':
            _setAttrib(element,action);
            break;
          case 'delete':
            element.parentNode.removeChild(element);
            break;
          case 'append':
            var elem = renderObject(action);
            element.appendChild(elem);
            element = elem;
            break;
          case 'insert':
            var elem = renderObject(action);
            var sibling = (action.location.match('after'))?element.nextSibling:element;
            element.parentNode.insertBefore(elem,sibling);
            break;
          case 'replace':
            var elem = renderObject(action);
            element.parentNode.replaceChild(elem, element);
            element = elem;
            break;
        }
      }
      else {
        element = renderObject(action);
      }
    }
  }
  if (data.script) {
    if (typeof globalEval == 'function') {
      globalEval(data.script);
    }
    else {
      eval(data.script);
    }
  }
  if (data.messages) {
    var msg = '';
    if (data.status) {
      msg = 'Action ' + data.status + "ed!\n";
    }
    msg += data.messages.join("\n");
    alert(msg);
  }
  return element;
}

// Function: _setAttrib
// Purpose:  set the attributes for a DOM element
// Params:   elem: DOM element
//           obj: json object containing attributes
function _setAttrib(elem,obj) {
  if (obj.attribs) {
    for (var k in obj.attribs) {
      // CSS styles
      if (k.match('style')) {
        elem.style.cssText = obj.attribs[k];
      }
      // IE uses className instead of class
      else if (k.match(/^class(Name)*$/)) {
        var att = (isMSie)?'className':'class';
        elem.setAttribute(att,obj.attribs[k]);
      }
      // Event actions
      else if (k.match(/^on(\w+)$/)) {
        var onvar = k.toLowerCase();
        var func = obj.attribs[k];
        if (typeof func == 'string' && func.match(/^\w+\(event\);?$/)) {
          func = func.replace(/\(event\);?$/, '');
        }
        // Bind function directly
        if (window[func]) {
          func = window[func];
        }
        // Run functions with parameters
        else if (typeof obj.attribs[k] == 'string') {
          func = new Function(obj.attribs[k]);
        }
        // Check for function
        else if (typeof func != 'function') {
          func = null;
        }
        elem[onvar] = func;
      }
      // Other attributes
      else {
        if (obj.attribs[k] == null) {
          obj.attribs[k] = '';
        }
        if (k == 'innerHTML') {
          elem.innerHTML = obj.attribs[k];
          var scripts = elem.getElementsByTagName('script');
          var end = scripts.length;
          for (var i=0; i<end; i++) {
            elem.appendChild(renderObject({'tag':'script','attribs':{'text':scripts[i].text}}));
          }
        }
        else if (k == 'checked') {
          if (obj.attribs[k]) {
            if (isMSie) {
              elem.defaultChecked = obj.attribs[k];
            }
            else {
              elem.setAttribute(k,obj.attribs[k]);
            }
          }
        }
        else if (k.substr(0,5) == "data-") {
          jQuery(elem).data(k.substr(5), obj.attribs[k]);
        }
        else {
          elem.setAttribute(k,obj.attribs[k]);
        }
      }
    }
  }
  // Recursively add children
  if (obj.children) {
    for (var c=0; c<obj.children.length; c++) {
      var child = obj.children[c];
      if (typeof child.nodeName != 'string') {
        child = renderObject(child);
      }
      elem.appendChild(child);
    }
  }
}
var thecount = 0;
// Function: renderObject
// Purpose:  make a DOM element
// Params:   obj: json object containing tag and attribs
// Returns:  new DOM element
function renderObject(obj) {
  var newElem;
  if (obj.tag == '#text') {
    var attribs = obj.attribs ? obj.attribs: obj;
    var text = attribs.text ? attribs.text : attribs.innerHTML ? attribs.innerHTML : '';
    newElem = document.createTextNode(text);
  }
  else {
    if (isMSie && obj.attribs && obj.attribs.name) {
      newElem = document.createElement('<'+obj.tag+' name="'+obj.attribs.name+'">');
    }
    else {
      newElem = document.createElement(obj.tag);
    }
    if (obj.tag == 'script' && obj.attribs.text) {
      globalEval(obj.attribs.text);
    }
    else {
      _setAttrib(newElem,obj);
    }

    // value seems to get messed up for checkboxes, so check it again
    if (obj.attribs && obj.attribs.value && obj.attribs.value != newElem.value) {
      newElem.value = obj.attribs.value;
    }
  }
  return newElem;
}

// Function: _getPID
// Purpose:  create a timestamp based on time
// Returns:  9 digit number
function _getPID() {
  var date = new Date();
  var h = _zeroPad(date.getHours());
  var m = _zeroPad(date.getMinutes());
  var s = _zeroPad(date.getSeconds());
  var u = _zeroPad(date.getMilliseconds(),3);
  return h+m+s+u;
}

// Function: _zeroPad
// Purpose:  Pad numbers with zeros as string
// Params:   num: number
//           dig: length to pad
// Returns:  String prepended with zeros
function _zeroPad(num,dig) {
  var sNum = num.toString();
  if (!dig) {
    dig = 2;
  }
  while (sNum.length < dig) {
    sNum = '0'+sNum;
  }
  return sNum;
}

// Function: _createRequestObject
// Purpose:  Create the proper xmlhttp object
// Returns:  xmlhttp object
function _createRequestObject() {
  var xmlhttp = null;
  // firefox and IE7+
  if (window.XMLHttpRequest) {
    xmlhttp = new XMLHttpRequest();
  }
  // Older IE browsers
  else if (window.ActiveXObject) {
    try {
      xmlhttp = new ActiveXObject("Msxml2.XMLHTTP.6.0");
    }
    catch(e) {
      try {
        xmlhttp = new ActiveXObject("Microsoft.XMLHTTP");
      }
      catch(e) {
      }
    }
  }
  // No xmlhttp created
  if (xmlhttp == null) {
    alert("Your browser does not support this action.\nPlease use Internet Explorer 6.0 or greater.");
  }
  return xmlhttp;
}

// Function: _findElementBy
// Purpose:  Helper for element finder (elements not attached to DOM)
// Params:   attrib: attribute to search on
//           node: node to check
//           value: value to match
// Returns:  node if attrib matches value
function _findElementBy(attrib,node,value) {
  if (node[attrib] == value) {
    return node;
  }
  var children = node.childNodes;
  for (var i=0; i<children.length; i++) {
    var found = _findElementBy(attrib,children[i],value);
    if (found) {
      return found;
    }
  }
  return null;
}

// Function: _findElementByClass
// Purpose:  Find element with class
// Params:   node: node to check
//           cname: class name
// Return:   node if class matches cname
function _findElementByClass(node,cname) {
  var tag = isMSie ? 'className' : 'class';
  return _findElementBy(tag,node,cname);
}

// Function: _getText
// Purpose:  Get the text from all the children nodes
// Params:   node: node to check
// Return:   Array of strings
function _getText(node) {
  var text_list = new Array();
  var children = node.childNodes;
  // No children means text node
  if (children.length == 0) {
    if (node.data && /\S+/.exec(node.data)) {
      text_list.push(node.data);
    }
  }
  else {
    for (var i=0; i<children.length; i++) {
      // Don't check comments and links
      if (!/^(\!|a)$/i.exec(children[i].tagName)) {
        text_list = text_list.concat(_getText(children[i]));
      }
    }
  }
  return text_list;
}

var refPID;
var refMax;
var refAdd = 15;
var refLoc;
var refTop;

function refresh(t, l, changetop) {
  if (!refMax) {
    refMax = (new Date()).getTime()/1000 + t;
    refLoc = l;
    refTop = changetop;
  }
  if(t && l) {
    if (changetop == 1) {
      refPID = setTimeout("top.location.href='" + l + "';", t*1000);
    }
    else {
      refPID = setTimeout("location.href='" + l + "';", t*1000);
    }
  }
  else if (t) {
    var cur_url = location.href;
    refPID = setTimeout("location.href='" + cur_url + "';", t*1000);
  }
}

function resetRefresh(keepTime) {
  if (refMax) {
    var timeLeft = refMax - (new Date()).getTime()/1000;
    if (keepTime) {
      stopRefresh();
      if (timeLeft<1) {
        timeLeft = 1;
      }
    }
    else if (timeLeft<refAdd) {
      stopRefresh();
      timeLeft = refAdd;
    }
    if (!refPID) {
      refresh(timeLeft,refLoc,refTop);
    }
  }
}

function stopRefresh() {
  if (refPID) {
    clearTimeout(refPID);
    refPID = '';
  }
}

// Header patient bar refresh
function refresher(ibexNum) {
  var url = 'ibex6z.ibx?mode=header&p='+ibexNum;
  sendRequest(url,reloadHandler);
}

function reloadHandler(data) {
  var doc = data.responseXML.documentElement;
  if (doc) {
    var newPB = doc.getElementsByTagName('pb')[0].childNodes[0].nodeValue;
    var newClock = doc.getElementsByTagName('t')[0].childNodes[0].nodeValue;
    document.getElementById('patient_bar_span').innerHTML = newPB;
    document.getElementById('header_time').innerHTML = newClock;
    if (out) {
      resizeFrames();
    }
  }
}

function resizeFrames() {
  var topFrame = parent.frames[0];
  if (topFrame && topFrame.location == window.location) {
    frameset_obj = window.frameElement.parentNode;
    if ( frameset_obj != null ) {
      var header = document.getElementById("fixed_header");
      if (header) {
      var newHeight = header.clientHeight + 5;
      var content = document.getElementById('fixed_content');
      if (content) {
        for(var i=0; i<content.childNodes.length; i++) {
          newHeight += content.childNodes[i].clientHeight;
        }
      }
      frameset_obj.rows = newHeight + ", *";
      }
    }
  }
}

function updateFrames() {
  for (var i=0; i<arguments.length; i+=2) {
    var framename = arguments[i];
    var frameloc = arguments[i+1];
    parent[framename].location = frameloc;
  }
  return false;
}

var ssClicked=false;
function notClicked() {
  if(ssClicked==true){
    return false;
  }
  else{
    ssClicked=true;
    return true;
  }
}

function sf(ele) {
  var eleo = document.getElementsByName(ele).item(0);
  if (eleo != undefined && eleo.type != "hidden") {
    eleo.focus();
  }
}

// editcheck
function hideHeader() {
  if(self.location != top.location || opener) {
    var hdr = document.getElementById('fixed_header');
    if (hdr) {
      hdr.style.display='none';
    }
  }
}

var all_dv;
var all_ifrm;
var all_lnk;
var out;
var max_h;
var using_window = false;
var keepopen = false;
var orig_rows;
var new_rows = 0;
var chg_rate = 25;

function pp(ibex) {
  var urltxt = "ibex4h.mpex?w=pp&n=-1&p=" + ibex;
  newWindow=window.open("","lmr",'toolbar=0,location=0,status=0,menubar=no,scrollbars=yes,resizable=yes,height=700,width=800,alwaysRaised=yes');
  newWindow.document.writeln("<html><head><title>Picis Charting</title></head>");
  newWindow.document.writeln("<frameset rows=\"0,*\" border=\"0\"><frame name=\"hidn\"></frame><frame name=\"view\" src=\"" + urltxt + "\"></frame>");
  newWindow.document.writeln("</frameset></html>");
  newWindow.document.close();
  newWindow.frames[0].document.writeln("<html><head></head><body onblur=\"setTimeout('parent.frames[0].focus()',750)\"></body></html>");
  newWindow.frames[0].document.close();
  newWindow.frames[0].focus();
  return(false);
}

function hlp(v) {
  newWindow=window.open("/ibex5c.mpex?f=$$GLPAGE$$","ibex5c","toolbar=0,location=0,status=0,scrollbars=yes,resizable=yes,alwaysRaised=yes,menubar=0,height=600,width=900");
}

function show_all(openit,ko) {
  keepopen = ko;
  state = openit ? "visible" : "hidden";
  all_dv = document.getElementById("all_div");
  all_lnk = document.getElementById('all_link');
  if (openit && all_dv.style.visibility == "visible" && !ko) {
    return;
  }
  if (openit) {
    all_dv.style.visibility = "visible";
    all_dv.style.width = dd_width + 'px';
    all_dv.style.overflow = "";
  }
  if (!keepopen) {
    all_dv.onmouseout = all_dv_mo;
    all_dv.onmouseover = function() { out = false }
    if (!openit) { all_dv_mo() }
  } else { all_dv.onmouseout = null }

  if (!max_h) {
    max_h = all_dv.offsetHeight;
  }

  if (((parent.document.getElementsByTagName("frame")).length > 0) && (new_rows == 0)) {
    orig_rows = parent.document.body.rows;
    new_rows = parseInt(max_h + all_lnk.offsetHeight + all_lnk.offsetTop + 10);
    parent.document.body.rows = new_rows + ', *';
    using_window = true;
  }

  all_ifrm = document.getElementById('ifram');
  if (!all_ifrm) { return }

  all_dv.style.left = all_ifrm.style.left = (all_lnk.offsetLeft - dd_width) + all_lnk.offsetWidth + 'px';
  all_dv.style.top = all_ifrm.style.top = all_lnk.offsetTop + all_lnk.offsetHeight + 2 + 'px';
  all_ifrm.style.width = all_dv.style.width;

  if (keepopen && openit && all_dv.style.visibility == "hidden") {
    all_dv.style.visibility = "visible";
    all_dv.onblur = all_dv_mo;
    all_dv.focus();
    return;
  }

  if (!openit) {
    out = false;
    setTimeout("hide_all()",750);
  } else {
    cur_h = 0;
    all_dv.style.visibility = all_ifrm.style.visibility = state;
    expand();
  }
  all_dv.style.overflow="hidden";
}

function hide_all() {
  if (out && all_dv != null) {
    all_dv.style.overflow = "hidden";
    cur_h = (all_dv.style.height).replace(/px/,"");
    contract();
  }
  if (all_lnk != null) { all_lnk.onmouseover = all_lnk_mo }
}

function all_lnk_mo() { show_all(true); out = false; }
function all_dv_mo()  { out = true; setTimeout("hide_all()",750); }

function eventAttach(obj, eventType, func) {
  eventType = eventType.replace(/^on/i, "");
  if (window.attachEvent) {
    obj.attachEvent('on' + eventType, func);
  } else {
    obj.addEventListener(eventType, func, false);
  }
}

function eventDetach(obj, eventType, func) {
  eventType = eventType.replace(/^on/i, "");
  try {
    if(window.detachEvent) {
      obj.detachEvent('on' + eventType, func);
    } else {
      obj.removeEventListener(eventType, func, false);
    }
  } catch (e) { }
}

function expand() {
  cur_h = (max_h - cur_h >= chg_rate) ? (cur_h + chg_rate) : max_h;
  all_dv.style.height = all_ifrm.style.height = cur_h;
  if(cur_h < max_h) { setTimeout("expand()",1) }
}

function contract() {
  all_dv.style.height = all_ifrm.style.height = cur_h;
  if(cur_h > 0) {
    cur_h = (cur_h >= chg_rate) ? (cur_h - chg_rate) : 0;
    setTimeout("contract()",1);
  } else {
    all_dv.style.visibility = all_ifrm.style.visibility = "hidden";
    all_dv.style.overflow = "";
    if (using_window) {
      parent.document.body.rows = orig_rows;
      new_rows = 0;
      using_window = false;
    }
  }
}

function test_pat_link (elem,cname) {
  if (elem.className == cname) {
    elem.href = elem.new_href;
    return true;
  }
  else {
    return false;
  }
}

// check if a required field has values
// An array of hashes
// elemDisplay = [
//                 { element => <element name>, display => <element display name> },
//                 { element => <element name>, display => <element display name> },
//                 ...,
//               ]
function checkRequiredField(elemDisplay) {
  var elems = new Array();
  var dispValue = new Array();
  var reqValue = false;
  for (var i = 0; i < elemDisplay.length; i++) {
    var reqValue = false;
    elems = document.getElementsByName(elemDisplay[i]['element']);
    for (var j = 0; j < elems.length; j++) {
      if (elems[j].checked) {
        reqValue =  true;
        break;
      }
    }
    if (reqValue == false) {
      dispValue.push(elemDisplay[i]['display'] + ' is required.');
    }
  }

  if (dispValue.length > 0){
    alert(dispValue.join("\n"));
    return false;
  }
  return true;
}

/* Submit a form based on drop down selection value.  If there is value
   containing non-whitespace, the form is submitted.  Otherwise nothing
   happens. */
function dropDownChangeSubmit(dropDownElement, formElement) {
  if (/\S/.test(dropDownElement.options[dropDownElement.options.selectedIndex].value)) {
    formElement.submit();
  }
}

// html encoding and decoding are not built in to JavaScript
var _HTML_ENCODING = {
  'amp'  : '&',
  'quot' : '"',
  'gt'   : '>',
  'lt'   : '<',
  '#39'  : "'",
  '#96'  : '`'
};

function htmlEncode(value) {
  if ( ! value ) {
    return '';
  }
  for (var code in _HTML_ENCODING) {
    var reggie = new RegExp(_HTML_ENCODING[code], 'g');
    value = value.replace(reggie, '&'+code+';');
  }
  return value;
}

function htmlDecode(value) {
  if ( ! value ) {
    return '';
  }
  for (var code in _HTML_ENCODING) {
    var reggie = new RegExp('&'+code+';', 'g');
    value = value.replace(reggie, _HTML_ENCODING[code]);
  }
  return value;
}

// implement JSON.stringify serialization
var JSON = JSON || {};
JSON.stringify = JSON.stringify || function (obj) {
  var t = typeof (obj);
  if (t != "object" || obj === null) {
    // simple data type
    if (t == "string") obj = '"'+obj.replace(/"/,'\\"')+'"';
    return String(obj);
  }

  // recurse array or object
  var n, v, json = [], arr = (obj && obj.constructor == Array);
  for (n in obj) {
    json.push((arr ? "" : '"' + n + '":') + JSON.stringify(obj[n]));
  }
  return (arr ? "[" : "{") + String(json) + (arr ? "]" : "}");
};

// disableFieldOnBlur and enableFieldOnFocus deal with the bug in IE6 & IE7 that
//  don't fire event triggers on textboxes after scrolling a different frame
function disableFieldOnBlur(elem) {
  if (isMSie && ieVersion < 8) {
    if (!elem.nodeName) {
      elem = elem.srcElement;
    }
    else if (typeof elem.onfocus != 'function') {
      elem.onfocus = enableFieldOnFocus;
    }
    elem.contentEditable = false;
  }
}

function enableFieldOnFocus(e) {
  if (isMSie  && ieVersion < 8) {
    var elem = this;
    if (!elem.nodeName) {
      if (!e) {
        e = window.event;
      }
      elem = e.srcElement;
    }
    elem.contentEditable = true;
  }
}

// see http://stackoverflow.com/questions/3446170/escape-string-for-use-in-javascript-regex for this
function escapeRegExp(str) {
  return str.replace(/[\-\[\]\/\{\}\(\)\*\+\?\.\\\^\$\|]/g, "\\$&");
}

function about() {
  if (parent.document.getElementsByTagName("frame").length > 0) {
    window.open('ibex7s.ibx', 'about', 'width=400, height=400');
  }
  else {
    if (typeof popup == 'undefined') {
      loadJS('javascript/popup_iframe.js');
    }
    all_dv_mo();
    popup({
      "animated": true,
      "url": "ibex7s.ibx",
      "size": POPUP_MINIMUM,
      "padding": "0",
      "width" : "400"
    });
  }
}

// replace some of the utf-8 characters that are common and will mess things up
function replaceSomeUtf8(str) {
  var replacers = {
    '’': "'",
    '‘': "'",
    '”': '"',
    '“': '"',
    '–': '-',
    '—': '-',
    '…': '...'
  };
  return str.replace(/[\W\S]/g, function(s) {
     return replacers[s] || s;
  });
}

function reportLocationEnd() {
  window.scrollTo(0,document.body.scrollHeight||document.documentElement.scrollHeight);
}
// Check patient data (before and after) to see if it changed.
// A detected change will trigger an alert with the appropriate fields identified.
// If the patData contains custom indicators, then ciData must be provided.
function checkPatientData(ibex, patData, ciData) {
  var patDataChange = false;
  sendRequest('ibex6z.ibx?mode=patdata&p=' + ibex, {handler:patDataHandler, 'type':'json', 'async':false});
  return patDataChange;

  function patDataHandler(data) {
    var msg = [];
    var str = 'Another process changed the patient information (';
    for(var i in patData) {
      if (patData[i] != data[0][i]) {
        if (i.slice(0, 3) == 'ci_') {
          i = ciData[i];
        }
        msg.push(i);
        str = str + i + ', ';
      }
    }
    if (msg.length > 0) {
      patDataChange = true;
      str = str.slice(0, -2) + '). Please refresh the page and re-enter the information.';
      alert(str);
    }
  }
}
