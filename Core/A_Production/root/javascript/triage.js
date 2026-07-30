var _retrieved = {};
var _pageLoaded = false;
var dfe;
var dummysubmit = false;
var red="/rmi/images/red.gif";
var grn="/rmi/images/green.gif";
var clr="/rmi/images/clear.gif";

jQuery(document).ready(function() {

  renderVitalSigns();

  // prevent multiple sumbits when holding down the enter key
  jQuery('form[name=tx]').submit(function() {
    if(typeof jQuery.data(this, "disabledOnSubmit") == 'undefined') {
      jQuery.data(this, "disabledOnSubmit", { submited: true });
      return true;
    }
    else
    {
      return false;
    }
  });
});

function get_part(section_id, row_num) {
	if (_retrieved[section_id]) {
		accordian(document.getElementById('imgacc_' + row_num),'acc_' + row_num);
		return true;
	}
	document.body.style.cursor = 'wait';
  sendRequest('ibex35.ibx?id='+section_id+'&r='+row_num,{handler:part_retrieved,type:'html'});
}

function part_retrieved(html) {
  var part_content = document.createElement('div');
  part_content.innerHTML = html;

  var tbl = part_content.firstChild;
  while (tbl && tbl.id != 'tbl') {
      tbl = tbl.nextSibling;
  }
  var rw = tbl.getAttribute('row_num');
  _retrieved[tbl.part_id] = true;
	var newRow = tbl.rows[0];
	var curRow = document.getElementById('acc_' + rw);

	if (newRow.cells.length > curRow.cells.length) {
		while (curRow.cells.length < newRow.cells.length) {
			curRow.insertCell(-1);
		}
	}
	else if (newRow.cells.length < curRow.cells.length) {
		while (curRow.cells.length > newRow.cells.length) {
			curRow.removeChild(curRow.childNodes.lastChild);
		}
	}
	for (var i=0; i<newRow.cells.length; i++) {
		curRow.cells[i].innerHTML = newRow.cells[i].innerHTML;
		if (newRow.cells[i].className) {
			curRow.cells[i].className = newRow.cells[i].className;
		}
	}
	var scriptTags = part_content.getElementsByTagName('script');
	for (var i=0; i<scriptTags.length; i++) {
		if (scriptTags[i].src) {
            loadJS(scriptTags[i].src);
			continue;
		}
        globalEval(scriptTags[i].innerHTML);
	}
	accordian(document.getElementById('imgacc_' + rw),'acc_' + rw);
	document.body.style.cursor = 'default';
}


/*  var step2 set in ibex35 */
function checkDOB(yyval, mmval, ddval) {
  var lbl='Gender/DOB';

  if(mmval!=0 || ddval!=0 || yyval!=0) {
    if(mmval==0 || ddval==0 || yyval==0) {
      alert('Invalid '+lbl);
      return false;
    }
  }

  var dobDate = new Date();
  dobDate.setFullYear(yyval);
  dobDate.setMonth(mmval-1);
  dobDate.setDate(ddval);

  if(mmval) {
    var now=new Date();
    if (dobDate>now) {
      alert(lbl+' cannot be after current date');
      return false;
    }
  }
  return true;
}

function checkBed(myForm) {
  var $selectedBed = jQuery('[name|="bed"]').filter(function() {return jQuery(this).val()});
  var bedCount = $selectedBed.length;
  if (bedCount == 0) {
    alert("Please select a bed");
  }
  else if (bedCount > 1) {
    alert("Please select only one bed");
  }
  else if ($selectedBed.attr("name") != "bed") {
    sendRequest("ibex35.ibx?ajax=1&bed=" + $selectedBed.val(), {
      type: 'text',
      handler: function (response) {
        if (response.length) {
          alert(response);
          return false;
        }
        return isReady(myForm);
      }
    });
  }
  else {
    return isReady(myForm);
  }
  return false;
}

function checkName(myForm) {
  if(!isFilled(dfe["lname"])) {
    var retVal = false;
    // is_female is defined in ibex36, because it needs access to IBEX::Patient and I
    // didn't want to make an ajax call for something that is basically just a stupid hash lookup.
    if (dfe["gender"] && is_female(dfe["gender"].value)) {
      retVal = confirm("Enter Jane Doe?");
    }
    else {
      retVal = confirm("Enter John Doe?");
    }
    if (retVal) {
      disableSubmit();
      document.forms['tx'].submit();
      return true;
    }
    else {
      return retVal;
    }
  }
  else {
    if (CheckSubmit(myForm)) {
      document.forms['tx'].submit();
      return true;
    }
    else {
      return false;
    }
  }
}

function CheckSubmit(fo) {
  if(!dummysubmit) {
    dummysubmit = true;
    return(CheckRequired());
  } else {
    return(false);
  }
}

function isReady(myForm) {
  var mmval  =(typeof(dfe["dobmm"]) != "undefined") ? dfe["dobmm"].value : currentPatient['PAT.DOB'].substring(4,6);
  var ddval = (typeof(dfe["dobdd"]) != "undefined") ? dfe["dobdd"].value : currentPatient['PAT.DOB'].substring(6,8);
  var yyval = (typeof(dfe["dobyy"]) != "undefined") ? dfe["dobyy"].value : currentPatient['PAT.DOB'].substring(0,4);

  if ( !checkDOB(yyval, mmval, ddval) ) {
    return false;
  }
  if ( !checkHeight(myForm) ) {
    return false;
  }
  if ( !checkWeightInput(myForm) ) {
    return false;
  }
  else {
    if ( weightRangeObj ) {
      var myAgeInDays = ageInDays(yyval, mmval, ddval);
      var myAgeGroup = locateAgeGroup(myAgeInDays, weightRangeObj);
      if (myAgeGroup && (weightRangeObj[myAgeGroup].normalHigh || weightRangeObj[myAgeGroup].normalLow)) {
        if( !checkWeightRange(myForm, myAgeGroup) ) {
          return false;
        }
      }
    }
  }
  if ( !checkName(myForm) ) {
    return false;
  }
  return true;
}

var idDescription = {
  'medrec': 'medical record number',
  'person': 'person ID'
};

function processForm(myForm,id) {

  dfe = document.forms[myForm].elements;
  if ( ! step2 ) {
    var idCheck = false;
    var $selectedBed = jQuery('[name|="bed"]').filter(function() {return jQuery(this).val()});
    var bedCount = $selectedBed.length;
    if (bedCount == 0) {
      alert("Please select a bed");
	  return false;
    }
    else if (bedCount > 1) {
      alert("Please select only one bed");
	  return false;
    }
    else if ($selectedBed.attr("name") != "bed") {
      idCheck = true;
    }

    var bedParam = '';
    var bedCheck = false;
    if (document.getElementById("hidden_bed").style.display === "none") {
      bedParam = "&bed=" + $selectedBed.val();
      bedCheck = true;
    }

    // Check if patient exists on tracking board.
    var value = jQuery(dfe[id]).val();
    var idParam = idCheck ? '&' + id + '=' + value : '';
    if (idCheck || bedCheck) {
      sendRequest("ibex35.ibx?ajax=1" + idParam + bedParam, {
        type: 'text',
        handler: function (response) {
          if (response.length) {
            alert(response);
            return false;
          }
          return isReady(myForm);
        }
      });
      return false;
    }
  }

  return isReady(myForm);;
}

function hrc(row) {
  var dfe=document.forms["tx"].elements;
  if((row.value=="") || (row.value.substring(0,1)=="^")) {
    dfe["_risknegativelocationpic2"].value="187";
    document.plocationpic2.src=clr;
  }
  document.plocationpic1.src = (row.value=="") ? red : grn;
  if(row.value > " ") {
    alert("High risk complaint: " + row.text + "\nThe attending physician or charge nurse should be contacted immediately.");
    dfe["_risknegativelocationpic2"].value="";
    dfe["^D^hrnotify^^187"].checked=false;
    lp();
  }
}

function lp() {
  var ch;
  var dfe=document.forms["tx"].elements;
  var dfc=dfe["complainthr"];
  for (i=0; i<dfc.length; i++) {
    if (dfc.options[i].selected) {
      ch=dfc.options[i].value;
      break;
    }
  }
  if(ch=="" || ch.substring(0,1)=="^") {
    return;
  }
  document.plocationpic2.src = (dfe["^D^hrnotify^^187"].checked==true) ? grn : red
}

function TVal(f) {
  var dfe=document.forms["tx"].elements[f];
  var hasNonWhitespace = /\S/;
  if (typeof(dfe)=="undefined") {
    return(true);
  }

  elemType = (dfe.length >= 1 && !dfe.options) ? dfe.item(0).type : dfe.type;

  if (elemType.indexOf("select") == 0) {
    // multiselects, such as race, use -1 for unselected, 0 for the first item in list
    // todo: must handle case where multiselect first item has value of 0 (test for -1 index exists?)
    if ( dfe.selectedIndex == 0 ) {
      return (hasNonWhitespace.test(dfe.item(0).value) && dfe.item(0).value != 0);
    }
    return ((dfe.selectedIndex > 0) && hasNonWhitespace.test(dfe.item(dfe.selectedIndex).value));
  } else if (elemType == "checkbox") {
    return (dfe.checked);
  } else if (elemType == "radio") {
    if (dfe.length > 1) {
      for(i=0; i<dfe.length; i++) {
        if (dfe.item(i).checked) {
          return true;
        }
      }
    } else {
      return dfe.checked;
    }
    return false;
  } else {
    var v='';
    if(dfe.length > 1) {
      for(i=0; i<dfe.length; i++) {
        v+=dfe.item(i).value
      }
    } else {
      v=dfe.value;
    }
    v = v.replace(/^\s+/,"").replace(/\s+$/,"");
    return (v!="" && v!=null && v!="undefined");
  }
}

function isUndefined(f) {
  return (typeof(document.forms["tx"].elements[f]) == "undefined");
}

function disableSubmit() {
  var subBtn = document.getElementById('submit_btn');
  if (subBtn) {
    subBtn.onclick = function(){
	    return false;
    };
  }
}

function CheckRequired() {
  var S = "";
  var V = "";
  var non_white_space = /\S/;

  if (window.getReq) {
    S = getReq();
  }

  if (window.validate_vitals) {
    var verrors = window.VitalSigns.validate_vitals();
    if (verrors.length > 0) {
      V = V + "\nThe following vital signs must have attributes selected:\n  " + verrors.join(", ");
    }
  }

	var pain = jQuery('#VVEPain');
	if ( pain.length > 0 ) {
	  if ( pain.val() < 0 || pain.val() > 10 ) {
	    if ( V ) V += "\n\n";
	    V += 'Pain scale is 0 to 10';
	  }
	}

  if(non_white_space.test(S)) {
    alert("The following field(s) are required:\n" + S + V);
    dummysubmit = false;
    return(false);
  }
  else if(!non_white_space.test(S) && non_white_space.test(V)) {
    alert(V);
    dummysubmit = false;
    return(false);
  }

  disableSubmit();
  return(true);
}

var bedDropDowns = new Array();
function setBeds(radVal) {
  /* Modify body.onload to set Ambulance patient bed when page loads, if
     patient's radio button is clicked before the page is done loading. */
  if (!_pageLoaded) {
    queueOnload("setBeds('" + radVal + "');");
    return true;
  }

  if (bedDropDowns.length == 0) {
    var allSelects = document.getElementsByTagName("SELECT");
    for(i = 0; i < allSelects.length; i++) {
      if (allSelects[i].name.indexOf("bed") == 0) {
        bedDropDowns.push(allSelects[i]);
      }
    }
  }

  for (i = 0; i < bedDropDowns.length; i++) {
    if (bedDropDowns[i].selectedIndex >= 0) {
      bedDropDowns[i].prevSelected = bedDropDowns[i].selectedIndex;
      bedDropDowns[i].selectedIndex = -1;
    }
  }

  var beds_dropdowns_span = document.getElementById("beds_dropdowns");
  var hidden_bed_span = document.getElementById("hidden_bed");
  var bed_field;
  var all_bed_fields = document.getElementsByName("bed");
  for(i=0; i<all_bed_fields.length; i++) {
    if (all_bed_fields.item(i).type != "select") {
      bed_field = all_bed_fields.item(i);
    }
  }
  var hidden_bed_display = document.getElementById("hidden_bed_display");

  if (beds_dropdowns_span == "undefined") {
    return;
  }

  var showDDs = ((radVal == "") || (radVal == null));
  var bedPart = "";
  if (!showDDs) {
    bedPart = ((radVal.split("|"))[2]).replace(/\^/g,"|");
    formattedBedPart = bedPart.replace(/[^\|]+\|/,"").replace("|", " ");
  }

  if (!bedPart.split("|")[2]) { showDDs = true; }
  bed_field.value = showDDs ? "" : bedPart;
 	hidden_bed_display.innerHTML = showDDs ? "" : formattedBedPart;
  if (showDDs) {
    for (i = 0; i < bedDropDowns.length; i++) {
      bedDropDowns[i].selectedIndex = bedDropDowns[i].prevSelected;
    }
  }
  beds_dropdowns_span.style.display = showDDs ? "inline" : "none";
  hidden_bed_span.style.display = showDDs ? "none" : "inline";
}

function openProblemator() {
  var url = "ibex2q.mpex";
  var params = new Array('popup=1');
  var genderBox = document.getElementsByName('gender').item(0);
  var patAge = document.getElementsByName('dob_val').item(0);
  var ageVal,genderVal;
  if (genderBox) {
    params.push("g=" + genderBox.options[genderBox.options.selectedIndex].value);
  }
  if (patAge) {
    params.push("a=" + patAge.value);
  }
  for(var i = 1; i <= 5; i++) {
    var ppid = "present_prob_" + i;
    var ppobj = document.getElementsByName(ppid).item(0);
    if (ppobj) {
      params.push("pp=" + ppobj.value);
    }
  }
  var query = params.join('&');
  var problemator = window.open(url + "?" + query,"Problemator","toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,resizable=yes,height=320,width=660,alwaysRaised=yes");
}


function closeProblemator(chosenProblems) {
  var problemDisplayList = document.getElementById('pp_display');
  if (problemDisplayList) {
    while(problemDisplayList.childNodes.length > 0) {
      problemDisplayList.removeChild(problemDisplayList.lastChild);
    }
  }
  var problemsExist = false;
  for(var i = 1; i <= 5; i++) {
    var ppid = "present_prob_" + i;
    var ppobj = document.getElementsByName(ppid).item(0);
    if (!ppobj) {
      continue;
    }
    ppobj.value = "";
    if (chosenProblems[i-1]) {
      if (/\S/.test(chosenProblems[i-1].text)) {
        problemsExist = true;
        ppobj.value = chosenProblems[i-1].id;
        var newLi = document.createElement("li");
        newLi.innerHTML = '<span class="super-search-selected">' + chosenProblems[i-1].text + '</span>';
        if (problemDisplayList) {
          problemDisplayList.appendChild(newLi);
        }
      }
    }
  }
  document.getElementById('pp_btn').innerHTML = (problemsExist ? 'Edit' : 'Add') + ' Presenting Problem(s)';
}

function accordian(img,divid) {
  var shrink = /down\.gif$/.test(img.src);
  document.getElementById(divid).style.display = shrink ? "none" : "block";
  img.src = "/rmi/images/" + (shrink ? "up" : "down") + ".gif";
}

function renderVitalSigns() {

    if (typeof window.vitalSignsEnabled == "undefined" || window.vitalSignsEnabled !== true) {
      return;
    }

    require(["../../javascript/vital_signs"],
      function(VitalSigns){
        VitalSigns.render("#vital-signs");
    });
}
