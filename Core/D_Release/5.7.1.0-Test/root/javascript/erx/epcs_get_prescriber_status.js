
var epcsDeaList = [];

var enrollment_descriptions = {};
enrollment_descriptions['NOTENROLLED']   = 'Prescriber is not enrolled in EPCS';
enrollment_descriptions['INVITED']       = 'Prescriber is in the invited state in EPCS';
enrollment_descriptions['INVITEFAILED']  = 'Prescriber could not be invited because of some error';
enrollment_descriptions['INVITEPENDING'] = 'Temporary state between NOTENROLLED and INVITED';
enrollment_descriptions['IDPFAILED']     = 'Prescriber failed the Identity proofing step in the registration process';
enrollment_descriptions['IDPVERIFIED']   = 'Prescriber’s identity has been verified however has not yet activated a TFA device.';
enrollment_descriptions['TOKENBOUND']    = 'Prescriber has completed Identity Proofing and is waiting to receive their IDP confirmation letter in the mail from Experian. ';
enrollment_descriptions['ENROLLED']      = 'Prescriber has entered their IDP confirmation ID and is enrolled in EPCS.' +
                                           'The prescriber may send controlled substance prescriptions if they have an active Grant associated to this organization.' +
                                           'Prescriber grant management is handled via the LAC process.';
enrollment_descriptions['NPINOTFOUND']   = 'Prescriber does not exist in EPCS Gold';
enrollment_descriptions['DISABLED']      = 'Prescriber has been disabled and can no longer send CS prescriptions';

function epcsSetPrescriberStatus(dea) {
  document.getElementById("epcs_status").value = 'I';
  for (var i = 0; i < epcsDeaList.length; i++) {
    if ( dea == epcsDeaList[i] ) {
      document.getElementById("epcs_status").value = 'A';
      return;
    }
  }
}

function epcsGetPrescriberStatus(rcopia_username, dea) {
  sendRequest('ibex0a.ibx?username=' + rcopia_username + '&command=epcs_get_prescriber_status', {
    handler: function(data) { handlePrescriberStatusData(data, dea) },
    type: 'json'
  });
}

function handlePrescriberStatusData(status_info, dea) {
  var $indicator = jQuery('#epcs_get_prescriber_status_indicator');
  var $epcsLACLaunch = jQuery('#epcs_lac_launch');

  if (status_info.Status == 'ok') {
    var user_status = status_info.EPCSPrescriberStatusList.EPCSPrescriberStatus[0];
    var show;
    if ( user_status.Error != undefined ) {
      show = 'Error: ' + user_status.Error.Text;
    } else {
      var enrollment = user_status.EPCSEnrollmentStatus;
      var enrollment_description;
      if ( enrollment_descriptions[enrollment] == undefined ) {
        enrollment_description = 'Unknown Status (' + enrollment + ')';
      } else {
        enrollment_description = enrollment_descriptions[enrollment];
      }
      show = 'Enrolment Status: <span title="' + enrollment_description + '">' + user_status.EPCSEnrollmentStatus + '</span>';
      
      var dea_status = '';
      var status_color = '#FF0000';
      if ( dea == undefined ) {
        dea_status = 'UNDEFINED - No DEA assigned.';
      }
      else {
        dea_status = 'INACTIVE';
        if ( enrollment == 'ENROLLED' ) {
          var sel = 0;
          dea_status = 'INACTIVE - DEA mismatch';
          while ( user_status.EPCSGrantList.EPCSGrant[sel] != undefined ) {
            var grant  = user_status.EPCSGrantList.EPCSGrant[sel];
            epcsDeaList.push(grant.DEANumber);
            show = show + '<BR>DEA: ' + grant.DEANumber + ' -- Status: ' + grant.Status;
            if ( dea == grant.DEANumber) {
              dea_status = grant.Status;
              if ( dea_status == 'ACTIVE' ) {
                document.getElementById("epcs_status").value = 'A';
                status_color = '#00CC00' ;
              }
            }
            sel++;
          }
        }
      }
      show = show + '<BR>User Status: ' + '<span style="font-weight:bold; color: ' + status_color + '">' + dea_status + '</span>';
    }
    
    $indicator
      .before('<span style="padding-right:5px;">' + show + '</span>')
      .attr('src', '/rmi/images/drc_passed.png').attr('width', '0');

    if (user_status.EPCSEnrollmentStatus == 'ENROLLED' && /^(ACTIVE|INACTIVE)$/.test(dea_status)) {
      $epcsLACLaunch.show();
    }
  }
  else {
    var error = 'No response from server';
    if ( status_info.Status == 'error' ) {
      error = status_info.Error.Text;
    }
    $indicator
      .before('<span style="padding-right:5px;">' + error + '</span>')
      .attr('src', '/rmi/images/unable_to_check.png');
  }
}
