// An 'Enter' [chr(13)] will will drive the 'change' event, and then the Submit, which we want to suppress.
// Saving the character received for the 'sub_check' will skip the submit when activated by the 'Enter' key.
// if the last key was any other character, or nothing typed, the submit operation will be performed.
var evKC;
var forceState = null;
var recStatDDs = new Array();
var reportiFrame;
var submitted = {};

loadJS('/res/assets/jquery-plugins/tablesorter/jquery.tablesorter.js');
loadCSS('/res/assets/jquery-plugins/tablesorter/tablesorter.css');

$(document).ready(function() {
  $('#unconfirmedTable').tablesorter({
    'headers': {0: {'sorter': false}, 1: {'sorter': false}, 2: {'sorter': false}, 3: {'sorter': false}, 5: {'sorter': false}, 6: {'sorter': false}, 7: {'sorter': false}, 8: {'sorter': false}, 9: {'sorter': 'shortDate'}, 10: {'sorter': false}, 11: {'sorter': false}},
    'sortList': [4],
    'cssInfoBlock': "tablesorter-no-sort"
  });
});

function accordian(row_num,count) {
  var img = document.getElementById('rowImg_' + row_num);
  var shrink;
  if (forceState != null) {
    shrink = forceState;
  } else {
    shrink = /down\.gif$/.test(img.src);
  }
  for(var i=(row_num+1); i<(row_num+1+count); i++) {
    var row = document.getElementById('row' + i);
    for(var j=0; j<row.cells.length; j++) {
      if (shrink) {
        if (!/ hiddenCell/.test(row.cells[j].className)) {
          row.cells[j].className += ' hiddenCell';
        }
      } else {
        row.cells[j].className = row.cells[j].className.replace(' hiddenCell', '');
      }
      var cellImgs = row.cells[j].getElementsByTagName('img');
      if (cellImgs.length > 0) {
        for(var k=0; k<cellImgs.length; k++) {
          cellImgs[k].style.display = shrink ? 'none' : '';
        }
      }
    }
  }
  img.src = "/rmi/images/" + (shrink ? "up" : "down") + ".gif";
  img.title = (shrink ? 'Expand' : 'Collapse') + ' multi-component allergy';
}

function accordianAll(img) {
  forceState = /down\.gif$/.test(img.src);
  var confirmedTable = document.getElementById('confirmedTable');
  for(var i=0; i<confirmedTable.rows.length; i++) {
    fireClick(confirmedTable.rows[i]);
  }
  img.src = "/rmi/images/" + (forceState ? "up" : "down") + ".gif";
  img.title = (forceState ? 'Expand' : 'Collapse') + " all multi-component allergies";
  forceState = null;
}

function applyToAll(val, meta, hid, obj) {
  var curVal = obj.value;
  obj.value = "Apply to All";

  if (curVal == "Apply to All" || (/\S/.test(curVal) && !/\S/.test(hid))) {
    return;
  }

  var i = 0;
  var prefix = (obj.name.split('|'))[0];
  var nextDisplayObj = document.getElementById(prefix + '|' + i + '|disp');
  var nextHiddenObj  = document.getElementById(prefix + '|' + i);
  while(nextDisplayObj) {
    if (!(/\S/.test(val) && !/\S/.test(hid))) {
      nextDisplayObj.value = val;
      if (nextHiddenObj) {
        nextHiddenObj.value = hid;
      }
    }
    i++;
    nextDisplayObj = document.getElementById(prefix + '|' + i + '|disp');
    nextHiddenObj  = document.getElementById(prefix + '|' + i);
  }
}
var aTAFunc = applyToAll;

function changeit(val, meta, hid, obj) {
  var sel = (obj.name.split('|'))[1];
  setTimeout("doCheck('" + sel + "')", 10);
}
var changeFunc = changeit;

function changeStateCheckbox(checkboxElement) {
  var checkboxName      = checkboxElement.name;
  var checkboxSplitName = checkboxName.split("|");
  var action = checkboxSplitName[0];
  var select = checkboxSplitName[1];

  if ( checkboxElement.checked == true ) {
    var checkbox_id = ( action == 'sel'  ? 'reject|' : 'sel|' ) + select;
    if ( document.getElementById( checkbox_id ) ) {
      document.getElementById( checkbox_id ).checked = false;
    }
  }
}

function checkSelector(elem, key, defaultUnchecked) {
  var ret;
  var cbx = document.forms["list"].elements[key]
  if (/\S/.test(document.forms["list"].elements[elem].value)) {
    cbx.checked = true;
    ret = true;
  } else if (defaultUnchecked) {
    cbx.checked = false;
    ret = false;
  }
  if (cbx.onclick && typeof(cbx.onclick) == "function") {
    cbx.onclick();
  }
  return ret;
}

function closeIframe() {
   reportiFrame.close();
}

function displayReport(ibex) {
  reportiFrame = popup({'padding'  : '5', 'url' : 'rep59.ibx?p=' + ibex, 'titlebar' : 'closeReport'});
}

function doCheck(sel) {
  if (window.event != undefined) {
    evKC = window.event.keycode;
  }

  var key = findKey(sel);
  if (!key) { return; }
  for (var i=0; i<checks.length; i++) {
    if (checkSelector(checks[i]+"|"+sel, key)) {
      return true;
    }
  }

  var cbx = document.forms["list"].elements[key]
  cbx.checked = false;
  if (cbx.onclick && typeof(cbx.onclick) == "function") {
    cbx.onclick();
  }
}

// This function is also use by functions in lib05. Do not change the name
function drugdet(cl,cat,drug,name) {
 newWindow=window.open(
  "ibex1u.ibx?l=" + cl + "&c=" + cat + "&d=" + drug + "&name=" + encodeURIComponent(name),
  "ibex1u",
  'toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,resizable=no,height=400,width=550,alwaysRaised=yes'
 );
}
function druginfo(cl,cat,drug,name) {
  // a do-nothing to allow the status bar to show info
}

var keys = new Array('sel', 'free_cb', 'free_cb_alg');
function findKey(sel) {
  var key;
  for(k in keys) {
    if ( document.forms["list"].elements[keys[k] + "|" + sel] &&
         document.forms["list"].elements[keys[k] + "|" + sel].type == "checkbox" ) {
      return keys[k] + "|" + sel;
    }
  }
}

function getApiPath(options) {
	var path = search_url;
	if (jQuery("input[name='s_type']:checked").val()) {
		path = "/pcng/api/drugs/picklist/";
	}
  return path;
}

var highlightStyle = "#d0e5fc";
function highlightRow(row) {
  if (row.style.backgroundColor != highlightStyle) {
    row.originalBGStyle = row.style.backgroundColor;
    row.style.backgroundColor = highlightStyle;
    row.newBGStyle = row.style.backgroundColor;
    row.onmouseout = unhighlightRow;
  }
}

function inactivationReason(ibex, aorm, num, set_cmd, tab, reason_data_item) {
  if (jQuery('#make_state' + num).text().match('Make active') || reason_data_item == 'A') {
    window.location = 'ibex1t.ibx?p=' + ibex + '&aorm=' + aorm + '&anum=' + num + '&' + set_cmd + '=1&tab=' + tab;
  }
  else {
    jQuery('#reaction' + num).hide();
    jQuery('#severity' + num).hide();
    jQuery('#source'   + num).hide();
    jQuery('#comment'  + num).hide();
    jQuery('#make_state' + num).hide();
    jQuery('#confirmedTable').find('a[id^=make_state]').removeAttr('href');

    var $reasonCell = jQuery('#inactReason' + num).attr({colSpan:5, align:'center'});

    var $inactForm = jQuery('<form>')
      .attr({
        id : 'inactForm',
        name : 'inactrsn',
        action : 'ibex1t.ibx'
      })
      .css('margin', '5px,0px');

    if (reason_data_item == 'R') {
      $inactForm.submit(function() { return verifyRequired() });
    }

    var $ibexHidden = jQuery('<input>')
      .prop('type', 'hidden')
      .attr('name', 'p')
      .val(ibex);

    var $aormHidden = jQuery('<input>')
      .prop('type', 'hidden')
      .attr('name', 'aorm')
      .val(aorm);

    var $anumHidden = jQuery('<input>')
      .prop('type', 'hidden')
      .attr('name', 'anum')
      .val(num);

    var $setCmdHidden = jQuery('<input>')
      .prop('type', 'hidden')
      .attr('name', set_cmd)
      .val(1);

    var $tabHidden = jQuery('<input>')
      .prop('type', 'hidden')
      .attr('name', 'tab')
      .val(tab);

    var $reason = jQuery('<span>').text('Reason: ');
    if (reason_data_item == 'R') {
      $reason.css('color', '#FF0000');
    }

    var $inactInput = jQuery('<input>')
      .prop('type', 'text')
      .attr({
        maxLength : 80,
        size      : 40,
        name      : 'inactRsnText',
        id        : 'inactRsnText'
      })
      .click(_stopPropagation);

    var $inactSubmit = jQuery('<input>')
      .prop('type', 'submit')
      .val('Enter')
      .click(_stopPropagation);

    var $inactCancel = jQuery('<input>')
      .prop('type', 'button')
      .val('Cancel')
      .click(function(e) {
        removeInactReason(ibex, aorm, num, set_cmd, tab, reason_data_item);
        _stopPropagation(e);
      });

    $inactForm.append($ibexHidden, $aormHidden, $anumHidden, $setCmdHidden, $tabHidden, $reason, $inactInput, $inactSubmit, $inactCancel);
    $reasonCell.append($inactForm);
  }
}

function NoteEdit(sel,name,edit_info){
 var esc_name = encodeURIComponent(name);
 var esc_edit_info = '';
 if ( edit_info != '' ) {
   esc_edit_info = encodeURIComponent(edit_info);
 }

 var url = "ibex1s.ibx?aorm=N&ri=" + sel + "&rd=" + esc_name + '&re=' + esc_edit_info;
 newWindow = window.open(url,"ibex1s","toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,alwaysRaised=yes,resizable=no,height=200,width=450");
}

function rec_stat_all(obj) {
  var set = obj.selectedIndex;
  if(recStatDDs.length == 0) {
    var dropDowns = document.getElementsByTagName('select');
    for(var i=0; i<dropDowns.length; i++) {
      if (/^recstat\|\d+$/i.test(dropDowns[i].name)) {
        recStatDDs.push(dropDowns[i]);
      }
    }
  }
  for(var i=0; i<recStatDDs.length; i++) {
    recStatDDs[i].selectedIndex = set;
  }
  obj.selectedIndex = 0;
}

function removeInactReason(ibex, aorm, num, set_cmd, tab, make_state, reason_data_item) {
  jQuery('#reaction' + num).show();
  jQuery('#severity' + num).show();
  jQuery('#source'   + num).show();
  jQuery('#comment'  + num).show();
  jQuery('#make_state' + num).show();

  jQuery('#confirmedTable').find('a[id^=make_state]').attr('href', '#');

  jQuery('#inactForm').remove();
  jQuery('#inactReason' + num).attr('colSpan', 1);
}

function selectDrug(event,ui) {
    var cookie = "";
    if ( getCookie("s_type") != null ) {
      cookie = "&s_type=" + getCookie("s_type");
      deleteCookie("s_type");
    }

    var ibexVal = currentPatient['IBEX'];
    var stypeVal = jQuery("input[name='stype']").val();
    var aormVal = jQuery("input[name='aorm']").val();
    var url = "ibex1s.ibx?p=" + ibexVal + "&medsch=1&tab=s&aorm=" + aormVal + "&s_type=" + stypeVal + "&brand=" + escape(ui.item.label).replace('+', '%2B');
    if (cookie) {
      url = url.replace(/&s_type=\w+/g, cookie);
    }
    window.location.href = url;
}

function setSearch(searchFieldId, cbx) {
  var sTypeVal = cbx.checked ? pick_list_search : drug_db_search;
  var sField = document.getElementById(searchFieldId);
  if (sField) { // This action is being taken from the search tab
    setCookie ('s_type', sTypeVal);

    // Keep cursor at the end of the field
    var val = sField.value;
    sField.value = '';
    sField.value = val;
    // Set focus and force search
    sField.focus();
    jQuery('#rxsearch').autocomplete("search");
  } else { // This action is being taken from the classes & categories tab
    var curURL = document.location.href;
    var newURL;
    if (/s_type/.test(curURL)) {
      newURL = curURL.replace(/s_type=\w+/, 's_type=' + sTypeVal);
    } else {
      newURL = curURL + '&s_type=' + sTypeVal;
    }
    document.location.href = newURL;
  }
}

function sub_check(formId){
  if ( evKC == 13 ) {
    evKC = 0;
    return false;
  }
  if (submitted[formId]) {
    return false;
  } else {
    // Do not submit the search form unless search text has been entered
    if (formId == 'searchForm') {
      var searchElem = document.getElementById('searchtext');
      if (searchElem && !/\S/.test(searchElem.value)) {
        searchElem.focus();
        return false;
      }
    }
    else if (formId == 'listForm') {
      // Add the s_type input to keep track of the picklist checkbox state
      var s_type = jQuery("input[name='s_type']:checked").val();
      jQuery('<input>').prop('type', 'hidden').attr('name', 's_type').val(s_type ? pick_list_search : drug_db_search).appendTo('#listForm');
    }
    disableTabsAndSubmits(formId);
    submitted[formId] = true;
    return true;
  }
}

function unhighlightRow() {
  if (this.style.backgroundColor == this.newBGStyle) {
    this.style.backgroundColor = this.originalBGStyle;
  }
}

function verifyRequired() {
 var inactRsnText = document.getElementById('inactRsnText');

  if ( /\S/.test(inactRsnText.value) ) {
    return true;
  }

  alert("Please provide a reason.");
  return false;
}

function _ssObj(prefix, idx, suffix) {
  var elemId = prefix + '|' + idx;
  if (suffix != null) {
    elemId += '|' + suffix;
  }
  return document.getElementById(elemId);
}

function _stopPropagation(e) {
  var evt = e ? e : window.event;
  if (evt.stopPropagation) {
    evt.stopPropagation();
  } else {
    evt.cancelBubble = true;
  }
}
