loadJS('tbuilder/htdocs/main/tbuilder.js');
var cmn="toolbar=0,location=0,status=0,scrollbars=yes,alwaysRaised=yes,menubar=0,resizable=yes,height=600,width=";

var instructionLanguages = {};
var instructionMapping = {};
var vendorLanguages = [];
var defaultLanguage;

function vow(d,l) {
  newWindow=window.open("ibex93.ibx?d=" + d + "&l=" + l,"ibex93",cmn+'800');
}

function setVendorLanguages(languages) {
  vendorLanguages = languages;
}

function processLanguages(instructionNum, availableLanguages) {
  jQuery.each(availableLanguages, function(index, language) {
    addInstructionLanguage(language, instructionNum);
    setLanguageCheckbox(language, false);
  });
}

function addInstructionLanguage(language, instructionNum) {
  if (typeof instructionLanguages[language] == 'undefined') {
    instructionLanguages[language] = [instructionNum];
  }
  else if (instructionLanguages[language].indexOf(instructionNum) < 0) {
    instructionLanguages[language].push(instructionNum);
  }
}

function setInstructionName(num, name) {
  instructionMapping[num] = name;
}

function setLanguageCheckbox(language, checkboxDisable) {
  var languageTitles = jQuery.map(instructionLanguages[language], function (num) {
    return instructionMapping[num];
  });
  languageTitles.sort();
  var $langCheckbox = jQuery('#lang_'+language);
  //remove the check if it won't be checkable (unless it's the default language, which we want to stay checked)
  if (checkboxDisable && language != defaultLanguage) {
    $langCheckbox.prop('checked', false);
  }
  $langCheckbox.prop('disabled',checkboxDisable).attr('title',languageTitles.join(" \n"));
}

function setDefaultLanguage(language) {
  defaultLanguage = language;
}

function enableLanguages(instruction) {
  var instructionData = instruction.split(/\^/);
  var instructionName = instructionData[0];
  var instructionNum = instructionData[1];
  instructionMapping[instructionNum] = instructionName;
  var languageRequest = vendorLanguages.join('&language=');
  sendRequest('ibex6z.ibx?mode=dci_languages&num='+instructionNum+'&language='+languageRequest, {type:'json', handler:function(data) {processLanguages(instructionNum, data);}});
}

function disableLanguages(instruction) {
  var instructionNum = (instruction.split(/\^/))[1];
  // remove the instruction from the language's list, then update the language's disabled attribute if there are no more instructions
  jQuery.each(instructionLanguages, function(language, languageList) {
    var numPosition = instructionLanguages[language].indexOf(instructionNum);
    if (numPosition > -1) {
      languageList.splice(numPosition,1);
    }
    setLanguageCheckbox(language, (languageList.length == 0));
  });
}

function special(value) {
  var df=document.forms["forma"];
  var instring=df.dcinst.value;
  var outstring=(df.dcinstw.options[df.dcinstw.selectedIndex].value);
  df.dcinst.value = (instring.length > 0) ? (instring+String.fromCharCode(13)+outstring) : outstring;
}

function deslectOtherList(f) {
  var otherListName = f.name;
  if (f.name.match(/search_list$/)) {
    otherListName=f.name.replace('search','collect');
  } else {
    otherListName=f.name.replace('collect','search');
  }
  var listOption = jQuery('#' + otherListName + ' option:selected');
  listOption.removeAttr("selected");
}

function INSpreview(v,p) {
  var discharge = (v == "drug") ? false : true;
  var searchListOption  = jQuery('#' + v + '_search_list option:selected');
  var collectListOption = jQuery('#' + v + '_collect_list option:selected');

  var searchCount = searchListOption.size();
  var collectCount = collectListOption.size();

  // Make sure we only have one instruction selected
  if (searchCount > 1 || collectCount > 1 || (searchCount > 0 && collectCount > 0) || (searchCount == 0 && collectCount ==0)) {
    alert(discharge ? "Please select a single Discharge instruction" : "Please select a single Pharmacy instruction");
  }
  else {
    var drug = searchCount == 1 ? searchListOption.val() : collectListOption.val();
    var row = drug.split("^");
    newWindow = window.open("ibex81.ibx?window=y&p="+p+"&t=" + (discharge ? 'i' : 'p') + "&chg=chg&inst="+ escape(row[1]),"ibex81",cmn+'770');
  }
}

function ClearSpecial(v) {
  document.forms['forma'].elements['dcinst'].value='';
}

function drugdet(cl,cat,drug) {
  var ut = "ibex1u.ibx?l=" + cl + "&c=" + cat + "&d=" + drug;
  newWindow = window.open(ut,"ibex1u",cmn+"resizable=no,height=400,width=550");
}

function checkContact() {
  if (document.forms["forma"].elements["fc_collect_string"].value.length < 2) {
    alert("Please select one of the followup contacts");
    return false;
  }
  else {
    return true;
  }
}

function updateInstructions(fieldPrefix, fromSelect, toSelect) {
  var updateLanguages = toSelect.match('collect_list') ? enableLanguages : disableLanguages;
  //Remove the options chosen in fromSelect that exist in toSelect
  jQuery('#' + fromSelect + ' > option:selected').each(function() {
    var from = jQuery(this);
    jQuery('#' + toSelect + ' > option').each(function() {
      if (jQuery(this).val() == from.val()) {
        from.remove();
        return;
      }
    });
    //check the available languages, but don't try to check for a language if followup contacts is the list modified
    if (fieldPrefix != 'fc') {
      updateLanguages(from.val());
    }
  });
  addOpt(fromSelect, toSelect);
  jQuery('#' + fieldPrefix + '_search_text').val("").focus();
}

function addInstruction(fieldPrefix) {
  updateInstructions(fieldPrefix, fieldPrefix + '_search_list',fieldPrefix + '_collect_list');
  _changeInstructions(fieldPrefix);
}

function removeInstruction(fieldPrefix) {
  updateInstructions(fieldPrefix, fieldPrefix + '_collect_list',fieldPrefix + '_search_list');
  _changeInstructions(fieldPrefix);
}

function _changeInstructions(fieldPrefix) {
  updateOpts(fieldPrefix + '_collect_list', fieldPrefix + '_collect_string', '|');
}

var losecsList = [], losecsPos = 0;
function showChartInstruction(img) {
  var imgNav = jQuery(img).attr('nav');
  if (imgNav == 3 || imgNav == 4) {
    if (imgNav == 4) {
      losecsPos = losecsList.length - 1;
    }
    else {
      losecsPos++;
    }
    if (losecsPos == losecsList.length - 1) {
      jQuery('#dci_next').addClass('invisible');
    }
    jQuery('#dci_prev').removeClass('invisible');
  }
  else {
    if (imgNav == 1) {
      losecsPos = 0;
    }
    else {
      losecsPos--;
    }
    if (losecsPos == 0) {
      jQuery('#dci_prev').addClass('invisible');
    }
    jQuery('#dci_next').removeClass('invisible');
  }

  jQuery('#dci').attr('src', 'ibex8c.ibx?p=' + currentPatient['IBEX'] + '&l=' + losecsList[losecsPos]);
}

function changeChartLosecs(newLosecsList) {
  losecsList = newLosecsList;
}

jQuery(document).ready(function() {
  jQuery('#dci_chart_nav').on('click', 'span.icon-med', function(){ showChartInstruction(this) });
});