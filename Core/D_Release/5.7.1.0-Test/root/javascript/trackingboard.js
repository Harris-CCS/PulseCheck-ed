function end_time() {
  window.status = (((new Date().getTime()) - start)/1000);
}

var total_counts;
var count = 0;

function goto_area(row) {
  document.forms["forma"].elements["lastField"].name = "areas";
  document.forms["forma"].elements["ara"].value = row.getAttribute('value');
  document.forms["forma"].submit();
}

var fa = goto_area;

function goto_transfer(row) {
  if (!row)
    row = this;

  //if it was an onclick, find the target
  if (!row.getAttribute)
    row = row.target;

  var ibxval = row.getAttribute("parentID");
  var bedval = row.getAttribute("value");

  if (bedval.match(/\*\*SHARE\*\*/)) {
    window.location = 'ibex90.ibx?f=s&p='+ibxval;
  }
  else if (bedval.match(/\*\*OOD\*\*/)) {
    window.location = 'ibex90.ibx?f=t&p='+ibxval;
  }
  else {
    var bar;
    if (row.id.match('ward2')) {
      bar = row.parentNode.firstChild;
    }
    else {
      bar = row.parentNode.parentNode;
    }
    var ibx = ibxval.substr(0,14);
    var bed = ibxval.substr(14);
    var url = 'ibex88.ibx?mode=ajax&o='+bed+'&n='+bedval+'&p='+ibx;

    var errObj = {status: 'fail',messages: ['Error occured during bed change!'],actions: [{action: 'update',id: ibxval+'_menu', attribs: {style: 'border-width:2px;border-color:#ff0000;'}}]};
    var indicator = {actions:[{action:'update',id:ibxval+'_menu',attribs:{style:'background-image:url(\'rmi/images/progress.gif\')'}}]};
    sendRequest(url, {error: errObj,indicator:indicator});
  }
}

var f = goto_transfer;

function time_scroll(speed) {
  seconds_at_bottom = 12;
  total_counts = Math.round((seconds_at_bottom*1000)/speed);
  setInterval("do_scroll()", speed);
}

function do_scroll() {
  var elem = $(document);
  var currentpos = elem.scrollTop();
  elem.scrollTop(currentpos + 2);
  if(elem.scrollTop() == currentpos) {
    count++;
  }
  if ($(window).scrollTop() + $(window).height() > elem.height() - 10) {
    count = 0;
    elem.scrollTop(0);
  }
}

function show_rows() {
  if (patCount > max_initial_display) {
    var mtbRows = document.getElementById('mainTable').getElementsByTagName("TBODY");
    var tr_list = mtbRows[0].rows;

    if (tr_list) {
      var n = tr_list.length;
      var endRow = (max_initial_display + 1);
      while (--n > endRow) {
        tr_list[n].style.cssText = "display:table-row";
      }
    }
  }
  goto_target();
  window.status += " " + (((new Date().getTime()) - start)/1000);
}

function owc(parm, wname) {
  if (!parm) {
    parm = this.url;
    wname = this.name;
  }
  wname = wname.replace(/\W/, '');
  newWindow = window.open(parm,wname,'toolbar=0,location=0,status=0,menubar=yes,scrollbars=yes,resizable=yes,height=480,width=640,alwaysRaised=yes');
}

function goto_url(url, e) {
  if (e) {
    e.cancelBubble = true;
  }

  if (url.indexOf("javascript:") > 0) {
    url = url.replace(/^.*javascript:/,"");
    var ibex = url.match(/\d{14}/g);
    url = url.replace(ibex, "");
    eval(url + "('" + ibex + "');");
  }
  else {
    window.location = url;
  }
}

function apply_filter(row) {
  location="index.mpex?flt=" + row.getAttribute('parentID') + "_filter|" + row.getAttribute('value');
}

var fl = apply_filter;

function go_menu(row) {
  var rowValue = row.getAttribute('value');
  if (rowValue.indexOf("javascript:") == 0) {
    rowValue = rowValue.replace("javascript:","");
    eval(rowValue + "('" + row.getAttribute('parentID') + "');");
  } else {
    window.location.href = rowValue + row.getAttribute('parentID');
  }
}
var ff = go_menu;

var prevHighlight = null;
var prevRadio = null;
function tr_highlight(num,clr) {
  resetRefresh();
  clearPrevious();
  var objects = findElements(num);
  prevHighlight = objects.tr;

  if (objects.input) {
    prevRadio = objects.input;
    prevRadio.checked = true;
  }
  if (objects.bed && objects.bed.className.match(/urgency N/)) {
    var bgcolor;
    if (prevHighlight.currentStyle) {
      bgcolor = prevHighlight.currentStyle.backgroundColor;
    }
    else {
      bgcolor = document.defaultView.getComputedStyle(prevHighlight,null).getPropertyValue("background-color");
    }
    objects.bed.style.backgroundColor = bgcolor;
  }

  prevHighlight.oldClassName = prevHighlight.className;
  prevHighlight.className = "urgency_highlight";

  if (objects.patName) {
    window.status = htmlDecode(objects.patName.innerHTML);
  }
}

function findElements(obj) {
  var objects = {};
  //var num = obj.id.replace(/^\D+/,"");
  if (obj.tagName == "INPUT") {
    objects.input = obj;
    while (obj.tagName != "TR") {
      obj = obj.parentNode;
    }
  }
  objects.tr = obj;
  var children = obj.childNodes;
  for (var i=0; i<children.length; i++) {
    if (children[i].nodeName == "#text" || children[i].nodeName == "#comment") {
      continue;
    }
    if (children[i].id.match(/^bed_\d+/)) {
      objects.bed = children[i];
    }
    else if (children[i].tagName == "TD") {
      if ( !objects.input ) {
        var input = children[i].getElementsByTagName("INPUT")[0];
        if (input && input.id.match(/^r_\d+/)) {
          objects.input = input;
        }
      }
      var span = children[i].getElementsByTagName("SPAN")[0];
      if (span && span.id.match(/^patName_\d+/)) {
        objects.patName = span;
        break;
      }
    }
  }
  return objects;
}

function clearPrevious() {
  if (prevHighlight != null) {
    prevHighlight.className = prevHighlight.oldClassName;
    if (prevRadio) {
      prevRadio.checked = false;
    }
  }
}

function goto_target() {
  var curURL = window.location.href;
  var matches = /(?:#|p=)(\d{14}|end)/.exec(curURL);
  if (matches) {
    var scrollId = matches[1];
    var sTop = 0;
    var mTable = document.getElementById('mainTable');
    if (scrollId == "end") {
      sTop = mTable.offsetHeight;
    } else {
      var offsetElem = document.getElementById('r_' + scrollId);
      while (offsetElem.tagName != "TR") {
        offsetElem = offsetElem.parentNode;
      }
      sTop = offsetElem.offsetTop + mTable.offsetTop;
    }
    document.getElementById('fixed_content').scrollTop = sTop;
  }
}

var sectionNames = {
  'D' : 'ATTENDING',
  'R' : 'RESIDENT',
  'X' : 'DOCTOR EXTENDER'
};

function patSignup(url, ibex, elem, evt, userType, signedUpAndNotSeen) {
  evt = evt ? evt : window.event;
  url += ibex;
  if (url.match('ibex5h')) {
    evt.cancelBubble = true;
    window.location = url;
  }
  else if (url.match('ibex65')) {
    var errObj = {status:'fail',messages:['Error occured during patient signup!'],actions:[{action:'update',id:elem.id,attribs:{style:'border:1px solid #ff0000;width:42px;height:18px;'}}]};
    var indicator = {actions:[{action:'update',id:elem.id,attribs:{style:'background-image:"url(rmi/images/progress.gif)"'}}]};
    var requestParams = {'error': errObj, 'indicator': indicator};

    // Special behavior for right click/seen time popup
    if (evt.type == 'contextmenu') {
      var par = elem.parentNode;
      while(par && par.tagName != 'TR') {
        par = par.parentNode;
      }
      par.onclick();
      jQuery('span[id^=MDRN][class="btnblank btnblank_normal"]').attr('disabled', true);
      requestParams['handler'] = seenTimeHandler;
      requestParams['type']    = 'json';
    }

    /* Go right to the popup if this user is already signed up for the patient
       but has not yet documented that they've seen the patient, and is
       right-clicking. */
    if (signedUpAndNotSeen && evt.type == 'contextmenu') {
      seenTimeHandler({'script' : "var ibex='" + ibex + "'; var userType='" + userType + "'"});
    /* Otherwise if the user has not yet documented that they've seen the
       patient, sign them up and load the documentation popup. */
    } else if (!signedUpAndNotSeen) {
      sendRequest(url + '&mode=ajax', requestParams);
    }
  }
}

function seenTimeHandler(json) {
  ajaxJsonHandler(json);
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }
  if (ibex && userType) {
    parent.seenTimeIFrame = popup({'padding' : '0', 'blanketOpacity' : '.4', 'url' : 'ibex4b.mpex?w=w&popup=1&seentime=1&p=' + ibex + '&n=238&H=' + sectionNames[userType] + '&t=' + userType, 'size' : POPUP_MINIMUM, 'animated' : false, 'ignoreRedirect' : true});
    resetRefresh();
  }
  jQuery('span[id^=MDRN]').attr('disabled', false);
}

function removeButton(ibex, userType) {
  var btnId = 'MDRN' + userType + '_' + ibex;
  var btnElem = document.getElementById(btnId);
  if (btnElem) {
    btnElem.oncontextmenu = '';
    btnElem.onclick = '';
    btnElem.className = '';
  }
}

// Aerial view functions
var delay_timer;
var cur_ibex;
var patbar_span;
var patbar_txt;
function delayed_update_pat_bar(ibex) {
  if ((!delay_timer) && (cur_ibex != ibex)) {
    delay_timer = setTimeout("update_pat_bar("+ibex+");updateCurrentPatient("+ibex+")",250);
  }
}

function cancel_update_pat_bar() {
  clearTimeout(delay_timer);
  delay_timer = null;
}

function update_pat_bar(ibex) {
  cur_ibex = ibex;
  patbar_span = document.getElementById('patient_bar_span');
  if (patbar_span) {
    if(typeof(ibex) != "undefined") {
      sendRequest('ibex6z.ibx?mode=patbar&p='+ibex,{handler:pat_bar_avail,type:'text'});
    }
  }
}

function pat_bar_avail(data) {
  if (data) {
    patbar_txt = data;
  }
  var patbar_span = document.getElementById("js_patbar_span");
  var patbar_span_iframe;
  if (!patbar_span) {
    var fixed_header = document.getElementById("fixed_header");
    patbar_span = document.createElement("span");
    patbar_span.style.zIndex = 9;
    patbar_span.style.position="absolute";
    patbar_span.style.width="100%";
    patbar_span.style.marginTop="-1px";
    patbar_span.style.borderCollapse="collapse";
    patbar_span.setAttribute("id","js_patbar_span");
    fixed_header.appendChild(patbar_span);
  }
  patbar_span.style.top = document.getElementById('patient_bar_span').offsetTop + "px";
  patbar_span.innerHTML = patbar_txt;
  if (!window.onresize) {
    window.onresize=pat_bar_avail;
  }
}

function setFloorPlanHeight() {
  var fp = document.getElementById('fp');
  var bdy = document.body.clientHeight;
  var hTab = document.getElementById('headerTab');
  var fH = document.getElementById('fixed_header');
  var msgs = document.getElementById('messages');
  newHeight = (bdy - hTab.offsetHeight - fH.offsetHeight) - 8;
  if (msgs && msgs.childNodes[0]) {
    newHeight -= msgs.offsetHeight;
  }
  fp.style.height = newHeight;
  document.getElementById('fixed_content').style.overflowY = "hidden";
}
