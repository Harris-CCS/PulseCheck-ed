/*
 * Provide a group of functions to be used by Prescription Writer and Med Services
 *
 * Variables that must be defined before calling thest functions:
 *
 *  mode - controls how the program will operate for areas that are not common
 *
 *  med_ovr_items - an array of drug interaction overrides
 *  alg_ovr_items - an array of alergic reaction overrides
 *
 * The following can be defined for use by client06.js for searchable dropdowns
 *
 *  drs_list     - an array of docror id/name pairs
 *  drsoo_list   - an array of order-only doctor id/name pairs
 *  routeList   - an array of route id/name pairs
 *  unitList    - an array of unit id/name pairs
 *  freqList     - an array of schedule id/name pairs
 *  catList     - an array of drug catagory id/name pairs
 *
 */

var drs_list = [], drsoo_list = [], routeList = [], freqList = [], catList = [], doseList = [], unitList = [];
var restrictedLists = {};


jQuery(document).ready(function() {
  // Functions to set up for document.ready
  jQuery(function() {
    var $medDisplays = jQuery('#med_displays');
    $medDisplays.on('click.authenticate', '.med .standard_link', function() {
      var $this = jQuery(this);
      //give has its own function, and repeat shouldn't do anything special
      if (!$this.attr('onclick') && $this.data('prog')) {
        administerMed($this);
      }
    });
  });

  jQuery('#quickListTabs').on('click', '.tab',
    function(evt){
      submitTab(evt, 'medQLTab', jQuery(this).attr('tab'), 'medSubmit');
    }
  );

  jQuery('#q_prod').on('change.pid', chooseQCPR);
  jQuery('#bolus').on('click', chooseBolus);

  if (jQuery('div.restricted').length > 0) {
    var restrictedTitle = "Restricted to valid order sets";
    var unrestrictedTitle = "Order not restricted; ensure proper dose, route and schedule";
    jQuery('div.restricted').attr("title", restrictedTitle);
    jQuery('#medOrderForm')
      .on('click.resctricted', 'div.restricted', function() {
        var $this = jQuery(this);
        var row = $this.data('row');
        var $medInfo = $this.closest('span#medinfo'+row);
        if (!$medInfo.length) {
          $medInfo = $this.closest('form');
        }

        $this.attr("title", unrestrictedTitle)
          .removeClass('restricted')
          .addClass('unrestricted');
        $medInfo.find('.hide_with_restricted').show();
        $medInfo.find('.show_with_restricted').hide();

        $medInfo.find('input.toggle_restricted').data('restricted', false);

        var freqOpts = jQuery('#disp_gpt' + row).data("options") || {};
        freqOpts.data_location = 'local';
        jQuery('#disp_gpt' + row).data("options", freqOpts);
      })
      .on('click.unrestricted', 'div.unrestricted', function() {
        var $this = jQuery(this);
        var row = $this.data('row');
        var $medInfo = $this.closest('span#medinfo'+row);
        if (!$medInfo.length) {
          $medInfo = $this.closest('form');
        }

        $this.attr("title", restrictedTitle)
          .removeClass('unrestricted')
          .addClass('restricted');
        $medInfo.find('.hide_with_restricted').hide();
        $medInfo.find('.show_with_restricted').show();

        $medInfo.find('input.toggle_restricted').data('restricted', true);

        $medInfo.find('input#gpd'+row).val('');
        $medInfo.find('input#disp_gpd'+row).val('');

        $medInfo.find('input#gpu'+row).val('');
        $medInfo.find('input#disp_gpu'+row).val('');

        $medInfo.find('input#rte'+row).val('');
        $medInfo.find('input#disp_rte'+row).val('');

        $medInfo.find('input#gpt'+row).val('');
        $medInfo.find('input#disp_gpt'+row).val('');
      })
      .on('click.restrictedCheck', 'input[name^="gpn"]:checked', function() {
        var row = jQuery(this).data('row');
        validateOrder(row);
      })
      .on('change.restricted', 'input[name^="gpd"]', function() {
        var $this = jQuery(this);
        var row = $this.data('row');
        jQuery('#disp_gpd' + row).val($this.val() + ' ' + jQuery('#disp_gpu' + row).val());
      });
    if (jQuery('input[name="losecs"]').length > 0) {
      validateOrder('');
    }
  }

  $('#fixed_content').on('click', 'span[name=add_additive]', createAdditive);
});

function administerMed($link) {
  var details = $link.data('details');
  var url = $link.data('prog');
  var params = "?a="+details.name+"&ajax=1"+$link.data('params');

  if (details.auth && !details.template) {
    loadJS('javascript/popup_iframe.js');
    loadJS('javascript/forms.js');

    var popupId = 'medAuthPopup';
    removePopup(popupId);
    var adminPopup = popup({
      'url'  : 'ibex7i.ibx' + params,
      'id'   : popupId,
      'size' : POPUP_MINIMUM,
      'parent': 'fixed_content'
    });

    var $adminPopup = jQuery(adminPopup);
    $adminPopup.bind({
      authenticated : function(event, authType, failed, wantsMail, authPrinter) {
        adminPopup.close();
        $adminPopup.remove();//remove it so funny things don't happen if the user needs to authenticate again

        // In case we printed, add the printer we want
        if (failed) {
          if (wantsMail) {
            params += "&want_mail=1";
          }
          params += '&auth_printer=' + authPrinter;
        }
        notify(url, params);
      },
      failed : function() {
        sizePopup(adminPopup);
      },
      adjustSize : function() {
        sizePopup(adminPopup);
      }
    });
    adminPopup.show();
  }
  else {
    notify(url, params);
  }
}

function checkRequired($form) {
  var details = $form.data('details');

  if (details.custom || details.name != 'give') {
    var name = details.name;

    var chkbox = $form.find('input[type="checkbox"]:checked').filter(function() {
      // Check for ^D^action, ^D^Action, or ^D^ACTION
      return jQuery(this).attr('name').toUpperCase() == '^D^'+name.toUpperCase();
    }).length;
    var txtarea = $form.find("textarea").filter(function() {
      return /^\^C\^OTHER ?TEXT:?$/.test(jQuery(this).attr('name'));
    }).val() || '';

    if (!chkbox && !/\S/.test(txtarea)) {
      alert('Must supply reason for '+details.description);
	    return false;
    }
  }

  var required = {};
  $form.find(".required-field").each(function() {
    var $this = jQuery(this);
    var group = $this.data('group');
    if (typeof required[group] == "undefined") {
      required[group] = [];
    }
    required[group].push($this);
  });
  var missingFields = [];
  jQuery.each(required, function(group, elements) {
    var empty = true;
    jQuery.each(elements, function(i, $input) {
      if ($input.is("input")) {
        if ($input.is(":checkbox")) {
          if ($input.prop("checked")) {
            empty = false;
            return false;
          }
        }
        else {
          if ($input.val()) {
            empty = false;
            return false;
          }
        }
      }
      else if ($input.is("select")) {
        if ($input.val()) {
          empty = false;
          return false;
        }
      }
    });
    if (empty) {
      missingFields.push(group);
    }
  });
  if (missingFields.length) {
    alert("The following fields are required:\n"+missingFields.join("\n"));
    return false;
  }
  return true;
}

function notify(url, params) {
  jQuery('input[name="nty"]:checked').each(function() {
    params += "&nty="+jQuery(this).val();
  });
  sendRequest(url+params, {handler:medAction, type:'json'});
	return;
}

// Remove a popup that may have been manually closed
function removePopup(popupId) {
  var $popup = jQuery('#' + popupId);
  if ($popup.get(0)) {
    $popup.get(0).close();
    $popup.remove();
	}

  return;
}

function submitForm(btn,los,url) {
  var formId = 'frm'+los;
	var $form = jQuery('form#'+formId);
	var $btn = jQuery(btn);
	$btn.prop('disabled', true);

  if (!checkRequired($form)) {
	  $btn.prop('disabled', false);
    return false;
  }

	$btn.next().css('visibility', 'visible');

  var details = $form.data('details');
  var params = $form.serialize()+"&a="+details.name+"&ajax=1";
  if (details.auth) {
	  $form.unbind('authenticated.submitForm').bind({
	    'authenticated.submitForm' : function(event, authType, failed, wantsMail, authPrinter) {
        if (failed) {
  	      if (wantsMail) {
            params += "&want_mail=1";
          }
          params += "&auth_printer="+authPrinter;
        }
	      sendRequest(url+'?'+params, {handler:medAction, type:'json'});
  	  },
  	  'authenticateClosed' : function() {
  	    $btn.prop('disabled', false);
  	    $btn.next().css('visibility', 'hidden');
			}
  	});
	  authenticateForm(formId);
  }
	else {
  	sendRequest(url+'?'+params, {handler:medAction, type:'json'});
	}
}

function cSetup(calPrefix,minYear,maxYear,showsTime) {
	Calendar.setup({
			inputField    : calPrefix + "_val",
			ifFormat      : "%Y%m%d%H%M%S",
			button        : calPrefix + "_calpic",
			weekNumbers   : true,
			range         : [minYear,maxYear],
			showsTime     : showsTime,
			showBackTimes : showsTime,
			timeFormat    : 24,
			singleClick   : !showsTime,
			onClose       : onNewCalExit
	});
	document.getElementById(calPrefix + "_calpic").onmousedown = null;
}

function medAction(data) {
	if (data) {
		if (data.msg) {
			alert(data.msg);
			parent.location.reload();
		}
		else if (data.msg1) {
			alert(data.msg1);
		}

    if (data.header) {
      parent.frames[0].location.reload();
    }

		var action = data.action;
		if (action == 'del') {
      parent.frames["right"].location.reload();
		}
		if (data.link) {
      window.top.location.href = data.link;
    }
		var losecs = data.losecs;
		var patNum = data.pat;
		if (data.refresh) {
			top.right.location.href = "ibex4x.ibx?p="+patNum+"&l="+losecs+"&show=1";
		}

		var $templateDisplay = jQuery('#div_' + losecs).html(data.info);
		if (data.form) {
      $templateDisplay.append(data.form);
      jQuery('body').scrollTop($templateDisplay.position().top - jQuery('#fixed_header').height());
		}
	}
	else {
		parent.frames["right"].location.reload();
	}
}

// Make sure the user has chosen a printer, alert and focus if not
function _checkPrintSelection(prtSel) {
  if(!/\S/.test(prtSel.value)) {
    alert("Please select a printer");
    if (prtSel.type.toLowerCase() != "input") {
      prtSel.focus();
    }
    return false;
  }
  return true;
}

// Return all order checkboxes on the screen
function _getOrderCheckboxes() {
  var orders = document.getElementsByTagName('input');
  var ret = [];
  for(var i=0; i<orders.length; i++) {
    if (/^prnlos/.test(orders[i].name)) {
      ret.push(orders[i]);
    }
  }
  return ret;
}

// Set ordered and given checkboxes back to their default states
function _restoreDefaultPrint(pbord, pbgiv) {
  pbord.checked = (pbord.getAttribute('defstate') == 'checked');
  pbgiv.checked = (pbgiv.getAttribute('defstate') == 'checked');
}

// Based on input checkbox state, check/uncheck orders present on the page
function checkOrders(cbx, evt) {
  var pbord = document.getElementById('pbord');
  var pbgiv = document.getElementById('pbgiv');
  if (evt) {
    // User clicked the checkbox, either uncheck or reset the given/ordered checkboxes
    if (cbx.checked) {
      pbord.checked = false;
      pbgiv.checked = false;
    } else {
      _restoreDefaultPrint(pbord, pbgiv);
    }
  }
  cbx.title = cbx.checked ? "Clear All" : "Select All";
  var orders = _getOrderCheckboxes();
  for(var i=0; i<orders.length; i++) {
    orders[i].checked = cbx.checked;
  }
  setPrintButtonValue(cbx, pbord, pbgiv);
}

function setPrintButtonValue(cbx, pbord, pbgiv) {
  var btn = document.getElementById('prtBtn');

  // A single checkbox triggered this call
  if (!pbord && !pbgiv) {
    pbord = document.getElementById('pbord');
    pbord.checked = false;
    pbgiv = document.getElementById('pbgiv');
    pbgiv.checked = false;
    var orders = _getOrderCheckboxes();
    btn.value = "All";
    for(var i=0; i<orders.length; i++) {
      if (orders[i].checked) {
        btn.value = "Selected";
        break;
      }
    }
    if (btn.value == "All") {
      _restoreDefaultPrint(pbord, pbgiv);
    } else {
      return;
    }
  }

  if (pbord.checked && pbgiv.checked) {
    btn.value = "All";
  } else if (pbord.checked) {
    btn.value = "Ordered";
  } else if (pbgiv.checked) {
    btn.value = "Given";
  } else if (cbx.checked) {
    btn.value = "Selected";
  } else {
    btn.value = "All";
  }
}

// Process row selection from print/checkbox drop down
function prtRow(selRow) {
  var selVal = selRow.getAttribute('value').toLowerCase();
  var cbx = document.getElementById('prtCbx');
  var pbord = document.getElementById('pbord');
  var pbgiv = document.getElementById('pbgiv');
  pbord.checked = false;
  pbgiv.checked = false;
  manipulateDD('prtOpts', false, false, document.getElementById('prtBox'))
  if (selVal == 'pball') {
    cbx.checked = true;
  } else if (selVal == 'pbnone') {
    cbx.checked = false;
    _restoreDefaultPrint(pbord, pbgiv);
  } else {
    if (selVal == 'pbord') {
      pbord.checked = true;
    } else if (selVal == 'pbgiv') {
      pbgiv.checked = true;
    }
    cbx.checked = false;
  }
  checkOrders(cbx);
}

// Submit form for printing
function submitPrint(prtSel) {
  var frm = prtSel.form;
  if(_checkPrintSelection(prtSel)) {
    setTimeout(function(){frm.submit()}, 1);
  }
}

function give(link,freetext,med_data){
  var rights = [];

  var data = $.parseJSON(med_data);
  jQuery.each(med_rights, function(i, right) {
    if (freetext) {
      if (right.name == "Dosage and Units" || right.name == "Schedule") {
        return;
      }
    }
    rights.push(right.description+" : "+data[right.name]);
  });

  if (confirm(rights.join("\n"))) {
    administerMed(jQuery(link));
  }
  return false;
}

function accordian(img, divid){
  var shrink = /down\.gif$/.test(img.src);
  img.src = "/rmi/images/" + (shrink ? "up" : "down") + ".gif";
  document.getElementById(divid).style.display = (shrink ? "none" : "block");
}

/*
 * Functions used to build/control the display of overrided or other sections of display
 *
 * Care must be exercized in defining the name/id of these objects to not duplicate them
 *
 */
function accordianTR(img, tr_name){
  jQuery('tr[group=' + tr_name + ']').toggle();

  img.src = /down\.gif$/.test(img.src) ? '/rmi/images/up.gif' : '/rmi/images/down.gif';
}


/*
 * Specific accordiass for building and the expand/collapse is required
 *
 * The *_id values are strictly numeric selectors for ease of accessing the items
 * the int_(ids) value contains the actual identifier used in the checkbox/textbox name/id
 */
function accordian_ovr(evt, img, drug_id, override_id, expand) {
  checkMode();

  evt = evt ? evt : window.event;

  var sel_id   = drug_id + '_' + override_id;
  var div_id   = 'acc_' + sel_id;
  var old_div  = document.getElementById(div_id);
  var acc_info = document.getElementById('int_' + sel_id).value.split(",");
  var acc_type = acc_info[0]; // Either 'drug' or 'alg'
  var item_id = acc_info[1] + '_' + acc_info[2];
  if(acc_info[3]) {
    item_id = item_id + '_' + acc_info[3];
  }

  function buildOverrides(new_div, ovr_type, ovr_items) {
    for (i = 0; i < ovr_items.length; i++) {
      if (ovr_items[i] != "") {
        var line_div = document.createElement("div");
        var checkbox = document.createElement("input");
        checkbox.setAttribute("type", "checkbox");
        checkbox.setAttribute("name", ovr_type + 'override_' + item_id);
        checkbox.setAttribute("value", ovr_items[i]);
        checkbox.onclick = function() { setRationale(this, drug_id, override_id) }
        line_div.appendChild(checkbox);
        line_div.appendChild(document.createTextNode(ovr_items[i]));
        new_div.appendChild(line_div);
      }
    }
    // Build the textbox entry
    new_div.appendChild(document.createTextNode("Other: "));
    var textbox = document.createElement("input");
    textbox.setAttribute("type", "textbox");
    textbox.setAttribute("name", ovr_type + 'othertext_' + item_id);
    textbox.setAttribute("size", 40);
    textbox.setAttribute("maxLength", 80);
    textbox.onchange = function() { setRationale(this, drug_id, override_id) }
    new_div.appendChild(textbox);

    if (override_id == 0 && drug_inters[drug_id] > 0 && mode != 'D') {
      new_div.appendChild(document.createElement("br"));
      var checkbox = document.createElement("input");
      checkbox.setAttribute("type", "checkbox");
      checkbox.setAttribute("name", 'applytoall_' + sel_id);
      checkbox.setAttribute("value", drug_inters[drug_id]);
      checkbox.onclick = function() { ApplyAll(this, drug_id, override_id, drug_inters[drug_id]); }
      new_div.appendChild(checkbox);
      new_div.appendChild(document.createTextNode("Apply to medication interactions below"));
    }
  }

  // On page load, the display style is empty, after the items are built it will be 'block' or 'none'
  if (old_div.style.display == '') {
    // Create a new 'div' section.
    var new_div = document.createElement("div");
    new_div.setAttribute("id", div_id);
    // Build the set of checkboxes
    if ( acc_type == "drug" ) {
      buildOverrides(new_div, '', med_ovr_items);
    } else {
      buildOverrides(new_div, 'a', alg_ovr_items);
    }
    // Insert the new 'div' into the document
    old_div.parentNode.replaceChild(new_div, old_div);
    old_div = new_div;
  }

  // update the 'icon' for the accordion
  if (img) {
    var doexpand = ( expand === undefined ) ? true : expand;
    if ( expand === undefined ) {
      var imgcheck = new RegExp("down\.gif$");
      if ( imgcheck.test(img.src) ) doexpand = !doexpand;
    }
    // Display/hide the 'div' section.
    if ( doexpand == true ) {
      old_div.style.display = "block";
      img.src = "/rmi/images/down.gif";
    } else {
      old_div.style.display = "none";
      img.src = "/rmi/images/up.gif";
    }
  }
}

function accordian_all(evt, chbx, drug) {
  evt = evt ? evt : window.event;
  for (var override = 0; override < acc_len[drug]; override++) {
    var img = document.images['img_' + drug + '_' + override];
    accordian_ovr(evt, img, drug, override, chbx.checked);
  }
}

/*
 *   mark the override selectors as apply to all entries obe checked ot not and
 *   adjust the accordians and their icons
 *
 */
var acc_save = Array();
function ApplyAll(cbxObj, drug_sel, base, count ) {
  if ( ! _applyToAllList[drug_sel] ) _applyToAllList[drug_sel] = [];
  if ( cbxObj.checked ) {
    for ( i = 1; i <= count ; i++ ) {
      var id_suffix = parseInt(base) + i
      _applyToAllList[drug_sel][id_suffix] = count;
      var sel_id = drug_sel + "_" + id_suffix;
      acc_save[drug_sel] = document.getElementById( "acc_" + sel_id ).style.display;
      document.getElementById( "acc_icon_" + sel_id ).style.display = "none";
      document.getElementById( "acc_" + sel_id ).style.display = "none";
    }
  } else {
    for ( i = 1; i <= count ; i++ ) {
      var id_suffix = parseInt(base) + i
      _applyToAllList[drug_sel][id_suffix] = 0;
      var sel_id = drug_sel + "_" + id_suffix;
      document.getElementById( "acc_" + sel_id ).style.display = acc_save[drug_sel];
      document.getElementById( "acc_icon_" + sel_id ).style.display = "inline";
    }
  }
}


/*
 * Functions uses for AJAX operation used in displaying Formulary icon pop-ups
 *
 */
function get_reason(ndc,site,formu) {
  sendRequest("ibex6z.ibx?mode=formu_reason&ndc=" + ndc + "&site=" + site + "&formu=" + formu, returnFormuReasonsResults)
}

function returnFormuReasonsResults(response) {
  alert(response.responseText);
}

function active_group(groupNum) {
  jQuery.each(['orderlink', 'resultslink'], function() {
    var $link = jQuery('#' + this, top.frames[0].document);

    var currentHref = $link.attr('href');
    var page = currentHref.split("?")[0];
    $link.attr('href', page + "?p=" + currentPatient['IBEX'] + "&n=" + groupNum);
  });
  return true;
}

function authenticateForm(formId) {
  loadJS('javascript/popup_iframe.js');
  loadJS('javascript/forms.js');

  var $frm = jQuery('#' + formId);
  if ($frm.attr('authenticated')) {
    return true;
  }
  var details = $frm.data('details');
  var losecs = $frm.find('input[name=l]').val();
  var params = "?";
  if (losecs) {
    params += 'l='+losecs+'&a='+details.name+'&p=' + $frm.find('input[name=p]').val();
  }

  var popupId = 'medAuthPopup';
  removePopup(popupId);

  var authPopup = popup({
    'url' : 'ibex7i.ibx' + params,
    'id' : popupId,
    'size' : POPUP_MINIMUM
  });

  var $authPopup = jQuery(authPopup);
  $authPopup.bind({
    authenticated : function(event, authType, failed, wantsMail, authPrinter) {
      authPopup.close();
      $frm.attr('authenticated', true);
      $authPopup.remove();//remove it so funny things don't happen if the user needs to authenticate again
      $frm.trigger('authenticated', [authType, failed, wantsMail, authPrinter]);
    },
    failed : function() {
      sizePopup(authPopup);
    },
    adjustSize : function() {
      sizePopup(authPopup);
    },
    manualClose : function() {
      enableTabsAndSubmits(formId);
      $frm.trigger('authenticateClosed');
    }
  });

  authPopup.show();

  return false;
}

// Prevent duplicate form submission
var form_submitted = 0;
// Resets form_submitted flag to 0 if the form could not be submitted due to issues outside checkMedOrder.
// (Currently dose overriding is the main issue.)
function clearFormSubmittedFlag() {
  form_submitted = 0;
}

function checkMedOrder(max, rationale, new_ft) {
  // Prevent duplicate form submissions
  if (form_submitted == 1) {
    return false;
  }
  checkMode();
  form_submitted = 1;
  var df = document.forms["forma"];
  var formId = df.id;

  if (typeof disableTabsAndSubmits == 'undefined') {
    loadJS('javascript/forms.js');
  }

  disableTabsAndSubmits(formId);

  if (mode == 'rx') {
    // prepare for the submit and check for interractions
    var return_val = displayInteractions(false, rationale);
    if (return_val && dest) df.dest.value = dest;
    if (! return_val) enableTabsAndSubmits(formId);
    return return_val;
  }

  var textbox;
  if (df.box) textbox = df.box.value;

  if (df.medopts) {
    var medopts = '';
    if (typeof df.medopts.length != 'undefined') {
      for (var i = 0; i < df.medopts.length; i++) {
        if (df.medopts[i].checked) {
          medopts += df.medopts[i].value;
        }
      }
    }
  }

  var S = "";
  var doctor = df.drs.value;
  var doctor_oo = '';

  if (df.drsoo) doctor_oo = df.drsoo.value;

  if (mode == 'D' || mode == 'Q') {
    var med_checked = 0;
    var unt_picked = 0;
    var rateunt_picked = 0;
    var confirm_inter = false;

    for (var i = 0; i < cnt; i++) {
      var M     = "";
      var check = "gpn" + i;
      var rout  = "rte" + i;
      var tim   = "gpt" + i;
      var dos   = "gpd" + i;
      var unt   = "gpu" + i;
      var note  = "nte" + i;
      var rpt   = "repeat" + i;
      var rate  = "rate" + i;
      var rate_unit = "disp_rate_unit" + i;
      var ind   = "ind" + i;

      // Skips over obsolete drugs, which do not have a checkbox to select them
      if (!df.elements[check]) { continue; }

      if (df.elements[check].checked == true) {
        med_checked++;
        var gpd;
        if (df.elements[dos]) {
          gpd = df.elements[dos].value;
        }
        var gpu;
        if (df.elements[unt]) {
          gpu = df.elements[unt].value;
          if (gpu != "") {
          	unt_picked++;
          }
        }
        var gprate;
        if (df.elements[rate]) {
          gprate = df.elements[rate].value;
        }
        var gprateu;
        if (df.elements[rate_unit]) {
          gprateu = df.elements[rate_unit].value;
          if (gprateu != "") {
          	rateunt_picked++;
          }
        }
        var nte = df.elements[note].value;

        if (route  == 1 && df.elements[rout].value == '') { M += "\n" + "  Route" ;     }
        if (dosage == 1 && gpd == '') { M += "\n" + "  Dose";       }
        if (dosage == 1 && gpu == '') { M += "\n" + "  Dose Units"; }
        if (rte    == 1 && gprate == '')  { M += "\n" + "  Rate";      }
        if (rte    == 1 && gprateu == '') { M += "\n" + "  Rate Units"; }
        if (df.elements[tim]) {
          var gpt = df.elements[tim].value;
          if (time == 1 && gpt == '') { M += "\n" + "  Schedule"; }
        }
        if (df.elements[rpt]) {
          var rep = df.elements[rpt].value;
          if (repeat == 1 && rep == '') { M += "\n" + "  Repeat"; }
        }
        if (df.elements[ind]) {
          if ($(df.elements[ind]).closest('td').is(':visible')) {
            var reason = df.elements[ind].value;
            if (indication == 1 && reason == '') { M += "\n" + "  Antimicrobial Indication"; }
          }
        }
        else if (df.elements[ind + "_0"]) {
          var indSuffix = 0;
          while (true) {
            var totalInd = ind + "_" + indSuffix;
            if (df.elements[totalInd]) {
              if ($(df.elements[totalInd]).closest('td').is(':visible')) {
                var reason = df.elements[totalInd].value;
                if (indication == 1 && reason == '') { M += "\n" + "  Antimicrobial Indication"; }
              }
              indSuffix++;
            }
            else {
              break;
            }
          }
        }
        if (textbox == '' && nte == '' && medopts == '' && notes == 1) { M += "\n" + "  Notes"; }

        if (M != "") { S += "\n" + "For: " + _medNamesList[i] + M; }

        if (dosage == 1 && unt_picked == 0) {
          alert("You must select a Unit for this Dose!");
          enableTabsAndSubmits(formId);
          form_submitted = 0;
          return false;
        } else if (df.elements[rate_unit] && rte == 1 && rateunt_picked == 0) {
          alert("You must select a Rate Unit for this Rate!");
          enableTabsAndSubmits(formId);
          form_submitted = 0;
          return false;
        }
      }
    }
    if (med_checked == 0) {
      alert("You must select at least 1 medication");
      enableTabsAndSubmits(formId);
      form_submitted = 0;
      return false;
    }
  }
  else if (mode == 'I') {
    var missingReqFields = [];
    $('.required_field').each(function() {
      var $this = $(this);
      if ($this.css('visibility') == "hidden") {
        return true;
      }
      var forField = $this.data('for');
      var custAddValue;
      if (forField) {
        var match = forField.match(/^(gpd|gpu)\d+_\d+/);
        if (match) {
          custAddValue = $('#iv_add_name' + match[0].substring(3)).val();
        }
        if (!$('#' + forField).val().match(/\S/)) {
          // get the text, but do this so we don't grab text in <script> tags
          if (!match || custAddValue) {
            missingReqFields.push(this.firstChild.nodeValue);
          }
        }
      }
    });
    if (missingReqFields.length) {
      S = "\n  " + missingReqFields.join("\n  ");
    }
  }
  else if (mode == 'F') {
    if (fname == 1 && df.freename.value == '') { S += "\n" + "  Medication"; }
    if (notes == 1 && textbox == '' && medopts == '') { S += "\n" + "  Free Text"; }
    if (route == 1 && df.rte.value == '') { S += "\n" + "  Route"; }
	if (indication == 1 && df.ind.value == '') { S += "\n" + "  Antimicrobial Indication"; }
  }
  else if (mode == 'O') {
    if (df.text) { textbox = df.text.value; }

    var returnVal = displayInteractions(false, rationale);

    if (!returnVal) { enableTabsAndSubmits(formId); form_submitted = 0; return returnVal; }
    if (route  == 1 && df.rte.value == '') { S += "\n" + "  Route";      }
    if (dosage == 1 && df.gpd.value == '') { S += "\n" + "  Dose";       }
    if (dosage == 1 && df.gpu.value == '') { S += "\n" + "  Dose Units"; }
    if (df.gpt) {
      var tim = df.gpt.value;
      if (time == 1 && tim == '') { S += "\n" + "  Schedule"; }
    }
    if (df.repeat) {
      var rep = df.repeat.value;
      if (repeat == 1 && rep == '') { S += "\n" + "  Repeat"; }
    }
	if (df.ind) {
	  if (indication == 1 && df.ind.value == '') { S += "\n" + "  Antimicrobial Indication"; }
	}
    if (notes == 1  && textbox == '' && medopts == '') { S += "\n" + "  Notes"; }
  }

  if (mode == 'D' || mode == 'Q' || mode == 'I' || (mode == 'F' && new_ft && df.enter_med.checked) || (mode == 'O' && (losecs || df.enter_med.checked))) {
    if (!doctor && !doctor_oo) { S += "\n" + "  Ordering Physician"; }
  }

  if ( S != "" ) { S = "The following field(s) are required:" + S; }

  if (doctor!='' && doctor_oo!=''){
    if (S.length > 0) { S += "\n\n"; }
    S += "Ordering Physician:\n  Select only 1 Attending or 1 Ordering Only Physician";
  }

  if (textbox && textbox.length > max){
    var diff = textbox.length - max;
    if (S.length > 0) { S += "\n\n"; }
    S += "Free text entry too large by " + diff + " characters";
  }

  if ((mode == 'F' && new_ft) || (mode == 'O' && !losecs)) {
    // Make sure that write medication and/or add to short list is checked
    if (!df.enter_med.checked && !df.subsl.checked) {
      if (S.length > 0) { S += "\n\n"; }
      S += "'Write Medication Service' and/or 'Add to Quick List' must be checked";
    }
  }

  if (S != "") {
    alert(S);
    enableTabsAndSubmits(formId);
    form_submitted = 0;
    return false;
  }
  if (mode == 'D' || mode == 'Q' || mode == 'I') {
    if (! displayInteractions(false, rationale)) {
      form_submitted = 0;
      enableTabsAndSubmits(formId);
      return false;
    }
  }

  return true;
}

// allow the submit if no drugs are checked
function submitTab(evt, tabId, tabValue, submitBtnId) {
  if (getMedCount() == 0) {
    checkMode();
    parent.left.location.href = "ibex4w.ibx?m=" + mode + "&p=" + pat + "&tab=" + tabValue;
    evt.stopImmediatePropagation();
  }
  else {
    jQuery('#' + tabId).val(tabValue);
    jQuery('#' + submitBtnId).click();
  }
}

function getMedCount() {
  return _orderCount;
}

function checkMode() {
  if (! mode) alert("The required 'mode' value is not defined : System Error");
}

/*
 *
 *  Control the display of the Category dropdown based on the Add to Wuick List checkbox
 *
 */

function checkedAddQL() {
  document.getElementById("listcat_disp").style.visibility =  (document.getElementById("subsl").checked) ? 'visible' : 'hidden';
}

/*  client10.js...  Handles the storage and display of interaction warnings
    for medications and prescriptions.  Replaces most of the functionality
    in the various  () functions.

    The programmer should only need to call four or five functions in this
    library.

      setOrderCount: adjust the count of drugs selected (needed for drugs that do not
        call setInitialInteractions

      setInitialInteractions: Store the entire list of interactions present
        for a specific med.  This function would be called when the user
        clicks on the group med's checkbox, or a short list med's checkbox,
        or the "Write prescription" checkbox

      setRationale: Set or clear a single rationale.  Called from
        checkboxes via an onclick, and called from text inputs via an
        onchange.

      displayInteractions: Show the final list of interactions before
        submitting the form to the server.
*/

/*  Stores the interactions list
      _overrideList,_allergies_list format:
        Array(Array(),
              Array(),
              Array());

      First-level array stores interactions/allergies for each group med on screen
      Second-level arrays store interactions for each med within the group

      On screens where the user is only presented with one med to give,
      the group number is assumed to be zero.
*/
var _overrideList = [];

/* Same structure as _overrideList, stores whether or not a rationale
   has been applied for a particular interaction.  This is to avoid having
   to pass the interaction text each time a rationale is cleared.
*/
var _appliedRationales = [];
var _appliedRationale = [];

/* Store the checkbox positions that are used to set values for checkboxes that
   follow when "Apply to All" is checked. List of lists where sublists contain
   a true/false flag for apply status in position 0, and position 1 contains a
   number representing the last interaction that the overrides should be
   applied to.
*/
var _applyToAllList = [];

// Store the medication names
var _medNamesList = [];

/*
 * setOrderCount is used to have the enter button ignored when nothing is selected
 *
 */
var _orderCount = 0;
function setOrderCount(callObj) {
  if (callObj.checked) {
    _orderCount++;
  } else {
    _orderCount--;
  }
}

function setMedNames(medNames) {
  _medNamesList[0] = medNames;
}

/*  Stores the initial list of interactions present for a drug.  This function
    should be called automatically on screens where only one drug is present,
    and called based on user actions (when a checkbox next to a med is clicked)
    on screens where there are multiple drugs present.

    Parameters:
      overrideList: The list of interactions for this med
      groupNumber:      The med's position within all other meds on the page
      callObj:  The object that was clicked (checkbox.)  Not provided in
        automatic calls.

    Returns:
      Nothing
*/
function setInitialInteractions(callObj, groupNumber, drugName, overrideList) {
  // Default to group 0 if not provided (single med on screen)
  if ( ! groupNumber ) {
    groupNumber = 0;
  }
  drugName = drugName.replace(/^\s+|\s+$/g, "");
  if (!_medNamesList[groupNumber]) {
    _medNamesList[groupNumber] = drugName;
  }
  // Set or clear the list if the user checks or unchecks a checkbox
  if ( callObj ) {
    setOrderCount( callObj );
    if ( callObj.checked ) {
      _overrideList[groupNumber] = overrideList;
    } else {
      // clears items when un-checking a drug
      _overrideList[groupNumber] = [];
    }
  } else {
    _orderCount = 1;
    _overrideList[groupNumber] = overrideList;
  }
  _appliedRationale[groupNumber] = [];
}


/*
    Track the number of rationale checkbox/text items that are selected/filled
    for use in determining when aan alert for orders being placed with any
    allergy/interaction that do not have override criteria specified.

    Parameters:
      callObj:  The object that was clicked (checkbox) or changed (text input)
      overridePosition: The interaction's position within the group
      groupNumber:      The med's position within all other meds on the page

    Returns:
      Nothing
*/
function setRationale( callObj, groupNumber, overridePosition ) {
  // Default to group 0 if not provided (single med on screen)
  if ( ! groupNumber ) {
    groupNumber = 0;
  }
  if ( ! overridePosition ) {
    overridePosition = 0;
  }
  if ( ! _appliedRationale[groupNumber] ) {
    _appliedRationale[groupNumber] = [];
  }
  if ( ! _appliedRationale[groupNumber][overridePosition] ) {
    _appliedRationale[groupNumber][overridePosition] = 0;
  }
  if ( callObj.type == "checkbox" ) {
    if ( callObj.checked ) {
      _appliedRationale[groupNumber][overridePosition] += 1;
    }   else {
      _appliedRationale[groupNumber][overridePosition] -= 1;
    }
  } else if ( callObj.type == "text"  ) {
    if ( callObj.value ) {
      _appliedRationale[groupNumber][overridePosition] += 1;
    } else {
      _appliedRationale[groupNumber][overridePosition] -= 1;
    }
  } else {  // Everything else (for future use?)
    return;
  }
}


/*  This function displays the interactions list in either the alert or confirm
    box, and returns a boolean for whether or not the user thinks its OK to enter
    the drugs with the interactions.

    Parameters:
      eliminateDuplicates: Allows you to eliminate duplicates from the
        "Reason for override is required/Enter with interactions" popup list of
        interactions.  "Duplicates" here are defined as two or more drugs that
        have the same displayed name and the same interaction severity level.
        Values:
          true:   Duplicates are eliminated
          false:  Duplicates are not eliminated
      rationaleFlag: Replaces the value of the 'rationale' variable in old
        xheckOrder() function.
        Values:
          1:      User is shown the "Reason for override is required" alert
                  box and this function returns false unless all interactions
                  have a rationale provided for them.
          Not 1:  Users is shown the "Enter with interactions: xxx?" confirm
                  box and this function returns true or false based on whether
                  the user hits the "OK" or "Cancel" button.
*/
function displayInteractions( eliminateDuplicates, rationaleFlag ) {
  if ( _medNamesList.length < 1 ) return true;  // None of the selected drugs have override rational conditions;

  /*  build displayed interactions, with each element being the list
      of interactions for a specific group, joined together by ', ' */
  var allIntersList = [];
  for ( var i = 0; i < _medNamesList.length; i++ ) {
    var newList = [];
    if ( ! _applyToAllList[i] ) _applyToAllList[i] = [];
    if ( _overrideList[i] ) {
      for ( var j = 0; j < _overrideList[i].length; j++ ) {
        if ( _applyToAllList[i][j] ) continue;
        var dupStore = {};
        if ( _appliedRationale[i][j] ) continue;
        var curInter = _overrideList[i][j] || "";
        if ( eliminateDuplicates && dupStore[curInter] ) continue;
        dupStore[curInter] = true;
        if ( curInter.length > 0 ) newList.push( curInter );
      }
    }

    // Join interactions with newlines, eliminating extra whitespace
    if ( newList.length == 0 ) continue;
    var newString = newList.join("\n  ");
    newString = newString.replace(/^\s+|\s+$/g, "");
    // Prepend the med name if we have it
    if ( _medNamesList[i] ) {
      var medName = _medNamesList[i];
      medName = medName.replace( /^\s+|\s+$/g, "" );
      if (medName.length > 0 && newString.length > 0) {
        newString = '* ' + medName + ':\n  ' + newString;
      }
    }
    if (newString.length > 0) allIntersList.push(newString );
  }
  /* Create the interactions list string from the array of strings generated
     above, and return it or null */
  var intersString = allIntersList.join('\n');
  if ( intersString.length > 0 ) {
    // Do the rationale required alert, or the rationale present confirm
    if ( rationaleFlag == 1 ) {
      alert( 'Reason for override is required to enter with interactions' + ':\n' + intersString );
      return false;
    } else {
      return ( confirm( 'Enter with interactions'+ '\n' + intersString ) );
    }
  }
  return true;
}

function makeVisible(arg){
  jQuery('#' + arg).toggle();
}

function chkMed(med) {
  var meds = document.getElementById(med);
  if (meds) {
    fireClick(meds, true);
  }
}

function setHiddenfield(ndc, ndc_multum, ibex, prog) {
  var formulationId = document.getElementById('multum');
  var newFormulationId = (ndc_multum[ndc] ? ndc_multum[ndc] : "");

  formulationId.value = newFormulationId;
  if ("createEvent" in document) {
    var evt = document.createEvent("HTMLEvents");
    evt.initEvent("change", false, true);
    formulationId.dispatchEvent(evt);
  }
  else {
    formulationId.fireEvent("onchange");
  }

  document.getElementById("dosingLink").onclick = function() {displayDosageInfo(ibex, newFormulationId, prog); return false;};
}

function _maxLen(l) {
  var len = 4;
  for(var x in l) {
    len = l[x]['name'].length > len ? l[x]['name'].length : len;
  }
  return Math.ceil(len / 1.25);
}

function sizeDropDowns() {
  if (typeof(unit_list) != 'undefined') {
    var sizes = {};
    sizes['gpu'] = _maxLen(unitList);
    sizes['rte'] = _maxLen(routeList);
    sizes['gpt'] = _maxLen(freqList);
    var inputs = document.getElementsByTagName('input');
    for(var i=0; i<inputs.length; i++) {
      if (inputs[i].type.toLowerCase() != "text") {
        continue;
      }
      var t = inputs[i].name.match(/^(gpu|gpt|rte)/);
      if (t && inputs[i].parentNode.className.toLowerCase() == "super_search") {
        inputs[i].size = sizes[t[0]];
      }
    }
  }
}

function getSearchRequest(request, options) {
  return {resultLimit: 100};
}

function getSearchPath(options) {
  var opt = jQuery('input[type="radio"]:checked').val();
  options.presentation_keys = [{template: 'text', item: 'value'}];
  options.presentation_type = 'autocomplete.default-template';

  var path = '/pcng/api/drugs';
  if (opt == "form") {
    path += '/formulary';
  }
  else if (opt == "group") {
    path += '/group';
    options.search_term_only = 0;
    options.presentation_keys = [{template: 'text', item: 'drug'}, {template: 'description', item: 'groupInfo'}];
    options.presentation_type = 'autocomplete.list-with-description-bold-template';
  }
  else if (opt == "qcpr_procedure") {
    path = '/api/qcpr/' + currentSite.site + '/procedures/';
    options.search_term_only = 1;
    options.presentation_keys = [{template: 'text', item: 'Name'}];
    options.presentation_type = 'autocomplete.default-template';
  }
  else if (opt == "qcpr_product") {
    path = '/Services/Drug/QCPR/Search.svc/Product';
    options.search_term_only = 0;
    options.presentation_keys = [{template: 'text', item: 'Name'}, {template: 'description', item: 'ProcedureName'}];
    options.presentation_type = 'autocomplete.list-with-description-bold-template';
  }

  return path;
}

function selectBase(event, ui, options) {
  var position = options.extra_data.row;
  jQuery('#iv_base_prod_code' + position).val(ui.item.Code);
  jQuery('#iv_base_proc_code' + position).val(ui.item.ProcedureCode);
  jQuery('#iv_base_drug' + position).val(ui.item.PrimaryDrugId);

  checkForReactions(event, ui.item.PrimaryDrugId, jQuery('#iv_base_reactions'), position);

  return ui.item.Name;
}

function checkForReactions(evt, drugId, reactionDisp, position) {
  reactionDisp.empty().hide();
  $.ajax({
    url: '/Services/Drug/Reaction.svc/GetReactionsForDrug',
    cache: false,
    data: {
      patient: currentPatient.IBEX,
      drugId: drugId
    },
    dataType: 'json'
  }).done (
    function(data) {
      if (!data.DrugInteractions && !data.Allergies) {
        return;
      }

      var reactionCtr = 0;

      // we sent the dispensable ID, but get the routed ID back.  There's only one drug sent, so it's a loop of one element
      for (var routedId in data.DrugInteractions) {
        var ints = data.DrugInteractions[routedId] || [];
        for (var i = 0; i < ints.length; i++) {
          reactionDisp.append('<input type="hidden" id="int_' + position + '_' + i + '" value="drug,' + position + ',' + i + '">');
          var interaction = ints[i];
          var sev = interaction.Severity + " INTERACTION: ";
          reactionDisp.append('<div class="drug_interaction"><span class="title_info">' + sev + '</span>' + interaction.ReactingDrugName + '<input type="hidden" name="inters_' + position + '_' + i + '" value="' + sev + interaction.ReactingDrugName + '"><br><div id="acc_' + position + '_' + i + '"></div></div>');
          accordian_ovr(evt, null, position, i);
          reactionCtr++;
        }
      }

      for (var routedId in data.Allergies) {
        var allergies = data.Allergies[routedId] || [];
        for (var i = reactionCtr; i < allergies.length + reactionCtr; i++) {
          reactionDisp.append('<input type="hidden" id="int_' + position + '_' + i + '" value="alg,' + position + ',' + i + '">');
          var allergy = allergies[i - reactionCtr];
          var sev = "ALLERGY REACTION: ";
          reactionDisp.append('<div class="allergy_interaction"><span class="title_info">' + sev + '</span>' + allergy.ExistingDrugName + '<input type="hidden" name="inters_' + position + '_' + i + '" value="' + sev + allergy.ExistingDrugName + '"><br><div id="acc_' + position + '_' + i + '"></div></div>');
          accordian_ovr(evt, null, position, i);
        }
      }

      reactionDisp.show();
    }
	);
}

function selectAdditive(event, ui, options) {
  var position = options.extra_data.row;
  $('#iv_add_prod' + position).val(ui.item.Code);
  $('#iv_add_drug' + position).val(ui.item.PrimaryDrugId).data('needsIndication', ui.item.NeedsIndication);
  $('#iv_add_prod_code' + position).val(ui.item.Code);

  var ind = $('#ind');
  var indVisibility = false;
  if (ui.item.NeedsIndication) {
    indVisibility = true;
  }
  else {
    $('[id^=iv_add_drug]').each(function() {
      if ($(this).data('needsIndication')) {
        indVisibility = true;
        return false;
      }
    });
  }
  ind.closest('td').css('visibility', indVisibility ? 'visible' : 'hidden');

  checkForReactions(event, ui.item.PrimaryDrugId, $('#iv_add_reactions' + position), position);

  return ui.item.Name;
}

var additiveSel = 0;
function createAdditive() {
  var currentRow = $('#add_row0_' + additiveSel);
  additiveSel++;
  var rowSuffix = '0_' + additiveSel;
  var newAddRow = currentRow
    .clone()
    .attr('id', 'add_row' + rowSuffix)
    .attr('data-row', rowSuffix)
    .insertAfter(currentRow);

  // remove the adder icon
  $(this).remove();

  require(['lib/autocomplete'], function(autocomplete) {
    newAddRow
      .find('[id]')
        .each(function() {
          var $this = $(this).val('');

          var newId = $this.attr('id').replace(/(\w+)0_\d+([a-z_]+)?/i, function(match, $1, $2) {
            return $1 + rowSuffix + ($2 || '');
          });
          $this.attr('id', newId);
          if (newId.match(/^ind\w+wrapper$/)) {
            $this.html('');
            require(["res/javascript/lib/superselect.js"], function(Select) {
              var settings = $('span[id^=ind].super-select').data('that').settings;
              new Select($this, false, settings);
            });
          }

          var newName = this.name;
          if (newName) {
            newName = newName.replace(/(\w+)0_\d+(\w+)?/, function(match, $1, $2) {
  						return $1 + rowSuffix + ($2 || '');
  					});
  					$this.attr('name', newName);
  				}

  				var opts = $this.data('options');
  				if (opts) {
  					opts.name = newName;
  					if (opts.extra_data) {
  						opts.extra_data.row = rowSuffix;
  					}
  					$this.data('options', opts);

  					autocomplete.init($this);
  				}
        })
      .end()
      .find('td')
        .each(function() {
          var dataFor = $(this).data('for');
          if (dataFor) {
            $(this).data('for', dataFor.slice(0,-3) + rowSuffix);
          }
        });
  });
}

function getIVSearchPath(options) {
  return  options.extra_data.type == 'base' ? '/Services/Drug/QCPR/Search.svc/IVBase' : '/Services/Drug/QCPR/Search.svc/IVAdditive';
}

function selectSearchDrug(event, ui) {
  var url = "ibex4w.ibx?p=" + currentPatient.IBEX;
  var opt = jQuery('input[type="radio"]:checked').val();
  var display;
  if (opt == "group") {
    url += "&m=D&asearch=G&g=" + ui.item.group + "&group_id=" + ui.item.groupId;
    display = ui.item.drug;
  }
  else if (opt == "qcpr_product") {
    url += "&asearch=P&q_proc=" + ui.item.ProcedureCode + "&q_prod=" + ui.item.Code + "&q_proc_name=" + escape(ui.item.ProcedureName).replace('+', '%2B') + "&q_prod_name=" + escape(ui.item.Name).replace('+', '%2B') + "&ndc=" + ui.item.DDID;
    display = ui.item.Name;
  }
  else if (opt == "qcpr_procedure") {
    url += "&asearch=C&q_proc_id=" + ui.item.Id + "&q_proc=" + ui.item.Code + "&q_proc_name=" + escape(ui.item.Name).replace('+', '%2B');
    display = ui.item.Name;
  }
  else {
    var asearch = opt == "form" ? 'F' : 'S';
    url += "&f=S&asearch=" + asearch + "&brand=" + escape(ui.item.value).replace('+', '%2B');
    display = ui.item.value;
  }
  window.location.href = url;
  return display;
}

function selectDoseUnit(val, meta, key, field) {
    var row = jQuery(field).data('row');
    jQuery('#gpu'+row).val(meta.unit);
    jQuery('#disp_gpu'+row).val(meta.unitName);
    jQuery('#gpd'+row).change();
}

function selectUnit(event, ui, options) {
  var choice = ui.item;

  var hidden = options.extra_data.hidden || 'gpu';
  var dropdown = options.extra_data.field || 'disp_gpu';

  var orderId = options.extra_data.row;
  jQuery('#' + hidden + orderId).val(choice.id);
  jQuery('#' + dropdown + orderId).val(choice.name).change();

  var doseUnitDisp = jQuery('#gpd' + orderId).val() + ' ' + choice.name;
  jQuery('#disp_gpd' + orderId).val(doseUnitDisp.replace(/\s+$/g,''));
  return choice.name;
}

function loadList(data) {
  var id = data.key+data.row;
  var dispId = 'disp_'+id;
  var searchList;
  var callback = data.callback || null;
  if (!jQuery('input#'+dispId).data('restricted')) {
    searchList = data.list;
  }
  else {
    var query = data.query || ''
    if (data.params) {
      jQuery.each(data.params, function(key, value) {
        query += '&'+key+'='+jQuery('input#'+value+data.row).val();
      });
    }
    if (restrictedLists[data.type] && restrictedLists[data.type][query]) {
      searchList = restrictedLists[data.type][query];
    }
    else {
      if (!restrictedLists[data.type]) {
        restrictedLists[data.type] = {};
      }
      restrictedLists[data.type][query] = [];

      jQuery.ajax({
        url: 'pcng/api/drugorder/'+data.type,
        data: query,
        dataType: 'json',
        success: function(list) {
          var map = data.map ? data.map : {'name':data.type+'Name','id':data.type};
          searchList = jQuery.map(list, function(i) {
            var item = {meta:i};
            jQuery.each(map, function(k,v) {
              item[k] = i[v];
            });
            return item;
          });
          restrictedLists[data.type][query] = searchList;
          InitQueryCode(dispId, searchList, null, id, callback, true);
        }
      });
      return;
    }
  }
  InitQueryCode(dispId, searchList, null, id, callback, true);
}

function validateOrder(rowId) {
  var vals = {
    dose: jQuery('#gpd' + rowId).val(),
    unit: jQuery('#gpu' + rowId).val(),
    frequency: jQuery('#gpt' + rowId).val(),
    route: jQuery('#rte' + rowId).val(),
    ndc: jQuery('#ndc' + rowId).val()
  };

  var ndc = vals.ndc;
  if (!ndc ||ndc == "ft") {
    jQuery('div.restricted[data-row="' + rowId + '"]').click().hide();
    return;
  }

  var params = [];
  jQuery.each(vals, function(k, v) {
    if (v) {
      params.push(k + '=' + v);
    }
  });

  // if we only have ndc (which won't happen too often in the real world), everything should be fine
  if (params.length == 1) {
    return;
  }

  jQuery.ajax({
    url: 'pcng/api/drugorder/valid?' + params.join('&'),
    dataType: 'json',
    success: function(isValid) {
      if (!isValid) {
        jQuery('div.restricted[data-row="' + rowId + '"]').click();
      }
    }
  });
}

function selectMedByGroup(groupId) {
  jQuery('#group_med_' + groupId).find('input[type="checkbox"]:first').click();
}

function chooseQCPR(event) {
  var $opt = jQuery(this).find('option:selected');
  var medName = $opt.text();
  setMedNames(medName);
  jQuery('#ndc').val($opt.data('packaging_id'));
  jQuery('input[name="med_name"]').val(medName);
}

function chooseBolus() {
  var checked = $(this).is(':checked');
  var rate = $('input[name="rate"]').val(checked ? '1000' : '');
  var unitVal = 'mL/hr';
  var rateUnit = $('#disp_rate_unit').val(unitVal);
  for (var unit in unitList) {
    if (unitList[unit].name == unitVal) {
      $('#rate_unit').val(unitList[unit].id);
    }
  }
}
