function getCheckedMode() {
  var modes = document.getElementsByName('m');
  for (var i=0; i<modes.length; i++) {
    if (modes.item(i).checked) {
      return modes.item(i).value;
    }
  }
}

function processRadioButtons(resultLimit) {
  var modes = document.getElementsByName('m');
  for (var i=0; i<modes.length; i++) {
    if (modes.item(i).checked) {
    	var val = modes.item(i).value;
      if (val == 'pathway') {
      	return 'clinicalpathways/?resultLimit=' + resultLimit + '&name=';
      }
      else if (val == 'service_name') {
      	return 'allservices/orderentry/?name=1&resultLimit=' + resultLimit + '&value=';
      }
      else if (val == 'service_code') {
      	return 'allservices/orderentry/?code=1&resultLimit=' + resultLimit + '&value=';
      }
    }
  }
}

// take three parameters to handle the return from the search properly
function changeUrl(fieldText,fieldMeta,fieldValue) {
  var mode = getCheckedMode();
  var url = "ibex6a.ibx?p=" + currentPatient['IBEX'] + "&m=" + mode;
  if (mode=='pathway') {
    url += "&n=" + fieldValue
  }
  else if (mode=='service_name' || mode=='service_code') {
    url += "&s=" + fieldValue;
  }
  window.location.href = url;
}

var notsubmitted = true;//used to make sure multiple submit buttons are not chosen

function disableSubmits(formId) {
  if (typeof disableTabsAndSubmits == 'undefined') {
    loadJS('javascript/forms.js');
  }
  disableTabsAndSubmits(formId);
}

function cptow(cpt) {
  var urltxt="ibex3t.ibx?w=l&c=" + cpt;
  newWindow=window.open(urltxt,'lmr','toolbar=0,location=0,status=0,menubar=yes,scrollbars=yes,resizable=yes,height=400,width=300,alwaysRaised=yes');
}

var checkhash = {};
// If no tableID was sent, then we were called by the queueOnload line at the beginning of ibex6a's output;
// this is done only to set the checkhash table, and we don't need to call jQuery (there is no corresponding
// table for the service itself).

// If we were called with a tableID, then we need to do the jQuery; but then there should be no need to escape
// the tableID, because those are all of the form 'table_id_dd' where dd is a numeric counter (the table of
// e.g. queries attached to the service, which we need to hide or show when the service checkbox is clicked).
function setQueries(quantitySelector, ela, tp, selected, tableID) {
  var elementName = 'S|' + ela + '|quantity|' + tp;
  if ( selected ) {
    if ( tableID != undefined ) {
      jQuery('#' + tableID).show();
    }
    checkhash[elementName] = true;
  }
  else {
    if ( tableID != undefined ) {
      jQuery('#' + tableID).hide();
    }
    checkhash[elementName] = false;
  }
}

function checkAll(selectAllCheckbox, selectAllHiddenId) {
  var $selectAllCheckbox = jQuery(selectAllCheckbox);

  var selectedAll = $selectAllCheckbox.is(':checked');
  jQuery('#' + selectAllHiddenId).val(selectedAll ? 'S' : 'D');

  var dfe = document.forms["forma"].elements;
  for (var i = 0; i < dfe.length; i++) {
    if (dfe[i].type == "checkbox" && dfe[i] != selectAllCheckbox && dfe[i].name != "S|CUSTOM|quantity|checkbox" && dfe[i].checked != selectAllCheckbox.checked) {
      dfe[i].click();
    }
    else if (dfe[i].type == "select-one" && dfe[i].name.indexOf("|quantity|dropdown") > -1) {
      if (selectedAll){
        dfe[i].options[1].selected = true;
      }
      else {
        dfe[i].options[0].selected = true;
      }
      if (dfe[i].onchange) {
        dfe[i].onchange();
      }
    }

  }
}

function checkCustom() {
  var $customCheckbox = jQuery('#custom_check');
  if (!$customCheckbox.is(':checked')) {
    $customCheckbox.click();
  }
}

function TVal(f) {
  var r = true;
  var dfe = document.forma.elements[f];

  if (dfe.type == "select-one" || dfe.type == "select-multiple") {
    if (dfe.options[dfe.selectedIndex].value <= "") {
      r = false;
    }
  }
  else if (dfe.type == "checkbox") {
    r = dfe.checked;
  }
  else {
    var v = '';
    if (dfe.length > 1) {
      for (var i = 0; i < dfe.length; i++) {
        v += dfe.item(i).value;
      }
    }
    else {
      v = dfe.value;
    }
    if(v == "" || v == " " || v == null || v == "undefined") {
      r = false;
    }
  }
  return(r);
}


function diagnosisSearch(resultsInputId, dxType) {
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }

  var searchPopup = popup({
    'url' : 'ibex50.ibx?t=p&popup=1&end_user_page=1&dx_type=' + dxType,
    'size' : POPUP_MINIMUM,
    'ignoreRedirect' : true
  });
  jQuery(searchPopup).bind({
    'addLinkClicked' : function(event, link) {
      jQuery('#' + resultsInputId).val(jQuery(link).html());
      this.close();
    },
    'load.orders' : function() {
      jQuery('#search_results', this.contentWindow.document).delegate('a', 'click', function(event){
        event.preventDefault();
        parent.jQuery(searchPopup, parent.document).triggerHandler('addLinkClicked', this);
      })
    }
  });
}

var _setupList = {};
function cSetup(calPrefix,minYear,maxYear,showsTime) {
  if (_setupList[calPrefix]) {
    return true;
  }
  else {
    _setupList[calPrefix] = true;
    Calendar.setup({
        inputField    : calPrefix + "_val",
        ifFormat      : "%Y%m%d%H%M%S",
        button        : calPrefix + "_calpic",
        weekNumbers   : true,
        range         : new Array(minYear,maxYear),
        showsTime     : showsTime,
        showBackTimes : showsTime,
        timeFormat    : 24,
        singleClick   : !showsTime,
        onClose       : onNewCalExit
    });
  }
}
allowFutureYears = true;

function checkRequired(formId, requiredFields) {
  disableSubmits(formId);

  var errors = [];

  if (jQuery('#custom_check:checked').val() &&
      !(jQuery('#custom_text').val().match(/\S/))
  ) {
    alert("Please enter a description for the Custom Order.")
    enableTabsAndSubmits(formId);
    return false;
  }

  for (var i in checkhash) {
    var required = requiredFields[i];
    var element  = document.forma.elements[i];
    if (typeof(required) != "undefined") {
      if (element.checked || element.selectedIndex > 0) { //do this so it will work for checkbox or dropdown
        for (tval in required) {
          if (TVal(tval) == false) {
            errors.push(required[tval]);
          }
        }
      }
    }

    var numbers = numericfieldhash[i];
    if (typeof(numbers) != "undefined") {

      if (element.checked || element.selectedIndex > 0) { <!--do this so it will work for checkbox or dropdown-->
        var numbersfieldvalue = document.forma.elements[numbers['field']].value;
        if (numbersfieldvalue.match(/\S/) && (!numbersfieldvalue.match(/^\-?\d*\.?\d+$/) || numbersfieldvalue > numbers['max'])) {
          errors.push(numbers['description'] + " (maximum value: " + numbers['max'] + ")");
        }
      }
    }
  }

  if(TVal("drs") == false && TVal("drsoo") == false) {
    errors.push("Ordering Physician");
  }

  for (i in globalhash) {
    var globalrequired = globalhash[i];
    if (TVal(i) == false) {
      var globalarr = globalrequired['fields'];
      for (var j = 0; j < globalarr.length; j++) {
        var boxordrop = document.forma.elements[globalarr[j]];
        if (boxordrop.checked || boxordrop.selectedIndex > 0) {
          errors.push(globalrequired['name']);
          break;
        }
      }
    }
    else {
      var numbers = numericfieldhash[i];
      if (typeof(numbers) != "undefined") {
          var numbersfieldvalue = document.forma.elements[numbers['field']].value;
          if (numbersfieldvalue.match(/\S/) && (!numbersfieldvalue.match(/^\-?\d*\.?\d+$/) || numbersfieldvalue > numbers['max'])) {
            errors.push(numbers['description'] + " (maximum value: " + numbers['max'] + ")");
          }
      }
    }
  }

  if(errors.length > 0) {
    errors.unshift("The following fields are required:")
    var errormsg = errors.join("\n");
    alert(errormsg);
    enableTabsAndSubmits(formId);
    return false;
  }
  else {
    return true;
  }
}
