var CONFIGTABLENAME = 'configtable';
var configiFrame = null;

/* Run through all conditional rows on a screen, hiding or showing their
   associated rows */
function allConditionalRows() {
  var configTable = document.getElementById(CONFIGTABLENAME);
  for(var i=1; i<configTable.rows.length - 1; i++) {
    var rowType = _getRowType(configTable.rows[i]);
    if (!/\S/.test(rowType)) {
      continue;
    }
    if (configTable.rows[i].style.display != 'none') {
      var optionObject = _getOptionObject(configTable.rows[i]);
      if (/conditionalRows/.test(optionObject.onchange)) {
        optionObject.onchange();
      }
    }
  }
}

/* Keep two dropdowns with the same options from having the same selected value,
   unless there is only one option to pick */
function changeSelection(sourceDropDown, targetDropDownName) {
  var sourceOption = sourceDropDown.options.selectedIndex;
  var targetDropDowns = document.getElementsByName(targetDropDownName);
  var targetDropDown;
  for(var i=0; i<targetDropDowns.length; i++) {
    if (!targetDropDowns.item(i).disabled) {
      targetDropDown = targetDropDowns.item(i);
      break;
    }
  }
  if (targetDropDown) {
    var targetOption = targetDropDown.options.selectedIndex;
    if (targetOption == sourceOption) {
      targetDropDown.options.selectedIndex =
        targetDropDown.options.length > (targetOption + 1) ? targetOption + 1 :
        targetOption > 0 ? targetOption - 1 :
        targetOption;
    }
  }
}

// Close configuration popup iframe
function closeConfig() {
  configiFrame.close();
}

// Hide or show rows based on the value of the option in another row
function conditionalRows(showDropDown, rowNames) {
  var configTable = document.getElementById(CONFIGTABLENAME);
  var foundDD = false;
  for(var i=1; i<configTable.rows.length - 1; i++) {
    var curRow = configTable.rows[i];
    var optionObject = _getOptionObject(curRow);
    if (optionObject == showDropDown) {
      foundDD = true;
    } else if (foundDD) {
      if (optionObject.name == showDropDown.name) {
        break;
      }
      var rowType = _getRowType(curRow);
      if (!/\S/.test(rowType)) {
        continue;
      }
      for (var j=0; j<rowNames.length; j++) {
        if (optionObject.name.toLowerCase() == rowNames[j].toLowerCase()) {
          _showHideRow(curRow, (showDropDown.options[showDropDown.options.selectedIndex].value == '1'), true);
        }
      }
    }
  }
}

// Ask the user if they really want to delete a dashboard
function confirmDelete(dashboardName) {
  return confirm("Delete the '" + dashboardName + "' dashboard?");
}

// Display configuration popup iframe for a particular dashboard file
function displayConfig(dashboardFile) {
  var url = 'ibex3j.ibx?dashboard=' + escape(dashboardFile);
  configiFrame = popup({'padding'  : '5', 'url' : url, 'size' : POPUP_MINIMUM, 'animated' : true});
  return configiFrame;
}

// Call the dispose() method on all FusionCharts objects in the page
function disposeAllFusionCharts() {
  var charts = getCharts();
  for(var i=0; i<charts.length; i++) {
    charts[i].dispose(); 
  }
}

// Expand (or contract) a particular dashboard
function expandDashboard(chartId, callObj) {
  var chartRef = getChart(chartId);
  var containerTable = document.getElementById("tbl_" + chartId);
  var captionDiv = document.getElementById("caption_" + chartId);
  if (/zoom_out/.test(callObj.src)) {
    chartRef.resizeTo(chartRef.originalWidth, chartRef.originalHeight);
    if (captionDiv) {
      captionDiv.style.marginTop = captionDiv.originalMarginTop;
    }
    containerTable.style.position = '';
    containerTable.style.zIndex = '';
    containerTable.style.width = '';
    callObj.src = "/rmi/images/zoom_in.gif";
    callObj.title = 'Zoom In';
  } else {
    if (!chartRef.originalHeight) {
      chartRef.originalHeight = chartRef.height;
      chartRef.originalWidth = chartRef.width;
      if (captionDiv) {
        captionDiv.originalMarginTop = captionDiv.style.marginTop;
      }
    }
    containerTable.style.zIndex = 100;
    containerTable.style.position = 'absolute';
    containerTable.style.left = 0;
    containerTable.style.width = '100%';
    var fc = document.getElementById('fixed_content');
    var dbTable = document.getElementById('dashboards_table');
    containerTable.style.top = dbTable.offsetTop;
    var newHeight = fc.clientHeight - dbTable.offsetTop - 30;
    chartRef.resizeTo(fc.clientWidth - 2, newHeight);
    if (captionDiv) {
      captionDiv.style.marginTop = '-' + (newHeight - 18);
    }
    callObj.src = "/rmi/images/zoom_out.gif";
    callObj.title = 'Zoom Out';
    fc.scrollTop = 0;
  }
  chartRef.render();
}

// Flip the opacity of an image to make it appear active/inactive
function flipOpacity(imgObj, activeFlag) {
  if (activeFlag) {
    if (!imgObj.getAttribute('oldFilter')) {
      imgObj.setAttribute('oldFilter', imgObj.style.filter);
      imgObj.setAttribute('oldOpacity', imgObj.style.opacity);
      imgObj.onmouseout = function() {
        flipOpacity(this);
      }
    }
    imgObj.style.filter = 'alpha(opacity=100)';
    imgObj.style.opacity = '.99';
    imgObj.src = imgObj.src.replace(/\.gif$/, '_ani.gif');
  } else {
    imgObj.style.filter = imgObj.getAttribute('oldFilter');
    imgObj.style.opacity = imgObj.getAttribute('oldOpacity');
    imgObj.src = imgObj.src.replace(/_ani\.gif$/, '.gif');
  }
}

// Given a chart ID, return the FusionCharts chart reference
function getChart(chartId) {
  return FusionCharts(chartId);
}

// Retrieves all FusionCharts chart references on a page
function getCharts() {
  var charts = document.getElementsByTagName('span');
  var fusionRefs = [];
  
  for(var i=0; i<charts.length; i++) {
    if (/Container$/.test(charts[i].id)) {
      var chartId = charts[i].id;
      chartId = chartId.replace(/Container$/, 'ChartId'); 
      var chartRef = FusionCharts(chartId);      
      if (chartRef) {
        fusionRefs.push(chartRef);
      }
    } 
  } 
  
  return fusionRefs;
}

/* Load the configured options for a dashboard type. By default, stores the
   current settings for the current dashboard type. */
function loadOptions(dashboardType, noStoreFlag) {
  var configTable = document.getElementById(CONFIGTABLENAME);
  var curWidth = configTable.offsetWidth;
  var displayedOptions = new Object();

  for(var i=1; i<configTable.rows.length - 1; i++) {
    var rowType = _getRowType(configTable.rows[i]);
    if (!/\S/.test(rowType)) {
      continue;
    }
    if (configTable.rows[i].style.display != 'none' && !noStoreFlag) {
      var optionObject = _getOptionObject(configTable.rows[i]);
      displayedOptions[optionObject.name] = (optionObject.type == 'text' ? optionObject.value : optionObject.options.selectedIndex);
    }
  }

  var changeObjects = new Array();
  for(var i=1; i<configTable.rows.length - 1; i++) {
    var rowType = _getRowType(configTable.rows[i]);
    if (!/\S/.test(rowType)) {
      continue;
    }
    var optionObject = _getOptionObject(configTable.rows[i]);
    if (rowType != dashboardType) {
      _showHideRow(configTable.rows[i], false);
    } else {
      _showHideRow(configTable.rows[i], true);
      var originalValue = displayedOptions[optionObject.name];
      if (originalValue != undefined) {
        if (optionObject.type == 'text') {
          optionObject.value = originalValue;
        } else {
          optionObject.options.selectedIndex = originalValue;
        }
      }
      if (optionObject.onchange) {
        changeObjects.push(optionObject);
      }
    }
  }

  for(var i=0; i<changeObjects.length; i++) {
    changeObjects[i].onchange();
  }

  configTable.style.width = curWidth;
}

// Load the dashboard mailing screen with a particular url and target
function mailLink(url, target) {
  if ( url == "?" ) {
    url = document.location.protocol + "//" + document.location.host + "/";
  }
  
  parent.mailIFrame = popup({'scrolling' : 'no', 'padding' : '0', 'url' : 'ibex60.ibx?db=1&link=' + escape(url + target), 'size' : POPUP_MINIMUM, 'animated' : false, 'ignoreRedirect' : true});
}

// Apply the post-configuration save behavior to a particular element
function postConfigSave(elemId) {
  var elem = document.getElementById(elemId);
  if (elem) {
    elem.style.cursor = 'pointer';
    elem.style.filter = 'alpha(opacity=50)';
    elem.style.opacity = '.50';
    elem.disabled = true;
    elem.title = 'Close Configuration';
    parent.focus();
  }
}

// Set JSON data for a given FusionCharts chart reference
function setJSON(chartRef, chartData, keyName) {
  chartRef.initJSON[keyName] = chartData;
  chartRef.setJSONData(chartRef.initJSON);

  // TODO for dials - convert existing JSON to XML and call setDataXML.
}

// Apply the time filter selected from a dropdown
function timeFilter(selectObj) {
  var curUrl = window.location.toString();
  curUrl = curUrl.replace(/&?dr=[^&]*/, '');
  window.location = curUrl + '&dr=' + selectObj.value;
}

// Update chart filtering data
function updateChart(updateElem, keyName) {
  var chartId = updateElem.name;
  chartId = chartId.replace(/^df_/, '');
  var chartRef = getChart(chartId + 'ChartId');
  // TODO for dials - access object with this call
  // chartRef = getChartFromId(chartId);
  if (chartRef) {
    var chartData = chartRef.filterData[updateElem.value];
    setJSON(chartRef, chartData, keyName);
  }
}

/* Get the option object for a particular row object, where the option
   object is the first non-text node present in the second 'td' of the row */
function _getOptionObject(row) {
  var cell = row.getElementsByTagName('td').item(1);
  for(var i=0; i<cell.childNodes.length; i++) {
    if (cell.childNodes[i].nodeType == 1) {
      return cell.childNodes[i];
    }
  }
}

// Get the type for a particlar row
function _getRowType(row) {
  var t = row.getAttribute('type');
  return t ? t.toLowerCase() : '';
}

// Restore option selection for a particular option
function _restoreDisplayedOption(optionObject) {
  var originalValue = optionObject.getAttribute('originalValue');
  if (optionObject.type == 'text') {
    if (originalValue != undefined) {
      optionObject.value = originalValue;
    }
  } else {
    if (originalValue != undefined) {
      optionObject.options.selectedIndex = originalValue;
    }
    while(optionObject.options[optionObject.options.length - 1].value == '') {
      optionObject.options.remove(optionObject.options.length - 1);
    }
  }
}

// Show or hide an option row
function _showHideRow(row, showFlag, clearFlag) {
  var optionObject = _getOptionObject(row);
  if (clearFlag && !showFlag) {
    _storeDisplayedOption(optionObject);
  } else {
    optionObject.disabled = !showFlag;
  }
  if (showFlag) {
    _restoreDisplayedOption(optionObject);
  }
  row.style.display = showFlag ? '' : 'none';
}

// Store the option selection for a particular option
function _storeDisplayedOption(optionObject) {
  var storeValue;
  if (optionObject.type == 'text') {
    storeValue = optionObject.value;
    optionObject.value = '';
  } else {
    storeValue = optionObject.options.selectedIndex;
    optionObject.options[optionObject.options.length] = new Option('', '');
    optionObject.options.selectedIndex = optionObject.options.length - 1;
  }
  optionObject.setAttribute('originalValue', storeValue);
}