
function checkEpcsStateDrugPermissions(ndcList, pharmacyRcopiaID, providerState) {
  var ndcs = "";
  for (var i=0; i < ndcList.length; i++) {
    var ndc = ndcList[i];
    ndcs += '&ndc=' + ndc;
  }
  return sendRequest('ibex0a.ibx?=' + 'pharmacyRcopiaID=' + pharmacyRcopiaID + '&providerState=' + providerState + ndcs + '&command=check_epcs_state_drug_permissions', {
    handler: function(data) { handleEpcsStateDrugPermissions(data) },
    type: 'json'
  });
}

function handleEpcsStateDrugPermissions(status_info) {
  var $indicator = jQuery('#epcs_get_prescriber_status_indicator');
  if (status_info.Status == 'ok') {
    alert ( 'check OK' );
    return ( true );
  }
  else {
    alert ( 'No response from e-Rx Server' );
    if ( user_status.Status == 'error' ) {
      alert ( user_status.Error.Text );
    } else {
      alert ( 'No response from e-Rx Server' );
    }
    return ( false );
  }
}
