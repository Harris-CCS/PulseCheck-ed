
loadJS('/javascript/jquery-ui.1.9.2/jquery-ui.1.9.2.min.js');
loadCSS('/stylesheet/jquery-ui/jquery-ui-1.9.2.custom.min.css');
loadJS('/javascript/validate.js');
loadJS('/res/assets/jquery-plugins/tablesorter/jquery.tablesorter.js');
loadCSS('/res/assets/jquery-plugins/tablesorter/tablesorter.css');

var drugInfo = {},
  rxFormId = 'rxForm',
  drugList = [],

  interactions = {},
  allergies = {},
  overrideIdSel = {},
  overrideSearchId = null,
  currentTabNum = 2,
  rxOrderCount = 0,
  rxChangeCount = 0;
  rxChange_ChangeRowID = '',  //rxchange - which rxchange entry fires the Search All
  searchCount = -1,
  aqlCount = 0,
  erx_iframe = null,
  rx_form_submit = 0,

  rxValues = {},
  validationMessages = {},
  drugIdTabs = {},
  checkBoxChecked = {},
  patientAddressExists = false,

  epcs_server_failure = 0,
  epcs_drugIds = [],
  epcs_drugIdNdc = {},
  epcs_drugIdErxNdc = {},
  epcs_drugIdOrderable = {},
  epcs_drugIdIcon = {},
  epcs_drugIdTitle = {},
  epcs_drugIdPrint = {},
  epcs_ndcDrugPermissions = {},
  epcs_selectedDrugIds = {},
  epcs_ndcDrugId = {},
  epcs_ndcError = {};

window.onbeforeunload = function() { if (getRxCount() > 0) { return "Unsubmitted prescriptions are in the queue."; }}

jQuery(document).ready(function() {
  currentTabNum = jQuery('span.tab-ql-select').attr('tab');
  jQuery('#rxForm')
    .find('input[name=w]').each(function() { epcs_drugIds.push(this.id.substring(1)); }).end()
    .on('click.addToTable', 'input[type="checkbox"][name="w"]', addToTable)
    .on('click.setOrder', 'input[type="checkbox"][name="w"]', setOrderCount)
    .on('click.checkRequired', 'input[type="checkbox"][name="w"]', function() {
      $this = jQuery(this);
      if ($this.val() == 'nonmedical') {
        return;
      }
      var drugId = $this.attr('drugId') || $this.val();
      if ($this.is(':checked')) {
        if (erx_only || jQuery('[name="send_to"]:checked').val() == 'erx') {
          drugIdTabs[drugId] = currentTabNum;
          checkRequired(drugId);
        }
        else {
          clearRequired(drugId);
          checkRequired(drugId, true);
        }
      }
      else {
        clearRequired(drugId);
      }
    })
    .on('click.accordian', 'div.drug_interaction, div.allergy_interaction', function() {
      var $this = jQuery(this);
      var accId = $this.attr('accordian');
      var selId = $this.attr('select');
      var forType = $this.attr('forType');
      var img = $('[forType="' + forType + '"] #img_' + selId + '_' + accId).get(0);
      accordian(img, selId, accId, undefined, forType);
    })
    .on('change.updateTable keyup.updateTable blur.updateTable', 'input, select', updateTable)
    .on('change keyup blur', 'input, select', checkWriteCheckbox)
    .on('change.checkDispense keyup.checkDispense  blur.checkDispense', 'input[id^="disp"]', checkRxField)
    .on('change.checkDose keyup.checkDose blur.checkDose', 'input[id^="quan"]', checkRxField, clearNote)
    .on('change.checkDoseUnit keyup.checkDoseUnit blur.checkDoseUnit', 'input[id^="unit"]', checkRxField)
    .on('change.checkSchedule keyup.checkSchedule blur.checkSchedule', 'input[id^="schd"]', checkRxField)
    .on('change.checkGHB keyup.checkGHB blur.checkGHB', 'input[id^="ghb_"]', checkRxField)
    .on('change.checkInd', 'input[id^="indication"]', checkRxField)
    .on('change.checkDuration', 'input[id^="duration"]', checkRxField)
    .on('change.checkDailyMedMme keyup.checkDailyMedMme blur.checkDailyMedMme', 'input[id^="daily_med_mme"]', checkRxField)
    .on('change.checkCSIndication', 'input[id^="csind"]', checkRxField)
    .on('click.changeTab', '.tab-ql a', function() {
      var $this = jQuery(this);
      if ($this.hasClass('disabled_submit')) {
        return false;
      }
      else {
        changeTab($this.parent().attr('tab'));
      }
    })
    .on('click.editNote', '.note-blank, .note-full, .note-temp', editNote)
    .on('focus.search click', '.super_search input[id^="search_list"]', searchResultDisplay)
    .on('focus.search', '.super_search[name="search_select"]', searchFocus)

    .on("autocompleteclose.size", '.super_search input[id^="search_list"]', function() { jQuery(this).adjustSize(); })
    .on('keypress.search', '.super_search input[id^="ndc"]', function(evt) {
      if (evt.keyCode != 38 && evt.keyCode != 40) {
        evt.preventDefault();
      }
    })
    .on('change.sendTo click.sendTo', '[name=send_to]', function() {
      var sendTo = jQuery(this).val();
      jQuery('input[type="checkbox"][name="w"]:checked').each(function() {
        var $this = jQuery(this);
        if ($this.val() == 'nonmedical') {
          return;
        }
        var drugId = $this.attr('drugId') || $this.val();
        if (erx_only || sendTo == 'erx'){
          checkRequired(drugId);
        }
        else {
          clearRequired(drugId);
          checkRequired(drugId, true);
        }
      });
    })
    .on('click.addQL', 'img[id^="fav"]', markForQL)
    .on('mouseover', 'img[src*="fav_off"]', function(){this.src='/rmi/images/fav_add.png';})
    .on('mouseout', 'img[src*="fav_add"]', function(){this.src='/rmi/images/fav_off.png';})
    .on('click.dosage', 'span.link[name^="dosing"]', function(){displayDoseIntWarn(this);})
    .on('keypress', 'input[type="text"]', function(e) { if (e.which == 13) { return false } })

    .on('change.rxchangeReq click.rxchangeReq', 'input[id^="rxchangerequest"]', rxchangeReqInit)
    .on('change.rxchangeReq click.rxchangeReq', 'input[id^="rxchangerequest"]', checkRxField)
    .on('click.modalClose', '.modal-close', closeModal);

  jQuery('body')
    .on('eligibility_initEpcsDrugPermissions', '', function(event) {
      var save_can_erx = can_erx;
      can_erx = true;
      initEpcsDrugPermissions(true);
      can_erx = save_can_erx;
      if ( erx_only ) disableForm(rxFormId);
    })
    .on('pharmacy_initEpcsDrugPermissions', '', function(event, newRcopiaID) {
      if ( pharmacyRcopiaID != newRcopiaID ) {
        pharmacyRcopiaID = newRcopiaID;
        initEpcsDrugPermissions();
      }
    })
    .on('demographic_initEpcsDrugPermissions', '', function(event, addressExists) {
      patientAddressExists = addressExists;
      initEpcsDrugPermissions();
    })
    .on('change keyup blur', 'textarea[id^="notes"]', checkRxField)
    .on('change keyup blur', 'textarea[id^="notes"]', checkWriteCheckbox)
    .on('focus.qlsearch', '.super_search[name="ql_cat_search"]', searchFocus)
    .on('click.collapse', 'span.accordian-collapsed, span.accordian-expanded, label.expanded-all, label.collapsed-all', function(evt) {
      var $this = jQuery(this);
      collapse($this, $this.data('for'));
      if ($this.is('span')) {
        $this.toggleClass('accordian-collapsed').toggleClass('accordian-expanded');
      }
      else {
        $this.toggleClass('expanded-all').toggleClass('collapsed-all');
      }
      evt.stopPropagation();
    });
  $('#erx_history').tablesorter({
    'headers': {1: {'sorter': false}, 2: {'sorter': false}, 3: {'sorter': false}, 4: {'sorter': false}, 5: {'sorter': false}},
    'sortList': [0]
  });

  setDropdowns();
  prepDialogs();
});

function getDrugId(formField) {
  var fieldRegexes = [
    /^dispunit(.*)_sel$/,
    /^disp(.*)$/,
    /^quan(.*)$/,
    /^unit(.*)_sel$/,
    /^schd(.*)_sel$/,
    /^notes(.*)$/,
    /^name(.*)$/,
    /^indication(.*)$/,
    /^duration(.*)$/,
    /^daily_med_mme(.*)$/,
    /^csind(.*)$/,
    /^ghb_(.*)$/,
    /^rxchangerequest(.*)O$/,
    /^rxchangerequest(.*)N$/
  ];
  var drugId;
  for (var i = 0; i < fieldRegexes.length; i++) {
    if (fieldRegexes[i].test(formField)) {
      drugId = fieldRegexes[i].exec(formField)[1];
      break;
    }
  }
  return drugId;
}

function checkRxField(evt){
  var forNonERx = jQuery(evt.target).data('req') || jQuery(evt.target).attr('data-req');
  if (erx_only || jQuery('[name="send_to"]:checked').val() == 'erx' || forNonERx) {
    var drugId = getDrugId(this.id);
    if (getWriteCheckbox(drugId).is(':checked')) {
      checkRequired(drugId, forNonERx);
    }
  }
}

function checkWriteCheckbox() {
  if (currentTabNum != 0 &&
      currentTabNum != 3) {
    var drugId = getDrugId(this.id);
    if (drugId && !checkBoxChecked[drugId]){
      var writeCheckbox = getWriteCheckbox(drugId);
      if (!writeCheckbox.is(':checked')) {
        writeCheckbox.click();
      }
      checkBoxChecked[drugId] = 1;
    }
  }
}

function getWriteCheckbox(drugId) {
  var checkbox = jQuery('input#w' + drugId + '[type="checkbox"]');
  if (checkbox.length == 0) {
    checkbox = jQuery('input#checkbox_' + drugId + '[type="checkbox"]');
  }
  return checkbox;
}

function DEAlookup(){
  var cmn = "toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,alwaysRaised=yes,";
  newWindow = window.open("ibex3t.ibx?w=d","ibex3t",cmn+"resizable=no,height=350,width=450");
}

function changeDestination(evt, dest) {
  if (!dest) {
    return;
  }

  // if no Rx is checked, just redirect
  if (getRxCount() == 0) {
    if (dest) {
      window.location = dest;
    }
    evt.stopImmediatePropagation();
  }
  jQuery('#submitDestination').val(dest);
}

function disableForm(frmId) {
  loadJS('javascript/forms.js');

  disableTabsAndSubmits('enter_button');
  disableTabsAndSubmits('more_rx_button');
  disableTabsAndSubmits('recon_button');
  disableTabsAndSubmits('inst_button');

}

function enableForm(frmId) {
  loadJS('javascript/forms.js');

  enableTabsAndSubmits('enter_button');
  enableTabsAndSubmits('more_rx_button');
  enableTabsAndSubmits('recon_button');
  enableTabsAndSubmits('inst_button');
}

// Check the order when a user hits the 'Enter' button
// rx_form_submit prevents multiple submissions
function checkRxOrder(rationale, ibex) {
  // prepare for the submit and check for interactions
  if (displayInteractions(false, rationale)) {
    if (jQuery('#erx').is(':checked')) {
      var dnum = document.forma.w;
      var drug = "";
      var drugArr = [];
      for (var i=0; i < dnum.length; i++) {
        if (dnum[i].checked) {
          var arr = [];
          arr = dnum[i].value.split("_");
          drugArr.push(arr[0].substring(1,arr[0].length));
        }
      }
      drug = drugArr.join("^");
      displayeRx(frm, ibex, drug);
      return false;
    }

    var validationMessage = getValidationMessage();
    if (validationMessage.length) {
      alert(validationMessage);
      return false;
    }

    if (jQuery('input:radio[name="send_to"]:checked').val() == "erx" && jQuery('input[name="w"]:checked').length > 0) {
      if (!jQuery('#pharm_val').val()) {
        alert('Please select a pharmacy.');
        return false;
      }
      if (demoValidationMessage.length) {
        alert(demoValidationMessage);
        return false;
      }
    }
    return true;
  }
  return false;
}

function displayeRx(frm, num, drug) {
  var url = 'ibex07.ibx?erx=1&p=' + num + '&frm=' + frm + '&dnum=' + drug;

  if (erx_iframe) {
    erx_iframe.setURL(url);
    erx_iframe.show();
  }
  else {
    erx_iframe = popup({
      'onfocus'  : '_resetTimeout',
      'onblur'   : '_refocus',
      'parent'   : 'fixed_header',
      'url'      : url,
      'display'  : 'inline',
      'padding'  : '50',
      'frameborder' : '1'
    });
  }
}

function checkErxOnlyOK() {
  var unorderable_drug = [];
  for (var drugId in epcs_selectedDrugIds) {
    if ( epcs_selectedDrugIds[drugId] && !epcs_drugIdOrderable[drugId] ) {
      unorderable_drug.push(jQuery('#name' + drugId).val());
    }
  }
  if ( unorderable_drug.length > 0 ) {
    var alert_msg =
      "The following Controlled Substance drugs cannot be submitted electronically:\n - " +
      unorderable_drug.join( "\n - " );
    if (jQuery('#epcs_pharm').val() == 'n') {
      alert_msg += "\n\nA different pharmacy may be able to accept this prescription";
    }
    alert ( alert_msg );
    return 0;
  }
  return 1;
}

function erxSubmit(dest){
  // Check if we're doing an e-Rx and actually have prescriptions selected
  // This submit will process the a-Rx send_prescriotion after the primary
  // submit creats the database entries and does the charting.

  if (jQuery('input[name="w"]:checked').length > 0 || aqlCount > 0 || rxChangeCount > 0) {
    
    if (rxChangeCount > 0) {
      var drugIDs = $("input[name='w']:checked").map(function(){  //won't catch the "Deny" but we dont need it in Order.pm anyway
        return $(this).val(); 
      }).get(); 
      
      jQuery.each(drugIDs, function(key, drugid) {
        var currSel = jQuery('#currSel' + drugid).val();
        var currVal = jQuery("input[name='inters_" + currSel + drugid  + "']").val();
        jQuery("input[name='inters" + drugid + "']").val(currVal);
        currVal = jQuery("#dea_schedule_" + currSel + drugid).val();
        jQuery("#dea_schedule" + drugid).val(currVal);
      });
    }
    
    if ( rx_form_submit == 1 ) {
      return false;
    }
    rx_form_submit = 1;
    disableForm(rxFormId);
    if (! checkRxOrder(rationale, currentPatient['IBEX']) ) {
      enableForm(rxFormId);
      rx_form_submit = 0;
      return false;
    }
    if ( erx_only && ! checkErxOnlyOK() ) {
      enableForm(rxFormId);
      rx_form_submit = 0;
      return false;
    }

    var reauth_callback = function() {
      rxOrderCount = 0;  // Allow page re-directs
      var erx_parms = jQuery('#rxForm').serialize();
      sendRequest('ibex07.ibx', {
        method : 'POST',
        content : erx_parms,
        type: 'json',
        handler : function(pc_data) {
          if ( pc_data.prescriptions.length == 0 ) {
            window.location = dest;
            return false;
          }

          showProcessing();

          // Process the call to the Java submitter
          jQuery.ajax({
            type      : 'POST',
            url       : '/pcng/api/erx/send',
            dataType: 'json',
            headers: {
              'Accept': 'application/json',
              'Content-type': 'application/json'
            },
            data      : JSON.stringify(pc_data),
            success   : function(j_data) {
              pc_info = {};
              var pc_array = pc_data.prescriptions;
              for (var j=0; j < pc_array.length; j++) {
                pc_info[pc_array[j].orderId] = pc_array[j];
              }

              var errorMsg = [];
              var epcsToken = [];
              for (var i=0; i < j_data.length; i++) {
                if ( j_data[i].status == 'ok' ) {
                  if ( j_data[i].token != undefined && j_data[i].token != '' ) {
                    epcsToken.push( j_data[i].token );
                  }
                }
                else {
                  errorMsg.push(
                    j_data[i].orderId + ": " +
                    pc_info[j_data[i].orderId].drug.drugDescription + "\n  - " +
                    j_data[i].errorText
                  );
                }
              }

              if ( errorMsg.length > 0 ) {
                alert ( "e-Rx Submit Errors:\n\n" + errorMsg.join("\n\n") );
              }

              // if there are tokens, launch the authentication
              if ( epcsToken.length > 0 ) {
                epcs_launch ( 'UILaunchSigningWithKey', epcsToken, dest );
              } else {
                hideProcessing();
                window.location = dest;
              }
            }
          });
        }
      });
    };

    reauthenticate(reauth_callback);
  } else {
    window.location = dest;
  }
  return false;
}

function getValidationMessage() {
  var validationMessage;
  var messageList = [];
  for (var drugId in validationMessages) {
    messageList.push('* ' + jQuery('#name' + drugId).val() + ":\n\n" + validationMessages[drugId]);
  }
  validationMessage = messageList.join("\n\n");
  return validationMessage;
}

function submitform(rworia, losecs) {
  var option = rworia == "rw" ? "Reprint" : "Inactivate";
  if ( getRxCount() > 0 ) {
    alert ( option + " cannot be used with prescriptions selected");
    return;
  }
  document.forms['formb'].elements[rworia].value = losecs;
  document.forms['formb'].submit();
}

function erxCancel(userName, rcopiaId, orderNumber) {
  if ( getRxCount() > 0 ) {
    alert ( "Cancel cannot be used with prescriptions selected");
    return;
  }
  showProcessing();

  var cancelText = prompt( "Enter 'reason' for Cancel");
  if (cancelText == null) {
    hideProcessing();
    return;
  }
  jQuery.ajax({
    type    : 'POST',
    url     : '/pcng/api/erx/cancel',
    dataType: 'json',
    headers : {
      'Accept': 'application/json',
      'Content-type': 'application/json'
    },
    data: JSON.stringify({
      ibex: currentPatient['IBEX'],
      userName: userName,
      rcopiaId: rcopiaId,
      orderNumber: orderNumber,
      cancelReason: cancelText
    }),
    success: function(j_data) {
      if (j_data.Status != "ok") {
        var status = j_data.Status;
        alert ("e-Rx Cancel request: " + (j_data.Status == "error" ? j_data.Error.Text : "unknown error" ));
        hideProcessing();
      }
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    },
    error: function(j_data) {
      alert("e-Rx Cancel could not be processed");
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    }
  });
}

function epcsDelete(rcopiaId, orderNumber) {
  if ( getRxCount() > 0 ) {
    alert ( "Delete cannot be used with prescriptions selected");
    return;
  }
  showProcessing();
  jQuery.ajax({
    type    : 'POST',
    url     : '/pcng/api/erx/delete',
    dataType: 'json',
    headers : {
      'Accept': 'application/json',
      'Content-type': 'application/json'
    },
    data: JSON.stringify({
      ibex: currentPatient['IBEX'],
      rcopiaId: rcopiaId,
      orderNumber: orderNumber
    }),
    success: function(j_data) {
      if (j_data.Status != "ok") {
        alert ("e-Rx ECPS Delete request: " + (j_data.Status == "error" ? j_data.Error.Text : "unknown error" ));
      }
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    },
    error: function(j_data) {
      alert("e-Rx ECPS Delete could not be processed");
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    }
  });
}

function epcsReauth(oldToken, rcopiaId, orderNumber) {
  if ( getRxCount() > 0 ) {
    alert ( "re-Authentication cannot be used with prescriptions selected");
    return;
  }
  showProcessing();
  var dest = 'ibex07.ibx?p='+currentPatient['IBEX'];
  jQuery.ajax({
    type    : 'POST',
    url     : '/pcng/api/erx/new_token',
    dataType: 'json',
    headers : {
      'Accept': 'application/json',
      'Content-type': 'application/json'
    },
    data: JSON.stringify({
      ibex: currentPatient['IBEX'],
      oldToken: oldToken,
      rcopiaId: rcopiaId,
      orderNumber: orderNumber
    }),
    success: function(j_data) {
      if (j_data.Status && j_data.Status == "ok") {
        var info = j_data.EPCSTokenList.EPCSToken;
        if (info.Status == "success") {
          var newToken = info.NewEPCSToken.EPCSPrescriptionToken;
          if ( newToken.length > 0 ) {
            var epcsTokens= [];
            epcsTokens.push( newToken );
            epcs_launch ( 'UILaunchSigningWithKey', epcsTokens, dest );
          } else {
            alert ("ECPS Authentication request failed: " + (info.Status == "error" ? info.Error.Text : "unknown error" ));
          }
        }
        else {
          alert ("ECPS Authentication request failed: " + (info.Status == "error" ? info.Error.Text : "unknown error" ));
        }
      }
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    },
    error: function(j_data) {
      alert("ECPS Authentication request could not be processed");
      window.location = 'ibex07.ibx?p='+currentPatient['IBEX'];
    }
  });
  hideProcessing();
}

function rxchangeAction(drugId, changeInfo) {
  var action = $('#action' + drugId).val();
  var action_txt = $('#action' + drugId + ' :selected').text();

  if ( action == '' ) {
    if ( changeInfo.selected == true ) rxChangeCount--;
    changeInfo.selected = false;
  }
  else {
    if ( changeInfo.selected == false ) rxChangeCount++;
    changeInfo.selected = true;
  }
  var checkbox = jQuery('#w' + drugId);
  if (action == 'approve' || action == 'change') {
    if (! checkbox.is(":checked") ) checkbox.click();
  }
  else {
    if (checkbox.is(":checked") ) checkbox.click();
  }

  $('#base_order_number' + drugId).val(changeInfo.base.rx_order_number);
  $('#base_rx_rcopia' + drugId).val(changeInfo.base.rx_rcopia);
  $('#rxchange_type' + drugId).val(changeInfo.base.change_type);

  rxChangeCount += ( action == '' ? -1 : 1 );
  if ( action == 'change' ) {    
    jQuery('#col1_rxchange_drugs' + drugId).hide();
    jQuery('#searchlink' + drugId).show();
    jQuery('#rxchangerequest' + drugId + 'O').show();
    jQuery('#rxchangerequest' + drugId + 'N').show();

    if (jQuery('#search_list' + drugId).val()) {
      jQuery('#rxchange_search_select' + drugId).show();
      jQuery('#rxchange_dosing' + drugId).show();
      jQuery('#rxselect' + drugId).hide();
    } else {
      jQuery('#rxselect' + drugId).show();
    }

    jQuery('#prior_auth' + drugId + 'container').hide();
    jQuery('#daw' + drugId).show();
    jQuery('#daw_accept' + drugId).hide();
    jQuery('#daw_change' + drugId).hide();
    jQuery('#quan' + drugId).show();
    jQuery('#quan_accept' + drugId).hide();
    jQuery('#quan_change' + drugId).hide();
    jQuery('#unit' + drugId + '_td').show();
    jQuery('#unit_accept' + drugId).hide();
    jQuery('#unit_change' + drugId).hide();
    jQuery('#schd' + drugId + '_td').show();
    jQuery('#schd_accept' + drugId).hide();
    jQuery('#schd_change' + drugId).hide();
    jQuery('#disp' + drugId).show();
    jQuery('#disp_accept' + drugId).hide();
    jQuery('#disp_change' + drugId).hide();
    jQuery('#dispunit' + drugId + '_td').show();
    jQuery('#dispunit_accept' + drugId).hide();
    jQuery('#dispunit_change' + drugId).hide();
    jQuery('#refills_change' + drugId + '_td').hide();
    jQuery('#refills' + drugId).show();
    jQuery('#refills_accept' + drugId).hide();
    jQuery('#refills_change' + drugId).hide();
    jQuery('#noteIcon' + drugId ).show();
    jQuery('#noteIconDiv' + drugId ).show();
    jQuery('#note_accept' + drugId ).hide();
    jQuery('#note_change' + drugId ).hide();
    jQuery('#csind' + drugId + 'container').show();
    jQuery('#daily_mme' + drugId + 'container').show();
    jQuery('#duration' + drugId + 'container').show();
    //if requested (med) radio button is selected - O: original
    if ($('#rxchangerequest' + drugId + 'O').is(':checked')) {
      jQuery('div[name="overrides_ord_' + drugId + '"]').hide();
      jQuery('div[name="overrides_req_' + drugId + '"]').show();
      jQuery('div[name="overrides_chg_' + drugId + '"]').hide();
      jQuery('#currSel' + drugId).val('req');
    } else {
      if (jQuery('#search_list' + drugId).val()) {
        $('div[name="overrides_chg_' + drugId + '"]').show();
      }
      jQuery('div[name="overrides_ord_' + drugId + '"]').hide();
      jQuery('div[name="overrides_req_' + drugId + '"]').hide();
      jQuery('#currSel' + drugId).val('chg');
    }
  }
  else if ( action == 'approve' ) {
    jQuery('#col1_rxchange_drugs' + drugId).hide();
    jQuery('#searchlink' + drugId).hide();
    jQuery('#rxchangerequest' + drugId + 'O').hide();
    jQuery('#rxchangerequest' + drugId + 'N').hide();
    jQuery('#rxchange_search_select' + drugId).hide();
    jQuery('#rxchange_dosing' + drugId).hide();

    if (changeInfo.base.change_type == 'P') {
      jQuery('#rxselect' + drugId).hide();
      jQuery('#prior_auth' + drugId + 'container').show();
    }
    else {
      jQuery('#rxselect' + drugId).show();
      jQuery('#prior_auth' + drugId + 'container').hide();
    }
    jQuery('#daw' + drugId).hide();
    jQuery('#daw_accept' + drugId).show();
    jQuery('#daw_change' + drugId).hide();
    jQuery('#quan' + drugId).hide();
    jQuery('#quan_accept' + drugId).show();
    jQuery('#quan_change' + drugId).hide();
    jQuery('#unit' + drugId + '_td').hide();
    jQuery('#unit_accept' + drugId).show();
    jQuery('#unit_change' + drugId).hide();
    jQuery('#schd' + drugId + '_td').hide();
    jQuery('#schd_accept' + drugId).show();
    jQuery('#schd_change' + drugId).hide();
    jQuery('#disp' + drugId).hide();
    jQuery('#disp_accept' + drugId).show();
    jQuery('#disp_change' + drugId).hide();
    jQuery('#dispunit' + drugId + '_td').hide();
    jQuery('#dispunit_accept' + drugId).show();
    jQuery('#dispunit_change' + drugId).hide();
    jQuery('#refills_change' + drugId + '_td').show();
    jQuery('#refills' + drugId).hide();
    jQuery('#refills_accept' + drugId).show();
    jQuery('#refills_change' + drugId).hide();
    jQuery('#noteIcon' + drugId ).hide();
    jQuery('#noteIconDiv' + drugId ).hide();
    jQuery('#note_accept' + drugId ).show();
    jQuery('#note_change' + drugId ).hide();
    jQuery('#csind' + drugId + 'container').hide();
    jQuery('#daily_mme' + drugId + 'container').hide();
    jQuery('#duration' + drugId + 'container').hide();
    jQuery('div[name="overrides_ord_' + drugId + '"]').hide();
    jQuery('div[name="overrides_req_' + drugId + '"]').show();
    jQuery('div[name="overrides_chg_' + drugId + '"]').hide();
    jQuery('#currSel' + drugId).val('req');
    
  } else { //deny and no-action
    jQuery('#col1_rxchange_drugs' + drugId).show();
    jQuery('#rxselect' + drugId).hide();
    jQuery('#searchlink' + drugId).hide();
    jQuery('#rxchangerequest' + drugId + 'O').hide();
    jQuery('#rxchangerequest' + drugId + 'N').hide();
    jQuery('#rxchange_search_select' + drugId).hide();
    jQuery('#rxchange_dosing' + drugId).hide();

    jQuery('#prior_auth' + drugId + 'container').hide();
    jQuery('#daw' + drugId).hide();
    jQuery('#daw_accept' + drugId).hide();
    jQuery('#daw_change' + drugId).show();
    jQuery('#quan' + drugId).hide();
    jQuery('#quan_accept' + drugId).hide();
    jQuery('#quan_change' + drugId).show();
    jQuery('#unit' + drugId + '_td').hide();
    jQuery('#unit_accept' + drugId).hide();
    jQuery('#unit_change' + drugId).show();
    jQuery('#schd' + drugId + '_td').hide();
    jQuery('#schd_accept' + drugId).hide();
    jQuery('#schd_change' + drugId).show();
    jQuery('#disp' + drugId).hide();
    jQuery('#disp_accept' + drugId).hide();
    jQuery('#disp_change' + drugId).show();
    jQuery('#dispunit' + drugId + '_td').hide();
    jQuery('#dispunit_accept' + drugId).hide();
    jQuery('#dispunit_change' + drugId).show();
    jQuery('#refills_change' + drugId + '_td').show();
    jQuery('#refills' + drugId).hide();
    jQuery('#refills_accept' + drugId).hide();
    jQuery('#refills_change' + drugId).show();
    jQuery('#noteIcon' + drugId ).hide();
    jQuery('#noteIconDiv' + drugId ).hide();
    jQuery('#note_accept' + drugId ).hide();
    jQuery('#note_change' + drugId ).show();
    jQuery('#csind' + drugId + 'container').hide();
    jQuery('#daily_mme' + drugId + 'container').hide();
    jQuery('#duration' + drugId + 'container').hide();
    jQuery('div[name="overrides_ord_' + drugId + '"]').show();
    jQuery('div[name="overrides_req_' + drugId + '"]').hide();
    jQuery('div[name="overrides_chg_' + drugId + '"]').hide();
    jQuery('#currSel' + drugId).val('');
  }


  if ( action == 'deny' ) {
    jQuery('#deny_reason' + drugId ).show();
  }
  else {
    jQuery('#deny_reason' + drugId ).hide();
  }
  $('#rxselect' + drugId).val( 0 );
  rxchangeSelect(drugId, changeInfo);
  
  //action change for refill
  var type = drugId.substr(0, 1);
  if ( type == 'R' ) {
    if (action_txt == 'Refill' || action_txt == 'Replace') {
      jQuery('#refills_change' + drugId + '_td').hide();
      jQuery('#refills' + drugId).show();
      jQuery('#refills_accept' + drugId).hide();
      jQuery('#refills_change' + drugId).hide();
      
      //added prn
      if ($("#refills" + drugId + " option[value='99']").length == 0) {
        jQuery('#refills' + drugId).append(new Option('PRN', 99));
      }
      
    } else {
      //deny and no-action
      jQuery('#refills_change' + drugId + '_td').show();
      jQuery('#refills' + drugId).hide();
      jQuery('#refills_accept' + drugId).hide();
      jQuery('#refills_change' + drugId).show();
    }
  }
  checkRequired(drugId);
}

function rxchangeSelect(drugId, changeInfo) {
  var action = $('#action' + drugId).val();

  var base = changeInfo.base;
  var info = changeInfo.ordered;
  if ( ( action == 'approve' && base.change_type != 'P' ) || action == 'change' ) {
    var sel = $('#rxselect' + drugId).val();
    info = changeInfo.requested[sel];
  }
    
  if ( action == 'approve' && base.change_type != 'P' ) {
    $('#quan_accept' + drugId).text(info.sig_dose);
    $('#unit_accept' + drugId).text(info.sig_dose_unit);
    $('#schd_accept' + drugId).text(info.sig_dose_timing);
    $('#disp_accept' + drugId).text(info.sig_quantity);
    $('#dispunit_accept' + drugId).text(info.sig_quantity_unit);
    $('#daw_accept' + drugId).text(info.sig_substitution == 'n' ? 'Dispense as written' : 'May substitute' );
    $('#refills_accept' + drugId).text(info.sig_refills);
    $('#note_accept' + drugId).text(info.sig_patient_notes);
    var notes_object = document.getElementById("note_accept" + drugId);
    notes_object.title = info.sig_patient_notes;
    notes_object.innerHTML = ( info.sig_patient_notes == '' ? 'None' : 'View' );
  }

  // always update the submitted items
  $('#drug_brand' + drugId).val(info.drug_brand);
  $('#name' + drugId).val(info.drug_description);
  $('#drug_description' + drugId).val(info.drug_description);
  $('#ndc' + drugId).val(info.drug_ndc);
  $('#erx_ndc' + drugId).val(info.drug_source_ndc);
  $('#erx_rcopia' + drugId).val(info.drug_rcopia);
  $('#rcopia' + drugId).val(info.drug_rcopia);
  $('#quan' + drugId).val(info.sig_dose);
  $('#unit' + drugId).val(info.sig_dose_unit);
  $('#unit' + drugId + '_sel').val(info.sig_dose_unit);
  $('#schd' + drugId).val(info.sig_dose_timing);
  $('#schd' + drugId + '_sel').val(info.sig_dose_timing);
  $('#disp' + drugId).val(info.sig_quantity);
  $('#dispunit' + drugId).val(info.sig_quantity_unit);
  $('#dispunit' + drugId + '_sel').val(info.sig_quantity_unit);
  document.getElementById('subs' + drugId +info.sig_substitution).checked = true;
  $('#refills' + drugId).val(info.sig_refills);
  var notes_object = document.getElementById("noteIcon" + drugId);
  notes_object.title = info.sig_patient_notes;
  notes_object.className = ( ( info.sig_patient_notes != '' ? 'note-full' : 'note-blank') + ' hand' );
  $('#notes' + drugId).val(info.sig_patient_notes);
  $('#newRxCell' + drugId).text(info.drug_description);
  $('#newRxCellquan' + drugId).text(info.sig_dose);
  $('#newRxCellunit' + drugId).text(info.sig_dose_unit);
  $('#newRxCellunit' + drugId + '_sel').text(info.sig_dose_unit);
  $('#newRxCellschd' + drugId).text(info.sig_dose_timing);
  $('#newRxCellschd' + drugId + '_sel').text(info.sig_dose_timing);
  $('#newRxCelldisp' + drugId).text(info.sig_quantity);
  $('#newRxCelldispunit' + drugId).text(info.sig_quantity_unit);
  $('#newRxCelldispunit' + drugId + '_sel').text(info.sig_quantity_unit);
  $('#newRxCellrefills' + drugId).text(info.sig_refills);
  $('#newRxCellsubs' + drugId).text(info.sig_substitution);
  $('#newRxCellnotes' + drugId).text(info.sig_patient_notes);
}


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

// called after the form is loaded to set up the individual dropdown elements not in drug groupings
function setDropdowns(newDrugs) {
  if (!newDrugs) {
    newDrugs = drugList;
  }
  require(["lib/superselect"], function(Select) {
    for (var drugItem in newDrugs) {
      var drug = newDrugs[drugItem];

      var drugId = drug.id;

      var drug_unit_td = document.getElementById("unit" + drugId + "_td");
      if (drug_unit_td) {
        buildDropdown(drug_unit_td, "unit" + drugId, drug.unit, drug.unitName, unitList);
        buildDropdown(document.getElementById("dispunit" + drugId + "_td"), "dispunit" + drugId, drug.dispUnit, drug.dispUnitName, unitList);
        buildDropdown(document.getElementById("schd" + drugId + "_td"), "schd" + drugId, drug.sched, drug.schedName, schdList);
      }

      var changeId = "change" + drugId;
      if (document.getElementById(changeId + "container")) {
        new Select("#" + changeId + "_wrapper", false, {id: changeId, options: changeList, label_classes: "form-control medium"});
      }

      var indId = "indication" + drugId;
      if (document.getElementById(indId + "container")) {
        new Select("#" + indId + "_wrapper", false, {id: indId, options: amsList, free_text: 'Other, please describe', label_classes: "form-control medium"});
        $('#' + indId).data('req', medIndReq);
        checkRequired(drugId, true);
      }

      var durId = "duration" + drugId;
      if (document.getElementById(durId + "container")) {
        new Select("#" + durId + "_wrapper", false, {id: durId, options: durOvrList, free_text: 'Other, please describe', label_classes: "form-control medium"});
        $('#' + durId).data('req', durOvrReq);
        checkRequired(drugId, true);
      }

      var csindId = "csind" + drugId;
      if (document.getElementById(csindId + "container")) {
        new Select("#" + csindId + "_wrapper", false, {id: csindId, options: csIndList, label_classes: "form-control medium"});
        $('#' + csindId).data('req', csIndReq);
        checkRequired(drugId, true);
      }
    }
  });
}

var optsSizes = {};
function _dropdown_size(storeName, defVal, ddOpts) {
  if (!optsSizes[storeName]) {
    var len = 4;
    var opt_name = 'name';
    if ( ddOpts[0]['name'] == undefined || ddOpts[0]['name'] == null) {
      opt_name = 'text';
    }
    for(var x in ddOpts) {
      len = ddOpts[x][opt_name].length > len ? ddOpts[x][opt_name].length : len;
    }
    optsSizes[storeName] = Math.ceil(len / 1.25);
  }

  return optsSizes[storeName];
}

function buildSuperSelect(col, drugId, parmList, opts, val) {
  var span = document.createElement("span");
  span.className = "super-select";
  span.id = drugId + '_wrapper';
  col.appendChild(span);

  var div   = document.createElement("div");
  div.id    = drugId + "_label";
  div.className  = "super-select-label";
  require(["lib/superselect"], function(Select) {
    new Select("#" + drugId + "_wrapper", false, {options: parmList, id: drugId, free_text: opts.free_text, label_classes: "form-control medium", selected: val});
    if (opts && opts.req) {
      $('#'+drugId).data('req', true);
    }
  });

  span.appendChild(div);
  return col;
}

function buildDropdown(col, drugId, val, valName, parmList, opts) {
  var span = document.createElement("span");
  span.className = "super_search form-control medium";
  span.id = drugId + "_span";
  var span_onclick = function() { showOptions(drugId + "_sel"); };
  col.appendChild(span);
  eventAttach(span, 'click', span_onclick);

  var sel  = document.createElement("input");
  sel.type = "text";
  sel.id   = drugId + "_sel";
  sel.name = drugId + "_sel";
  sel.className = "form-control";

  if (opts && opts.req) {
    sel.setAttribute('data-req', true);
  }

  if (valName !== undefined) {
    sel.value = valName;
  }
  sel.size  = _dropdown_size(drugId.substring(0, 4), valName, parmList);
  var sel_onfocus = function() { InitQueryCode(sel.name, parmList, null, drugId, null, true); };

  var hid   = document.createElement("input");
  hid.type  = "hidden";
  hid.id    = drugId;
  hid.name  = drugId;

  if (val !== undefined) {
    sel.defaultValue = val;
    hid.defaultValue = val;

    hid.value = val;
  }

  span.appendChild(sel);
  eventAttach(sel, 'focus', sel_onfocus);
  col.appendChild(hid);
  return col;
}

function build_hidden(elemName, elemValue) {
  var newElem = document.createElement('input');
  newElem.setAttribute('type', 'hidden');
  newElem.setAttribute('name', elemName);
  newElem.setAttribute('value', elemValue);
  newElem.setAttribute('id', elemName);

  return newElem;
}

function buildQty(drugId, size, len, init_value) {
  var qty = document.createElement('span');
  var qtyLabel = 'Qty (' + (drugId.substring(0, 4) == 'quan' ? 'per dose' : 'total') + ')';
  qty.appendChild(document.createTextNode(qtyLabel));
  qty.appendChild(document.createElement('br'));

  var textbox = document.createElement("input");
  textbox.setAttribute("type", "text");
  textbox.setAttribute("name", drugId);
  textbox.setAttribute("id", drugId);
  textbox.setAttribute("size", size);
  textbox.setAttribute("maxLength", len);
  textbox.className = "form-control";
  textbox.value = init_value;
  qty.appendChild(textbox);

  qty.appendChild(document.createElement('br'));
  return qty;
}

function buildIcon(ndc, site, iconInfo) {
  var icon = [];
  icon = iconInfo.split("^") // source, reason, title, class
  var image = document.createElement("img");
  var imgClass = 'icon icon-small';
  if (/\S/.test(icon[0])) {
    image.src = icon[0];
    image.ondblclick = function() { get_reason(ndc, site, icon[1]); };
    image.title = icon[2];
  }
  else {
    imgClass += ' invisible';
  }
  image.className = imgClass;
  return image;
}


// When expanding, find the location where the elements will be inserted.
// create the rows and insert the entries not previously checked in the proper location
// When colapsing, only delete the rows that have not been checked.
function accordianDrugGroup(img, section, prog) {
  var ndcs = [];
  var lastDrugId = '';

  var acc_info = [];
  var int_info = document.getElementById('int_' + section + '_0');
  if ( int_info ) acc_info = int_info.value.split(",");

  // create and insert the new row
  function createRow(sel, deaSchedule) {
    if (!drugInfo[section + "_" + sel]) {
      return null;// done processing the entries
    }

    var info = drugInfo[section + "_" + sel];

    var drugId =  info.drugId;

    ndcs.push(info.ndc);

    var drugParts = info.drugName.split(' : ');
    var drugDisplayName = drugParts.shift();
    var drugOtherInfo = drugParts.join(' : ');

    var tr = document.createElement('tr');
    tr.className = info.color;
    tr.id = "group_sel" + section + "_" + sel;
    tr.setAttribute('name', "group_sel" + section);

    var col0 = document.createElement("td");
    col0.appendChild(document.createTextNode(' '));//Column beneath the arrow
    col0.className = 'grid';
    tr.appendChild(col0);

    var nameCol = document.createElement("td");// holds the checkbox and name
    nameCol.className = 'grid top';
    nameCol.style.borderRight = "none";

    var checkbox1;
    var epcsImg;
    if (document.all) {
      checkbox1 = document.createElement(
        '<input groupId="' + section +  '" drugId="' + drugId + '" type="checkbox" name="w" value="' + drugId + '_' + acc_info[1] + '" id="checkbox_' + drugId + '">' );
    } else {
      checkbox1 = document.createElement('input');
      checkbox1.setAttribute('type', 'checkbox');
      checkbox1.setAttribute('name', 'w');
      checkbox1.setAttribute('value', drugId + '_' + acc_info[1]);
      checkbox1.setAttribute('drugId', drugId);
      checkbox1.setAttribute('id', 'w' + drugId);
      checkbox1.setAttribute('groupId', section);
    }

    // Gather the interactions for override checks
    if (interactions[section] || allergies[section]) {
      var interList = [];
      var algList   = [];
      if (interactions[section]) interList = interactions[section];
      if (allergies[section]) algList = allergies[section];
      checkbox1.onclick = function() {accordian_group(this, section); setInitialInteractions(acc_info[1], info.drugName, interList, algList, this);};
    }

    nameCol.appendChild(checkbox1);

    if ( can_erx && has_epcs ) {
      epcs_drugIds.push(drugId);
      lastDrugId = drugId;
      var epcsImg = document.createElement('img')
      epcsImg.src = "/rmi/images/erx_ok.png";
      epcsImg.className = 'icon icon-small';
      epcsImg.setAttribute('id', 'epcs_icon' + drugId);
      nameCol.appendChild(epcsImg);

      var printImg = document.createElement('img')
      printImg.src = "/rmi/images/Button_Printer.gif";
      printImg.className = 'icon icon-small';
      printImg.setAttribute('id', 'print' + drugId);
      nameCol.appendChild(printImg);

      nameCol.appendChild(build_hidden('epcs_print' + drugId, 0));
    }

    nameCol.appendChild(build_hidden('ndc' + drugId, info.ndc));
    nameCol.appendChild(build_hidden('erx_ndc' + drugId, info.erx_ndc));
    nameCol.appendChild(build_hidden('erx_rcopia' + drugId, info.erx_rcopia));

    // Create the dea_schedule hidden info if required
    nameCol.appendChild(build_hidden('dea_schedule' + drugId, deaSchedule));

    // Create the link to displayDosageInfo
    if (info.multum && prog) {
      var dosageInfo = document.createElement("span");
      dosageInfo.setAttribute("drugId", drugId);
      dosageInfo.setAttribute("dosingProg", prog);
      dosageInfo.setAttribute("id", "link" + drugId);
      dosageInfo.setAttribute("name", "dosing" + drugId);
      dosageInfo.setAttribute("multum", info.multum);
      dosageInfo.className = "link";
      dosageInfo.appendChild(document.createTextNode(drugDisplayName));
      nameCol.appendChild(document.createTextNode(' '));
      nameCol.appendChild(dosageInfo);
    } else {
      nameCol.appendChild(document.createTextNode(' ' + drugDisplayName));
    }
    nameCol.appendChild(document.createElement('br'));

    var drugData = nameCol.appendChild(document.createElement('div'));
    drugData.id = 'drugData' + drugId;
    drugData.appendChild(document.createTextNode("\u00a0"));
    drugData.appendChild(document.createTextNode("\u00a0"));
    drugData.appendChild(document.createTextNode(drugOtherInfo));

    if (info.indication != 'A' && info.indShow) {
      var indication = document.createElement('div');
      indication.id = "indication" + drugId + "container";
      indication.setAttribute("data-req", medIndReq);
      indication.appendChild(document.createTextNode('Antimicrobial Indication'));
      nameCol.appendChild(document.createElement('br'));
      nameCol.appendChild(buildSuperSelect(indication, "indication" + drugId, amsList, {req: medIndReq, free_text: 'Other, please describe'}));
    }

    if (info.csShow) {
      var csind = document.createElement('div');
      csind.id = "csind" + drugId + "container";
      csind.setAttribute("data-req", csIndReq);
      csind.appendChild(document.createTextNode('Rx Indication'));
      nameCol.appendChild(document.createElement('br'));
      nameCol.appendChild(buildSuperSelect(csind, "csind" + drugId, csIndList, {req: csIndReq, free_text: false}));
    }

    var subs = document.createElement('input');
    subs.type = "radio";
    subs.value = "Y";
    subs.setAttribute('name', "subs" + drugId);
    subs.defaultChecked = true;

    var daw = document.createElement('input');
    daw.type = "radio";
    daw.value = "N";
    daw.name = "subs" + drugId;

    var dawSpan = document.createElement('span');
    dawSpan.id = 'daw' + drugId;
    dawSpan.className = "cloaked font-medium";
    dawSpan.appendChild(daw);
    dawSpan.appendChild(document.createTextNode('Dispense as written'));
    dawSpan.appendChild(subs);
    dawSpan.appendChild(document.createTextNode('May substitute'));
    nameCol.appendChild(dawSpan);
    var iconCol = document.createElement('td');
    iconCol.className = 'centered';

    var iconDisp = iconCol.appendChild(document.createElement('div'));
    // If there are Formulary icons, create them
    if (info.icons) {
      var icon = info.icons.split(":");
      for (i = 0; i < icon.length; i++) {
        iconDisp.appendChild(buildIcon(info.ndc, info.site, icon[i]));
        iconDisp.appendChild(document.createTextNode("\u00a0"));
      }
    }

    if (has_erx) {
      var covImg = document.createElement('img')
      covImg.src = "/rmi/images/rx.png";
      covImg.className = 'icon icon-small';
      var cov = document.createElement('span');
      cov.setAttribute('name', 'cov' + info.ndc);
      cov.appendChild(covImg);
      iconDisp.appendChild(cov);
    }

    if (info.multum) {
      nameCol.appendChild(build_hidden('multum' + drugId, info.multum));
    }
    nameCol.appendChild(build_hidden('route' + drugId, info.route));
    nameCol.appendChild(build_hidden('name' + drugId, info.drugName));
    nameCol.appendChild(build_hidden('ndc' + drugId, info.ndc));
    nameCol.appendChild(build_hidden('rteId' + drugId, info.rteId));

    tr.appendChild(nameCol);
    tr.appendChild(iconCol);

    var quanCol = document.createElement("td");
    quanCol.className = "grid nowrap top";
    quanCol.style.borderRight = "none";
    quanCol.appendChild(buildQty("quan" + drugId, 7, 10, info.quan));
    tr.appendChild(quanCol);

    var unitCol = document.createElement("div");
    unitCol.className = "grid nowrap top";
    var tdElem = document.createElement("td");
    tdElem.style.paddingLeft = '0px';
    unitCol.appendChild(document.createTextNode('Unit'));
    unitCol.appendChild(buildDropdown(tdElem, "unit" + drugId, info.unit, info.unitName, unitList));
    if (info.daily_med_mme && info.daily_med_mme != 'A') {
      var textnode = document.createElement('div');
      textnode.appendChild(document.createTextNode('Daily MED/MME'));
      textnode.setAttribute("title", "Morphine Equivalent Dose (MED)/Morphine Milligram Equivalent (MME)");
      unitCol.appendChild(textnode);
      var textbox = document.createElement("input");
      textbox.setAttribute("type", "text");
      textbox.setAttribute("name", "daily_med_mme" + drugId);
      textbox.setAttribute("id", "daily_med_mme" + drugId);
      textbox.setAttribute("size", 9);
      textbox.setAttribute("maxLength", 10);
      textbox.setAttribute("data-req", dailyMedMmeReq);
      textbox.className = "form-control";
      textbox.onkeyup = function() { CharFilter(this, '^0-9a-zA-Z/ \.') }
      unitCol.appendChild(textbox);
    }
    tr.appendChild(unitCol);

    var statusCol = document.createElement("td");  // holds DDS results
    statusCol.className = "grid top";
    statusCol.style.borderLeft = "0px";
    statusCol.name = "StatusCell";
    statusCol.setAttribute('id', 'StatusCell' + drugId);
    statusCol.appendChild(document.createElement('br'));
    tr.appendChild(statusCol);

    var schd_col = document.createElement("td");
    schd_col.setAttribute("align", "left");
    schd_col.className = 'grid top';
    schd_col.appendChild(document.createElement('br'));
    tr.appendChild(buildDropdown(schd_col, "schd" + drugId, info.schd, info.schdName, schdList));

    var dispCol = document.createElement("td");
    dispCol.style.width = "200px";
    dispCol.className = "grid";


    var dispColDisplay = document.createElement("table");
    dispColDisplay.className = "font-medium";
    var dispColFirstRow = document.createElement("tr");

    var totalDisp = document.createElement('td');
    var dispQuan = buildQty("disp" + drugId, 4, 8, info.disp);
    totalDisp.appendChild(dispQuan);
    dispColFirstRow.appendChild(totalDisp);

    var dispUnitDisplay = document.createElement("td");
    dispUnitDisplay.appendChild(document.createTextNode("Unit"));
    dispUnitDisplay.appendChild(document.createElement("br"));
    buildDropdown(dispUnitDisplay, "dispunit" + drugId, info.dispUnit, info.dispUnitName, unitList);
    dispColFirstRow.appendChild(dispUnitDisplay);

    dispColDisplay.appendChild(dispColFirstRow);

    var dispColSecRow = document.createElement("tr");

    var select = document.createElement("select");
    select.className = "cloaked form-control medium";
    select.setAttribute("name", "refills" + drugId);
    select.id = "refills" + drugId;
    for (var i=0; i < 4; i++) {
      var option = document.createElement("option");
      option.value = i;
      option.innerHTML = i + ' Refill' + (i != 1 ? 's' : '');
      select.appendChild(option);
    }
    var refillsCell = document.createElement("td");
    refillsCell.appendChild(select);
    dispColSecRow.appendChild(refillsCell);

    dispColDisplay.appendChild(dispColSecRow);

    if (info.duration != 'A') {
      var dispColThirdRow = document.createElement("tr");

      var durationCell = document.createElement("td");
      var duration = document.createElement('div');
      duration.id = "duration" + drugId + "container";
      duration.setAttribute("data-req", durOvrReq);
      duration.appendChild(document.createTextNode('Duration Override Reason'));
      durationCell.appendChild(duration);
      durationCell.appendChild(document.createElement('br'));
      durationCell.appendChild(buildSuperSelect(duration, "duration" + drugId, durOvrList, {req: durOvrReq, free_text: 'Other, please describe'}));
      dispColThirdRow.appendChild(durationCell);

      dispColDisplay.appendChild(dispColThirdRow);
    }

    dispCol.appendChild(dispColDisplay);
    tr.appendChild(dispCol);

    var col6 = document.createElement("td"); // holds the note link
    col6.setAttribute("align", "center");
    col6.className = 'grid top';
    col6.style.paddingTop = "2px";

    var note = document.createElement('span');
    //note.drugId = drugId;
    note.title = info.notes;
    note.className = 'hand ' + (info.notes.length > 0 ? 'note-full' : 'note-blank');
    note.id = 'noteIcon' + drugId
    note.setAttribute('drugId', drugId);

    var noteDlg = document.createElement('div');
    noteDlg.id = 'noteDlg' + drugId;
    noteDlg.setAttribute('name', 'noteDlg');

    var noteData = document.createElement('textarea');
    noteData.setAttribute('name', 'notes' + drugId);
    noteData.style.width = '100%';
    noteData.style.height = '100';
    noteData.className = 'cloaked';
    noteData.value = info.notes;
    noteData.id = 'notes' + drugId;

    noteDlg.appendChild(noteData);

    col6.appendChild(document.createElement('br'));
    col6.appendChild(note);
    col6.appendChild(noteDlg);
    tr.appendChild(col6);

    tr.style.display = "";

    return tr;
  }

  // When expanding, create rows that do not exist and set all rows visible
  // When collapsing, hide any rows where the drug checkbox is not selected
  if (img.src.search(/up.gif/) > 0) {
    if (!jQuery('#qlTab' + currentTabNum + 'Body tr[name^="group_sel' + section + '"]').show().length) {
      // create the rows and insert them when they do not exist
      var sel = 1;
      var deaSchedule = jQuery('#dea_schedule' + section).val();
      var expandedRows = [];
      while (true) {
        var row = createRow(sel, deaSchedule);
        if (!row) {
          break;
        }
        sel++;
        expandedRows.push(row);
      }

      var $drugRow = jQuery('#drug_group' + section);
      for (var i = expandedRows.length - 1; i>-1; i--) {
        $drugRow.after(expandedRows[i]);
      }
    }
    img.src = "/rmi/images/down.gif";
    if (has_erx) {
      findCoverage(ndcs);
    }
    prepDialogs();

    // Wait for objects to be rendered before updating the icons
    if ( lastDrugId ) {
      var timer = setInterval( function(){
        if ( jQuery('#dea_schedule' + lastDrugId).val() != undefined ) {
          updateEpcsDrugPermissions();
          clearInterval(timer);
        }
      }, 200);
    }
  }
  else {
    jQuery('#qlTab' + currentTabNum + 'Body tr[name^="group_sel' + section + '"]').each(function() {
      var $this = jQuery(this);
      if ($this.find('input[type="checkbox"]:checked').length == 0) {
        $this.hide();
      }
    });
    img.src = "/rmi/images/up.gif";
  }
}

// Expand/Collapse the Override criteria options
function accordian(img, section, item, expand, forType) {
  function build_overrides(new_div, acc_type, ovr_items) {
    var ovr_id = 'override_' + key + '_' + ov;
    for (i = 0; i < ovr_items.length; i++) {
      if (ovr_items[i] != "") {
        var line_div = document.createElement("div");
        var checkbox = document.createElement("input");
        checkbox.setAttribute("type", "checkbox");
        checkbox.setAttribute("name", ovr_id);
        checkbox.setAttribute("value", ovr_items[i]);
        checkbox.onclick = function() { setRationale(this, key, item) }
        line_div.appendChild(checkbox);
        line_div.appendChild(document.createTextNode(ovr_items[i]));
        new_div.appendChild(line_div);
      }
    }
    // Build the textbox entry
    var text_id = 'othertext_' + key + '_' + ov;
    new_div.appendChild(document.createTextNode("Other:"));
    var textbox = document.createElement("input");
    textbox.setAttribute("type", "textbox");
    textbox.setAttribute("name", text_id);
    textbox.setAttribute("size", 40);
    textbox.setAttribute("maxLength", 80);
    textbox.onchange = function() { setRationale(this, key, item) }
    new_div.appendChild(textbox);
  }
  var divid = 'acc_' + section + '_' + item;
  var old_div = $('[forType="' + forType + '"] #' + divid).get(0);
  var intid = 'int_' + section + '_' + item;
  var int_input = $('[forType="' + forType + '"] #' + intid).get(0);
  var acc_info = int_input.value.split(",");
  var acc_type = acc_info[0];
  var key      = acc_info[1];
  var ov       = acc_info[2];
  overrideIdSel[section] = key;
  // On page load, the display style is empty, after the items are built it will be 'block' or 'none'
  if (old_div.style.display == '') {
    // Create a new 'div' section.
    var new_div = document.createElement("div");
    new_div.setAttribute("id", divid);
    new_div.style.cursor = "default";
    new_div.onclick = function(evt){ evt=evt?evt:window.event; evt.cancelBubble=true};

    // Build the set of checkboxes
    if (acc_type == "drug") {
      build_overrides(new_div, acc_type, med_ovr_items);
    } else {
      build_overrides(new_div, acc_type, alg_ovr_items);
    }
    // Insert the new 'div' into the document
    old_div.parentNode.replaceChild(new_div, old_div);
    old_div = new_div;
  }
  // update the 'icon' for the accordion
  var doexpand = (expand === undefined) ? true : expand;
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

function accordian_all(chbx, section) {
  var selectId = jQuery(chbx).attr('select');
  if (selectId) {
    section = selectId;
  }
  var imageCnt = 0;
  var img;
  while (img = document.getElementById('img_' + section + '_' + imageCnt)) {
    var forType = $(img).parent().attr('forType');
    accordian(img, section, imageCnt, chbx.checked, forType);
    imageCnt++;
  }
}

function accordian_group(chbx, section) {
  // don't autocollapse unless all boxes in the group are unchecked
  if (!chbx.checked) {
    var sel = 1;
    while (document.getElementById("checkbox_" + section + "_" + sel)) {
      var sel_chbx = document.getElementById("checkbox_" + section + "_" + sel);
      if (sel_chbx.checked) return;
      sel++;
    }
  }
  accordian_all(chbx, section);
}

var reason_text = null;
function get_reason(ndc,site,formu) {
  var base_url = "ibex6z.ibx";
  reason_text = null;
  if (window.XMLHttpRequest) {
    // If IE7, Mozilla, Safari, and so on: Use native object.
    reason_text = new XMLHttpRequest();
  }
  else {
    try {
      reason_text = ActiveXObject("Msxml2.XMLHTTP.6.0");
    }
    catch(e) {
      try {
        reason_text = ActiveXObject("Microsoft.XMLHTTP");
      }
      catch(e) {
      }
    }
  }
  if (reason_text != null) {
    try {
      reason_text.onreadystatechange = returnFormuReasonsResults;
      reason_text.open("POST", base_url , true);
      reason_text.send("mode=formu_reason&ndc=" + ndc + "&site=" + site + "&formu=" + formu);
    } catch(e) { }
  }
}

function returnFormuReasonsResults() {
  if (reason_text.readyState == 4) {
    if (reason_text.status == 200) {
      alert(reason_text.responseText);
    }
  }
}


/*  client10.js...  Handles the storage and display of interaction warnings
    for medications and prescriptions.  Replaces most of the functionality
    in the various CheckOrder() functions.

    The programmer should only need to call four or five functions in this
    library.

      setOrderCount: adjust the count of drugs selected

      setInitialInteractions: Store the entire list of interactions present
        for a specific med.  This function would be called when the user
        clicks on the group med's checkbox, or a short list med's checkbox,
        or the "Write prescription" checkbox

      setRationale: Set or clear a single rationale.  Called from
        checkboxes via an onclick, and called from text inputs via an
        onchange.

     setApplyToAll: Applies or clears a rationale flag on all interaction
        warnings following the warning stored in a specified position.
        Optionally stops applying the rationale flag at a specified end
        position.

      displayInteractions: Show the final list of interactions before
        submitting the form to the server.
*/


var _interactionsList = {};
var _allergiesList    = {};
var _appliedRationale = {};
var _applyToAllList   = {};
var _medNamesList     = {};

function setOrderCount(callObj) {
  if (jQuery(this).is(':checked')) {
    rxOrderCount++;
  } else {
    rxOrderCount--;
  }
}

function getRxCount() {
  return rxOrderCount;
}

/*
    Stores the initial list of interactions present for a drug.  This function
    should be called automatically on screens where only one drug is present
    that is not selected by a checkbox, and called based on user actions (when
    a checkbox next to a med is clicked) on screens where there are multiple
    drugs present.

    Parameters:
      drugId            Index to Select the name
      drugName:         The name of the drug
      interactionsList: The list of interactions for this med
      allergiesList:    The list of allergies for this med
      callObj:  The object that was clicked (checkbox.)  Not provided in
        automatic calls.

    Returns:
      Nothing
*/
function setInitialInteractions(drugId, drugName, interactionsList, allergiesList, callObj) {
  // Set or clear the list if the user checks or unchecks a checkbox
  if ( overrideSearchId ) drugId = overrideSearchId;
  overrideSearchId = null;
  if (callObj) {
    var searchDrugId = jQuery(callObj).attr('select');
    if (searchDrugId) {
      drugId = searchDrugId;
      drugName = jQuery('#search_list' + drugId).val();
    }
    if (callObj.checked) {
      _interactionsList[drugId] = interactionsList;
      _allergiesList[drugId]    = allergiesList;
    } else {
      // clears items when un-checking a drug
      _interactionsList[drugId] = [];
      _allergiesList[drugId]    = [];
    }
  } else {
    _interactionsList[drugId] = interactionsList;
    _allergiesList[drugId]    = allergiesList;
  }

  drugName = drugName.replace(/^\s+|\s+$/g, "");
  _medNamesList[drugId] = drugName;
  if (!_appliedRationale[drugId]) {
    _appliedRationale[drugId] = [];
  }
}



/*
    Track the number of rationale checkbox/text items that are selected/filled
    for use in determining when an alert for orders being placed with any
    allergy/interaction that do not have override criteria specified.

    Parameters:
      callObj:  The object that was clicked (checkbox) or changed (text input)
      overridePosition: The interaction's position within the group
      groupNumber:      The med's position within all other meds on the page

    Returns:
      Nothing
*/
function setRationale(callObj, groupNumber, overridePosition) {
  // Default to group 0 if not provided (single med on screen)
  if (!groupNumber) {
    groupNumber = 0;
  }
  if (!overridePosition) {
    overridePosition = 0;
  }
  if (!_appliedRationale[groupNumber]) {
    _appliedRationale[groupNumber] = [];
  }
  if (!_appliedRationale[groupNumber][overridePosition]) {
    _appliedRationale[groupNumber][overridePosition] = 0;
  }
  if (callObj.type == "checkbox") {
    if (callObj.checked) {
      _appliedRationale[groupNumber][overridePosition] += 1;
    }   else {
      _appliedRationale[groupNumber][overridePosition] -= 1;
    }
  } else if (callObj.type == "text") {
    if (callObj.value) {
      _appliedRationale[groupNumber][overridePosition] += 1;
    } else {
      _appliedRationale[groupNumber][overridePosition] -= 1;
    }
  } else {// Everything else (for future use?)
    return;
  }
}

/*
    Track the 'Apply to all interactions' checkbox items that are selected/filled.

    Parameters:
      callObj: The object that was clicked (checkbox)
      groupNumber: The med's position within all other meds on the page

    Returns:
      Nothing
*/
function setApplyToAll( callObj, groupNumber ) {
  _applyToAllList[groupNumber] = callObj.checked;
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
        CheckOrder() function.
        Values:
          1:      User is shown the "Reason for override is required" alert
                  box and this function returns false unless all interactions
                  have a rationale provided for them.
          Not 1:  Users is shown the "Enter with interactions: xxx?" confirm
                  box and this function returns true or false based on whether
                  the user hits the "OK" or "Cancel" button.
*/
function displayInteractions(eliminateDuplicates, rationaleFlag) {
  if (_medNamesList.length < 1) return true;  // None of the selected drugs have override rational conditions;

  /*  build displayed interactions, with each element being the list
      of interactions for a specific group, joined together by ', ' */
  var allIntersList = [];
  for (var drugId in _medNamesList) {
    var i = overrideIdSel[drugId] || drugId;
    var currSel = jQuery('#currSel' + drugId).val();

    if (currSel && (currSel === 'req' || currSel === 'chg')) {
        var medName;
        if (currSel === 'req') medName = jQuery('#newRxCell' + drugId).text();
        if (currSel === 'chg') medName = jQuery('#search_list' + drugId).val();
        
        var int = new Object();
        var inter_str = jQuery("input[name='inters_" + currSel + drugId + "']").val();
        if (inter_str) {
          var inters_arr = inter_str.split('|');
          inters_arr.forEach(function(item) {
            var item_arr = item.split('^');
            var line = item_arr[1] + ': ' + item_arr[2];

            //override_ components are not being created - user did not click on the interaction/reaction 
            if (!jQuery("[forType='" + currSel + "'] input[name='override_" + drugId + '_' + item_arr[0] + "']").length) {
              int[item_arr[0]] = line;
            } //check if inters has been documented
            else if (jQuery("[forType='" + currSel + "'] input[name='override_" + drugId + '_' + item_arr[0] + "']:checked").length === 0 && 
                jQuery("[forType='" + currSel + "'] input[name='othertext_" + drugId + '_' + item_arr[0] + "']").val() === '') {
                  int[item_arr[0]] = line;
            }
          });
        
        if (!isEmpty(int)) {
          var newString = '* ' + medName + ': ';
          if (newString.length > 0) allIntersList.push(newString);
          var text = Object.keys(int).map(function(key){return int[key]})
          allIntersList.push(text);
        }
      }
    } else {
      var newList = [];
      if (_interactionsList[i]) {
        for (var j = 0; j < _interactionsList[i].length; j++) {
          var dupStore = {};
          if (_appliedRationale[i][j]) continue;
          var curInter = _interactionsList[i][j] || "";
          if (eliminateDuplicates && dupStore[curInter]) continue;
          dupStore[curInter] = true;
          if (curInter.length > 0) newList.push(curInter);
        }
      }
      if (_allergiesList[i]) {
        var base = _interactionsList[i].length;
        for (var j = 0; j < _allergiesList[i].length; j++) {
          var sel = j + _interactionsList[i].length;
          if (_appliedRationale[i][sel]) continue;
          var curAlg = _allergiesList[i][j] || "";
          if (curAlg.length > 0) newList.push(curAlg);
        }
      }
      // Join interactions with newlines, eliminating extra whitespace
      if (newList.length == 0) continue;
      var newString = newList.join("\n  ");
      newString = newString.replace(/^\s+|\s+$/g, "");
      // Prepend the med name if we have it
      if (_medNamesList[i]) {
        var medName = _medNamesList[i];
        medName = medName.replace(/^\s+|\s+$/g, "");
        if (medName.length > 0 && newString.length > 0) {
          newString = '* ' + medName + ':\n  ' + newString;
        }
      }
      if (newString.length > 0) allIntersList.push(newString);
    }
  }
  /* Create the interactions list string from the array of strings generated
     above, and return it or null */
  if (allIntersList.length > 0) {
    var intersString = allIntersList.join('\n');
    // Do the rationale required alert, or the rationale present confirm
    if (rationaleFlag == 1) {
      alert('Reason for override is required to enter with interactions' + ':\n' + intersString);
      return false;
    } else {
      return confirm('Enter with interactions'+ '\n' + intersString);
    }
  }
  return true;
}

function recall(recallLink, recallIbex) {
  var $recallLink = jQuery(recallLink);
  jQuery('#qlTab0').show();

  disableForm(rxFormId);

  drugList = [];
  sendRequest('ibex08.ibx?p=' + currentPatient['IBEX'] + '&o=' + recallIbex, {
   handler : function(data) {
      ajaxJsonHandler(data);
      for (var drugItem in drugList) {
        epcs_drugIds.push(drugList[drugItem].id);
      }
      enableForm(rxFormId);
      setDropdowns();
      // Click the checkboxes, making sure to set checked, because things get confused if it's not
      jQuery('#qlRecall' + recallIbex + ' input[name=w]').click();
      jQuery('#recallLabel' + recallIbex).text($recallLink.text());
      prepDialogs();
      updateEpcsDrugPermissions();
    },
    type: 'json'
  });
  jQuery('#recallCell' + recallIbex).hide();
  changeTab(0);
}

function changeTab(newTabNum) {
  if (newTabNum == currentTabNum) {
    return;
  }
  var recallBodies = 'tbody[name="recallBody"]';
  var searchBodies = 'tbody[name="searchBody"]';
  var failuresBodies = 'tbody[name="failuresBody"]';
  var changesBodies = 'tbody[name="changesBody"]';
  var refillsBodies = 'tbody[name="refillsBody"]';

  //tab 0 is the Recall tab
  var currentTabBody, newTabBody;
  switch(currentTabNum) {
    case "0":
      currentTabBody = recallBodies;
      break;
   case "3":
      currentTabBody = searchBodies;
      break;
    case "5":
      currentTabBody = failuresBodies;
      break;
    case "6":
      currentTabBody = changesBodies;
      break;
    case "8":
      currentTabBody = refillsBodies;
      break;
    default:
      currentTabBody = '#qlTab' + currentTabNum + 'Body';
  }
  $("#col_3_header").text("Formulary");
  $("#hdr_3").attr('colspan',1);
  $("#col_4_header").text("Dose");
  $("#hdr_4").attr('colspan',3);
  $("#col_5_header").text("Schedule");
  $("#col_6_header").text("Dispense");
  $("#col_7_header").text("Notes");
  switch(newTabNum) {
    case "0":
      newTabBody = recallBodies;
      break;
    case "3":
      newTabBody = searchBodies;
      break;
    case "5":
      newTabBody = failuresBodies;
      break;
    case "6":
      $("#col_3_header").text("Dose");
      $("#hdr_3").attr('colspan',2);
      $("#col_4_header").text("Schedule");
      $("#hdr_4").attr('colspan',1);
      $("#col_5_header").text("Dispense");
      $("#col_6_header").text("Notes");
      $("#col_7_header").text("Source Patient");
      newTabBody = changesBodies;
      break;
    case "8":
      $("#col_3_header").text("Dose");
      $("#hdr_3").attr('colspan',2);
      $("#col_4_header").text("Schedule");
      $("#hdr_4").attr('colspan',1);
      $("#col_5_header").text("Dispense");
      $("#col_6_header").text("Notes");
      $("#col_7_header").text("Source Patient");
      newTabBody = refillsBodies;
      break;
    default:
      newTabBody = '#qlTab' + newTabNum + 'Body';
  }

  jQuery(currentTabBody).hide();
  var $newTab = jQuery(newTabBody).show();
  if ($newTab.length == 0) {
    drugList = [];
    if (!(newTabNum == 0 || newTabNum == 3)) {
      disableForm(rxFormId);
      var sel = "";
      if (newTabNum == 5) sel = '&erx_failures=1';
      if (newTabNum == 6) sel = '&erx_changes=1';
      if (newTabNum == 8) sel = '&erx_refills=1';
      sendRequest('ibex08.ibx?p=' + currentPatient['IBEX'] + '&tab=' + newTabNum + sel, {
        handler : function(data) {
          ajaxJsonHandler(data);
          for (var drugItem in drugList) {
            var drugId = drugList[drugItem].id;
            var checkboxId = document.getElementById('w' + drugId);
            if (checkboxId) {
              epcs_drugIds.push(drugId);
              if ( drugList[drugItem].key == 'C' || drugList[drugItem].key == 'R') {
                var actiontId = document.getElementById('action' + drugId);
                jQuery(actiontId).change(rxchangeAction.bind(null, drugId, drugList[drugItem].rxchangeInfo));
                var selectId = document.getElementById('rxselect' + drugId);
                jQuery(selectId).change(rxchangeSelect.bind(null, drugId, drugList[drugItem].rxchangeInfo));
              }
            }
          }
          enableForm(rxFormId);
          setDropdowns();
          prepDialogs();
          updateEpcsDrugPermissions();
        },
        type: 'json'
      });
    }
  }

  // show recall tab
  if (newTabNum == 0) {
    jQuery(recallBodies).show();
    jQuery('tbody[name="searchTbody"]').hide();
    jQuery('tbody[name="nonMedTbody"]').hide();
    jQuery(failuresBodies).hide();
    jQuery(changesBodies).hide();
    jQuery('#addQL').hide();
    jQuery('#labelRow').show();
  }
  // show search tab
  else if (newTabNum == 3) {
    jQuery(recallBodies).hide();
    jQuery('tbody[name="searchTbody"]').show();
    jQuery('tbody[name="nonMedTbody"]').hide();
    jQuery(failuresBodies).hide();
    jQuery(changesBodies).hide();
    jQuery('#addQL').show();
    jQuery('#labelRow').show();
  }
  // show non-med tab
  else if (newTabNum == 4) {
    jQuery(recallBodies).hide();
    jQuery('tbody[name="searchTbody"]').hide();
    jQuery('tbody[name="nonMedTbody"]').show();
    jQuery(failuresBodies).hide();
    jQuery(changesBodies).hide();
    jQuery('#addQL').hide();
    jQuery('#labelRow').hide();
  }
  // show e-Rx failures tab
  else if (newTabNum == 5) {
    jQuery(recallBodies).hide();
    jQuery('tbody[name="searchTbody"]').hide();
    jQuery('tbody[name="nonMedTbody"]').hide();
    jQuery(failuresBodies).show();
    jQuery(changesBodies).hide();
    jQuery('#addQL').hide();
    jQuery('#labelRow').show();
  }
  // show e-Rx changes tab
  else if (newTabNum == 6) {
    jQuery(recallBodies).hide();
    jQuery('tbody[name="searchTbody"]').hide();
    jQuery('tbody[name="nonMedTbody"]').hide();
    jQuery(failuresBodies).hide();
    jQuery(changesBodies).show();
    jQuery('#addQL').hide();
    jQuery('#labelRow').show();
  }
  else {
    jQuery(recallBodies).hide();
    jQuery('tbody[name="searchTbody"]').hide();
    jQuery('tbody[name="nonMedTbody"]').hide();
    jQuery(failuresBodies).hide();
    jQuery(changesBodies).hide();
    jQuery('#addQL').hide();
    jQuery('#labelRow').show();
  }

  _updateTabDisplay(newTabNum);
  currentTabNum = newTabNum;
}

function dropDownChangeUpdate(dropDownElement) {
  if (/\S/.test(dropDownElement.options[dropDownElement.options.selectedIndex].value)) {
    var subCat = dropDownElement.options[dropDownElement.options.selectedIndex].value;
    jQuery('#brandSelect').show();

    sendRequest('ibex6z.ibx?mode=cat&cat=' + subCat, {
      handler : function(data) {
        loadDropdown(data);
      },
      type: 'json'
    });
  }
}

function dropDownChangeAdd(dropDownElement) {
  var brand = jQuery(dropDownElement).val();
  if (/\S/.test(brand)) {
    jQuery('tbody[name="labelRow"]').show();
    disableForm(rxFormId);
    sendSearchRequest(brand, rxFormId);
  }
}

function sendSearchRequest(brand, rxFormId) {
  brand = encodeURIComponent(brand);
  if (currentTabNum != 6 && currentTabNum != 8) {
    row = '&row=' + ( searchCount + 1 );
  } else {
    row = '&row=' + rxChange_ChangeRowID;
  }

  sendRequest('ibex08.ibx?p=' + currentPatient['IBEX'] + '&brand=' + brand + '&tab=' + currentTabNum + row, {
    handler : function(data) {
      if(currentTabNum != 6 && currentTabNum != 8) {
        ajaxJsonHandler(data);
        handleSearchResults(rxFormId);
      } else {
        ajaxJsonHandler(data);
        $('#search_list' + rxChange_ChangeRowID).show();
        rxChange_ChangeRowID = '';
        closeModal();
        enableForm(rxFormId);
      }
    },
    type: 'json'
  });
}

// creates the brand drop down after the category is selected
function loadDropdown(brands) {
  if (brands) {
    var options = '<option value=""></option>';
    jQuery.each(brands, function(index, brand) {
      options += '<option value="' + brand + '">' + brand + '</option>';
    });
    jQuery('#brandSelect').html(options).css("width", "100%").css('width', 'auto');
  }
}

function search(event, ui) {
  jQuery('#labelRow').show();
  disableForm(rxFormId);
  sendSearchRequest(ui.item.value, rxFormId);
}

function _updateTabDisplay(newTabNum) {
  var selectedTabClasses = 'tab-ql-select macro_Tabselect';
  var nonSelectedAClasses = 'tab tabbed_link2';
  jQuery('#qlTab' + currentTabNum)
    .removeClass(selectedTabClasses)
    .css('margin-bottom', '0px')
    .find('a')
      .addClass(nonSelectedAClasses)
      .css('color', 'black');

  jQuery('#qlTab' + newTabNum)
    .addClass(selectedTabClasses)
    .removeClass('tab')
    .css('margin-bottom', '1px')
    .find('a')
      .removeClass(nonSelectedAClasses)
      .css({
        color: 'white',
        'text-decoration' : 'none'
      });
}

function checkPrinter(whichForm){
  var $printers = jQuery('#' + whichForm + ' input[name="prn"]:radio');
  if ($printers.length == 0 || $printers.filter(':checked').length > 0) {
    return true;
  }
  else {
    alert('Please select a prescription printer');
    enableForm(whichForm);
    return false;
  }
}

function editNote() {
  var $this = jQuery(this);
  var drugId = $this.attr('drugId');

  //set up what to do when opening/closing the dialog
  //because the dialog gets attached to the body, we need to make sure to move the textarea to the form
  var $noteText = jQuery('textarea[name="notes' + drugId + '"]');
  var $noteDisp = jQuery('#noteDlg' + drugId);
  var currentNote = $noteText.val();
  $noteDisp
    .dialog('option', 'close', function(){
      var note = $noteText.hide().appendTo('#rxForm').val();
      var noteIcon = jQuery('#noteIcon' + drugId);
      if (note) {
        var addClass, remClass;
        if (note == currentNote) {
          addClass = 'note-full';
          remClass = 'note-temp';
        }
        else {
          addClass = 'note-temp';
          remClass = 'note-full';
        }
        noteIcon
          .addClass(addClass)
          .removeClass('note-blank ' + remClass)
          .attr('title', note);
        jQuery('#notes' + drugId).val(note);
        jQuery('#newRxCellnotes' + drugId).text(note);
      }
      else {
        noteIcon
          .addClass('note-blank')
          .removeClass('note-full note-temp')
          .attr('title', '');
          jQuery('#newRxCellnotes' + drugId).html('');
      }
      jQuery('#fixed_content').off('mousedown.mydialog scroll.mydialog');
    })
    .dialog('option', 'open', function(event, ui) {
      $noteDisp.append($noteText.show());
      var $dialog = jQuery(this);
      jQuery('#fixed_content').on('mousedown.mydialog scroll.mydialog', function(e) {
        // Close when user clicks elsewhere
        if($dialog.dialog('isOpen') && !jQuery.contains($dialog.dialog('widget')[0], e.target)){
          $dialog.dialog('close');
        }
      });
    })
    .dialog('open')
    .dialog('widget').position({
      my: 'left center',
      at: 'right center',
      of: $this
    });
    $noteText.focus().val(currentNote);
}

function prepDialogs() {
  jQuery('div[name="noteDlg"]')
    .dialog({
      autoOpen: false,
      draggable: false,
      resizable: false,
      title: 'Notes'
    });

  //Calling .dialog moves the textarea, so we move it back
  jQuery('textarea[name^="notes"]').appendTo('#rxForm');
}

function updateTable() {
  if (this.id == 'namenonmedical') {
    jQuery('#newRxCellnonmedical').text(jQuery(this).val());

  } else if (this.id.substring(0,15) == 'rxchangerequest') {
    id = this.id.substring(15, this.id.length - 1);
    which = this.id.substring(this.id.length - 1);

    if (which == 'O') {
      jQuery('#newRxCell' + id).text(jQuery('#rxselect' + id + ' option:selected').text());
      $('#drug_description' + id).val(jQuery('#rxselect' + id + ' option:selected').text());
    }
    else {
      jQuery('#newRxCell' + id).text(jQuery('#search_list' + id).val());
      $('#drug_description' + id).val(jQuery('#search_list' + id).val());
    }

  } else if (this.id == 'rxchangesearch') {
    jQuery('#newRxCell' + id).text(jQuery('#search_list' + id).val());
    $('#drug_description' + id).val(jQuery('#search_list' + id).val());

  } else if (this.id.substring(0,4) == 'subs') {
    id = this.id.substring(0, this.id.length - 1);
    jQuery('#newRxCell' + id).html(jQuery('#' + this.id).val());

  } else {
    jQuery('#newRxCell' + this.id).text(jQuery(this).val());
  }
}

function addToTable() {
  var $newRxTable = jQuery('#newRxList');
  var drugId = this.getAttribute('drugId') || this.value;


  if (this.checked) {
    jQuery('#daw' + drugId).show();
    jQuery('#refills' + drugId).show();
    var dataText = jQuery('#drugData' + drugId).text();

    $newRxTable.show();
    if (jQuery('#newRxRow' + drugId).length) {
      jQuery('#newRxRow' + drugId).remove();
    }
    var printerIcon = '';
    var epcsIcon = '';
    if ( can_erx && has_epcs ) {
      epcs_selectedDrugIds[drugId] = 1;
      var hide = epcs_drugIdNdc[drugId] ? '' : ' style="visibility: hidden"';
      epcsIcon = document.getElementById('epcs_icon' + drugId).src;
      epcsIcon = epcsIcon.substr( epcsIcon.indexOf( '/rmi/' ) );
      var ttl = jQuery('#epcs_icon' + drugId).attr('title');
      epcsIcon = '<img width="20" height="20" id="newRxCell_epcs_icon' + drugId + '"' + hide + ' title="' + ttl + '" src="' + epcsIcon + '" complete="complete"/>&nbsp;';
      var print_ttl = jQuery('#print' + drugId).attr('title');
      var print_visibility = document.getElementById('print' + drugId).style.visibility;
      printerIcon = '<img width="16" height="16" id="newRxCell_print' + drugId + '" style="visibility: ' + print_visibility + '" title="' + print_ttl + '" src="/rmi/images/Button_Printer.gif" complete="complete"/>';
    }
    else if (cannotERxDrug(drugId)) {
      var grpId = this.getAttribute('groupId');
      var ttl = grpId ? jQuery('#print' + grpId).attr('title') : jQuery('#print' + drugId).attr('title');
                                             if ( ! erx_only ) {
                                                            printerIcon = '<img width="16" height="16" id="newRxCell_print' + drugId + '" title="' + ttl + '" src="/rmi/images/Button_Printer.gif" complete="complete"/>';
                                             }
    }

    var rxText = jQuery('#name' + drugId).val() || jQuery('#link' + drugId).text() + (dataText ? ' :' + dataText : '');

    var tdRight = '<td class="grid text-right" id="newRxCell';
    var tdLeft = '<td class="grid text-left" id="newRxCell';
    var tdCenter = '<td class="grid centered" id="newRxCell';

    $newRxTable.append('<tr class="grid" id="newRxRow' + drugId + '">' +
      tdCenter + 'icon' + drugId + '" width="12"></td>' +
      tdCenter + '_status_' + drugId + '">' + epcsIcon + printerIcon + '</td>' +
      tdLeft + drugId + '" style="border-left:none">' + rxText + '</td>' +
      tdRight + 'quan' + drugId + '" style="border-right:none">' + (jQuery('#quan' + drugId).val() || '') + '</td>' +
      tdLeft + 'unit' + drugId + '_sel" style="border-left:none">' + (jQuery('#unit' + drugId + '_sel').val() || '') + '</td>' +
      tdLeft + 'schd' + drugId + '_sel">' + (jQuery('#schd' + drugId + '_sel').val() || '') + '</td>' +
      tdRight + 'disp' + drugId + '" style="border-right:none">' + (jQuery('#disp' + drugId).val() || '') + '</td>' +
      tdLeft + 'dispunit' + drugId + '_sel" style="border-left:none">' + (jQuery('#dispunit' + drugId + '_sel').val() || '') + '</td>' +
      tdCenter + 'refills' + drugId + '">' + (jQuery('#refills' + drugId).val() || '') + '</td>' +
      tdCenter + 'subs' + drugId + '">' + (jQuery('input[name="subs' + drugId + '"]:checked').val() || '') + '</td>' +
      tdLeft + 'notes' + drugId + '">' + htmlEncode(jQuery('#notes' + drugId).val()) + '</td>' +
    '</tr>');
  }
  else {
    if ( can_erx && has_epcs ) {
      epcs_selectedDrugIds[drugId] = 0;
    }
    // hide the prescription
    jQuery('#newRxRow' + drugId).remove();
    jQuery('#daw' + drugId).hide();
    jQuery('#refills' + drugId).hide();
    // hide the table if there aren't other Rxs displaying
    if ($newRxTable.find('tr').length == 1) {
      $newRxTable.hide();
    }
    // Disable the checkbox if the drug can't be ordered or printed
    if ( can_erx && has_epcs ) {
      if ( ! ( epcs_drugIdOrderable[drugId] || epcs_drugIdPrint[drugId] || drugId.match(/^nonmedical/) )  ) {
                                                            var checkbox = jQuery('#w' + drugId);
                                                            if ( checkbox.is(":checked") ) {
                                                                           checkbox.click();
                                                            }
        this.disabled = true;
      }
    }
  }
}

function initEpcsDrugPermissions() {
  if (can_erx && has_epcs) {
    epcs_drugIdNdc = {};
                              epcs_ndcDrugId = {};
                              epcs_ndcError  = {};
    epcs_drugIdErxNdc = {};
    epcs_ndcDrugPermissions = {};
    updateEpcsDrugPermissions();
  }
}

function checkEpcsDrugPermissions(checkDrugIds, checkNdcs) {
  if (pharmacyRcopiaID && checkNdcs.length && (pharmacyRcopiaID || providerState)) {
    // Dr First can only handle 50, so let's break it up here, instead of on the Java side.
    var i,j,temparray,chunk = 50;
    for (i=0,j=checkNdcs.length; i<j; i+=chunk) {
      temparray = checkNdcs.slice(i,i+chunk);
      $.ajax({
        method: "POST",
        url: '/pcng/api/erx/check-epcs-state-drug-permission',
        contentType: 'application/json',
        data: JSON.stringify({
          ndcs: temparray,
          pharmacy:{'rcopiaId':pharmacyRcopiaID},
          providerState: providerState
        })
      })
      .done(function(data) {
        ajaxJsonHandler(data);
        if (handleEpcsDrugPermissions(data, checkDrugIds) == 0) {
          epcs_server_failure = 1;
        }
        handleEpcsStatusUpdates(checkDrugIds);
      });
    }
  }
  else if (checkDrugIds.length > 0) {
    handleEpcsStatusUpdates(checkDrugIds);
  }
  return true;
}

function handleEpcsDrugPermissions(response, checkDrugIds) {
  var statusInfo = response.Response;
  if (statusInfo.Status == 'ok') {
    var permissions = statusInfo.StateEpcsDrugPermissionsList.StateEpcsDrugPermission;
    if (!(permissions instanceof Array)) {
      permissions = [permissions];
    }
    for (var i=0; i<permissions.length; i++) {
      var info = permissions[i];
      // If we have an RcopiaID, the NDC may not be the base NDC, so use the map.  If there is no mapped entry, the NDC was used (and probably failed)
			var ndc = response.Mapping[info.Drug.RcopiaID] || info.Drug.NDCID;
			var drugId = epcs_ndcDrugId[ndc];

                                             var newErrCode;
                                             switch( epcs_ndcError[ndc] ) {
                                                            case undefined:
          if ( info.Error == undefined ) {
            newErrCode = "OK";
          }
          else {
            newErrCode = info.Error.Code;
          }
                                                                           break;
                                                            case "ER":
          if ( info.Error == undefined ) {
            newErrCode = "OK";
          }
          else if ( info.Error.Code == "warning" ) {
            newErrCode = "OK"; // warning is a nonscheduled drug
          }
          else {
            newErrCode = info.Error.Code;
          }
                                                                           break;
                                                            case "warning":
          if ( info.Error == undefined ) {
            newErrCode = "OK";
          }
          else {
            newErrCode = info.Error.Code;
          }
                                                                           break;
                                                            case "OK":
                                                                           // A drug with good EPCS permissions has already been found
          continue;
                                                            default:
          if ( info.Error == undefined ) {
            newErrCode = "OK";
          }
          else {
            newErrCode = info.Error.Code;
          }
                                             }
      epcs_ndcError[ndc] = newErrCode;
      epcs_ndcDrugPermissions[ndc] = info;
      // TODO: There shouldn't be this mapping anymore, but lots of things currently use it
      epcs_drugIdErxNdc[drugId] = ndc;
      jQuery('#erx_ndc' + drugId).val(ndc);
      jQuery('#erx_rcopia' + drugId).val(info.Drug.RcopiaID);
    }
    return 1;
  }
  else if (statusInfo.Status == 'Error') {
    alert("Error processing EPCS Drug Permission Check\n - " + statusInfo.Error.Text);
  }
  else {
    alert("No response from e-Rx Server when processing EPCS Drug Permission Check\nContact your Administrator.");
  }
  return 0;
}

function handleEpcsStatusUpdates(checkDrugIds) {
  var non_erx_drugs = {};
  for (var sel in checkDrugIds) {
    var drugId = checkDrugIds[sel];
    var ndc = epcs_drugIdNdc[drugId];
    var erxNdc = epcs_drugIdErxNdc[drugId];
    var info = epcs_ndcDrugPermissions[ndc];
    var drugIdOrderable = false;
    var drugIdIcon = '';
    var drugIdTitle = ''
    var drugIdPrint = erx_only ? false : true;
    var checkbox = jQuery('#w' + drugId);

    if ( epcs_server_failure == 1 ) {
      drugIdIcon = '/rmi/images/erx_no.png';
      drugIdTitle = 'Unable to communicate with the e-Rx Server';
      if ( ! erx_only ) drugIdOrderable = true;
    }
    else if ( hospital_info_missing ) {
      drugIdIcon = '/rmi/images/erx_no.png';
      drugIdTitle = hospital_info_missing;
      if ( ! erx_only ) drugIdOrderable = true;
    }
    else if (!currentPatient.RCOPIA) {
      drugIdIcon = '/rmi/images/erx_no.png';
      drugIdTitle = "Patient ID for e-Rx submits cannot be acquired.\nVerify Patient information and try again later.\nContact your administrator if this continues.";
      if ( ! erx_only ) drugIdOrderable = true;
    }
    else if ( ! ( has_phone && pharmacyRcopiaID && has_address && height_ok && weight_ok) ) {
      drugIdIcon = "/rmi/images/erx_no.png";
      // new
      var missingElements = [];
      if ( ! has_phone ) missingElements.push("Phone #");
      if ( ! has_address ) missingElements.push("Address");
      if ( ! pharmacyRcopiaID ) missingElements.push("Pharmacy selection");
	  if ( ! height_ok ) missingElements.push("Height");
	  if ( ! weight_ok ) missingElements.push("Weight");
	  drugIdTitle = "Patient's ";
	  var i;
      for (i = 0; i < missingElements.length; i++) {
        drugIdTitle += missingElements[i];
		// if two or more elements left in array then append comma, if one more element then append "and", else don't add anything (we're on the last element)
		drugIdTitle += i < (missingElements.length - 2) ? ", " : i == (missingElements.length - 2) ? " and " : "";
	  }
      drugIdTitle += ( missingElements.length > 1 ) ? " are" : " is";
      drugIdTitle += " required for e-Prescribing.";
      // If no pharmacy selected and quicklist drug, make drug orderable
      if ( !pharmacyRcopiaID && checkbox != undefined && checkbox.is(':not(:checked)') ) {
        if ( ! erx_only )drugIdOrderable = true;
      }
    }
    else if ( erxNdc == undefined || erxNdc == "" ) {
      drugIdIcon = '/rmi/images/erx_warning.png';
      drugIdTitle = 'The ' + drugdb_vendor + ' database has no NDC codes associated with this medication';
      if ( ! erx_only ) drugIdOrderable = true;
    }
    else if ( erxNdc == undefined || erxNdc == "" ) {
      drugIdIcon = '/rmi/images/erx_warning.png';
      drugIdTitle = 'The ' + drugdb_vendor + ' database has no NDC codes associated with this medication';
    }
    else if ( info == undefined ) {
      drugIdIcon = "/rmi/images/erx_no.png";
      drugIdTitle = "No response for EPCS information request.";
    }
    else if (info.Error != undefined && info.Error.Code == 'ER') {
      if ( document.getElementById('dea_schedule' + drugId).value > 0 ) {
        drugIdIcon = ( erx_only ) ? '/rmi/images/epcs_no.png' : '/rmi/images/erx_warning.png';
        drugIdTitle = 'This Controlled Substance drug does not have EPCS permission and cannot be electronically prescribed';
      }
      else {
        drugIdOrderable = true;
        drugIdPrint = false;
        drugIdIcon = '/rmi/images/erx_warning.png';
        drugIdTitle = 'This non-Controlled Substance drug does not have e-Rx/EPCS permission but can be electronically prescribed' + "\n";
        if ( info.Error.Code == 'ER' ) {
          drugIdTitle += 'The e-Rx prescription will be delivered to the pharmacy by Fax';
        }
        else {
          drugIdTitle += info.Error.Text;
        }
      }
    }
    else {
      var permissions = info.PrescriptionPermissions;
      var title_header = 'DEA Schedule ' + permissions.DrugSchedule + ' Drug ';
      document.getElementById('dea_schedule' + drugId).value = permissions.DrugSchedule;
      if (permissions.DrugSchedule == '0') {
        drugIdOrderable = true;
        drugIdPrint = false;
        drugIdIcon = "/rmi/images/erx_ok.png";
        drugIdTitle = "This drug is not a DEA/State Schedule controlled substance and can be electronically prescribed";
      }
      else if ( can_epcs != true ) {
        if ( ! erx_only ) drugIdOrderable = true;
        drugIdIcon = '/rmi/images/epcs_notify.png';
        drugIdTitle = 'Not authorized for EPCS prescribing. Check the User EPCS Status (mouseover)';
        //allow EPCS enrolled Inactive prescriber to write(print) the controlled substances
        drugIdOrderable = true;
        drugIdPrint = true;
      }
      else if (jQuery('#epcs_pharm').val() == 'n') {
        drugIdIcon = '/rmi/images/epcs_pharmacy.png';
        drugIdTitle = 'The selected Pharmacy does not accept prescriptions for Controlled Substances';
      }
      else if (! patientAddressExists) {
        drugIdIcon = '/rmi/images/epcs_no.png';
        drugIdTitle = drugIdTitle = title_header + 'requires Patient Address information to be electronically prescribed';
      }
      else if (permissions.EpcsPermitted == 'y') {
        var drugData = document.getElementById('drugData' + drugId);
        if ( permissions.PharmacyNotePrefix != undefined ) {
          if ( permissions.PharmacyNotePrefix == 'NADEAN:' ) {
            drugIdOrderable = true;
            if ( document.getElementById('nadean') != undefined && document.getElementById('nadean').value != '') {
              drugIdIcon = "/rmi/images/epcs_ok.png";
              drugIdTitle = title_header + 'has EPCS permission and will require Authentication';
              drugIdPrint = false;
            }
            else {
              drugIdIcon = "/rmi/images/epcs_no.png";
              drugIdTitle = title_header + 'cannot be electronically prescribed without a NADEAN on file';
            }
          }
         else if ( permissions.PharmacyNotePrefix == 'GHB:' ) {
            drugIdOrderable = true;
            drugIdPrint = false;
            drugIdIcon = "/rmi/images/epcs_ok.png";
            drugIdTitle = title_header + 'has EPCS permission and will require Authentication';
          }
        }
        else {
          drugIdOrderable = true;
          drugIdPrint = false;
          drugIdIcon = "/rmi/images/epcs_ok.png";
          drugIdTitle = title_header + 'has EPCS permission and will require Authentication';
        }
      }
      else { // .EpcsPermitted != 'y'
        var epcsSource = info.PrescriptionPermissions.Source ? info.PrescriptionPermissions.Source :  '<Not Specified>';
        drugIdIcon = "/rmi/images/epcs_no.png";
        drugIdTitle = 'This Controlled Substance drug does not have Drug/State EPCS permission and cannot be electronically prescribed' +
                      "\n based on " + epcsSource + ' guidelines';
      }
    }

    // always process the NADEAN and GHB displays when necessary
    if ( info && info.PrescriptionPermissions ) {
      var permissions = info.PrescriptionPermissions;
      if ( permissions.PharmacyNotePrefix != undefined ) {
       var drugData = document.getElementById('drugData' + drugId);
        if ( permissions.PharmacyNotePrefix == 'NADEAN:' ) {
          var nadeanMsg = document.getElementById('nadeanMsg' + drugId);
          if ( ! nadeanMsg ) {
            var nadeanValue = '';
            if ( document.getElementById('nadean') != undefined && document.getElementById('nadean').value != '') {
              nadeanValue = document.getElementById('nadean').value;
            }
            if ( document.getElementById('nadean') != undefined && document.getElementById('nadean').value != '') {
              nadeanValue = document.getElementById('nadean').value;
              nadeanMsg = document.createTextNode("Narcotics Addiction DEA Number (NADEAN '" + nadeanValue + "') will be included when ordering this drug");
            }
            else {
              nadeanMsg = document.createTextNode('Narcotics Addiction DEA Number (NADEAN) is required to order this drug');
            }
            if ( drugData ) {
              // Attach the message to the drug data
              var msgDiv = document.createElement('div');
              msgDiv.id = 'nadeanMsg' + drugId;
              msgDiv.appendChild(nadeanMsg);
              drugData.appendChild(msgDiv);
              // Create the info needed for the submit
              var nadean = document.createElement("input");
              nadean.type = "hidden";
              nadean.name = 'nadean_' + drugId;
              nadean.value = nadeanValue;
              drugData.appendChild(nadean);
            }
          }
        }
        else if ( permissions.PharmacyNotePrefix == 'GHB:' ) {
          var ghbInput = document.getElementById('ghb_' + drugId);
          if ( ! ghbInput ) {
            if ( drugData ) {
              // Create the description/textbbox entry
              var ghbMsg = document.createTextNode( permissions.PharmacyNoteDescription + ': ' );
              ghbInput = document.createElement("input");
              ghbInput.setAttribute("name", 'ghb_' + drugId);
              ghbInput.setAttribute("id", 'ghb_' + drugId);
              ghbInput.setAttribute("size", 40);
              ghbInput.setAttribute("maxLength", 200);
              ghbInput.setAttribute("class", '');
              var ghbVal = document.createElement("input");
              ghbVal.type = "hidden";
              ghbVal.id = 'ghbMinLength' + drugId;
              ghbVal.value = permissions.PharmacyNoteMinLength;
              var ghbDiv = document.createElement('div');
              ghbDiv.appendChild(ghbMsg);
              ghbDiv.appendChild(ghbInput);
              ghbDiv.appendChild(ghbVal);
              drugData.appendChild(ghbDiv);
            }
          }
        }
        else {
          var noteErrDiv = document.getElementById('noteErrDiv' + drugId);
          if ( ! noteErrDiv ) {
            if ( drugData ) {
              noteErrDiv = document.createElement('div');
              noteErrDiv.id = 'noteErrDiv' + drugId;
              noteErrDiv.appendChild(document.createTextNode( "EPCS required Pharmacy Note (" + permissions.PharmacyNotePrefix + ") is not supported." ));
              drugData.appendChild(noteErrDiv);
            }
          }
        }
      }
    }

    var epcs_icon = document.getElementById('epcs_icon' + drugId);
    epcs_icon.src = epcs_drugIdIcon[drugId] = drugIdIcon;
    epcs_icon.title = epcs_drugIdTitle[drugId] = drugIdTitle;
    epcs_icon.style.height = '20px';
    epcs_icon.style.width = '20px';

    epcs_drugIdPrint[drugId] = drugIdPrint;
    var printerVisible = drugIdPrint ? 'visible' : 'hidden';
    document.getElementById('print' + drugId).style.visibility = printerVisible;
    document.getElementById('print' + drugId).title = "This Prescription will be printed";
    document.getElementById('epcs_print' + drugId).value = drugIdPrint ? 1 : 0;

    epcs_drugIdOrderable[drugId] = drugIdOrderable;
    if ( checkbox != undefined ) {
      // enable the checkbox if any one of the following conditions occurs:
      //   1. drug is orderable
      //   2. checkbox is checked
      //   3. erx only is off
      //   4. pharmacy controlled substance accepting
      checkbox.attr("disabled", ( drugIdOrderable || checkbox.is(":checked") || !erx_only || jQuery('#epcs_pharm').val() == 'y' ? false : true ) );
      if ( checkbox.is(":checked") && ! drugIdOrderable ) {
        non_erx_drugs[drugId] = jQuery('#name' + drugId).val();
        if ( erx_only ) jQuery('#w' + drugId).click();
      }
    }

    var searchId;
    var searchItem;
    var rxchange_search = false;
    if ( drugId.substring(0,2) == "SR" ) {
      var parts = drugId.split('-');
      if ( parts.length == 3 ) {
        searchId = parts[0] + '-' + parts[1];
        searchItem = parts[2];
      }
      else {
        searchId = drugId;
      }
    }

    if ( searchId ) {
      var sl = $('#search_list' + searchId);
      var info = $.parseJSON(sl.attr('searchlist'));
      for (var sel in info ) {
        var epcs = info[sel].epcs;
        if (epcs.search( 'epcs_icon' + drugId ) > -1) {
          var item = epcs.split('><');
          item[0] = item[0].replace(/src="[^"]*"/, 'src="' +  drugIdIcon + '"');
          item[0] = item[0].replace(/title="[^"]*"/, 'title="' +  drugIdTitle + '"');
          item[1] = item[1].replace(/"visibility: \w*"/, '"visibility: ' + printerVisible + '"');
          epcs = item.join('><', item);
          info[sel].epcs = epcs;
          sl.attr('searchlist', JSON.stringify(info));
        }
      }
    }
  }

  // handle the selected drugs
  for (var drugId in epcs_selectedDrugIds) {
    if ( epcs_selectedDrugIds[drugId] ) {
      var newRxIcon = document.getElementById('newRxCell_epcs_icon' + drugId);
      var epcsIcon = document.getElementById('epcs_icon' + drugId);
      var epcsSrc = epcsIcon.src;
      epcsSrc = epcsSrc.substr( epcsSrc.indexOf( '/rmi/' ) );
      newRxIcon.src = epcsSrc;
      newRxIcon.title = epcsIcon.title;
      newRxIcon.style.visibility = 'visible';

      document.getElementById('newRxCell_print' + drugId).style.visibility = document.getElementById('print' + drugId).style.visibility;

      var orderable = epcs_drugIdOrderable[drugId] || epcs_drugIdPrint[drugId];
      document.getElementById('newRxCell_status_' + drugId).style.backgroundColor = orderable || !epcs_drugIdNdc[drugId] ? '' : '#dd0000';
    }
  }

  var msg = "";
  for (var drug in non_erx_drugs) {
    msg += "\n - " + non_erx_drugs[drug];
  }
  if ( msg.length > 0 ) {
    var header = "";
    if ( erx_only ) {
      header = "The following drugs were removed from the order";
    }
    else {
      header = "The following drugs will be printed";
    }
    alert ( header + msg );
  }
  
  return (true);
}

function updateEpcsDrugPermissions() {
  if ( ! ( can_erx && has_epcs ) ) { return; }
  var checkDrugIds = [];
  var checkNdcs = [];

  for (var sel in epcs_drugIds) {
    var drugId = epcs_drugIds[sel];
    if ( epcs_drugIdNdc[drugId] == undefined ) {
      var ndc = jQuery('#ndc' + drugId).val();
      var erx_ndc = jQuery('#erx_ndc' + drugId).val();
      // ndc == "" is an accordian / undefined is a Supersearch pseudo id
      if ( ndc != undefined && ndc != "" ) {
        checkDrugIds.push(drugId);
        epcs_drugIdNdc[drugId] = ndc;
        epcs_ndcDrugId[ndc] = drugId;
        epcs_drugIdErxNdc[drugId] = erx_ndc;
        if ( epcs_ndcDrugPermissions[ndc] == undefined ) {
          checkNdcs.push(erx_ndc);
        }
        else {
          var info = epcs_ndcDrugPermissions[ndc];
          if ( info ) {
            jQuery('#erx_ndc' + drugId).val(info.Drug.NDCID || ndc);
            jQuery('#erx_rcopia' + drugId).val(info.Drug.RcopiaID);
          }
        }
        if (document.getElementById('w' + drugId) != undefined) {
          document.getElementById('w' + drugId).disabled = true;
          document.getElementById('epcs_icon' + drugId).src = "/rmi/images/progress_indicator.gif";
          document.getElementById('epcs_icon' + drugId).style.visibility = "visible";
          document.getElementById('print' + drugId).style.visibility = "hidden";
        }
      }
    }
  }

  if ( epcs_server_failure == 1 ) {
    handleEpcsStatusUpdates(checkDrugIds);
  }
  else if ( has_phone ) {
    checkEpcsDrugPermissions(checkDrugIds, checkNdcs);
  }
  else {
    handleEpcsStatusUpdates(checkDrugIds);
  }
  return (true);
}


function checkRequired(drugId, forNonERx) {
  if (!$('#w' + drugId).is(':checked')) {
    return;
  }

  var sigFig = 2; //DrFirst only does 3 numbers after the decimal.  PulseCheck supports 2 digits after decimal.

  var patNotesToLong = 0;
  var pharmNotesTooLong = 0;
  var pharmNotesFields = 'Notes to Pharmacy';

  var key = drugId.substr(0, 1);
  var selectedAction = $('#action' + drugId + " :selected").val();
  
  if ( has_epcs ) {
    var maxLength = ( jQuery('#dea_schedule' + drugId).val() > 0 ) ? 136 : 1996;
    var ghbMinLength = jQuery('#ghbMinLength' + drugId).val();

    var doseLength = jQuery('#quan' + drugId).val() ? ( jQuery('#quan' + drugId).val().length + jQuery('#unit' + drugId + '_sel').val().length ) : 0;
    var routeLength = jQuery('#route' + drugId).val() ? jQuery('#route' + drugId).val().length : 0;
    var schdLength = jQuery('#schd' + drugId + '_sel').val() ? jQuery('#schd' + drugId + '_sel').val().length : 0;

    var patNotesLength = jQuery('#notes' + drugId).val().length;
    patNotesToLong = ( patNotesLength + doseLength + routeLength + schdLength ) - maxLength;


    var NotesLength = 0;
    if ( jQuery('#nadeanMsg' + drugId) && jQuery('#nadeanMsg' + drugId).val() != undefined ) {
      NotesLength += jQuery('#nadean').val().length + 10;
      pharmNotesFields += ' / NADEAN';
    }
    if ( jQuery('#ghb_' + drugId) && jQuery('#ghb_' + drugId).val() ) {
      NotesLength += jQuery('#ghb_' + drugId).val().length + 7;
      pharmNotesFields += ' / GHB';
    }
    if ( jQuery('#csind' + drugId) && jQuery('#csind' + drugId).val() ) {
      NotesLength += jQuery('#csind' + drugId).val().length + 19;
      pharmNotesFields += ' / Rx Indication';
    }
    if ( jQuery('#daily_med_mme' + drugId) && jQuery('#daily_med_mme' + drugId).val() ) {
      NotesLength += jQuery('#daily_med_mme' + drugId).val().length + 20;
      pharmNotesFields += ' / Daily MED/MME';
    }
    if ( jQuery('#duration' + drugId) && jQuery('#duration' + drugId).val() ) {
      NotesLength += jQuery('#duration' + drugId).val().length + 30;
      pharmNotesFields += ' / Duration Override Reason';
    }
    NotesLength += jQuery('#pharmNotes').val().length;
    pharmNotesTooLong = NotesLength - 210;
  }

  var requiredFields = [
    {
      id: '#quan' + drugId,
      name: 'Dose Quantity',
      checkFunction: function(value) {
        return ((key == 'C' || key == 'R') && selectedAction == 'approve') ? true :
          validate.isNotBlank(value) ? ( validate.isPositiveNumber(value, sigFig) && $('#quan' + drugId).val(Number(value)) ) || validate.isNumberRange(value, sigFig) :
          false;
      }
    },
    {
      id: '#unit' + drugId + '_sel',
      name: 'Dose Unit',
      checkFunction: function(value, drugId) {
        return ((key == 'C' || key == 'R') && selectedAction == 'approve') ? true :
          validate.isNotBlank(jQuery('#quan' + drugId).val()) ? validate.isNotBlank(value) :
          false;
      },
      displayId: '#unit' + drugId + "_span"
    },
    {
      id: '#disp' + drugId,
      name: 'Dispense Quantity',
      checkFunction: function(value){return validate.isPositiveNumber(value, sigFig) && $('#disp' + drugId).val(Number(value));}
    },
    {
      id: '#dispunit' + drugId + '_sel',
      name: 'Dispense Unit',
      checkFunction: validate.isNotBlank,
      displayId: '#dispunit' + drugId + "_span"
    },
    {
      id: '#schd' + drugId + '_sel',
      name: jQuery('#action' + drugId + ' option:selected').val() == 'change' ? 'Schedule' : 'Schedule or Note',
      checkFunction: function(value, drugId) {
        if (jQuery('#action' + drugId + ' option:selected').val() == 'change') {
          return validate.isNotBlank(jQuery('#schd' + drugId + '_sel').val());
        } else {
          return validate.isNotBlank(jQuery('#schd' + drugId + '_sel').val()) ||
            validate.isNotBlank(jQuery('#notes' + drugId).val());
        }
      },
      displayId: '#schd' + drugId + "_span"
    },
    {
      id: '#notes' + drugId,
      name: 'Schedule or Note',
      checkFunction: function(value, drugId) {
        return validate.isNotBlank(jQuery('#schd' + drugId + '_sel').val()) ||
          validate.isNotBlank(jQuery('#notes' + drugId).val());
      }
    },
    {
      id: '#ghb_' + drugId,
      input: 'A "medical need for prescribing GHB" (' + ghbMinLength + ' characters minimum)',
      checkFunction: function(value, drugId) {
        var ghbObject = jQuery('#ghb_' + drugId);
        if ( ghbObject == undefined || ghbObject.val() == undefined ) return true;
        return ghbObject.val().length >= ghbMinLength && ghbObject.val().length < 206;
      }
    },
    {
      id: '#notes' + drugId,
      checkOnly: 'Patient Notes too long. (by ' + patNotesToLong + ' characters)',
      checkFunction: function(value, drugId) {
        return patNotesToLong <= 0 || ! has_erx;
      }
    },
    {
      id: '#pharmNotes',
      checkOnly: pharmNotesFields + '  too long. (by ' + pharmNotesTooLong + ' characters)',
      checkFunction: function(value, drugId) {
        return pharmNotesTooLong <= 0 || ! has_erx;
      }
    },
    {
      id: '#indication' + drugId,
      name: 'Antimicrobial Indication',
      hasReqFlag: true,
      checkOnly:  function(drugId){return medIndReq && getWriteCheckbox(drugId).is(':checked');},
      checkFunction: function(value, drugId){return ! medIndReq || validate.isNotBlank(value);},
      displayId: '#indication' + drugId + '_label'
    },
    {
      id: '#duration' + drugId,
      name: 'Duration Override Reason',
      hasReqFlag: true,
      checkOnly:  function(drugId){return durOvrReq && getWriteCheckbox(drugId).is(':checked');},
      checkFunction: function(value, drugId){return ! durOvrReq || validate.isNotBlank(value);},
      displayId: '#duration' + drugId + '_label'
    },
    {
      id: '#daily_med_mme' + drugId,
      name: 'Daily MED/MME',
      hasReqFlag: true,
      checkOnly:  function(drugId){return dailyMedMmeReq && getWriteCheckbox(drugId).is(':checked');},
      checkFunction: function(value, drugId){return ! dailyMedMmeReq || validate.isNotBlank(value);},
      displayId: '#daily_med_mme' + drugId
    },
    {
      id: '#csind' + drugId,
      name: 'Rx Indication',
      hasReqFlag: true,
      checkOnly:  function(drugId){return csIndReq && getWriteCheckbox(drugId).is(':checked');},
      checkFunction: function(value, drugId){return ! csIndReq || validate.isNotBlank(value);},
      displayId: '#csind' + drugId + '_label'
    }
  ];

  var invalidFields = [];
  var invalidInput = [];
  var invalidCheck = [];

  if (forNonERx) {
    for (var i = 0; i < requiredFields.length; i++) {
      var requiredField = requiredFields[i];
      var checkField = jQuery(requiredField.id);
      var supersearchField = jQuery(requiredField.id + 'container');
      var fieldvalue = checkField ? checkField.val() : supersearchField.val();
	  // Following line is for case where fieldvalue is incorrectly set to 0 or '[object Object]' (how?) within superselect dropdown
	  // And to compound this, handle case where fieldvalue is legitimately 0 for non superselect dropdowns
      if ((fieldvalue == 0 && requiredField.displayId != requiredField.id) || fieldvalue == "[object Object]") fieldvalue = '';
      if (checkField.data('req') || checkField.attr('data-req') || supersearchField.attr('data-req')) {
        var fieldDisplay = requiredField.displayId ? jQuery(requiredField.displayId) : checkField;
        if (requiredField.checkFunction(fieldvalue, drugId)) {
          fieldDisplay.removeClass('required_border_thick');
        }
        else {
          if (! requiredField.checkOnly) fieldDisplay.addClass('required_border_thick'); // still need?
          if (requiredField.name) invalidFields.push(requiredField.name);
          if (requiredField.input) invalidInput.push(requiredField.input);
          if (typeof requiredField.checkOnly == "string") {invalidCheck.push(requiredField.checkOnly);}
          else if (typeof requiredField.checkOnly == "function" && requiredField.checkOnly(drugId)) fieldDisplay.addClass('required_border_thick');
        }
      }
    };

    var iconCell = jQuery('#newRxCellicon' + drugId);
    if (invalidFields.length == 0 && invalidInput.length == 0 && invalidCheck.length == 0) {
      delete validationMessages[drugId];
      iconCell.html('');
    }
  }
  else {
    var ePrescribable = !cannotERxDrug(drugId);
    for (var i = 0; i < requiredFields.length; i++) {
      var requiredField = requiredFields[i];
      var checkField = jQuery(requiredField.id);
      if (checkField.length) {
        if ((!requiredField.hasReqFlag && ePrescribable) || checkField.data('req') || checkField.attr('data-req')) {
          var fieldDisplay = requiredField.displayId ? jQuery(requiredField.displayId) : checkField;
          if (requiredField.checkFunction(checkField.val(), drugId)) {
            fieldDisplay.removeClass('required_border_thick');
          }
          else {

            if (! requiredField.checkOnly) fieldDisplay.addClass('required_border_thick');
            if (requiredField.name) invalidFields.push(requiredField.name);
            if (requiredField.input) invalidInput.push(requiredField.input);
            if (typeof requiredField.checkOnly == "string") {invalidCheck.push(requiredField.checkOnly);}
            else if (typeof requiredField.checkOnly == "function" && requiredField.checkOnly(drugId)) fieldDisplay.addClass('required_border_thick');
          }
        }
      }
    }
  }
  var iconCell = jQuery('#newRxCellicon' + drugId);
  if (invalidFields.length == 0 && invalidInput.length == 0 && invalidCheck.length == 0) {
    delete validationMessages[drugId];
    iconCell.html('');
  }
  else {
    var msgParts = [];
    if (invalidFields.length > 0) {
      msgParts.push(
          '   Valid ' + joinWithCommas(unique(invalidFields))
        + (invalidFields.length > 1 ? ' are ' : ' is ')
        + 'required for ' + (forNonERx ? '' : 'e-') + 'Prescribing.' + "\n"
      );
    }
    for (var i = 0; i < invalidInput.length; i++) {
      msgParts.push('   ' + invalidInput[i] + ' is required for ePrescribing.' + "\n");
    }
    for (var i = 0; i < invalidCheck.length; i++) {
      msgParts.push('   ' + invalidCheck[i] + ' for ePrescribing.' + "\n");
    }
    var validationMessage = msgParts.join("\n");
    if (msgParts.length > 0) {
      validationMessages[drugId] = validationMessage;
    }
    iconCell.html('<a href="#" onclick="changeTab(\'' + drugIdTabs[drugId]+ '\')"><img src="/rmi/images/error1.gif" style="border:none" title="'+ validationMessage + '"></a>');
  }
}

function clearRequired(drugId) {
  var requiredFields = [
    '#quan' + drugId,
    '#unit' + drugId + '_span',
    '#disp' + drugId,
    '#dispunit' + drugId + '_span',
    '#schd' + drugId + '_span',
    '#notes' + drugId,
    '#ghb_' + drugId,
    '#indication' + drugId + '_wrapper',
    '#duration' + drugId + '_wrapper',
    '#daily_med_mme' + drugId,
    '#csind' + drugId + '_wrapper',
  ];

  jQuery('#newRxCellicon' + drugId).html('');
  for (var i = 0; i < requiredFields.length; i++) {
    jQuery(requiredFields[i]).removeClass('required_border_thick');
  }
  delete validationMessages[drugId];
}

function cannotERxDrug(drugId) {
  if (drugId.match(/^nonmedical/)) {
    return true;
  }

  if ( can_erx && has_epcs && can_epcs ) {
    return false;
  }

  var deaSchedule = jQuery('#dea_schedule' + drugId);
  if (deaSchedule.val() > 0) {
    return true;
  }
  return false;
}

function getDrugName(drugId) {
  var searchNdc = jQuery('#ndc' + drugId);
  var dataText = jQuery('#drugData' + drugId).text();
  var rxText = (searchNdc.length ? searchNdc.val() :
               (jQuery('#link' + drugId).text() + (dataText ? ' :' + dataText : '')));
  return rxText;
}

function joinWithCommas(list) {
  tempList = list.slice(0);
  if (tempList.length == 0) {
    return '';
  }
  if (tempList.length == 1) {
    return tempList[0];
  }
  var last = tempList.pop();
  var rest = tempList.join(', ');
  return rest + ' and ' + last;
}

function unique(list) {
  var uniqueItems = {};
  for (var i = 0; i < list.length; i++) {
    uniqueItems[list[i]] = 1;
  };
  var uniqueList = [];
  for (var item in uniqueItems) {
    uniqueList.push(item);
  }
  return uniqueList;
}

// Function: searchResultDisplay
//
//   Create the dropdown content of medication selections
//
//   The content of the 'this' object is the information generated by IBEX::drug::Rx::TabDisplay
//
function searchResultDisplay() {
  var $this = jQuery(this);

  if (!$this.attr('searchList')) {
    // no object to work with
    return;
  }

  var id = $this.attr('id');
  var searchId = id.substr(11); // remove the 'search_list' prefix
  if ($this.data("SuperSearch")) {
    // the supersearch display was built. but reverts to the initial definitions
    // update the EPCS info again.
    if ( can_erx && has_epcs ) {
      // the hidden items that were created still exist
      // re-do the icon updating.
      var searchList = jQuery.parseJSON($this.attr('searchList'));
      var epcsId = '';
      for (var e in searchList) {
        var item = searchList[e];
        var rowNdc = item.ndc;
        epcsId = searchId + '-' + rowNdc;
        // mark the epcsId for updating
        epcs_drugIdNdc[epcsId] = undefined;
      }
      if ( epcsId ) {
        var timer = setInterval( function(){
          if ( jQuery('#dea_schedule' + epcsId).val() != undefined ) {
            updateEpcsDrugPermissions();
            clearInterval(timer);
          }
        }, 200);
      }
    }
    return;
  }

  if (typeof SuperSearch == "undefined") {
    loadJS('javascript/super_search.js');
  }

  var hiddens = {};
  hiddens['multum' + searchId] = 'multum';

  var searchList = jQuery.parseJSON($this.attr('searchList'));
  var searchWidth = $this.width() + jQuery('span[id^="icons"]').width();

  // create the action that occurs when the entry being created is actually selected
  // when eRx is enabled, the icons of the selected drug are assigned to the icons displayed for the row
  // when EPCS is enabled, the Drug Permissions Icon replaces the icon for the prescription and.
  var searcher = new SuperSearch(
    $this.get(0),
    { cacheResults: true,
      hidden: hiddens,
      minWidth: searchWidth,
      resultsClass: 'nowrap',
      resultsOnly: true,
      searchAll: true,
      searchList: searchList,
      prefixClass: 'left',
      prefixField: 'epcs',
      severeClass: 'nowrap right',
      severeField: 'icons',
      open: updateEpcsDrugPermissions
    },
    function(event, ui) {
      var item = ui.item;
      jQuery('#newRxCell' + searchId).text(item.label);
      var $icons = jQuery(item.icons);
      if (has_erx) {
        var selNdc = item.ndc;
        var selErxNdc = item.erx_ndc;
        if (can_erx && has_epcs) {
          var selId = searchId + '-' + selNdc;
          // update the row checkbox/ndc/dea_schedule and epcs/printer icons to match the selection

          epcs_drugIdOrderable[searchId] = epcs_drugIdOrderable[selId];
          epcs_drugIdPrint[searchId] = epcs_drugIdPrint[selId];
          epcs_drugIdNdc[searchId] = epcs_drugIdNdc[selId];
          var checkbox = jQuery('#w' + searchId);
          if ( erx_only && ! epcs_drugIdOrderable[selId] ) {
            if ( checkbox.checked ) checkbox.click;
          }
          var checkbox = jQuery('#w' + searchId);
          checkbox.attr("disabled", ( epcs_drugIdOrderable[selId] || checkbox.is(":checked") ? false : true ) );
          jQuery('#ndc' + searchId).val( jQuery('#ndc' + selId).val() );
          jQuery('#erx_ndc' + searchId).val( jQuery('#erx_ndc' + selId).val() );
          jQuery('#erx_rcopia' + searchId).val( jQuery('#erx_rcopia' + selId).val() );
          jQuery('#dea_schedule' + searchId).val( jQuery('dea_schedule' + selId).val() );
          document.getElementById('epcs_icon' + searchId).src = epcs_drugIdIcon[selId];
          document.getElementById('epcs_icon' + searchId).title = epcs_drugIdTitle[selId];
          document.getElementById('print' + searchId).style.visibility = epcs_drugIdPrint[selId] ? 'visible' : 'hidden';
          jQuery('#epcs_print' + searchId).val(epcs_drugIdPrint[selId] ? '1' : '0');
          // update the selected row if one exists
          if ( document.getElementById('newRxCell_epcs_icon' + searchId ) ) {
            document.getElementById('newRxCell_epcs_icon' + searchId).src = epcs_drugIdIcon[selId];
            document.getElementById('newRxCell_epcs_icon' + searchId).title = epcs_drugIdTitle[selId];
            document.getElementById('newRxCell_print' + searchId).style.visibility = epcs_drugIdPrint[selId] ? 'visible' : 'hidden';
            var orderable = epcs_drugIdOrderable[selId] || epcs_drugIdPrint[selId];;
            document.getElementById('newRxCell_status_' + searchId).style.backgroundColor = orderable ? '' : '#dd0000';
          }
        }

        var covMap = getCoverageMapping();
        if (covMap[selErxNdc]) {
          // show the PulseCheck Formulary icons and the new e-Rx Coverage icon
          $icons.find('span[name="cov' + selErxNdc + '"]').replaceWith(covMap[selErxNdc]);
          jQuery('#icons' + searchId).html($icons);
          autoAlts($this.closest('tr').find('input[name="w"]'));
        }
        else {
          // show the PulseCheck Formulary icons
          jQuery('#icons' + searchId).html($icons);
          // Adjust the Eligibility Coverage icon
          jQuery('#icons' + searchId)
            .find('span[name^="cov"]').attr('title', 'Unknown')
              .find('img').attr('src', '/rmi/images/rx_unknown.png').end()
              .contents()
                .filter(function() {
                  return this.nodeType == 3; //Node.TEXT_NODE
                }).remove();
        }
      }
      else {
        jQuery('#icons' + searchId).html($icons);
      }
      $this.data('SuperSearch').updateHidden(event, ui);
      jQuery('span[name="dosing' + searchId + '"]').attr('multum', jQuery('#multum' + searchId).val());
      jQuery('#route' + searchId).val(item.route_id || item.route);
      jQuery('#rteId' + searchId).val(item.route_id || item.route);
      jQuery('#multum' + searchId).val(item.multum);
      jQuery('#dea_schedule' + searchId).val(item.dea_schedule);
      jQuery('#ndc' + searchId).val(item.ndc);
      jQuery('#name' + searchId).val(item.name);
      $('#drug_description' + searchId).val(item.name);

      var checkbox = jQuery('#w' + searchId);
      if (checkbox.is(":checked") && can_epcs && has_epcs && can_erx && !epcs_drugIdOrderable[searchId] && !epcs_drugIdPrint[searchId] ) {
        checkbox.click();
        checkbox.attr('disabled', true);
      }
      else {
        checkbox.attr('disabled', false);
      }
    }
  );

  if (has_erx) {
    // creeate an event handler that can be used to update the icons
    $this.on("autocompletesearch.cov", function(event, ui) {
      var covMap = getCoverageMapping();
      for (var e in searchList) {
        var item = searchList[e];
        var covNdc = item.erx_ndc;
        if (covNdc && covMap[covNdc]) {
          item.icons = jQuery('<span>' + item.icons + '</span>')
            .find('span[name="cov' + covNdc + '"]')
             .replaceWith(covMap[covNdc].clone())
            .end()
          .html();
        }
      }
      searcher.searchList(searchList);
    })
    .on("autocompleteopen.cov", function(event, ui) {
      handleUnknownCoverage();
    });

    // update the EPCS Drug Permission icons
    if ( can_erx && has_epcs ) {
      var epcsId = '';
      for (var e in searchList) {
        var item = searchList[e];
        var rowNdc = item.ndc;
        var erxNdc = item.erx_ndc;
        epcsId = searchId + '-' + rowNdc;
        // Create the dea_schedule/ndc element for this selection
        $('<input>').attr({
          type: 'hidden',
          id: 'dea_schedule' + epcsId,
          value: item.dea_schedule
        }).appendTo('form').end().html();
        $('<input>').attr({
          type: 'hidden',
          id: 'ndc' + epcsId,
          value: rowNdc
        }).appendTo('form').end().html();
        $('<input>').attr({
          type: 'hidden',
          id: 'erx_ndc' + epcsId,
          value: erxNdc
        }).appendTo('form').end().html();
        // $('<input>').attr({
        //   type: 'hidden',
        //   id: 'erx_rcopia' + epcsId,
        //   value: ''
        // }).appendTo('form').end().html();

        // add the epcsId to the list of icons to be updated
        if ( epcs_drugIdNdc[epcsId] == undefined ) {
          epcs_drugIds.push(epcsId);
        }
        else {
          epcs_drugIdNdc[epcsId] = undefined;
        }
      }
      if ( epcsId ) {
        var timer = setInterval( function(){
          if ( jQuery('#dea_schedule' + epcsId).val() != undefined ) {
            updateEpcsDrugPermissions();
            clearInterval(timer);
          }
        }, 200);
        if (erx_only) checkErxOnlyOK();
      }
    }
  }
}

function setDrugInfo(index, value) {
  drugInfo[index] = value;
}

function setAllergies(index, value) {
  allergies[index] = value;
}

function setInteractions(index, value) {
  interactions[index] = value;
}

function markForQL() {
  var $this = jQuery(this);
  var drugId = this.id.substr(3);
  var $cbx = jQuery('#aql' + drugId);
  $cbx.click();
  if ($cbx.prop('checked')) {
    aqlCount++;
    $this.attr({src: '/rmi/images/fav_on.png', title: 'Cancel add to quick list.'});

    if (this.id != 'favnonmedical') {
      chooseQL($this, drugId);
    }
  }
  else {
    aqlCount--;
    $this.attr({src: '/rmi/images/fav_off.png', title: 'Click to add to quick list.'})
  }
}

function chooseQL($icon, drugId) {
  var $cat = jQuery('#cat' + drugId);
  var cat = $cat.val();
  jQuery('#cat_disp' + drugId).val("Other");
  $cat.val("000");
  for(var x in catList) {
    var catListId = catList[x].id;
    if (catListId == cat) {
      jQuery('#cat_disp' + drugId).val(catList[x].label);
      $cat.val(catListId);
      break;
    }
  }
  jQuery('#aql_dialog' + drugId).dialog({
    draggable: false,
    resizable: false,
    title: 'Category',
    height: 400,
    width: 450,
    open: function(event, ui) {
      var $dialog = jQuery(this);
      jQuery('#fixed_content').on('mousedown.closeQLCat scroll.closeQLCat', function(e) {
        // Close when user clicks elsewhere
        if($dialog.dialog('isOpen') && !jQuery.contains($dialog.dialog('widget')[0], e.target)){
          $dialog.dialog('close');
        }
      });
      $('[aria-describedby="aql_dialog' + drugId + '"] .ui-button-icon-primary.ui-icon.ui-icon-closethick').css({top: 0, left: 0})
    },
    focus: function(event, ui) {},//don't focus
    position: {
      my: 'left top',
      at: 'right bottom',
      of: $icon,
      within: '#fixed_content'
    }
  });

  var hid = {};
  hid['cat' + drugId] = 'id';
  new SuperSearch(document.getElementById('cat_disp' + drugId), {
    cacheResults: true,
    hidden: hid,
    minLength: 0,
    resultsClass: 'nowrap',
    resultsOnly: true,
    searchAll: true,
    searchList: catList,
    onPlace: function(searcher) {
      searcher.$widget.css({height: 300})
    },
  });
}

function searchFocus(e) {
  if (e.target == this) {
    jQuery(this).find('input:visible').focus();
  }
}

// Increments the counter as new search results are added to the table.
// Pre-incrments so that the current value of the counter matches the item most recently added to the table.
function getSearchId() {
  return 'SR' + ++searchCount;
}

// Retrieves the current value of the counter.
// Should be used by functions external to this file (e.g., autoAltSearch in eligibility.js) that need to read the current value without incrementing it (which is getSearchId's job).
function retrieveCurrentSearchId() {
  return 'SR' + searchCount;
}

function handleSearchResults(rxFormId) {
  enableForm(rxFormId);
  var searchId = getSearchId();
  var drugId = searchId + '-' + currentTabNum; //append the tab number

  jQuery('tbody[name="searchBody"], #qlTab' + currentTabNum + 'Body').children()
    .find('[id*="SR"], [name*="SR"]')
      .each(function() {
        // only update the info if this is the new entry
        var searchReg = /SR-/;
        if ( ! this.id.match(searchReg) ) {
          return;
        }

        this.id = this.id.replace(searchReg, searchId + '-');

        var $this = jQuery(this);

        if (/^searchOverride/.test(this.id)) {
          overrideSearchId = this.id.substring(14, this.id.length);
        }
        if (/^int_/.test(this.id)) {
          $this.val($this.attr('int_type') + ',' + searchId + '-' + currentTabNum + ',' + $this.attr('dnum'));
        }
        var attrs = {select:drugId};
        var name = $this.attr('name');
        if (name) {
          if (name == "w") {
            $this.val(drugId);
          }
          else {
            attrs.name = name.replace(searchReg, searchId + '-');
          }
        }

        var tempId = $this.attr('drugId');
        if (tempId) {
          $this.attr('drugId', tempId.replace(searchReg, searchId + '-'));
        }
        $this.attr(attrs);
      })
    .end()
    .find('.drug_interaction, .allergy_interaction')
      .attr('select', drugId)
    .end()
    .find('input[name="intersSO"]')
      .attr('name', 'inters' + drugId)
    .end()
    .not('[type="checkbox"], [name*="SR"]')
      .each(function() {
        var $this = jQuery(this);
        var name = $this.attr('name');
        if (!name) {
          return true;
        }
        $this.attr('name', name + drugId);
      });
  jQuery('#search_list' + drugId).adjustSize();

  //set the inputs to include the searchId
  jQuery('#unit_td').attr('id', 'unit' + drugId + '_td');
  jQuery('#schd_td').attr('id', 'schd' + drugId + '_td');

  epcs_drugIds.push(drugId);
  setDropdowns([{id: drugId}]);
  prepDialogs();

  if (jQuery('#search_list' + drugId).val() == "") {
    jQuery('#search_list' + drugId).val( "No Dispensable drugs for '" + jQuery('#search_name' + drugId).val() + "'" ).adjustSize();
    jQuery('#w' + drugId).prop("checked", false).attr("disabled", true);
    var epcs_icon = document.getElementById('epcs_icon' + drugId);
    epcs_icon.src = epcs_drugIdIcon[drugId] = '/rmi/images/erx_no.png';
    epcs_icon.title = epcs_drugIdTitle[drugId] = "No Dispensable drugs";
    epcs_icon.style.height = '20px';
    epcs_icon.style.width = '20px';
  }
  else {
    jQuery('#search_list' + drugId).adjustSize();
    jQuery('#indication' + drugId).data('req', (jQuery('#indication' + drugId + "container").data('req') || jQuery('#indication' + drugId + "container").attr('data-req')));
    jQuery('#duration' + drugId).data('req', (jQuery('#duration' + drugId + "container").data('req') || jQuery('#duration' + drugId + "container").attr('data-req')));

    // setTimeout allow dropdowns to finish rendering in DOM
    setTimeout(
      function () {
         jQuery('#w' + drugId).click();
         updateEpcsDrugPermissions();
       }, 0
    )
  }
}

function showProcessing() {
  loadJS("javascript/popup_iframe.js");
  var coverRX = new popup({
    id: 'coverRX',
    size: POPUP_MINIMUM,
    coverHeader: true,
    noClose: true,
    content: '<div class="centered">Processing Rx. Do not reload the page.<br><br><img src="/rmi/images/wait.gif"></div>',
    parent: 'fixed_content'
  });
  return coverRX;
}

function hideProcessing() {
  var $coverRX = jQuery('#coverRX');
  $coverRX.get(0).close();
  $coverRX.remove();
}

function displaySearchAll(drug_id) {
  // display the Search All input super search
  rxChange_ChangeRowID = drug_id;
  // clear out old form values 
  rxchangeReqInit();
  $('#rxModalContainer').show();
}

function rxchangeReqInit() {
  var $this = jQuery(this);
  var searchId = $this.attr('id');

  if(searchId.match(/^rxchangerequest/)){
    searchId = searchId.substring(15, searchId.length - 1); // remove the 'rxchangerequest' prefix and tailing 'N' or 'O'
  }

  $('#quan' + searchId).val('').trigger( "change" );
  $('#unit' + searchId + '_sel').val('').trigger( "change" ); // Sets the unit description seen by the user to ''
  $('#unit' + searchId).val('').trigger( "change" ); // Sets the unit code tied to the description to ''
  $('#schd' + searchId + '_sel').val('').trigger( "change" ); // Sets the schedule description seen by the user to ''
  $('#schd' + searchId).val('').trigger( "change" ); // Sets the schedule code tied to the description to ''
  $('#disp' + searchId).val('').trigger( "change" );
  $('#dispunit' + searchId + '_sel').val('').trigger( "change" ); // Sets the dispense unit description seen by the user to ''
  $('#dispunit' + searchId).val('').trigger( "change" ); // Sets the dispense unit code tied to the description to ''
  $('#refills' + searchId).val('0').trigger( "change" );
  $('#noteIcon' + searchId).attr('title','').trigger( "change" );
  $('#notes' + searchId).empty().trigger( "change" );

  //O - original pharmacy requested
  if ($('#rxchangerequest' + searchId + 'O').is(':checked')) {
    $('#rxselect' + searchId).prop('disabled', false);
    $('#searchlink' + searchId).prop('disabled', true);
    $('#searchlink' + searchId).css({"text-decoration":"none",'cursor':'default','color':'black'});
    $('#search_list' + searchId).prop('disabled', true);
    $('#ssDiv' + searchId).hide();
    $('#rxselect' + searchId).show();
    $('#rxchange_dosing' + searchId).hide();
    
    $('div[name="overrides_ord_' + searchId + '"]').hide();
    $('div[name="overrides_req_' + searchId + '"]').show();
    $('div[name="overrides_chg_' + searchId + '"]').hide();
    $('#currSel' + searchId).val('req');
  } else { //N - a new med from Seach All
    $('#rxselect' + searchId).prop('disabled', true);
    $('#searchlink' + searchId).prop('disabled', false);
    $('#searchlink' + searchId).css({"text-decoration":"underline",'cursor':'pointer','color':'blue'});
    $('#search_list' + searchId).prop('disabled', false);

    $('#rxselect' + searchId).hide();
    $('#ssDiv' + searchId).show();

    if (jQuery('#search_list' + searchId).val()) {
      $('#rxchange_dosing' + searchId).show();
      $('div[name="overrides_chg_' + searchId + '"]').show();
    } else {
      $('div[name="overrides_chg_' + searchId + '"]').hide();
    }
    $('div[name="overrides_ord_' + searchId + '"]').hide();
    $('div[name="overrides_req_' + searchId + '"]').hide();
    $('#currSel' + searchId).val('chg');
  }
}

function clearNote() {
  var $this = jQuery(this);
  var id = $this.attr('id');
  var searchId = id.substring(4, id.length); // removd 'quan'

  $('#noteIcon' + searchId).attr('title','').trigger( "change" );
  $('#noteIcon' + searchId).addClass('note-blank').removeClass('note-temp');
  $('#notes' + searchId).empty().trigger( "change" );
}

function closeModal() {
  $('#rxModalContainer').hide();  //hide Search All modal
}

function checkEpcsDrugRcopiaID(checkDrugId, checkNdc) {
  if (pharmacyRcopiaID && checkNdc.length && (pharmacyRcopiaID || providerState)) {
      $.ajax({
        method: "POST",
        url: '/pcng/api/erx/check-epcs-state-drug-permission',
        contentType: 'application/json',
        data: JSON.stringify({
          ndcs: checkNdc,
          pharmacy:{'rcopiaId':pharmacyRcopiaID},
          providerState: providerState
        })
      })
      .done(function(data) {
        ajaxJsonHandler(data);
        if (handleEpcsDrugPermissions(data, checkDrugId) == 0) {
          epcs_server_failure = 1;
        }

        var permissions = data.Response.StateEpcsDrugPermissionsList.StateEpcsDrugPermission;
        if (!(permissions instanceof Array)) {
          permissions = [permissions];
        }
        var erx_rcopia = $.grep(permissions, function(v) {
            return v.Drug.NDCID === checkNdc;
        });

        if (erx_rcopia.length) {
          jQuery('#erx_rcopia' + checkDrugId).val(erx_rcopia[0].Drug.RcopiaID);
        } else {
          //sent ndc 00074304113 return ndc 00074304153 for example
          jQuery('#erx_rcopia' + checkDrugId).val(permissions[0].Drug.RcopiaID);
        }
      });
  }
  else if (checkDrugId.length > 0) {
    handleEpcsStatusUpdates(checkDrugIds);
  }
  return true;
}

function isEmpty(obj) {
    for(var key in obj) {
        if(obj.hasOwnProperty(key))
            return false;
    }
    return true;
}

