var _currentTab = '';

// Change screen sorting
function changeSort(ibexlosecs, face, newSort) {
  var newURL = 'ibex6d.ibx?p=' + ibexlosecs + '&sort=' + newSort + '&t=' + _currentTab +'&f=' + face;
  var checkbox = document.getElementById('showCancels');
  if (checkbox && checkbox.checked) {
    newURL += '&v=c';
  }
  window.location.href = newURL;
}

/* Set the single losecs value when pressing the Done, Send, or Cancel
   button for a single order. */
function setCompletionLosecs(buttonObj, losecs) {
  var singleLosecs = document.getElementById('singleLosecs');
  var newElemName = buttonObj.name.substring(0, 1).toLowerCase();

  singleLosecs.value = losecs;
  singleLosecs.name = newElemName;
  if(document.forma.onsubmit()) {
    submitPrint(false);
    document.forma.submit();
  } else {
    singleLosecs.value = '';
    singleLosecs.name = 'd';
  }
}

// Required field checking
function checkRequired(f) {
  var r = true;
  var dfe = document.getElementsByName(f).item(0);
  if (typeof(dfe) == "undefined") {
    return(true);
  }
  if (dfe.type == "select-one" || dfe.type == "select-multiple") {
    var ind1 = dfe.selectedIndex;
    var val1 = dfe.options[ind1].value;
    if(val1 <= " ") {
      r = false;
    }
  } else if(dfe.type == "checkbox") {
    if(dfe.checked == false) {
      r = false;
    }
  } else {
    var v="";
    if(dfe.length > 1) {
      var i;
      for(i = 0; i < dfe.length; i++) {
        v = v + dfe.item(i).value;
      }
    } else {
      v = dfe.value;
    }
    if (v == "" || v == " " || v == null || v == "undefined") {
      r = false;
    }
  }
  return r;
}

// Expand/Collapse all sections on left or right side
function expandCollapseAll(img) {
  var newSrc = '/rmi/images/button_expand_all.gif';
  var newTitle = 'Collapse All';
  var newDisplayStyle = '';
  if (!/collapse/.test(img.src)) {
    newSrc = '/rmi/images/button_collapse_all.gif';
    newTitle = 'Expand All';
    newDisplayStyle = 'none';
  }

  // Orders table is present on the left side of My Tasks
  var ordersTable = document.getElementById('orders');
  if (ordersTable) {
    var tableRows = ordersTable.getElementsByTagName('tr');
    var rowCount = tableRows.length;
    for(var i=0; i<rowCount; i++) {
      if (tableRows[i].getAttribute('name') == 'headingRow') {
        _flipHeaderArrow(tableRows[i], newDisplayStyle);
      } else {
        tableRows[i].style.display = newDisplayStyle;
      }
    }

  // Different processing for the right side of My Tasks
  } else {
    var tableRows = document.getElementsByTagName('tr');
    var rowCount = tableRows.length;
    for(var i=0; i<rowCount; i++) {
      if (tableRows[i].getAttribute('name') == 'headingRow') {
        expandCollapseOrderDetails(tableRows[i], newDisplayStyle);
      }
    }
  }
  img.src = newSrc;
  img.title = newTitle;
}

// Expand/Collapse a patient's details on the left side
function expandCollapseDetails(rowObj) {
  var newDisplayStyle = _flipHeaderArrow(rowObj);
  var tableRows = rowObj.parentNode.rows;
  var rowCount = tableRows.length;
  var foundRow = false;
  for(var i=0; i<rowCount; i++) {
    if (tableRows[i] == rowObj) {
      foundRow = true;
    } else if (foundRow) {
      if (tableRows[i].getAttribute('name') != 'headingRow') {
        tableRows[i].style.display = newDisplayStyle;
      } else {
        break;
      }
    }
  }
}

// Expand/Collapse a single order's details on the right side
function expandCollapseOrderDetails(rowObj, forceStyle) {
  if (typeof(rowObj) == "string") {
    rowObj = document.getElementById(rowObj);
  }
  var img = rowObj.getElementsByTagName('img').item(0);
  var newSrc = '/rmi/images/down.gif';
  var newDisplayStyle = '';

  if (forceStyle == 'none' || ((forceStyle == undefined) && !/up\.gif$/.test(img.src))) {
    newSrc = '/rmi/images/up.gif';
    newDisplayStyle = 'none';
  }
  document.getElementById('details_' + rowObj.id).style.display = newDisplayStyle;
  img.src = newSrc;
}

// Change the order filtering on the left side
function filter(option) {
  var url = 'ibex6c.ibx?filter=' + option.getAttribute('value');
  location = _addFilter(url);
}

// Filter out certain order types. Works for tables on the left and right
function filterOrders(filterValue) {
  // Orders table is present on the left side of My Tasks
  var ordersTable = document.getElementById('orders');
  var selectedTab = document.getElementById('tab_' + filterValue);
  if (ordersTable) {
    var tableCells = ordersTable.getElementsByTagName('td');
    var cellCount = tableCells.length;
    var filterMatchRe = new RegExp(filterValue);
    for(var i=0; i<cellCount; i++) {
      if (filterValue == 'all' || filterMatchRe.test(tableCells[i].getAttribute('name'))) {
        tableCells[i].style.display = '';
      } else {
        tableCells[i].style.display = 'none';
      }
    }

    var tableRows = ordersTable.getElementsByTagName('tr');
    var rowCount = tableRows.length;
    for (var i=0; i<rowCount; i++) {
      if (tableRows[i].getAttribute('name') == 'headingRow') {
        if (filterValue == 'all' || tableRows[i].getAttribute(filterValue) == 'true') {
          tableRows[i].style.display = '';
        } else {
          tableRows[i].style.display = 'none';
        }
      }
    }

  // Different processing for the right side of My Tasks
  } else {
    if (!selectedTab) {
      filterValue = 'all';
    }
    var spans = document.getElementsByTagName('span');
    var spanCount = spans.length;
    var finishBtn = document.getElementById('finishButton');
    if (finishBtn) {
      finishBtn.disabled = true;
    }
    for(var i=0; i<spanCount; i++) {
      if (spans[i].getAttribute('name') == 'orderSpan') {
        var newDisplay = 'none';
        var checkBoxChecked = false;
        var checkBoxDisabled = true;
        if (filterValue == 'all' || spans[i].getAttribute(filterValue) == 'true') {
          newDisplay = '';
          checkBoxChecked = (filterValue != 'all');
          checkBoxDisabled = false;
          var buttons = spans[i].getElementsByTagName('button');
          for(var btn in buttons) {
            if (btn == 'Send' || btn == 'done') {
              finishBtn.disabled = false;
              break;
            }
          }
        }
        var inputs = spans[i].getElementsByTagName('input');
        var inputCount = inputs.length;
        for(var j=0; j<inputCount; j++) {
          if (inputs[j].type.toLowerCase() == 'checkbox') {
            inputs[j].disabled = checkBoxDisabled;
            inputs[j].checked = checkBoxChecked;
            break;
          }
        }
        spans[i].style.display = newDisplay;
      } else if (spans[i].getAttribute('name') == 'tab') {
        spans[i].className = 'tab';
        if(spans[i].id == 'tab_' + filterValue) {
          _currentTab = filterValue;
          spans[i].className += '_select macro_Tabselect';
        }
      }
    }

    var $cbx = jQuery('#ordCbx');
    $cbx.prop('checked', (filterValue != 'all'));
    setCheckboxTitle($cbx);
  }
}

/* URL loader for the left side - used to add filter value so it is kept when
   the page changes */
function loadURL(url, evt) {
  evt = evt || event;
  evt.cancelBubble = true;
  url = _addFilter(url);
  window.parent.location.href = url;
}

// Open a new window. TODO: I am not sure this function is still used
function ow(which,parm) {
  var urltxt = which + '?' + 'w=w' + parm;
  newWindow=window.open(urltxt, 'new', 'toolbar=0,location=0,status=0,menubar=yes,scrollbars=yes,resizable=yes,height=300,width=500,alwaysRaised=yes');
}

// Scroll the left side to a particular patient
function scrollToPatient() {
  var url = window.parent.location.href;
  var patientRe = new RegExp(/p=(\d{14})/);
  var ibexNumber = patientRe.exec(url)[1];
  if (ibexNumber) {
    var headerRow = document.getElementById(ibexNumber);
    if (headerRow) {
      document.getElementById('fixed_content').scrollTop = headerRow.offsetTop;
    }
  }
}

// Select the checkboxes for certain order types
function selectOrders(selObj, evt) {
  var selVal = selObj.getAttribute('value').toLowerCase();
  var $cbx = jQuery(selObj);
  var objType;
  if (selObj.getAttribute('type')) {
    objType = selObj.getAttribute('type').toLowerCase();
  }
  if (objType != 'checkbox') {
    manipulateDD('prtOpts', false, false, document.getElementById('ordBox'))
    $cbx = jQuery('#ordCbx');
  } else {
    selVal = selObj.checked ? 'all' : 'none';
    setCheckboxTitle($cbx);
    evt.cancelBubble = true;
  }
  $cbx.prop('checked', (selVal == 'all'));
  setCheckboxTitle($cbx);
  _doOrdersCheckboxes($cbx.prop('checked'), selVal);
}

// Set Clear All/Select All mouseover for a provided checkbox
function setCheckboxTitle($cbx) {
  $cbx.attr('title', $cbx.prop('checked') ? 'Clear All' : 'Select All');
}

// Clear out the "Reason for Cancel" text box value if necessary
function setReasonValue(elem, losecs) {
  var reasonElem = (/^reason_for_cancel_\d+/.test(elem)) ? elem : document.getElementById('reason_for_cancel_' + losecs);
  if (reasonElem) {
    if (!reasonElem.getAttribute('defaultText')) {
      reasonElem.setAttribute('defaultText', reasonElem.value);
    }
    var defaultText = reasonElem.getAttribute('defaultText');
    if (reasonElem.value == defaultText) {
      reasonElem.style.color = 'black';
      reasonElem.value = '';
    } else if (!/\S/.test(reasonElem.value)) {
      reasonElem.style.color = 'gray';
      reasonElem.value = defaultText;
    }
  }
}

// Reload the current frame with the parameter for showing canceled orders
function showAll(checkbox, ibexlosecs, face) {
  var newURL = 'ibex6d.ibx?p=' + ibexlosecs + '&f=' + face + '&t=' + _currentTab;
  if (checkbox && checkbox.checked) {
    newURL += '&v=c';
  }
  var sortBy = document.getElementById('sortby');
  if (sortBy) {
    newURL += '&sort=' + sortBy.value;
  }
  location.href = newURL;
}

function submitAll() {
  var checkedCount = 0;
  var checkboxes = document.getElementsByName('cbx');
  var checkboxCount = checkboxes.length;
  for(var i=0; i<checkboxCount; i++) {
    if (!checkboxes[i].disabled) {
      if (checkboxes[i].checked && checkboxes[i].getAttribute('pend') != 'true') {
        checkboxes[i].checked = false;
      }
      if (checkboxes[i].checked) {
        checkedCount++;
      }
    }
  }
  if (checkedCount) {
    if(document.forma.onsubmit()) {
      document.getElementById('send_done').value = 1;
      submitPrint(false);
      return document.forma.submit();
    }
  } else {
    var $cbx = jQuery('#ordCbx');
    if ($cbx.prop('checked')) {
      $cbx.prop('checked', false);
      setCheckboxTitle($cbx);
    }
    alert('Please select an outstanding order.');
  }
  return false;
}

/* Checks inputs for a print request. If printPressed is true, will
   submit the form for printing */
function submitPrint(printPressed) {
  var printDD = document.getElementById('printer');
  if (printDD && /^\d+$/.test(printDD.value)) {
    var checkboxes = document.getElementsByName('cbx');
    var checkboxCount = checkboxes.length;
    var checkedOrder = false;
    for(var i=0; i<checkboxCount; i++) {
      if(checkboxes[i].checked) {
        checkedOrder = true;
        break;
      }
    }
    if (checkedOrder || !printPressed) {
      document.getElementById('print').value = 1;
      if (printPressed) {
        setTimeout(function(){document.forma.submit()}, 1);
      } else {
        return true;
      }
    } else if (printPressed) {
      alert('Please select an order.');
      return false;
    }
  } else if (printPressed) {
    alert('You must select a printer first.');
    return false;
  }
  return false;
}

// Add the filtering criteria from the left to the provided URL
function _addFilter(url) {
  var filterRadios = document.getElementsByName('seltype');
  for(var i=0; i<filterRadios.length; i++) {
    if (filterRadios[i].checked) {
      url += '&r=' + filterRadios[i].value;
      break;
    }
  }
  return url;
}

// Check/uncheck checkboxes for orders
function _doOrdersCheckboxes(cbxChecked, selVal) {
  var checkedCount = 0;
  var checkboxes = document.getElementsByName('cbx');
  var checkboxCount = checkboxes.length;
  if (selVal == 'pend' || selVal == 'donesent') {
    for(var i=0; i<checkboxCount; i++) {
      if (!checkboxes[i].disabled) {
        checkboxes[i].checked = (checkboxes[i].getAttribute(selVal) == 'true');
        if (checkboxes[i].checked) {
          checkedCount++;
        }
      }
    }
  } else {
    for(var i=0; i<checkboxCount; i++) {
      if (!checkboxes[i].disabled) {
        checkboxes[i].checked = cbxChecked;
        if (checkboxes[i].checked) {
          checkedCount++;
        }
      }
    }
  }

  return checkedCount;
}

// Flip the patient row header arrow on the left side
function _flipHeaderArrow(rowObj, newDisplayStyle) {
  var img = rowObj.getElementsByTagName('img').item(0);
  var newSrc = '/rmi/images/arrow_expanded';

  if (newDisplayStyle == undefined) {
    newDisplayStyle = '';
    if (!/_up\.gif$/.test(img.src)) {
      newSrc += '_up';
      newDisplayStyle = 'none';
    }
  } else if (newDisplayStyle == 'none') {
    newSrc += '_up';
  }

  img.src = newSrc + '.gif';

  return newDisplayStyle;
}
