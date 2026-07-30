function sortNumber(a,b) {
    return a - b;
}

function ageInDays(yyyy, mm, dd, dateString ) {
    if ( !yyyy && !mm && !dd ) {
        return -1;
    }
    var firstDate = new Date(yyyy, mm-1, dd);
    var secondDate;
    if ( dateString ) {
        secondDate = new Date( dateString.substring(0, 4), dateString.substring(4, 6)-1, dateString.substring(6,8));
    }
    else {
        secondDate = new Date();
    }
    var days = (secondDate - firstDate)/(1000 * 60 * 60 * 24);
    return days;
}

function isFilled(doe) {
    if(typeof(doe) == "undefined") {
        return false;
    }
    return !(doe.value == "" || doe.value == null);
}

function locateAgeGroup(ageInDays, propertyRangeObj) {
    if ( ageInDays == -1 ) {
        return -1;
    }

    var ageGroups = new Array();
    for (var prop in propertyRangeObj) {
        ageGroups.push(prop);
    }
    ageGroups.sort(sortNumber);

    var myAgeGroup;
    for(var i = 0; i < ageGroups.length; i++) {
        if (ageInDays < ageGroups[i]) {
            myAgeGroup = ageGroups[i];
            break;
        }
    }
    return myAgeGroup;
}

function checkWeightInput(myForm) {
    var dfe = document.forms[myForm].elements;
    var kgval = '';
    var kgdec = '';
    var lbval = '';
    var lbdec = '';
    var kgc = 0;
    var lbc = 0;
    var retval = true;
    var alertMsg = '';

    if( isFilled(dfe["wtamt"])==true ) {
        kgval=parseInt(dfe["wtamt"].value);
        kgc++;
    }
    if( isFilled(dfe["wtdec"])==true ) {
        kgdec=parseInt(dfe["wtdec"].value);
        kgc++;
    }
    if( isFilled(dfe["lbamt"])==true ) {
        lbval=parseInt(dfe["lbamt"].value);
        lbc++;
    }
    if( isFilled(dfe["lbdec"])==true ) {
        lbdec=parseInt(dfe["lbdec"].value);
        lbc++;
    }

    if( kgc>0 && lbc>0 ) {
        alertMsg = "Enter either kg weight or lb weight";
        retval = false;
    }

    if( isNaN(kgval) || isNaN(kgdec) ) {
        alertMsg = alertMsg + "\nEnter numbers for weight measured in kg";
        retval = false;
    }
    else if (isNaN(lbval) || isNaN(lbdec)) {
        alertMsg = alertMsg + "\nEnter numbers for weight measured in lb";
        retval = false;
    }

    if ( alertMsg ) {
      alert(alertMsg);
    }
    return retval;
}

function checkWeightRange(myForm, myAgeGroup) {
    var dfe = document.forms[myForm].elements;
    var kgval = '';
    var lbval = '';
    if( isFilled(dfe["wtamt"])==true ) {
        kgval=parseInt(dfe["wtamt"].value);
    }
    if( isFilled(dfe["lbamt"])==true ) {
        lbval=parseInt(dfe["lbamt"].value);
    }

    var focusOnWeight;
    if ( kgval ) {
        focusOnWeight = 'wtamt';
    }
    else if ( lbval) {
        kgval = 0.454 * lbval;
	focusOnWeight = 'lbamt';
    }
    if ( kgval && ( (weightRangeObj[myAgeGroup].normalHigh != 0 && kgval > weightRangeObj[myAgeGroup].normalHigh)
                  ||(weightRangeObj[myAgeGroup].normalLow != 0 && kgval < weightRangeObj[myAgeGroup].normalLow) ) ) {
        var answer = confirm("The patient's weight is out of the normal range.");
        if (!answer) {
            document.getElementById(focusOnWeight).focus();
            document.getElementById(focusOnWeight).select();
            return false;
        }
	else {
            return true;
        }
    }
    else {
        return true;
    }
}

function checkWeightRequired(elem, dobVal) {
  var yyyy = dobVal.substring(0, 4);
  var mm   = dobVal.substring(4, 6);
  var dd   = dobVal.substring(6, 8);
  
  var yrs = parseInt(parseInt(ageInDays(yyyy,mm,dd)) / 365);
  var $weightLabels = jQuery("span[name='weight_label']");
  if($weightLabels.length > 0) {
    if (!data_items_obj['default_weight']) {
      data_items_obj['default_weight'] = data_items_obj['weight'];
    }
    if (data_items_obj['default_weight'] == 'C') {
      var pedAge = $weightLabels.attr('pedage');
      var addClass = (pedAge > yrs) ? true : false;
      $weightLabels.toggleClass('required_field', addClass);
      data_items_obj['weight'] = (addClass ? 'C' : 'P');
    }
  }
}

function checkHeight(myForm) {
    var dfe = document.forms[myForm].elements;
    var mtval = '';
    var ftval = '';
    var ftdec = '';
    var mtc = 0;
    var ftc = 0;
    var retval = true;
    var alertMsg = '';

    if( isFilled(dfe["mtamt"])==true ) {
        mtval=parseInt(dfe["mtamt"].value);
        mtc++;
    }
    if( isFilled(dfe["ftamt"])==true ) {
        ftval=parseInt(dfe["ftamt"].value);
        ftc++;
    }
    if( isFilled(dfe["ftdec"])==true ) {
        ftdec=parseInt(dfe["ftdec"].value);
        ftc++;
    }

    if( mtc>0 && ftc>0 ) {
        alertMsg = "Enter height in either cm or ft/in";
        retval = false;
    }
    if( isNaN(mtval) ) {
        alertMsg = alertMsg + "\nEnter numeric value for height measured in cm";
        retval = false;
    }
    if (isNaN(ftval) || isNaN(ftdec)) {
        alertMsg = alertMsg + "\nEnter numeric value for height measured in ft/in";
        retval = false;
    }
    if( dfe["ftamt"] && parseInt(dfe["ftamt"].value) > 0 && dfe["ftdec"] && dfe["ftdec"].value>=12 ) {
        alertMsg = alertMsg + "\nIn height, the number of inches should be less than 12";
        retval = false;
    }

    if ( alertMsg ) {
      alert(alertMsg);
    }
    return retval;
}

// If the element's string matches the regular expression it is all numeric or all non-numeric
function onlyNumericNonnumeric(evt, numeric){
  var keynum;
  var keychar;
  var numcheck;

  if(window.event) { // IE
    keynum = evt.keyCode;
  }
  else if(evt.which) { // Netscape/Firefox/Opera
    keynum = evt.which;
  }

  keychar = String.fromCharCode(keynum);
  numcheck = /\d/;

  if (numeric == '1') {
    return numcheck.test(keychar);
  }
  else {
    return !numcheck.test(keychar);
  }
}

function getBMI() {
  var $bmiVal = jQuery('#bmi_val');
  if (!$bmiVal.length) {
    return;
  }
  var weight = parseFloat(jQuery('#wtamt').val() + "." + jQuery('#wtdec').val()) || 0;
  if (!weight) {
    var lbWeight = parseFloat(jQuery('#lbamt').val() + "." + jQuery('#lbdec').val()) || 0;
    weight = (Math.round(lbWeight * 0.45359237 * 100) / 100).toFixed(2);
  }

  var height = parseFloat(jQuery('#mtamt').val() + "." + jQuery('#mtdec').val()) || 0;
  if (!height) {
    var inchHeight = (jQuery('#ftamt').val() || 0) * 12 + parseInt(jQuery('#ftdec').val() || 0);
    height = (Math.round(inchHeight * 2.54 * 100) / 100).toFixed(2);
  }
  $bmiVal.html(calculateBMI(weight,height));
}

function calculateBMI(weight, height) {
  if (height == 0 || weight == 0) {
    return '';
  }
  // Formula: http://www.cdc.gov/healthyweight/assessing/bmi/adult_bmi/index.html
  //          Also used in IBEX::Patient->get_bmi()
  height *= 0.393701;
  weight *= 2.20462;
  // if estimated weight (negative value), then reverse sign
  if (weight < 0) {
  	weight *= -1;
  }
  var bmi = ( weight / ( height * height ) ) * 703;
  return bmi.toFixed(2);
}

function disableLB() {
  var lbamtObj = document.getElementById('lbamt');
  var lbdecObj = document.getElementById('lbdec');

  if (lbamtObj && lbdecObj) {
    var wtamt = document.getElementById('wtamt').value;
    var wtdec = document.getElementById('wtdec').value;

    if (wtamt || wtdec) {
      disableInputObj(lbamtObj);
      disableInputObj(lbdecObj);
    }
    else {
      enableInputObj(lbamtObj);
      enableInputObj(lbdecObj);
    }
  }

  getBMI();
}

function disableKilo() {
  var lbamt = document.getElementById('lbamt').value;
  var lbdec = document.getElementById('lbdec').value;
  var wtamtObj = document.getElementById('wtamt');
  var wtdecObj = document.getElementById('wtdec');

  if (lbamt || lbdec) {
    disableInputObj(wtamtObj);
    disableInputObj(wtdecObj);
  }
  else {
    enableInputObj(wtamtObj);
    enableInputObj(wtdecObj);
  }

  getBMI();
}

function disableFeet() {
  var mtamt = document.getElementById('mtamt').value;
  var ftamtObj = document.getElementById('ftamt');
  var ftdecObj = document.getElementById('ftdec');
  document.getElementById('mtdec').value=0;

  if (mtamt) {
    disableInputObj(ftamtObj);
    disableInputObj(ftdecObj);
  }
  else {
    enableInputObj(ftamtObj);
    enableInputObj(ftdecObj);
  }

  getBMI();
}

function disableMeter() {
  var ftamt = document.getElementById('ftamt').value;
  var ftdec = document.getElementById('ftdec').value;
  var mtamtObj = document.getElementById('mtamt');
  var mtdecObj = document.getElementById('mtdec');
  if (ftamt || ftdec) {
    disableInputObj(mtamtObj);
    disableInputObj(mtdecObj);
  }
  else {
    enableInputObj(mtamtObj);
    enableInputObj(mtdecObj);
  }

  getBMI();
}

function disableInputObj(inObject) {
  inObject.disabled = true;
  inObject.style.backgroundColor="#dddddd";
  inObject.value = '';
}

function enableInputObj(inObject) {
  inObject.disabled = false;
  inObject.style.backgroundColor="#ffffff";
}
