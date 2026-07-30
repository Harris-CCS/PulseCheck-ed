// Columns to hide, per device type
var hideCols = {
  'A' : {'location':1,'pfunction':1,'ptype':1},
  'E' : {'dname':1,'location':1,'tray':1,'pfunction':1},
  'Z' : {'dname':1,'location':1,'tray':1,'pfunction':1},
  'M' : {'dname':1,'location':1,'tray':1,'pfunction':1,'ptype':1}, 
  'N' : {'dname':1,'location':1,'tray':1,'pfunction':1,'ptype':1}, 
  'P' : {'dname':1,'ptype':1,'tray':1},
  'I' : {},
  'W' : {'dname':1,'tray':1},
  'D' : {'dname':1,'tray':1},
  'C' : {'dname':1,'ptype':1,'location':1,'tray':1,'pfunction':1},
  'L' : {'location':1,'ptype':1,'pfunction':1},
  '2' : {'location':1,'ptype':1,'pfunction':1},
  'S' : {'dname':1,'location':1,'tray':1,'pfunction':1}
};

// All output options, with types they apply to, and possible default display
var outputInfo = [
  {'text':'Single', 'value':'I', 'types':{'S':1}},
  {'text':'PCL',    'value':'C', 'types':{'I':1,'W':1},       'default':1},
  {'text':'Multi',  'value':'M', 'types':{},                  'default':1},
  {'text':'PS',     'value':'P', 'types':{'I':1,'W':1,'D':1}, 'default':1},
  {'text':'Sml',    'value':'S', 'types':{'E':1,'Z':1}},
  {'text':'Std',    'value':'N', 'types':{'E':1,'Z':1}},
  {'text':'XML',    'value':'X', 'types':{'I':1,'W':1}}
];


// Hide/show input elements and populate drop down values based on chosen device type
function changeOptions(device) {
  var dType = device.value;
  var dc = device.form;
  if (!dType) {
    dType = 'I';
  }

  var toggleElem = document.getElementById('toggle_' + (dc.num ? dc.num.value : '0'));
  if (toggleElem) {
    toggleElem.style.visibility = (dType == 'I' ? '' : 'hidden');
  }
  
  var num = dc.num ? dc.num.value : '0';
  for(var i=0; i<dc.elements.length; i++) {
    var curElem = dc.elements[i];
    var curName = curElem.name;
    
    if (curName == 'vdevice') {
      if (dType != 'I') {
        curElem.style.display = 'none';
      }
      continue;
    }
    
    // Hide columns that do not apply to this type, keep the ones that do
    curElem.style.display = hideCols[dType][curName] ? 'none' : '';
    
    // Set output options
    if (curName == 'ptype' && curElem.style.display != 'none') {
      // Keep original selection from drop down, to restore if original device type is re-selected.
      if(!curElem.selectedValue) {
        curElem.selectedValue = curElem.value;
      }
      _clearDD(curElem);
      
      var optPos = _populateOutputs(curElem, dType);
      
      // No options were added - use the defaults
      if (optPos == 0) {
        _populateOutputs(curElem, 'default');
      }
    }
  }
}

// Check required fields
var _scannerAvailable = false;
function CheckRequired(elem) {
  var errs = new Array();
  var dc = elem ? elem.form : document.cv;
  var num = elem ? dc['num'].value : '0';
  var addrInput = 'address_' + num;

  // Check virtual device setup first and fail immediately if necessary
  var vDev = dc['vdevice'];
  if (vDev && vDev.style.display != 'none') {
    var selDevs = 0;
    for(var i=0; i<vDev.options.length; i++) {
      if (vDev.options[i].selected) {
        selDevs++;
      }
    }
    
    // Only fail when there is one selection. 0 selections is ok, 2 or more is also ok.    
    if (selDevs == 1) {
      alert("More than one printer must be picked if setting up a virtual printer");
      return false;
    }
  }
   
  // Now check required fields
  if (!/\S/.test(dc.descrip.value)) {
    errs.push(dc.descrip.getAttribute('display'));
  }
  if (!/\S/.test(dc[addrInput].value) && dc.type.value != 'D') {
    errs.push(dc[addrInput].getAttribute('display'));
  }
  if (dc.dname && dc.dname.type != 'hidden' && dc.dname.style.display != 'none' && !/\S/.test(dc.dname.value)) {
    errs.push(dc.dname.getAttribute('display'));
  }
  if (!/\S/.test(dc.type.value)) {
    errs.push(dc.type.getAttribute('display'));
  }
  if (dc.pfunction && dc.pfunction.type != 'hidden' && dc.pfunction.style.display != 'none' && !/\S/.test(dc.pfunction.value)) {
    errs.push(dc.pfunction.getAttribute('display'));
  }

  if (errs.length > 0) {
    alert("The following field(s) are required:\n" + errs.join('\n'));
    return false;
  }
  return true;
}

// Check availability of a network scanner
function checkAvailability(scannerName) {
  if (/\S/.test(scannerName)) {
    sendRequest('ibex16.ibx?addr_scanner=' + encodeURIComponent(scannerName), {'handler':_availResponseHandler,'async':false});
  }
}

// Set the default values for the inputs in a provided form element
function defaultValues(frm) {
  var dc = document.forms[frm];
  var num = dc['num'] ? dc['num'].value : '0';
  var addrInput = 'address_' + num;  
  dc.elements['descrip'].value = '';
  dc.elements[addrInput].value = '';
  dc.elements['dname'].value = '';
  dc.elements['type'].value = 'I';
  dc.elements['location'].value = '';
  dc.elements['ptype'].value = 'P';
  dc.elements['tray'].value = 'D';
  dc.elements['pfunction'].value = 'X'; 
  dc.elements['status'].checked = true;  
}

// Filter table rows based on an object's value
function filterBy(obj, tableId) {
  var tbl = document.getElementById(tableId);
  if (!tbl) {
    return;
  }
  var tableRows = tbl.rows;

  var searchVal = obj.value.replace(/([.*+?|(){}[\]\\])/g, '\\$1');
  var re = new RegExp("^" + searchVal, "i");
  var filterText = (/\S/.test(obj.value));
  for(var i=2; i<tableRows.length; i++) {
    var parentForm = jQuery(tableRows[i]).first('form');
    var matchElem = findChild(parentForm, obj.name, obj.tagName);
    tableRows[i].style.display = '';

    if (!matchElem) {
      tableRows[i].style.display = filterText ? 'none' : '';
      continue;
    }

    if (filterText) {
      var tn = matchElem.tagName.toLowerCase();
      if (/^select/.test(tn)) {
        tableRows[i].style.display = (matchElem.value != obj.value) ? 'none' : '';
      } else if (/^input/.test(tn)) {
        if (matchElem.type == obj.type) {
          tableRows[i].style.display = (re.test(matchElem.value)) ? '' : 'none';
        } else {
          tableRows[i].style.display = 'none';
        }
      } else {
        tableRows[i].style.display = 'none';
      }
    }
  }
}

// Find a matching child element for filtering
function findChild(parObj, childName, filterTag) {
  if (!filterTag) {
    filterTag = '*';
  }
  var $childObjs = parObj.find(filterTag);
  childName = childName.split('_')[0];
  var matchLen = childName.length;
  var matchedChild = null;
  $childObjs.each(
    function(i) {
      if (this.name.substring(0, matchLen) == childName) {
        matchedChild = this;
        return true;
      }
    }
  );
  
  return matchedChild;
}

// Populate the virtual printer device options
function rebuildVirtualOptions(num, useOtherType) {
  var dc = document.forms['form_' + num];
  
  // Store selected device options for appropriate output type. Could be
  // based on the output type currently displayed, or the other type available,
  // (only PCL and PS are available) based on the user action.
  var storeType = (dc.ptype.value == 'C' ? 'P' : 'C');
  if (useOtherType) {
    storeType = (storeType == 'C' ? 'P' : 'C');
  }
  if (dc.vdevice.selectedOptions == undefined) {
    dc.vdevice.selectedOptions = {'P':{},'C':{}}; 
  }
  // If the user has selected something, clear out previous selection storage
  if (dc.vdevice.options.selectedIndex > -1) {
    dc.vdevice.selectedOptions[storeType] = {};
  }
  for(var i=0; i<dc.vdevice.options.length; i++) {
    if (dc.vdevice.options[i].selected) {
      var opt = dc.vdevice.options[i];
      dc.vdevice.selectedOptions[storeType][opt.value] = 1;
    } 
  }
  
  // Populate the device options for the appropriate type, re-selecting anything
  // that the user had selected for the current output type
  var newType = dc.ptype.value;
  _clearDD(dc.vdevice);
  
  // deviceOptions is generated by ibex15 and is included in that page.
  if (deviceOptions[newType]) {
    for(var i=0; i<deviceOptions[newType].length; i++) {
      var newOpt = new Option(deviceOptions[newType][i]['name'], deviceOptions[newType][i]['value']);
      if (newOpt.value == num) {
        continue;
      }
      if (dc.vdevice.selectedOptions[newType][newOpt.value]) {
        newOpt.selected = true;
      }
      dc.vdevice.options[dc.vdevice.options.length] = newOpt;
    }  
  }
}

// Toggle the display of virtual printer device options
function toggleVirtual(num, force) {
  var dc = document.forms['form_' + num];
  var addrInput = 'address_' + num;  
  
  // Virtual printers have to be PCL or PS. Rather than changing things without
  // the user noticing, make them pick PCL or PS if one is not currently selected.
  if (dc.ptype.value != 'C' && dc.ptype.value != 'P') {
    alert("Virtual printers require PCL or PS output"); 
    dc.ptype.focus();
    return;
  }
  
  // Display options
  if (dc.vdevice.style.display == 'none' || force == 'none') {
    dc.vdevice.disabled = false;
    rebuildVirtualOptions(num);
    dc.vdevice.style.display = '';
    dc[addrInput].style.display = 'none';
    if (dc[addrInput].value == '') {
      dc[addrInput].value = 'n/a';
    }
    dc.vdevice.focus();
    dc.type.style.display = 'none';
    dc.dname.style.display = 'none';
    dc.tray.style.display = 'none';
  // Hide options
  } else if (dc.vdevice.style.display =='' || force == '') {
    rebuildVirtualOptions(num, true);
    dc.vdevice.disabled = true;
    dc.vdevice.style.display = 'none';
    dc[addrInput].style.display = '';
    if (dc[addrInput].value == 'n/a') {
      dc[addrInput].value = '';
    }
    dc[addrInput].focus();
    dc.type.style.display = '';
    dc.type.onchange();
  }
  
  // Add or remove the XML output option depending on whether virtual device
  // options are being displayed
  _toggleXMLOutput(dc.ptype, dc.vdevice.style.display);
}

// Highlight table row
var prevRow;
var prevClass;
function tr_highlight(row) {
  if (prevRow) {
    prevRow.className = prevClass;
  }
  if (!row) {
    return;
  }
  prevRow = row;
  prevClass = row.className;
  row.className = "urgency_highlight";
}

// Handle the network scanner availability check response
function _availResponseHandler(xhr) {
  eval("var res = " + xhr.responseText);
  if (res[0] && res[0]['msg'].length > 0) {
    _scannerAvailable = false;
    alert(res[0]['msg'].join("\n")); 
  } else {
    _scannerAvailable = true;
  }
  
  return _scannerAvailable;
}

// Remove all options from a drop down
function _clearDD(ddElem) {
  for(var i=ddElem.options.length; i>0; i--) {
    ddElem.remove(ddElem.options[i]);
  }
}

// Populate the output options for a chosen device type
function _populateOutputs(curElem, dType) {
  var optPos = 0;
  for(var i=0; i<outputInfo.length; i++) {
    if ((dType != 'default' && outputInfo[i]['types'][dType]) || (dType == 'default' && outputInfo[i][dType])) {
      curElem.options[optPos] = new Option(outputInfo[i]['text'], outputInfo[i]['value']);
      if (curElem.selectedValue && outputInfo[i]['value'] == curElem.selectedValue) {
        curElem.selectedIndex = optPos;
      }
      optPos++;
    }
  }
  
  return optPos;
}

// Add or remove the XML option from the output drop down
function _toggleXMLOutput(ddElem, vdevDisplay) {
  if (vdevDisplay != 'none') {
    var newOpts = [];
    var selOpt = -1;
    for(var i=0; i<ddElem.options.length; i++) {
      if (ddElem.options[i] && ddElem.options[i].value != 'X') {
        newOpts.push(ddElem.options[i]);
        if (ddElem.options[i].selected) {
          selOpt = i;
        }
      } 
    }
    _clearDD(ddElem);
    for(var i=0; i<newOpts.length; i++) {
      ddElem.options[i] = newOpts[i]; 
    }
    ddElem.options.selectedIndex = selOpt;
  } else {
    for(var i=0; i<ddElem.options.length; i++) {
      if (ddElem.options[i].value == 'X') {
        return;
      }
    }
    ddElem.options[ddElem.options.length] = new Option('XML', 'X');
  }   
}