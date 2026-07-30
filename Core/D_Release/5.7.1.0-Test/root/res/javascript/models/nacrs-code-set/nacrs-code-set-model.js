define(["backbone"],
function(Backbone){

	var NACRSCodeSetModel = Backbone.Model.extend({
		urlRoot: "pcng/api/nacrscodeset",
		idAttribute: "id",
		validate: function(attrs) {
		    var errors = [];
	        if (attrs.code.length > 25) {
	        	errors.push("NACRS code must be 25 characters or less.");
	        }
	        if (attrs.code.length == 0) {
	        	errors.push("NACRS code is required");
	        }
  
  	        if (attrs.complaint.length > 50) {
  	        	errors.push("CEDIS complaint must be 50 characters or less.");
  	        }
  	        if (attrs.complaint.length == 0) {
  	        	errors.push("CEDIS complaint is required");
	        }

	        if (errors.length) {
	        	return errors.join("\n");
	        }

		}

	});

	return NACRSCodeSetModel;

});