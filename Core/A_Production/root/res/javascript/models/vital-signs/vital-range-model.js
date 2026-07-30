define(["backbone", "models/base-model"],
function(Backbone, BaseModel){

	var VitalRange = BaseModel.Model.extend({
		urlRoot: "pcng/api/vitalrange",
		url: "pcng/api/vitalrange",
		idAttribute: "id"	
	});

	return VitalRange;
});