define(["backbone"],
function(Backbone){

	var ComplaintModel = Backbone.Model.extend({
		urlRoot: "pcng/api/complaints",
		idAttribute: "id",
		validate: function(attrs) {
			var errors = [];

			if (_.isUndefined(attrs.name) || attrs.name == "") {
				errors.push("Complaint name is required.");
			}

			if (_.isUndefined(attrs.status)) {
				errors.push("Complaint status is required.");
			}

			if (!_.isUndefined(attrs.codes)) {
				var maxLength = 50;

				_.each(attrs.codes, function(code) {
					if (!_.isUndefined(code.code) && code.code.length > maxLength) {
						errors.push("Code for " + code.codeSystem.display + " has to be less than " + maxLength + " characters.")
					}
				});
			}

			if (errors.length) {
				return errors.join("\n");
			}
		}
	});

	return ComplaintModel;
});