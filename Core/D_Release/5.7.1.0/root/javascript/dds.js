// Define names for parameters - used when displaying errors
var _parameterNames = {
  'DoseAmount' : 'Dose Amount',
  'DoseUnit'   : 'Dose Unit',
  'RouteID'    : 'Route',
  'TermID'     : 'Medication'
};

var _inputStore = {};    // Store inputs from triggers
var _needsOverride = {}; // Drugs that need overrides
var _params = {};        // Setup parameters
var _pendingCalls = {};  // Drugs that have calls pending/in progress
var _responseCache = {}; // Web service responses
var _overrideLink;       // Override link that the user just clicked on

// Web service input parameter names
var _wsInputs = ['DoseAmount', 'DoseUnit', 'RouteID', 'TermID'];

// Maximum dose value that can be sent to the web service
var _MAX_DOSE = 79228162514264337593543950335;

function descendingNumericSort(a, b) {
  return (b-a);
}

var _attachedUnload = false;
var monographWindow;

function displayDosageInfo(pat, multum, prog) {
  var url;

  if ( !/ibex7d/i.test(prog) ) {
    prog = "ibex5u.ibx";
    url = prog + "?p=" + pat + "&m=" + multum;
  } else {
    url = prog + "?method=GetDoseMonograph&TermTypeID=" + termTypeID + "&TermID=" + multum;
  }
  prog = prog.replace(/\..*$/,"");

  monographWindow = window.open("", prog, cmn + "resizable=yes,height=500,width=800,left=15,top=15");
  if (monographWindow) {
    var htm = "<html><head><title></title></head>";
    htm += '<frameset id="outerframe">';
    htm += "<frame id='frame' name='frame' width='100%' frameborder='0' noresize>";
    htm += "</frameset>";
    htm += "</html>"
    monographWindow.document.write(htm);
  }
  if (!_attachedUnload) {
    eventAttach(window, 'unload', function() { monographWindow.close(); })
    _attachedUnload = true;
  }
  monographWindow.frames[0].location = url;
  monographWindow.focus(); // Make sure window is raised to the front
  setTimeout(function(){ monographWindow.document.title = monographWindow.frames[0].document.title; }, 1000);
}

function joinWithAnd(list) {
  if (list.length <= 2) {
    return list.join(' and ');
  } else {
    var lastElem = list.pop();
    return list.join(', ') + ' and ' + lastElem;
  }
}

function removeChildren(elem) {
  if(elem) {
    while(elem.lastChild && (/\S/.test(elem.lastChild.innerHTML) || elem.lastChild.getAttribute('fromDDS') == '1')) {
      elem.removeChild(elem.lastChild);
    }
  }
}

/* Main entry point of this library.  setupDDS() is called with the appropriate
   parameter hash and internal functions of this library take care of the rest. */
function setupDDS(params) {
  _params = params;

  if(_params['triggerElem']) {
    jQuery('#' + _params['formId']).on('click.ddsSetup', 'input[name^="' + _params['triggerElem'] + '"]', function() {
      var self = this;
      setTimeout(function() {_configureInputs(self)}, 100);
    }).find('input[name^="' + _params['triggerElem'] + '"]:checked').each(function() {
      _configureInputs(this);
    });
  } else {
    _configureInputs(document.body);
  }

  if (_params['formId'] && typeof disableTabsAndSubmits == 'undefined') {
    loadJS('javascript/forms.js');
  }

  // Pre-expand status cells to avoid the page jumping around too much.
  var tableCells = document.getElementsByTagName('td');
  var nameMatch = _params['StatusCell'].replace(/\$\$uniq\$\$/, '');
  for(var i=0; i<tableCells.length; i++) {
    if (tableCells[i].getAttribute('name') == nameMatch || tableCells[i].id == nameMatch) {
      tableCells[i].width = 125;
    }
  }
}

function _addCell(grandParentElem, parentElem, cellID) {
  var cell = document.createElement('td');
  cell.style.verticalAlign = "top";
  parentElem.appendChild(cell);
  if (/\S/.test(cellID)) {
    cell.id = _uniqueName(grandParentElem, cellID);
    grandParentElem[cellID] = cell;
  }
}

function _addDDSDisplay(elem) {
  if (!elem.statusCell) {
    return false;
  }
  var ddsTable = document.createElement('table');
  ddsTable.setAttribute('border', '0');
  ddsTable.setAttribute('cellpadding', '0');
  ddsTable.setAttribute('width', '100%');

  var row1 = ddsTable.insertRow(0);
  _addCell(elem, row1, 'indicatorCell');
  _addCell(elem, row1, 'infoCell');
  row1.style.height = '20px';

  var row2 = ddsTable.insertRow(1);
  _addCell(elem, row2, '');
  _addCell(elem, row2, 'actionCell');

  elem.indicatorCell.style.paddingRight = '2px';
  elem.infoCell.width = '100%';
  elem.statusCell.appendChild(ddsTable);

  var indicator = document.createElement('img');
  indicator.src = "/rmi/images/progress_indicator.gif";
  indicator.style.display = "none";
  elem.indicatorCell.appendChild(indicator);

  if (!_params['autoCheck']) {
    var doseCheckButton = document.createElement('button');
    doseCheckButton.innerHTML = 'Check Single Dose';
    doseCheckButton.onmousedown = function(){btnMouseDown(this);};
    doseCheckButton.onclick = function(){_startCall(elem.inputElements[0], true);return false;};
    doseCheckButton.className = "btn size_mlrg Blank_mlrg_normal";
    elem.indicatorCell.colSpan = 2;
    elem.indicatorCell.appendChild(doseCheckButton);
  }
  return true;
}

function _appendField(parentElem, fieldID, attributeName) {
  var elemID = _getID(parentElem);

  // _0 indicates Rx Long List order
  var suffix = (elemID.toLowerCase() != "body") ? '_' + elemID : '_0';
  fieldID = fieldID + suffix;

  var newField = document.createElement('input');
  newField.setAttribute('type', 'hidden');
  newField.setAttribute('id', fieldID);
  newField.setAttribute('name', fieldID);
  newField.setAttribute('fromDDS', 1);

  parentElem.statusCell.appendChild(newField);
  parentElem[attributeName] = newField;
}

function _buildCacheKey(data) {
  var wsParams = [];
  data['DoseAmount'] = _formatDose(data['DoseAmount']);
  for(var e in _wsInputs) {
    wsParams.push(_wsInputs[e] + '=' + encodeURIComponent(data[_wsInputs[e]]));
  }
  return wsParams.join('&');
}

// Check validity of input parameters before making a call
function _checkInput(resElem) {
  var missing = [];
  var badInput = [];

  var data = _getInputParamValues(resElem)
  for(var e in data) {
    if (!/\S/.test(data[e])) {
      missing.push('<b>' + _parameterNames[e] + '</b>');
    } else if (e == 'DoseAmount') {
      var amount = _formatDose(data[e]);
      if (amount == undefined || !/\S/.test(amount)) {
        badInput.push('<b>' + _parameterNames[e] + '</b>');
      }
    }
  }
  if (_params['WeightInKG'] <= 0) {
    missing.push('<b>Weight in KG</b> is');
  }

  var errors = [];
  if (missing.length > 0) {
    errors.push(joinWithAnd(missing) + " required for dose check");
  }

  if (badInput.length > 0) {
    errors.push(joinWithAnd(badInput) + " must be a positive decimal");
  }

  var evalue = _getID(resElem);
  _needsOverride[resElem.name + '|' + evalue] = false;

  var result;
  _setOverrideLink(resElem, false);
  if (errors.length > 0) {
    result = {'DoseCheckStatus':'unabletocheck', 'InputError':true};
    _setInfo(resElem, result, errors.join('. ') + '.');
  } else {
    result = {'DoseCheckStatus':'clear', 'InputError':false};
    _setInfo(resElem, result, '');
  }
  _setIndicator(resElem, result, '');

  return (errors.length < 1);
}

/* Find the parent form for a particular element and attach or detach pending
   call checks to the submission of the form.  Also handle functions that may
   be used to submit the form without providing an onsubmit */
function _configureForm(elem, addEvents) {
  if (!elem.form) {
    return;
  }

  var $form = jQuery(elem.form);

  if ($form.attr('ddsConfigured') == 'true') {
    return;
  }
  $form.attr('ddsConfigured', 'true');

  if (addEvents) {
    $form.on('click.dds', ':submit', function(evt) { if (!_formSubmitCheck()) { evt.stopPropagation(); return false; } });
  }
  else {
    $form.off('click.dds');
  }
}

/* Perform input element configuration/remove configuration.  Links trigger
   elements to child elements and adds display information, or removes all
   of the configuration in the case of unchecking a checkbox. */
function _configureInputs(elem) {
  if (!elem.tagName && !elem.triggerElem && !elem.value) {
    elem = event.srcElement;
  }
  var cbxConfig = false;

  // Handle checkboxes
  var clearSetup = false;
  if (elem.type && elem.type.toLowerCase() == "checkbox") {
    cbxConfig = true;

    // If the checkbox is currently showing as unchecked, deconfigure
    clearSetup = !elem.checked;
  }
  else if (elem.type && elem.type.toLowerCase() == "select") {
    clearSetup = true;
  }

  if (clearSetup) {
    var elemID = _getID(elem);
    var eid = elem.triggerElem ? elem.triggerElem.name : elem.name;
    _needsOverride[eid + '|' + elemID] = false;
    _removePendingCall(elem);
    _setupInputElements(elem, false);
    _configureForm(elem, false);
    elem.inputElements = null;
    elem.addedResultFields = false;
    removeChildren(elem.statusCell);

    return;
  }

  // Do configuration - it has not been done already
  if(!elem.inputElements) {
    var inputsList = [];
    for (var e in _wsInputs) {
      if (_params[_wsInputs[e]]) {
        var inputElem = _getInputElement(elem, _params[_wsInputs[e]]);
        if (inputElem) {
          inputElem.serviceParamName = _wsInputs[e];
          inputsList.push(inputElem);
        }
      }
    }

    // Continue setup only if all required inputs were found
    if (inputsList.length == _wsInputs.length) {
      elem.inputElements = inputsList;
      var configElem = cbxConfig ? elem : elem.inputElements[0];
      // Do not continue setup unless termID has a value or comes from a select
      // (which may not have a value, but could be changed by the user.)
      var termID = _getInputElement(configElem, _params['TermID']);
      if (/\S/.test(termID.value) || /^select/.test(termID.tagName)) {
        _setupInputElements(elem, true);
        _configureForm(configElem, true);
        if (_addDDSDisplay(elem)) {
          _startCall(configElem, _params['autoCheck']);
        }
      }
    }
  }
}

function copyInfo(elem) {
  _removePendingCall(elem);

  var textElem = document.getElementById('timeoutCopy')
  if (!textElem) {
    textElem = document.createElement('textarea');
    textElem.setAttribute('name', 'timeoutCopy');
    textElem.setAttribute('id',   'timeoutCopy');
    textElem.style.display = 'none';
    document.body.appendChild(textElem);
  }

  var loc = window.location.href.replace(/(\?|&)[pc]=\d{14}/g, '');
  var req = elem.url;

  /* De-identify request age if greater than 89 years old, and/or weight is
     greater than 300 pounds. */
  if (_params['AgeInDays'] > 32485) {
    var newAge = Math.floor(Math.random() * 89) * 365;
    req = req.replace(/&AgeInDays=\d+/, '&AgeRand=1&AgeInDays=' + newAge);
  }
  if (_params['WeightInKG'] > 136) {
    var newWeight = Math.floor(Math.random() * 136);
    req = req.replace(/&WeightInKG=[\.\d]+/, '&WeightRand=1&WeightInKG=' + newWeight);
  }

  textElem.value = "Time: " + (new Date()) + "\r\nLocation: " + loc + "\r\nDrug: " + elem.drug + "\r\nRequest: " + req;
  var copied = textElem.createTextRange();
  copied.execCommand('RemoveFormat');
  copied.execCommand('Copy');

  alert('Request information copied to clipboard');
}

// Process DDS web service responses
function _ddsResponseHandler(xmlhttp1) {

  // Typically expect a JSON associative array back
  try {
    eval("var res = " + xmlhttp1.responseText);
  }

  // If that does not work, perhaps it is XML...
  catch(e) {
    try {

      // Looks like XML, do a redirect to ibex00.
      var errType = xmlhttp1.responseText.match(/<error type="?(\w)"?/i);
      if (errType) {
        window.location = "ibex00.ibx?r=ibex7d.ibx&t=" + errType[1];
        return;
      }

    // We have no idea what this is.
    } catch (ex) {
      alert("Error processing response from DDS web service:\n\n" + xmlhttp1.responseText);
      return;
    }
  }

  var elem = _findInput(res['eid'], res['evalue']);

  // The request timed out
  if (res['tout']) {
    var eid = res['eid'];
    var evalue = res['evalue'];
    var ddsURL = res['ddsURL'];
    res = _getInputParamValues(elem);
    res['eid'] = eid
    res['evalue'] = evalue;
    res['DoseCheckStatus'] = 'timedout';
    res['ErrorMessage'] = ddsURL;
    _responseDisplay(res);

  /* Cache all responses, but only display them to the user if the current
     inputs are the same as what we received in the response, a timeout has
     not occurred, and the element is still configured for DDS */
  } else if (_hasPendingCall(elem, true)) {
    var receivedCacheKey = _buildCacheKey(res);
    _responseCache[receivedCacheKey] = res;

    if (elem.inputElements) {
      var currentCacheKey = _buildCacheKey(_getInputParamValues(elem));
      if (receivedCacheKey == currentCacheKey) {
        _responseDisplay(res);
      } else if (_responseCache[currentCacheKey]) {
        _responseDisplay(_responseCache[currentCacheKey]);
      } else {
        _setResults(elem, {'DoseCheckStatus':'clear'});
      }
    }
  }
}

function _findInput(eid, evalue) {
  if (!_inputStore[eid]) {
    _inputStore[eid] = {};
  }
  if (!_inputStore[eid][evalue]) {
    var tagElems = document.getElementsByTagName(evalue);
    if (tagElems.item(0)) {
      _inputStore[eid][evalue] = tagElems.item(0);
    } else {
      var elems = document.getElementsByName(eid);
      if (elems) {
        for (var i=0; i<elems.length; i++) {
          if (elems[i].value == evalue) {
            _inputStore[eid][evalue] = elems[i];
            break;
          }
        }
      }
    }
  }
  return _inputStore[eid][evalue];
}

function _formatDose(doseVal) {
  var parts = [];
  var badPart = false;

  // If dose does not start with a decimal point or a number, and end with
  // a number, we're done.
  doseVal = doseVal.toString();
  doseVal = doseVal.replace(/\s+$/, '');
  doseVal = doseVal.replace(/^\s+/, '');
  if (!/^[\.\d]/.test(doseVal) || !/\d$/.test(doseVal)) {
    return;
  }

  // Find ranges or just use the only value provided
  if (/\-/.test(doseVal)) {
    parts = doseVal.split(/\s*\-\s*/);
    if (parts.length != 2) {
      return;
    }
  } else {
    parts.push(doseVal);
  }

  for(var i=0; i<parts.length; i++) {
    try {
      // Remove leading/trailing whitespace and convert slashes
      parts[i] = "" + parts[i];
      parts[i] = parts[i].replace(/\s+$/, '');
      parts[i] = parts[i].replace(/^\s+/, '');
      parts[i] = parts[i].replace(/\s*(\/|\\)\s*/, '/');

      /* We're only going to support /, ., numbers, and spaces in range portions.
         If this amount contains something else, or starts with multiple 0s,
         it's invalid so pretend it's totally empty */
      if(parts[i].search(/[^\/\.\d ]/) > -1 || /^00/.test(parts[i])) {
        parts[i] = '';
        badPart = true;
      }

      // Find fractions, convert mixed numbers to whole+fraction
      var matches = parts[i].match(/\d\s+\d+\/\d/g);
      if (matches) {
        for(var j=0; j<matches.length; j++) {
          var newStr = "" + matches[j];
          newStr = newStr.replace(/\s+/g, '+');
          parts[i] = parts[i].replace(matches[j], newStr);
        }
      }

      var dividers = parts[i].match(/\//g);
      if (dividers && dividers.length > 1) {
        parts[i] = '';
        badPart = true;
      }

      // Turn fractions into decimal equivalents
      parts[i] = parseFloat(eval(parts[i]));
    } catch (e) {
      parts[i] = '';
      badPart = true;
    }

    // Final format/range check
    if ((!/(^\s*\d*\.?\d*[1-9]+\d*\s*$)|(^\s*[1-9]+\d*\.\d*\s*$)/.test(parts[i])) ||
          (parseFloat(parts[i]) > _MAX_DOSE)) {
      parts[i] = '';

      // Don't fail for zero, it's no good for the service, but fine in ranges
      if (parts[i] != 0) {
        badPart = true;
      }
    }
  }

  // Sort into descending order because we want the highest number found
  parts = parts.sort(descendingNumericSort);

  // If dealing with a range and part of it was bad, the whole thing is bad
  if (parts.length > 1 && badPart) {
    parts[0] = '';
  }

  // Return the highest number found
  return parts[0];
}

// Check for whether or not a form with DDS elements can be submitted
function _formSubmitCheck() {
  if ( !_noPendingCalls() ) {
    return false;
  }

  if ( _needsOverrides() ) {
    return false;
  }

  return true;
}

// Return the cache key for an element with a given ID and value
function _getCacheKey(eid, evalue) {
  return _buildCacheKey(_getInputParamValues(_findInput(eid, evalue)));
}

function _getID(elem) {
  if (!elem.eID) {
    var eID = "";
    if (elem.triggerElem) {
      eID = elem.triggerElem.value ? elem.triggerElem.value : elem.triggerElem.tagName;
    } else if (elem.value) {
      eID = elem.value;
    } else {
      eID = elem.tagName;
    }
    elem.eID = eID ? eID : '';
  }
  return elem.eID;
}

/* Return the screen element associated with a given a parent/trigger element
   and a setup parameter generic name */
function _getInputElement(parentElem, elemName) {
  if (!parentElem[elemName]) {
    var uniq = _getUniqueIdentifier(parentElem);
    var uniqElemName = elemName;
    // For Rx writer: strip off section information from value
    if (uniq) {
      uniq = uniq.replace(/_\d+-\d+$/, '');
      uniqElemName = uniqElemName.replace(/\$\$uniq\$\$/i, uniq);
    }
    parentElem[elemName] = document.getElementById(uniqElemName) || document.getElementsByName(uniqElemName).item(0);
  }
  return parentElem[elemName];
}

/* Given a parent/trigger element, return an associative array of data with web
   service parameter names and values for the element */
function _getInputParamValues(elem) {
  var inputs = (elem.inputElements) ? elem.inputElements : elem.triggerElem.inputElements;
  var data = {};
  for(var i=0; i<inputs.length; i++) {
    var paramName  = inputs[i].serviceParamName;
    var paramValue = inputs[i].value;
    if(paramName == 'RouteID') {
      paramValue = paramValue.toLowerCase();
      paramValue = _params['routes'][paramValue] ? _params['routes'][paramValue] : (_params['routes'][paramValue] === undefined && !/^\d+$/.test(paramValue) ? paramValue : '');
    }
    data[paramName] = paramValue;
  }
  return data;
}

function _getMedName(elem) {
  var medName = "";
  var medNameElem = elem.medNameInput;
  if (medNameElem) {
    if (medNameElem.tagName.toLowerCase() == "select") {
      medName = medNameElem.options[medNameElem.options.selectedIndex].text;
    } else {
      medName = medNameElem.value;
    }
  }
  return (medName.split(' : '))[0];
}

// Get the unique identifier for a given parent element
function _getUniqueIdentifier(parentElem) {
  var match = /(\d+)$/.exec(parentElem.name);
  if (match && match[0]) {
    uniq = match[0]
  } else {
    uniq = parentElem.value;
  }
  return uniq;
}

// Check to see if a given element has a pending web service call
function _hasPendingCall(elem, paramsMatch) {
  var elem = elem ? elem : this;
  var elemID = _getID(elem);

  if (_pendingCalls[elemID]) {
    if (paramsMatch) {
      var currentCacheKey = _buildCacheKey(_getInputParamValues(elem));
      return (_pendingCalls[elemID]['cacheKey'] == currentCacheKey) ? true : false;
    }
    return true;
  }
  return false;
}

// Perform a web service call
function _makeCall(elem) {
  var resElem = elem.triggerElem ? elem.triggerElem : elem;

  if(!_checkInput(resElem)) {
    _removePendingCall(elem);
    return;
  }

  var eid = elem.triggerElem ? elem.triggerElem.name : elem.name;
  var elemID = _getID(elem);
  var cacheKey = _getCacheKey(eid, elemID);

  // Already made this call - use cached response
  if (_responseCache[cacheKey]) {
    _responseDisplay(_responseCache[cacheKey], eid, elemID);

  // Make the call
  } else {
    var wsParams = 'eid=' + eid + '&evalue=' + elemID + '&BSA=' + _params['BSA']
    + '&AgeInDays=' + _params['AgeInDays'] + '&WeightInKG=' + _params['WeightInKG']
    + '&TermTypeID=' + _params['TermTypeID']
    + '&method=' + (_params['method'] || 'DoSingleDoseMaxCheck');
    _setResults(resElem, {});
    var ddsURL = "ibex7d.ibx?" + wsParams + '&' + cacheKey;
    sendRequest(ddsURL, _ddsResponseHandler);
    _pendingCalls[elemID]['receiveResponseTimeout'] = setTimeout(function(){_ddsResponseHandler({'responseText':"{'eid':'" + eid + "','evalue':'" + elemID + "','tout':true,'ddsURL':'" + ddsURL + "'}"})}, _params['tout']);
  }
}

// Run an "overrides required" check and display an error if necessary
function _needsOverrides() {
  if (_params['overrideItem'] == 'R') {

    //If there user is just adding the drug to their QL don't worry about dose checking
    var rxCbx = document.getElementById('rx_checkbox');
    var emCbx = document.getElementById('enter_med');

    if ((rxCbx && rxCbx.type.toLowerCase() == "checkbox" && !rxCbx.checked) ||
        (emCbx && emCbx.type.toLowerCase() == "checkbox" && !emCbx.checked)) {
      return false;
    }

    var _overrideStatus = getOverrideStatus();
    var errMsg = [];
    //TODO: Change override.js
    for(var e in _needsOverride) {
      if (_needsOverride[e]) {
        var parts = e.split('|');
        var eid = parts[0];
        var evalue = parts[1];
        // 0 indicates Rx Long List order
        var ovrCheck = (eid == "undefined" && evalue.toLowerCase() == "body") ? "0" : evalue;
        if (!_overrideStatus[ovrCheck]) {
          errMsg.push(_getMedName(_findInput(eid, evalue)));
        }
      }
    }

    if (errMsg.length > 0) {
      var endChar = (errMsg.length > 1) ? 's' : '';
      var overrideMessage = "Override" + endChar + " for " + joinWithAnd(errMsg) + " must be completed first."
      if (_params['overridePerm'] != 'W') {
        overrideMessage += "\n\nYou do not have permission to enter overrides. Adjust your order" + endChar + " or find a user with override permission.";
      }
      alert(overrideMessage);
      clearFormSubmittedFlag();
      enableTabsAndSubmits(_params['formId']);
      return true;
    }
  }
  return false;
}

// Check to see if there are no pending web service calls
function _noPendingCalls() {
  // TODO: Accelerate pending calls here?
  for(var e in _pendingCalls) {
    return false;
  }
  return true;
}

// TODO: This needs to be cleaned up
function _popupOverride(elem, eid, evalue) {
  setDataItem(_params['overrideItem']);
  var elemID = _getID(elem);
  setUniqueSuffix(elemID.toLowerCase() != 'body' ? elemID : '0');

  _overrideLink = _findInput(eid, evalue).actionCell.childNodes[0];
  var ovrFunc = function(res) {
    if (/\S/.test(res['value'])) {
      _overrideLink.innerHTML = 'Override Entered';
      _overrideLink.style.fontWeight = 'bold';
    } else {
      _overrideLink.innerHTML = 'Override';
      _overrideLink.style.fontWeight = '';
    }
    _overrideLink.title = res['value'];

  };
  displayOverride(_getMedName(elem.triggerElem ? elem.triggerElem : elem) + " - Dose Override Reason", ovrFunc);
}

// Remove a pending web service call for a particular parent/trigger element
function _removePendingCall(elem) {
  var elemID = _getID(elem);
  if (_pendingCalls[elemID]) {
    clearTimeout(_pendingCalls[elemID]['makeCallTimeout']);
    clearTimeout(_pendingCalls[elemID]['receiveResponseTimeout']);
    delete(_pendingCalls[elemID]);
  }

  // if we don't have any more pending calls, allow clicking of the submits
  if (_params['formId'] && _noPendingCalls()) {
    enableTabsAndSubmits(_params['formId']);
  }
}

// Display the results of a web service call or a cached response
function _responseDisplay(res, eid, elemID) {
  var elem = (eid) ? _findInput(eid, elemID) : _findInput(res['eid'], res['evalue']);
  if (elem && elem.inputElements) {
    // Only cancel the element's pending call if it's for the current input set
    if (_hasPendingCall(elem, true)) {
      _removePendingCall(elem);
    }
    if (res['DoseCheckStatus']) {
      res['DoseCheckStatus'] = res['DoseCheckStatus'].toLowerCase();
      if (_params['overrideItem'] == 'R') {
        var elemID = _getID(elem);
        setUniqueSuffix(elemID.toLowerCase() != 'body' ? elemID : '0');
        setOverrideDone(false);
        _needsOverride[res['eid'] + '|' + res['evalue']] = (res['DoseCheckStatus'] == 'failed') ? true : false;
      }
    } else if (res['DoseCheckStatus'] != 'timedout') {
      res['DoseCheckStatus'] = 'unabletocheck';
      res['UnableToCheckMessage'] = res['ErrorMessage'];
    }
    if (!document.getElementById('override_layer')) {
      var hasFixedHeader = (document.getElementById('fixed_header')) ? true : false;
      eval("var data = " + _params['override']);
      if (data.actions) {
        for (var i=0; i<data.actions.length; i++) {
          var action = data.actions[i];
          if(action.id == "fixed_header" && !hasFixedHeader) {
            action.id = "body";
          }
        }
      }
      ajaxJsonHandler(data);
    }
    _setResults(elem, res);
  }
}

// Show or hide the "Override" link
function _setOverrideLink(elem, show, eid, evalue) {
  var actionCell = elem.actionCell;
  if (show) {
    if (_params['overridePerm'] == 'W' && _params['overrideItem'] != "A") {
      if(!actionCell.innerHTML) {
        var overrideStyle = (_params['overrideItem'] == "R") ? "color:red;text-decoration:underline" : "";
        actionCell.innerHTML = '<a class="standard_link" style="cursor:pointer;' + overrideStyle + '"></a>';
      }
      var ovrLink = actionCell.childNodes[0];
      ovrLink.onclick = function() { _popupOverride(elem.inputElements[0], eid, evalue) };
      ovrLink.innerHTML = 'Override';
      ovrLink.style.fontWeight = '';
      ovrLink.title = '';
    }
    actionCell.style.visibility = 'visible';
  } else {
    if (actionCell) actionCell.style.visibility = 'hidden';
  }
}

// TODO: Can these switches be simplified?
function _setResults(elem, result) {
  var eid = result['eid'];
  var evalue = result['evalue'];
  _setOverrideLink(elem, false);
  switch(result['DoseCheckStatus']) {
    case 'unabletocheck':
      _setInfo(elem, result, result['UnableToCheckMessage']);
      break;
    case 'timedout':
      _setInfo(elem, result, result['ErrorMessage']);
      break;
    case 'failed':
      _setInfo(elem, result, "Dose is " + result['MSDPercentageVarianceDisplay'] + '% higher than maximum single dose');
      _setOverrideLink(elem, true, eid, evalue);
      break;
    default:
      _setInfo(elem, result);
  }

  // Collect dose, unit and route for tiptext display
  var title = 'Dose/Unit: ' + result['DoseAmount'] + " " + result['DoseUnit'] + " Route: " + (_params['route_desc'][result['usedRoute']] || result['usedRoute']);
  // Pass title to _setIndicator
  _setIndicator(elem, result, title);
}

function _setIndicator(elem, result, newTitle) {
  var $indicator = jQuery(elem.indicatorCell.childNodes[0]);
  var attrs = {title: newTitle};
  switch(result['DoseCheckStatus']) {
    case 'passed':
      attrs.src = (result['IsRenalImpairment'] != "false" || result['IsHepaticImpairment'] != "false") ? "/rmi/images/drc_passed_caveat.png" : "/rmi/images/drc_passed.png";
      $indicator.show();
      break;
    case 'timedout':
      $indicator.hide();
      break;
    case 'unabletocheck':
      attrs.src = "/rmi/images/unable_to_check.png";
      $indicator.show();
      break;
    case 'clear':
      $indicator.hide();
      break;
    case 'failed':
      attrs.src = "/rmi/images/out_of_range.png";
      $indicator.show();
      break;
    default:
      attrs.src = "/rmi/images/progress_indicator.gif";
      $indicator.show();
  }
  $indicator.attr(attrs);
  if (result['DoseCheckStatus'] != 'clear') {
    if (!_params['autoCheck']) {
      elem.indicatorCell.childNodes[1].style.display = "none";
    }
    elem.indicatorCell.colSpan = 1;
  }
}

function _setInfo(elem, result, tipText) {
  var infoCell = elem.infoCell;
  var termID = _getInputElement(elem, _params['TermID']);
  var newHTML;
  tipText = tipText ? tipText : '';

  if (result['DoseCheckStatus'] == 'passed') {
    var impairments = [];
    if (result['IsRenalImpairment'] != "false") {
      impairments.push('Renal');
    }
    if (result['IsHepaticImpairment'] != "false") {
      impairments.push('Hepatic');
    }
    if (impairments.length > 0) {
      tipText = "Dosing of this drug is affected by " + joinWithAnd(impairments) + " impairment";
    }
  }

  var linkText = '<a id="more_info" class="standard_link" href="" onclick="displayDosageInfo(\'' + ibex + '\', \'' + termID.value + '\', \'ibex7d.ibx\'); return false;" title="' + tipText + '">';
  var userMessage = '';

  switch(result['DoseCheckStatus']) {
    case 'passed':
      userMessage = (impairments.length > 0) ? (impairments.join('/') + " Dosing") : "";
      newHTML = linkText + userMessage + "</a>";
      break;
    case 'timedout':
      userMessage = "Single Dose Check Request Timed Out";
      newHTML =  "<a class=\"popup_required\" href=\"#\" onclick=\"copyInfo(this);return false;\" url=\"" + tipText + "\" drug=\"" + _getMedName(elem) + "\" title=\"Copy request information to clipboard\"><b>" + userMessage + "</b></a>";
      break;
    case 'unabletocheck':
      userMessage = tipText.replace(/<\/?.*?>/gi, '');
      newHTML = result['InputError'] ? tipText : "<span><b>" + linkText + tipText + "</a></b></span>";
      break;
    case 'failed':
      userMessage = "Single Dose Exceeded";
      newHTML = "<b>" + linkText + userMessage + "</a></b>";
      break;
    default:
      userMessage = newHTML = '';
  }

  if (infoCell && newHTML != infoCell.currentHTML) {
    infoCell.innerHTML = infoCell.currentHTML = newHTML;

    if (!elem.addedResultFields) {
      _appendField(elem, 'drc_status', 'checkStatusBox');
      _appendField(elem, 'drc_message', 'messageBox');
      _appendField(elem, 'drc_percent_over', 'percentOverBox');
      elem.addedResultFields = true;
    }

    var elemID = _getID(elem);
    setUniqueSuffix(elemID.toLowerCase() != 'body' ? elemID : '0');
    var ovrField = getHiddenOverrideReason();
    if (ovrField) {
      ovrField.value = '';
    }
    elem.checkStatusBox.value = result['DoseCheckStatus'] != 'clear' ? result['DoseCheckStatus'] : '';
    elem.messageBox.value = userMessage;
    elem.percentOverBox.value = result['MSDPercentageVarianceDisplay'] || '0';
  }
}

/* For a given parent/trigger element, add or remove web service call queueing
   event handlers on all of its 'child' elements and link the children to the
   parent or unlink them */
function _setupInputElements(parentElem, addEvents) {
  if (parentElem.inputElements) {
    for(var i=0; i<parentElem.inputElements.length; i++) {
      var inputElem = parentElem.inputElements[i];
      var $inputElem = jQuery(inputElem);
      if (addEvents) {
        var cf = function(){ _startCall(this) };
        inputElem.triggerFunc = cf;
        inputElem.triggerElem = parentElem;
        inputElem.restoreAutocomplete = inputElem.autocomplete;
        inputElem.autocomplete = 'off';

        $inputElem
          .on('keyup.dds',  cf)
          .on('blur.dds', disableFieldOnBlur)
          .on('focus.dds', enableFieldOnFocus);
        if ($inputElem.parent().hasClass('super_search') || $inputElem.hasClass('autocomplete_field') || $inputElem.prop('type').toLowerCase() == 'hidden' || !$inputElem.is(':visible')) {
          $inputElem.on('change.dds', cf);
        }
      }
      else {
        $inputElem
          .off('change.dds')
          .off('keyup.dds')
          .off('blur.dds')
          .off('focus.dds');
        inputElem.triggerElem = null;
        inputElem.autocomplete = inputElem.restoreAutocomplete;
      }
    }

    if (_params['StatusCell']) {
      parentElem.statusCell = _getInputElement(parentElem, _params['StatusCell']);
    }
    if (_params['medName']) {
      parentElem.medNameInput = _getInputElement(parentElem, _params['medName']);
    }
  }
}

// Queue a web service call for a provided element
function _startCall(elem, immediate) {
  if (!elem.triggerElem && !elem.value) {
    elem = event.srcElement;
  }
  var elemID = _getID(elem);
  var resElem = elem.triggerElem ? elem.triggerElem : elem;

  if (!_params['autoCheck']) {
    if(!_checkInput(resElem)) {
      resElem.indicatorCell.childNodes[1].style.display = "none";
      resElem.indicatorCell.colSpan = 1;
      return;
    } else {
      resElem.indicatorCell.childNodes[1].style.display = "";
      resElem.indicatorCell.colSpan = 2;
    }
  }

  var eid = elem.triggerElem ? elem.triggerElem.name : elem.name;
  var cacheKey = _getCacheKey(eid, elemID);

  // Instead of delaying cached response or error display, do it automatically here
  if (_responseCache[cacheKey]) {
    _responseDisplay(_responseCache[cacheKey], eid, elemID);
  } else {
    if (!_params['autoCheck'] && !immediate) {
      return;
    }

    if (_checkInput(resElem)) {
      _removePendingCall(elem);
      var cf = function() { _makeCall(elem); };
      _pendingCalls[elemID] = {
        'cacheKey'        : cacheKey,
        'makeCallTimeout' : setTimeout(cf, (immediate ? 0 : _params['delay'])),
        'func'            : cf
      };
      // don't allow clicking of the submits when we're making a call
      if (_params['formId']) {
        disableTabsAndSubmits(_params['formId']);
      }
    }
  }
}

/* Generate a unique name based on a parent/trigger element's unique identifier
   and a provided element name */
function _uniqueName(parentElem, elemName) {
  var uniq = _getUniqueIdentifier(parentElem);

  // For Rx writer: strip off section information from value
  if (uniq) {
    uniq = uniq.replace(/_\d+$/, '');
    elemName = elemName + "_" + uniq;
  }
  return elemName;
}
