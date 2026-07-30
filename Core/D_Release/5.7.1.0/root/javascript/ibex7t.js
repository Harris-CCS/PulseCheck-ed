function submitBiometrics(biometrics) {
  if (biometrics.length == 0) {
    biometrics = -1;
  }
  $('#biometrics').val(biometrics);
  $('#loginForm').submit();
}

function triggerAuthSuccess(token, authMethodUsed) {
  parent.jQuery('#reauthPopup', parent.document).triggerHandler('auth_success', [token, authMethodUsed]);
}

function triggerAuthFailure() {
  var printer = $('#printer').val();
  var wantsMail = $('#wants_mail').is(':checked');
  parent.jQuery('#reauthPopup', parent.document).triggerHandler('auth_failure', [printer, wantsMail]);
}

function loadPrinters() {
  var printers = parent.jQuery('select[name="prn"]', parent.document).html();
  $('#printer').html(printers).css("width", "100%").css('width', 'auto');
}

function showFailOver() {
  $('#failOverArrow').remove();
  $('#failOver').removeClass('cloaked');
  parent.jQuery('#reauthPopup', parent.document).trigger('resize');   
}