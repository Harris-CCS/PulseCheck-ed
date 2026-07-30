function sendPatient(handler) {
  var ajaxParams = {type:'json'};
  if (handler) {
    ajaxParams.handler = function(data){
    	if (data.Patient && data.Patient.RcopiaID) {
    		currentPatient.RCOPIA = data.Patient.RcopiaID;
        jQuery('body').trigger('demographic_initEpcsDrugPermissions', [true]);
    	}
    	handler(data);
    };
  }
  var now = new Date().getTime();
  sendRequest('ibex0a.ibx?p=' + currentPatient['IBEX'] + '&command=send_patient&time=' + now, ajaxParams);
}
