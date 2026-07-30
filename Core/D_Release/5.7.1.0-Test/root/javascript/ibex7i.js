jQuery(function() {
  setTimeout(function(){jQuery('#pwd').focus();}, 500);//need a timeout, for some reason I can't figure out
});

function submitBiometrics(bioInfo) {
  jQuery('#didBio').val(1);
  jQuery('#bioInfo').val(bioInfo);
  jQuery('#loginForm').submit();
}

function printMed(losecs, authType) {
  parent.jQuery('#printer_' + losecs, parent.document).val(jQuery('#authPrinter').val());
  var wantsMail = jQuery('#wantMail').is(':checked');
  triggerAuthenticate(authType, true, wantsMail, jQuery('#authPrinter').val()); 
}

function triggerAuthenticate(authType, failed, wantsMail, authPrinter) {
  parent.jQuery('#medAuthPopup', parent.document).triggerHandler('authenticated', [authType, failed, wantsMail, authPrinter]);
}

function triggerFailure() {
  parent.jQuery('#medAuthPopup', parent.document).triggerHandler('failed'); 
}

function updatePrintBtn() {
  var printerClass = 'printer_btn_normal';
  var actionClass  = 'Blank_mid_normal';
  var $printBtn = jQuery('#prtBtn');
  if (!jQuery('#authPrinter').val()) {
    $printBtn
      .removeClass(printerClass)
      .addClass(actionClass)
      .val(actionName)
      .attr('title', actionName);
  }
  else {
    $printBtn
      .removeClass(actionClass)
      .addClass(printerClass)
      .val('Print')
      .attr('title', 'Print and ' + actionName); 
  }
}

var actionName;
function setActionName(newActionName) {
  actionName = newActionName;
}

function showMedAuthPrinters() {
  jQuery('#printersArrow').remove();
  jQuery('#medAuthPrinters').removeClass('cloaked');
  parent.jQuery('#medAuthPopup', parent.document).trigger('adjustSize');   
}
