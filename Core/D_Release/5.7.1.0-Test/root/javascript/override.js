var _dataItem = "P";
var _overrideLayer;
var _overrideTitle;
var _overrideReasonField;
var _overrideReasonList;
var _uniqueSuffix = "";
var _pageBody;
var _overridesDone = new Object();
var _overrideEndFunction;

function displayOverride(title, overrideEndFunc) {
  _overrideEndFunction = overrideEndFunc;
  resetOverride();
  if (getDataItem() == "A") {
    return true;
  }
  if (title || getDataItem() == "R") {
    var titlebar = _getOverrideTitle();
    if (!/required_field/.test(titlebar.className)) {
      titlebar.className = titlebar.className + " required_field";
    }
    if (title) {
      titlebar.innerHTML = title;
    }
  }

  var existingReason = getHiddenOverrideReason().value;
  var list = _getOverrideReasonList();
  var foundCode = false;
  for(var i = 0; i < list.length; i++) {
    list[i].checked = false;
    list[i].initialReason = false;
    if (list[i].value == existingReason) {
      list[i].checked = true;
      list[i].initialReason = true;
      foundCode = true;
    }
  }

  _getOverrideLayer().style.display = 'inline';
  _disableBody();
  _sizeOverride();
  document.body.onresize = _sizeOverride;

  var reasonField = _getOverrideReasonField();
  var list = _getOverrideReasonList();
  if (!foundCode && /\S/.test(existingReason)) {
    list[list.length-1].checked = true;
    list[list.length-1].initialReason = true;
    list[list.length-1].reasonText = existingReason;
    list[list.length-1].onclick;
    reasonField.disabled = false;
    reasonField.className = "";
    reasonField.focus();
    reasonField.value = existingReason;
  } else if (foundCode || !/\S/.test(existingReason)) {
    reasonField.value = '';
    reasonField.disabled = true;
    reasonField.className = "disabled";
  }

  // TODO: Clear this every time the override comes up?
  setOverrideDone(false);
  _refocus();
}

function hideOverride(canceledFlag) {
  var reasonField = _getOverrideReasonField();
  var list = _getOverrideReasonList();
  var foundChecked = false;

  if (canceledFlag) {
    for (var i = 0; i < list.length; i++) {
      if (list[i].initialReason) {
        list[i].checked = true;
        foundChecked = true;
        if (i == list.length-1) {
          getHiddenOverrideReason().value = list[i].reasonText;
          ending(list[i].reasonText);
        } else {
          getHiddenOverrideReason().value = list[i].value;
          ending(list[i].value);
        }
        _overridesDone[_uniqueSuffix] = true;
      } else {
        list[i].checked = false;
      }
    }
    if (!foundChecked) {
      getHiddenOverrideReason().value = '';
    }
  } else {
    var endValue;
    for(var i = 0; i < list.length; i++) {
      if (list[i].checked) {
        foundChecked = true;
        endValue = list[i].value;
        break;
      }
    }
    var errMsg;
    var refocusText = false;
    if (getDataItem() == "R" && !foundChecked) {
      errMsg = "Please choose a reason for override.";
    } else if (list[list.length-1].checked && !/\S/.test(reasonField.value)) {
      errMsg = "Description for Other is required.";
      refocusText = true;
    }
    if (errMsg) {
      alert(errMsg);
      if (refocusText) {
        reasonField.focus();
      }
      return;
    }
    if (/\S/.test(reasonField.value)) {
      getHiddenOverrideReason().value = reasonField.value;
      endValue = reasonField.value;
    }
    if (endValue) {
      ending(endValue);
      setOverrideDone(true);
    }
  }

  _enableBody();
  _getOverrideLayer().style.display = 'none';
  _copyStyles();

  return !canceledFlag;
}

function resetOverride() {
  _overrideLayer = null;
  _overrideTitle = null;
  _overrideReasonField = null;
  _overrideReasonList = null;
}

function setDataItem(display_override_item) {
  //check to make sure we got a valid data item setting (present, absent, required)
  if (/[PAR]/.test(display_override_item)) {
    _dataItem = display_override_item;
  }
}

function ending(overrideValue) {
  if (_overrideEndFunction && typeof(_overrideEndFunction) == "function") {
    _overrideEndFunction({'value':overrideValue});
  }
}

function getDataItem() {
  return _dataItem;
}

function getHiddenOverrideReason() {
  return _getField('hidden_override_reason');
}

function getOverrideStatus() {
  return _overridesDone;
}

function checkReason() {
  return getHiddenOverrideReason().value != "";
}

function lengthCheck(obj, maxLen) {
  if (obj.value.length >= maxLen) {
    obj.value = obj.value.substring(0,maxLen);
    return false;
  }
}

function setOverrideDone(newStatus) {
  _overridesDone[_uniqueSuffix] = newStatus;
}

function setUniqueSuffix(suffix) {
  _uniqueSuffix = suffix;
}

function flipOverrideReason(callingRadio) {
  var overrideReasonText = _getOverrideReasonField();
  var hiddenOverrideReasonText = getHiddenOverrideReason();

  if (callingRadio && callingRadio.checked && callingRadio.value == "<OT>") {
    hiddenOverrideReasonText.value = "";
    overrideReasonText.disabled = false;
    overrideReasonText.className = "";
    overrideReasonText.focus();
  } else {
    overrideReasonText.value = "";
    hiddenOverrideReasonText.value = callingRadio.value;
    overrideReasonText.disabled = true;
    overrideReasonText.className = "disabled";
  }
  return true;
}

var offLeft, offTop;
function startDrag(e) {
  if (!e) {
    e = window.event;
  }

  var overrideLayer = _getOverrideLayer();
  offLeft = e.clientX - overrideLayer.offsetLeft;
  offTop = e.clientY - overrideLayer.offsetTop;
  document.onmousemove = trackMouse;
  document.onmouseup = endDrag;
  document.onselectstart = function(){return false};
}

function trackMouse(e) {
  if (!e) {
    e = window.event;
  }

  var overrideLayer = _getOverrideLayer();
  overrideLayer.style.top = (e.clientY - offTop) + 'px';
  overrideLayer.style.left = (e.clientX - offLeft) + 'px';
  _copyStyles();
}

function endDrag() {
  document.onmousemove = null;
  document.onmouseup = null;
  document.onselectstart = null;
}

function _sizeOverride() {
  var topRow = document.getElementById("fixed_header");
  if (!topRow) {
    topRow = document.body;
  }
  var fc = document.getElementById("fixed_content");
  var topOffset = 25 + topRow.offsetTop + topRow.scrollTop;
  if (fc) {
    topOffset += fc.offsetTop;
  }
  var overrideLayer = _getOverrideLayer();
  overrideLayer.style.top = topOffset;
  overrideLayer.style.width = (topRow.offsetWidth / 2);
  overrideLayer.style.left = (topRow.offsetWidth / 4) + topRow.offsetLeft;
  _copyStyles();
}

function _copyStyles() {
  var overrideLayer = _getOverrideLayer();
  var iframe = overrideLayer.nextSibling;
  if (!iframe || iframe.nodeName != 'IFRAME') {
    return;
  }
  var style;
  if (window.getComputedStyle) {
    style = window.getComputedStyle(overrideLayer, null);
  } else {
    style = overrideLayer.currentStyle;
  }
  iframe.style.top = style.top;
  iframe.style.left = style.left;
  iframe.style.display = style.display;
  iframe.style.height = overrideLayer.offsetHeight;
  iframe.style.width = overrideLayer.offsetWidth;
}

function _disableBody() {
  var element = _getOverrideLayer();
  var body = _getPageBody();
  while (element = element.parentNode) {
    if (element == body) {
      return;
    }
    if (element.nodeName == 'BODY') {
      break;
    }
  }
  body.disabled = true;
}

function _enableBody() {
  _getPageBody().disabled = false;
}

function _getOverrideLayer() {
  if (!_overrideLayer) {
    _overrideLayer = document.getElementById("override_layer");
  }
  return _overrideLayer;
}

function _getOverrideTitle() {
  if (!_overrideTitle) {
    _overrideTitle = document.getElementById('override_titlebar');
  }
  return _overrideTitle;
}

function _getOverrideReasonField() {
  if (!_overrideReasonField) {
    _overrideReasonField = document.getElementById('override_reason');
  }
  return _overrideReasonField;
}

function _getOverrideReasonList() {
  if (!_overrideReasonList) {
    _overrideReasonList = document.getElementsByName('ovr_reason');
  }
  return _overrideReasonList;
}

function _getPageBody() {
  if(!_pageBody) {
    _pageBody = document.getElementById('fixed_content');
    if (!_pageBody) {
      _pageBody = document.forms[document.forms.length - 1];
      if (!_pageBody) {
        _pageBody = document.body;
      }
    }
  }
  return _pageBody;
}

function _getField(elemID) {
  if (/\S/.test(_uniqueSuffix)) {
    elemID += ('_' + _uniqueSuffix);
  }

  var elem = document.getElementById(elemID);

  // Make the storage field if it is not in the page already
  if (!elem) {
    elem = document.createElement('input');
    elem.setAttribute('type', 'hidden');
    elem.setAttribute('name', elemID);
    elem.setAttribute('id', elemID);

    /* Try to add the storage field to the last form in the page, otherwise it
       goes into the body */
    var parentElem = (document.forms) ? document.forms[document.forms.length - 1] : document.body;
    parentElem.appendChild(elem);
  }

  return elem;
}

function _refocus() {
  _timeout = setTimeout('self.focus()', 750);
}
