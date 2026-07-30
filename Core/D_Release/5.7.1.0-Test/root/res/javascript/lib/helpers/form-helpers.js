define(["handlebars", "underscore"],
function(Handlebars, _) {
  
  function determineSelectedItem(value, compare, strict) {
    if (value == compare) {
      return "selected='selected'";
    }

    if (typeof strict === "undefined" || strict === true) {
    	return;
    }

    if (!_.isString(value)) {
      value = _.isNumber(value) ? value.toString() : "";
    }

  	if (value == compare) {
  		return "selected='selected'";
  	}
  }

  function determineCheckedItem(value, compare) {
    if (value == compare) {
      return "checked='checked'";
    }

  }
  
  function lowerCase(value) {
	if (typeof value === "string") {
	  value = value.replace(/\s+/g, "-");
	  return value.toLowerCase();
	} else {
	  return value;
	}
  }

  function valueExists(value) {
    if (value == null) {
      return false;
    }
    if (typeof value === "string") {
      return value != "";
    } else if (typeof value === "object") {
      return value.length > 0;
    }
  }

  Handlebars.registerHelper('determineSelectedItem', determineSelectedItem);
  Handlebars.registerHelper('determineCheckedItem', determineCheckedItem);
  Handlebars.registerHelper('lowerCase', lowerCase);
  Handlebars.registerHelper('valueExists', valueExists);
});
