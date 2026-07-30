define(["backbone"],
function(Backbone){

	var PreferredDiagnosisModel = Backbone.Model.extend({
		urlRoot: "pcng/api/preferreddiagnosis",
		idAttribute: "code",
		validate: function(attrs) {
		    var errors = [];
	        if (attrs.code.length > 50) {
	        	errors.push("Code must be less than 8 characters.");
	        }
	        if (attrs.code.length == 0) {
	        	errors.push("Code is required");
	        }
  
  	        if (attrs.name.length > 80) {
  	        	errors.push("Preferred description must be less than 80 characters.");
  	        }
  	        if (attrs.code.length == 0) {
  	        	errors.push("Preferred description is required");
	        }

	        if (attrs.snomed.length > 20) {
	        	errors.push("SNOMED must be less than 20 characters.");
	        }

	        if (errors.length) {
	        	return errors.join("\n");
	        }

		}

	});

	return PreferredDiagnosisModel;

});