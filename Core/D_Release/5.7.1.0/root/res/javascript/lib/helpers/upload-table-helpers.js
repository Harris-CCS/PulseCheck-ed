define(["handlebars", "underscore"],
function(Handlebars, _) {
  
	function doesColumnHaveError(columnName, errorColumns) {
		if (_.indexOf(errorColumns, columnName) !== -1) {
			return "error-column";
		}
	}

	function getErrorMessages(errorMessages, errorType) {
		if (errorType == "duplicate") {
			return "Duplicate code";
		}
		var messages = errorMessages.join("\n- ");

		return messages;
	}

	function capitalize(element) {
		return element.charAt(0).toUpperCase() + element.slice(1);
	}



	Handlebars.registerHelper("doesColumnHaveError", doesColumnHaveError);
	Handlebars.registerHelper("getErrorMessages", getErrorMessages);
	Handlebars.registerHelper("capitalize", capitalize);


});
