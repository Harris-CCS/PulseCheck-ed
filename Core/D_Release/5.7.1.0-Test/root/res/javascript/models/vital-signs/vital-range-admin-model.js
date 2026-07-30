define(["backbone", "models/base-model"],
function(Backbone, BaseModel){

	var VitalRange = BaseModel.Model.extend({
		urlRoot: "pcng/api/vitalrange/history",
		url: "pcng/api/vitalrange/history",
		idAttribute: "id",

	    defaults: {
	      id: 0,
	      username: '',
	      userId: 0,
	      changeDate: ''
	    }
	});

	return VitalRange;
});