define(["backbone", "models/base-model"],
function(Backbone, BaseModel){

	var AttributeModel = BaseModel.Model.extend({
		urlRoot: "pcng/api/vitalattributes/attributes",
		id: "id",
		validate: function(attrs) {
			var errors = [];
			if (_.isUndefined(attrs.code) || attrs.code == "") {
				errors.push("Code is required");
			}
			
			if (_.isUndefined(attrs.name) || attrs.name == "") {
				errors.push("Description is required.");
			}
			else if (attrs.name.length > 100) {
				errors.push("Description must be less than 100 characters");
			}

			if (_.isUndefined(attrs.status) || attrs.status == "") {
				errors.push("Status is required");
			}

			if (_.isUndefined(attrs.type) || attrs.type == "") {
				errors.push("Type is required");
			}




			if (errors.length) {
				return errors.join("\n");
			}

		}
	});

	return AttributeModel;

});