define(["handlebars"],
function(Handlebars) {
  
  function getRowType(index) {
  	if ((index % 2) === 0) {
  		return 'even';
  	} else {
  		return 'odd';
  	}
  }

  // Do not return "active" if status == A b/c that could mess up css classes
  function getStatusClass(status) {
  	if (status == "I") {
  		return "inactive";
  	}
  }


  Handlebars.registerHelper('getRowType', getRowType);
  Handlebars.registerHelper('getStatusClass', getStatusClass);

  return getRowType;
});
