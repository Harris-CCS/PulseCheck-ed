loadJS('client07.js');

var ELIG_POPUP_ID = 'eligibilityPopup',
    ALT_POPUP_ID = 'altsPopup',
    insConflictData = {};

var can_erx = can_erx || false;

jQuery(document).ready(function() {
  jQuery('body')
    .on('mouseover.ttWrapper', 'span[name^="cov"]', ttWrapper)
    .on('click.makeqtip', 'input[name="w"]', function() { if (!/nonmedical/.test(this.value)) { autoAlts(jQuery(this)); } });
});

function autoAlts($cbx) {
  if ($cbx.prop('checked')) {
    var $frm = $cbx.closest('tr').find('span[name^="cov"]');
    showAlternatives(jQuery('<span>' + $frm.attr('tooltip') + '</span>').find('a.link').attr('ndc'), $frm);
  }
}

function getEligibility(insCheckId) {
  // we possibly didn't register the patient with DrFirst, so we'll
  // have to send the patient, if we didn't
  var addressExists = false;
  if (currentPatient.RCOPIA && currentPatient['PAT.EPCS_ADDR_OK'] == 'Y') {
    _sendEligibilityRequest(insCheckId);
    addressExists = true;
  }
  else {
    if ( currentPatient['PAT.EPCS_ADDR_OK'] != 'Y' && currentPatient['ADR.ADDR1'] && currentPatient['ADR.CITY'] && currentPatient['ADR.STATE'] ) {
      addressExists = true;
    }
    sendPatient(function(){_sendEligibilityRequest(insCheckId)});
  }
  jQuery('body').trigger( 'demographic_initEpcsDrugPermissions', [addressExists] );
}

function _sendEligibilityRequest(insCheckId) {
  var indicator = {actions:[{action:'update',id:'demographics_indicator'}]};
  jQuery('#demographics_indicator').attr('src', 'rmi/images/progress_indicator.gif');
  sendRequest('ibex0a.ibx?p=' + currentPatient.IBEX + '&command=update_eligibility', {
    handler: function(data) { handleEligibilityData(data, insCheckId) },
    type: 'json',
    indicator: indicator
  });
}

function handleEligibilityData(data, insCheckId) {
  var $demoIndicator = jQuery('#demographics_indicator');
  insConflictData = {};
  if (data.Status != 'ok') {
    var error = 'No response from server';
    if (data.Status == 'error') {
      error = data.Error.Text;
    }
		if ( can_erx ) {
			can_erx = false;
			$('input[name=send_to][value=print]').prop('checked', true);
			$('input[name=send_to]').attr('disabled',true);
		}
		if ( erx_only) {
			disableForm(rxFormId);
		}
		alert ( error );
    $demoIndicator
      .before('<span style="padding-right:5px;">' + error + '</span>')
      .attr('src', '/rmi/images/unable_to_check.png');
    return;
  }

	if ( ! currentPatient.RCOPIA && data.Patient ) {
		currentPatient.RCOPIA = data.Patient.RcopiaID;
    jQuery('body').trigger('demographic_initEpcsDrugPermissions', [true]);
	}

  var active = 0;
  if (data.InsuranceList) {
    var insurance = data.InsuranceList.Insurance,
        tempIns;

    for (var i = 0; i < insurance.length; i++) {
      var insuranceData = insurance[i];
      if (!insuranceData.EligibilityStatusActive) {
        continue;
      }
      active++;
      var isPatIns = /\S/.test(insCheckId) && insuranceData.CheckID == insCheckId;
      if (isPatIns || active == 1) {
        tempIns = insuranceData;
      }
      insConflictData[insuranceData.CheckID] = insuranceData.PatientDataConflict == "y";
    }

    if (active > 0) {
      if (tempIns.CheckID != currentPatient.insurance) {
        if (active == 1) {// we only have one insurance, so set that value
          sendRequest('ibex45.ibx?pbm_update=1&ibex=' + currentPatient.IBEX + "&insurance=" + tempIns.CheckID, {type: ''});
        }
        resetInsurance(tempIns.CheckID);
      }
      updateDemoLink((tempIns.PatientDataConflict != "y"), insurance, tempIns.CheckID, makePlanName(tempIns));
    }
  }
  if (active == 0) {
    $demoIndicator.before('No Information returned').hide();
    markAllUnknown();
  }
}

function updateDemoLink(noConflict, insurance, insId, insName) {
  if (noConflict !== undefined) {
    var imgSrc = "/rmi/images/unknown.png",
        imgTitle = "Demographic Discrepancy";

    if (noConflict) {
      imgSrc = "/rmi/images/drc_passed.png";
      imgTitle = "Demographics matched";
    }
    jQuery('#demographics_indicator').attr({src: imgSrc, title: imgTitle});
  }
  jQuery('#erx_demo_link')
    .text(insName)
    .off('click.sEP')
    .on('click.sEP', function() {
      showEligibilityPopup(insurance, insId);
    });
}

function useInsuranceData(insuranceData, $popup) {
  var patient = insuranceData.Patient;
  var $popupContents = $popup.contents();
  var rowCount = 0;
  var noConflict = true;
  for (var e in patient) {
    var $row = $popupContents.find('#row' + e);
    if ($row.length) {
      rowCount++;
      var pbmVal = patient[e];
      $row.find('td:nth-child(4)').text(pbmVal);
      var $pcCol = $row.find('td:nth-child(2)');
      if ((e == 'MiddleName' || e == 'Suffix') && pbmVal.toLowerCase() != $pcCol.text().toLowerCase()) {
        noConflict = false;
        var $button = jQuery('<button>')
          .attr('type', 'button')
          .click({pbmVal: pbmVal, pcCol: $pcCol, hidden: $row.find('input')}, function(event) {
            var newVal = event.data.pbmVal;
            event.data.pcCol.text(newVal);
            event.data.hidden.val(newVal).attr('changed', true);//mark it as dirty
          })
          .html('&larr;');
        $row.find('td:nth-child(3)').html($button);
      }
    }
  }

  //hide or show the third td/th based on the match
  $popupContents.find('tr :nth-child(3):not(input)').toggle(!noConflict);

  var eligibility = insuranceData.EligibilityStatusActive;
  var $pharmTd = jQuery('<td id="benefits" rowspan="' + rowCount + '">'
    + coverageText('Retail', eligibility.PharmacyBenefitRetail)
    + coverageText('Mail', eligibility.PharmacyBenefitMailOrder)
    + coverageText('Specialty', eligibility.PharmacyBenefitSpecialty)
    + coverageText('Long Term Care', eligibility.PharmacyBenefitLTC)
    + '</td>'
  )
  .css({
    'vertical-align': 'top',
    background: 'transparent !important'
  })
  .on('mouseenter mouseleave', function(event) {
    event.stopImmediatePropagation();
  });

  $popupContents.find('#benefits').replaceWith($pharmTd);
}

function coverageText(label, coverage) {
  var hasCoverage = '';
  if (coverage) {
    var stat = coverage.CoverageStatus.replace(/_/, " ");//make not_covered into covered
    hasCoverage = stat.charAt(0).toUpperCase() + stat.slice(1);
  }
  return '<div class="nowrap centered" style="border-bottom:1px solid #3B516C;"><div class="th">' + label + ':</div> ' + hasCoverage + '</div>';
}

function showEligibilityPopup(insurance, insCheckId) {
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }

  var url = 'ibex0b.ibx?p=' + currentPatient['IBEX'];
  var eligPopup = popup({
    animated : true,
    url  : url,
    id   : ELIG_POPUP_ID,
    size : POPUP_MINIMUM
  });

  jQuery(eligPopup).load(function() {
    var $this = jQuery(this);
    var insuranceList = [];
    for (var i = 0; i < insurance.length; i++) {
      var insuranceData = insurance[i];
      if (!insuranceData.EligibilityStatusActive) {
        continue;
      }
      var id = 'ins' + i;
      insuranceList.push(
        '<input type="radio" id="' + id + '" name="insurance" value="' + insuranceData.CheckID + '">' +
        '<label for="' + id + '">' + makePlanName(insuranceData) + '</label>'
      );
    }

    var $contents = $this.contents();
    $contents
      .find('#insuranceList')
        .html(insuranceList.join(''))
      .end()
      .find('#demo_form')
        .submit(function(event) {
          event.preventDefault();
          updatePage($contents, insurance);
          eligPopup.close();
        })
        .on('mouseenter mouseleave', 'tbody > tr', function() {
          jQuery(this).toggleClass('urgency_highlight');
        })
        .on('click.newIns', 'input[type="radio"]', function() {
          $contents.find('button').remove();
          jQuery(this).prop('checked', true);
          useInsuranceData(findInsurance(insurance, jQuery(this).val()), $this);
          eligPopup.resize();
        })
        .find('tr:even').addClass('data_row0').end()
        .find('tr:odd').addClass('data_row1').end()
        .find('input[name="insurance"][value="' + insCheckId + '"]').click().end()
      .end();
  });
}

function makePlanName(insurance) {
  var insName = (insurance.PlanName ? insurance.PlanName + ' / ' : '') + insurance.PbmName;
  return insName;
}

function findInsurance(insurance, insCheckId) {
  for (var i = 0; i < insurance.length; i++) {
    var insuranceData = insurance[i];
    if (insuranceData.CheckID == insCheckId) {
      return insuranceData;
    }
  }
  return {};
}

var allNdcs = [];
function findCoverage(ndcList, doNotAddToList) {
	if ( ! currentPatient["RCOPIA"] ) {
		var now = new Date().getTime();
		sendRequest('ibex0a.ibx?p=' + currentPatient['IBEX'] + '&command=send_patient&time=' + now,  {
			handler: function(data) {
				ajaxJsonHandler(data);
				if ( data.PatientList && data.PatientList.Patient && data.PatientList.Patient.RcopiaID ) {
					currentPatient.RCOPIA = data.PatientList.Patient.RcopiaID;
          jQuery('body').trigger('demographic_initEpcsDrugPermissions', [true]);
				}
				else {
					can_erx = false;
					$('input[name=send_to][value=print]').prop('checked', true);
					$('input[name=send_to]').attr('disabled',true);
					alert ( "Patient ID for e-Rx submits cannot be acquired.\nVerify Patient information and try again later.\nContact your administrator if this continues.");
					jQuery('body').trigger( 'eligibility_initEpcsDrugPermissions', [] );
				}
			},
			type: 'json'
		});
	}

  if (!ndcList.length) {
    return;
  }
  var ndcs = "";
  for (var i=0; i < ndcList.length; i++) {
    var ndc = ndcList[i];
    if (coverageMapping[ndc] !== undefined && coverageMapping[ndc]) {
      var $covDisp = jQuery('span[name="cov' + ndc + '"]').replaceWith(coverageMapping[ndc].clone(true,true));
      continue;
    }
    allNdcs.push(ndc);
    ndcs += '&ndc=' + ndc;
  }
  if (currentPatient.insurance && ndcs.length) {
    sendRequest('ibex0a.ibx?p=' + currentPatient.IBEX + '&command=check_drug_formulary' + ndcs + "&insurance=" + currentPatient.insurance, {
      handler : function(data) {
        displayCoverage(data);
      },
      type : 'json'
    });
  }
  else if (!currentPatient.insurance) {
    markAllUnknown();
  }
  return;
}

function autoAltSearch(tabNum) {
  if (typeof currentTabNum != 'undefined' && currentTabNum == tabNum) {//autoselect on a search/alternative
    var searchId = retrieveCurrentSearchId() + '-' + tabNum;
    autoAlts(jQuery('#w' + searchId));
  }
}

var coverageMapping = {};
function displayCoverage(data, listName) {
  if (!listName) {
    listName = 'Reaction';
  }
  if (data.Status == 'error') {
    jQuery('span[name^="cov"]').attr('tooltip', data.Error.Text);
    return;
  }
  else if (!data[listName + 'List']) {
    return;
  }

  var reactions = data[listName + 'List'][listName];
  loop: for (var e in reactions) {
    var cov = [];
    var imgSrc = '';
    var drugInfo = reactions[e].IndexDrug ? reactions[e].IndexDrug : reactions[e];
    var ndcToUse = (drugInfo.PC_NDCID || drugInfo.NDCID);
    if (!ndcToUse) {
      continue;
    }
    var formularyInfo = [''];
    var coverageFactors = 0;
    for (var w in reactions[e].WarningList.Warning) {
      var warn = reactions[e].WarningList.Warning[w];

      // Make the tooltop, which should be the WarningText or WarningUrl
      var display = warn.WarningText;
      //check for a very specific message that we are aware of that will not make any sense to users and treat it as if we didn't get a response
      if (display == "Error: Invalid Index Drug ID") {
        continue loop;
      }
      if (!display) {
        display = '<a href="'+warn.WarningUrl+'" target="_blank">' + warn.WarningUrl + '</a>';
      }

      var code = warn.WarningCode;
      // These codes should be mutually exclusive
      // don't display the NF or ER
      if (code == 'F' || /^P\d+$/.test(code)) {
        formularyInfo[0] = code;
        imgSrc = '/rmi/images/rx_yes.png';
      }
      else if (code == 'NR' || code == 'NF') {
        if (code == 'NR') {
          formularyInfo[0] = code;
        }
        imgSrc = '/rmi/images/rx_no.png';
        cov.push('<a class="link" ndc="' + drugInfo.NDCID +'" href="#">Search for alternatives</a>');
      }
      else if (code == 'ER') {
        imgSrc = '/rmi/images/rx_error.png';
      }
      else if (code == 'U') {
        formularyInfo[0] = code;
        imgSrc = '/rmi/images/rx_unknown.png';
      }
      // Set a flag if coverage factors exist
      if (!coverageFactors) {
	      if (code == 'DE' || code == 'TM' || code == 'AL' || code == 'GL' || code == 'QL' || code == 'PA' || code == 'SM' || code == 'ST' || code == /^RD-.+/.test(code) || /^RS-.+/.test(code) || code == 'MN') {
	      	coverageFactors = 1;
	      }
	    }
      cov.push('<label class="top bold">' + code + ' - </label>' + display);
    }
    if (reactions[e].CoPayList) {
      var coPayCodes = {};
      for (var cp in reactions[e].CoPayList.CoPay) {
        cov.push('<label class="bold">Co-pay - </label>' + reactions[e].CoPayList.CoPay[cp].CoPayDescription);
        cov.push('<label class="bold">Co-pay Note - </label>' + reactions[e].CoPayList.CoPay[cp].CoPayNote);
        coPayCodes[reactions[e].CoPayList.CoPay[cp].PharmacyType] = reactions[e].CoPayList.CoPay[cp].CoPayCode;
      }

      //find copay codes to display, showing the first two (based on a specific order)
      var cpCnt = 0, cpOrder = ['A', '', 'R', 'M', 'S', 'L'];
      for (var c in cpOrder) {
        if (coPayCodes[cpOrder[c]]) {
          // Add the copay code info to the formulary info array
          formularyInfo.push(coPayCodes[cpOrder[c]]);
          if (++cpCnt == 2) {
            break;
          }
        }
      }
    }

    if (coverageFactors) { // If present, Coverage Factor indicator should be displayed next to the formulary icon
    	formularyInfo[0] += '+';
    }
    if (reactions[e].WarningList && (reactions[e].WarningList.Warning.length > 1 || (!imgSrc && reactions[e].WarningList.Warning.length))) { //we have restrictions
      formularyInfo[0] += '*';
    }
    if (!imgSrc) {
      imgSrc = '/rmi/images/rx_unknown.png';
    }
    var newTitle = cov.join("<br>");
    var covName = "cov" + ndcToUse;
    var $covDisp = jQuery("span[name='" + covName + "']");
    if ($covDisp.length == 0) {
      $covDisp = jQuery('<span name="' + covName + '"><img class="icon icon-small"></span>');
    }
    var $img = $covDisp.find('img').attr('src', imgSrc).first();
    $covDisp
      .attr('tooltip', newTitle)
      .html($img)
      .append(formularyInfo.join('<br>'));
    coverageMapping[ndcToUse] = $covDisp.first();//get :first, in case there are many showing up
  }
  handleUnknownCoverage();
  autoAltSearch(3);//get the ones on the search tab
}

function ttWrapper(e) {
  var $covSpan = jQuery(this);
  var title = '<b>e-Rx Patient Formulary</b><br><br>'+$covSpan.attr('tooltip');

  var ttDiv = toolTip(title, this, e);
  jQuery(ttDiv).on('click.showAlternatives', 'a.link', function() {
    showAlternatives(jQuery(this).attr('ndc'), $covSpan);
  });
}

function handleUnknownCoverage() {
  // Find any where DrFirst didn't even send back an ndc code
  jQuery('img[src$="/rmi/images/rx.png"]').each(function() {
    var $this = jQuery(this);
    if (!coverageMapping[$this.parent().attr('name').substr(3)]) {
      $this.attr('src', '/rmi/images/rx_unknown.png')
      .parent().attr('tooltip', 'Unknown');
    }
  });
}

function getCoverageMapping() {
  return coverageMapping;
}

function updatePage($origin, insurance) {
  jQuery('form input', $origin).each(function() {
    var $this = jQuery(this);
    jQuery('input[name="' + $this.attr('name') +'"]').val($this.val())
  })

  var $currIns = jQuery('input[type="radio"]:checked', $origin);
  var newIns = $currIns.val();
  resetInsurance(newIns);

  var srOpts = {type: ''};
  var noConflict;
  if (jQuery('table tr', $origin).find('input[type="hidden"]').attr('changed')) {
    srOpts.handler = function() { sendPatient(function(){_sendEligibilityRequest(newIns)}); };
  }
  else {
    noConflict = !insConflictData[newIns];
  }
  sendRequest('ibex45.ibx?' + $origin.find('form').serialize(), srOpts);

  updateDemoLink(noConflict, insurance, newIns, $origin.find('label[for="' + $currIns.attr('id') + '"]').text());
}

function showAlternatives(ndcToUse, $formulary) {
  if (! /\/rmi\/images\/rx_no\.png$/.test($formulary.find('img').attr('src'))) {
    return;
  }
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }

  var url = 'ibex0f.ibx?p=' + currentPatient.IBEX + '&ndc=' + ndcToUse;
  var altPopup = popup({
    animated : true,
    size : POPUP_MINIMUM,
    url  : url,
    id   : ALT_POPUP_ID
  });

  jQuery(altPopup).load(function() {
    jQuery(this).contents().on('click', 'a', function() {
      sendRequest('ibex08.ibx?p=' + currentPatient['IBEX'] + '&ndc=' + this.getAttribute('ndc') + '&tab=' + currentTabNum, {
        handler : function(data) {
          // If they searched for alternatives from the dropdown, then we'll assume they're on the first drug and find the row by it. Otherwise the search was in a tr, so use that row.
          var $tr = $formulary.parent().parent().parent().is('tr') ? $formulary.closest('tr') : jQuery('tbody[name="searchBody"]').find('tr').first();
          $tr.find('input[name="w"]:checked').click();
          jQuery(ajaxJsonHandler(data)).next().find('tr').insertAfter($tr);
          handleSearchResults('rxForm');
          autoAltSearch(currentTabNum);
        },
        type: 'json'
      });
      altPopup.close();
    });
    var $table = jQuery(this).contents().find('#alt_holder');
    if ($table.width() < 500) {
      $table.width(500);
    }
    if ($table.height() < 300) {
      $table.height(300);
    }
  });
}

function resetInsurance(insuranceID) {
  if (currentPatient.insurance == insuranceID) {
    return;
  }
  coverageMapping = {};
  currentPatient.insurance = insuranceID;
  jQuery('span[name^="cov"]').html('<img class="icon icon-small" src="/rmi/images/rx.png">').attr('tooltip', 'Not yet loaded');
  findCoverage(allNdcs, true);
}

function markAllUnknown() {
  jQuery('span[name^="cov"]').attr('tooltip', 'Unknown').find('img').attr('src', '/rmi/images/rx_unknown.png');
}
