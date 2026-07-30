define(["backbone", "models/base-model"],
function(Backbone, BaseModel){

	var VitalSignsModel = BaseModel.Model.extend({
		urlRoot: "pcng/api/vitalattributes",
		idAttribute: "id",
		validate: function(attrs) {
		},

		updateAttribute: function(newAttribute) {
			var attributes = this.get("attributes");
			_.each(attributes, function(attribute, index){
				if (attribute.id == newAttribute.id) {
					attributes[index] = newAttribute;
				}
			});

			this.set({attributes: attributes});
		},

		addAttribute: function(attribute) {
			var attributes = this.get("attributes");

			if (_.isUndefined(attributes)) {
				attributes = [];
			}

			attributes.push(attribute);
			this.set({attributes: attributes});
		}
	});

	return VitalSignsModel;
});