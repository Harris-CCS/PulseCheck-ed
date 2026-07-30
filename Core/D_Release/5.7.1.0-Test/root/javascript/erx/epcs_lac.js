var $epcsLACLaunch = jQuery('#epcs_lac_launch');
var $epcsLACButton = jQuery('#epcs_lac_launch_button');
var lacButtonText = $epcsLACButton.val();

function epcsLACInit() {
  $epcsLACButton.on('click', epcsLACLaunch);
}

function epcsLACLaunch(e) {
  var rcopiaUsername = '';
  if (jQuery('[name=rcopia_username]')[0]) {
    rcopiaUsername = jQuery('[name=rcopia_username]')[0].value;
  }
  var validatingNpi = '';
  if (jQuery('[name=npi]')[0]) {
    validatingNpi = jQuery('[name=npi]')[0].value;
  }
  var staffNum = '';
  if (jQuery('[name=n]')[0]) {
    staffNum = jQuery('[name=n]')[0].value;
  }

  // Required fields
  if (/^\s*$/.test(rcopiaUsername)) {
    alert("Rcopia username is required");
    return;
  }
  if (/^\s*$/.test(staffNum)) {
    alert("Staff ID is required.");
    return;
  }

  $epcsLACButton.prop('disabled', true);
  $epcsLACButton.val(lacButtonText + ' - Launching...');

  jQuery.ajax({
    url: 'pcng/api/erx/lac',
    type: 'POST',
    contentType: 'application/json',
    dataType: 'json',
    data: JSON.stringify({
      validatingNpi: validatingNpi,
      providers: [
        { username: rcopiaUsername }
      ],
      staffNum: staffNum,
      rcopiaUsername: rcopiaUsername
    }),
    success: function(data) {
      if (data.token) {
        epcs_launch('UILaunchLogicalAccessWithKey', [data.token], window.location.href);
      } else {
        epcsLACError(null, 'error', 'Unable to launch LAC. Please verify e-Rx configuration.');
      }
    },
    error: function(xhr, textStatus, errorThrown) {
      epcsLACError(xhr, textStatus, errorThrown);
    }
  });
}

function epcsLACError(xhr, textStatus, errorThrown) {
  alert("Unable to launch LAC\n" + textStatus + ": " + errorThrown);
  $epcsLACButton.val(lacButtonText);
  $epcsLACButton.prop('disabled', false);
}