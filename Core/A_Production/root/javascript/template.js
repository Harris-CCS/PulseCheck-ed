var dotNETmessage = "To use this feature, please install .NET 2.0 or greater on this computer.";

function rec_accordian(img, divid, count){
	event.cancelBubble = true;
	if (hasdotnet()){
		if (document.getElementById('PicisRecorder' + count).classid == ""){
			document.getElementById('PicisRecorder' + count).classid = '/scripts/PCRecorder.dll#PCRecorder.RecorderWrapper';
		}
		var shrink = /micdown\.gif$/.test(img.src);
		img.src = "/rmi/images/" + (shrink ? "mic" : "micdown") + ".gif";
		document.getElementById(divid).style.display = (shrink ? "none" : "block");
	} else {
		alert(dotNETmessage);
	}
}

function hasdotnet(){
	var splitagent = navigator.userAgent.split(";");
	for (var i = 0; i < splitagent.length; i++){
		if (splitagent[i].indexOf(".NET CLR") > -1){
			if (splitagent[i].indexOf(".NET CLR 1") > -1){
				continue;
			} else {  // a .NET version greater than 1.1 must be installed
				return true;
			}
		}
	}
	return false; // no .NET installed
}

function gotoNext(tabs,next){
	/* formSubmittable flag is a global flag set and cleared by client09 that
	 * should be used to ascertain whether or not structured time validation has
	 * succeeded.  The form should not be submitted (formSubmittable will be set
	 * to false) if structured time validation fails. */
	if ( !formSubmittable) {
		return false;
	}
	if (tabs) {
		var userTime = document.getElementsByName('time_val').item(0);
		if (userTime) {
			next += "&ut=" + userTime.value;
		}
	}
	window.location=next;
}

function stopTimeChange(form) {
  if ( form.org_stop_time.value ) {
    var alertMsg = 'After submitting your changes, please (re)calculate the infusion and injection CPTs by running the Charge Calculator to ensure that the appropriate charges are assigned.';
    var calName  = form.org_stop_time.value.substring(14);
    var stopTime = form.org_stop_time.value.substring(0, 14);

    if ( form[calName].value != stopTime ) {
      alert(alertMsg);
    }
  }
}

function tabRedirect(nextLoc,tabs) {
	if (tabs) {
		var userTime = document.getElementsByName('time_val').item(0);
		if (userTime) {
			nextLoc += "&ut=" + userTime.value;
		}
	}
	setTimeout(function(){window.location=nextLoc;},1);
}

// Any onSubmit key operation will cause any following submit key selections to be ignoredand the 'submitted'
// variable will also be used by the disableSubmit function to identify when to disable the buttons. This works
// since each JavaScript function runs to completion unless it calls the 'event' function to intentionally give
// up execution control.
//  NOTE: The disable of the buttons cannot be done here since the value for
//        the selected button will not be passed to ibex4c for processing.
var submitted = false;
function doSubmit(){
	// See notes on the formSubmittable flag above.
	if ( !formSubmittable) {
		return false;
	}
	if ( submitted == true) {
		return false;
	}
	submitted = true;
	return true;
}
// The onClick will wait for the onSubmit to complete before disabling the buttons.
function disableSubmits(){
	if ( submitted == false ) {
		window.setTimeout("disableSubmits();", 1);
		return;
	}
	var buttonList = new Array("add","change","erase","trans_change","do_next");
	for (i=0; i<buttonList.length; i++) {
    jQuery('input:submit[name="' + buttonList[i] + '"]').attr('disabled', true);
	}
}

function checkVitals() {
	if (window.validate_vitals) {
	  var errorString = '';
	  
		var errors = window.VitalSigns.validate_vitals({template: true});
		if ( errors.length > 0 ) {
		  errorString = 'The following vital signs must have attributes selected:\n' + errors.join('\n');
		}
		
		var pain = jQuery('#VVEPain');
		if ( pain.length > 0 ) {
		  if ( pain.val() < 0 || pain.val() > 10 ) {
		    if ( errorString ) errorString += "\n\n";
		    errorString += 'Pain scale is 0 to 10';
		  }
		}
		
		if (errorString.length > 0) {
			alert( errorString );
			return false;
		}
	}
	return true;
}