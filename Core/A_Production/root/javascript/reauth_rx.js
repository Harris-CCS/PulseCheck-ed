function getOrderedDrugs() {
  return $('input[type="checkbox"][name="w"]:checked').map(function() {
    var $this = jQuery(this);
    if ($this.val() == 'nonmedical') {
      return {
        name: $('#namenonmedical').val(),
        dose: 0,
        controlled: false,
        order_method: 'print',
        auth_method: 'rx'
      };
    }
    else {
      var drugId = $this.attr('drugId') || $this.val();
      var searchNdc = $('#ndc' + drugId);
      var dataText = $('#drugData' + drugId).text();
      var rxText = searchNdc.length ? searchNdc.val() : ($('#name' + drugId).val() || $('#link' + drugId).text() + (dataText ? ' :' + dataText : ''));
      var matches = rxText.match(/^\w+/);
      rxText = matches[0];
      var controlled = $('#dea_schedule' + drugId).val() > 0;
      var method = 'print';
      if (jQuery('input:radio[name="send_to"]:checked').val() == "erx" && !controlled) {
        method = 'electronic';
      }
      var auth_method = 'rx';
      if (method == 'electronic') {
        auth_method = 'e' + auth_method;
      }
      if (controlled) {
        auth_method = auth_method + '_cs';
      }
      return {
        name: rxText,
        dose: $('#quan' + drugId).val() || '',
        controlled: controlled,
        order_method: method,
        auth_method: auth_method
      };
    }
  }).sort(function(a, b) {
    var nameCompare = a.name.localeCompare(b.name);
    if (nameCompare == 0) {
      return a.dose.localeCompare(b.dose);
    }
    else {
      return nameCompare;
    }
  });
}

function orderedDrugsToString(orderedDrugs) {
  return $.map(orderedDrugs, function(drug) {
    return drug.name + drug.dose;
  }).sort().join('');
}

reauth_precedence = {
  'A': 4,
  'O': 3,
  'B': 2,
  'P': 1,
  'N': 0
}

reauth_precedence_reverse = ['N', 'P', 'B', 'O', 'A'];

function getAuthMethod(orderedDrugs) {
  return reauth_precedence_reverse[Math.max.apply(null, $.map(orderedDrugs, function(drug) {
    return reauth_precedence[reauth_settings[drug.auth_method]];
  }))];
}

function reauthenticate(callback) {
  var orderedDrugs = getOrderedDrugs();
  var authMethod = getAuthMethod(orderedDrugs);
  if (authMethod != 'N' && orderedDrugs.length > 0) {
    var content = encodeURIComponent(orderedDrugsToString(orderedDrugs)) + authMethod;
    if (typeof popup == 'undefined') {
      loadJS('javascript/popup_iframe.js');
    }
    var popupId = 'reauthPopup';
    var reauthPopup = popup({
      'url'  : 'ibex7t.ibx?auth_method=' + authMethod + '&token_type=rx&content=' + content,
      'id'   : popupId,
      'size' : POPUP_MINIMUM
    });
    var $reauthPopup = jQuery(reauthPopup);
    $reauthPopup.bind({
      auth_success: function(event, token, authMethodUsed) {
        reauthPopup.close();
        window.onbeforeunload = null;
        $('#auth_token').val(token);
        $('#auth_method_used').val(authMethodUsed);
        callback();
      },
      auth_failure: function(event, printer, wantsMail) {
        reauthPopup.close();
        window.onbeforeunload = null;
        $('select[name="prn"]').val(printer);
        $('#auth_failure').val(true);
        $('#auth_wants_mail').val(wantsMail ? 1 : 0);
        $('input[name="send_to"]')[1].click();
        callback();
      },
      resize: function() {
        sizePopup(reauthPopup);
      }
    });
    reauthPopup.show();
    return false;
  }
  else {
    callback();
    return true;
  }
}
