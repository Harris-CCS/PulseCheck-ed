define(function(require){

	var $ = require("jquery");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var BaseView = require("views/base-view");
	
	var VitalSignsModel = require("models/vital-signs/vital-signs-model");
	var VitalSignsAttributeModel = require("models/vital-signs/attribute-model");
	
	var AdminSearchModule = require("lib/modules/adminSearch");

	require("lib/helpers/form-helpers");

	var EditView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.edit-template"),
		initialize: function(options) {
			this.id = options.id;
			this.processing = false;

			if (_.isUndefined(options.model)) {
				this.model = new VitalSignsModel(options.vitalSignType);
			} else {
				this.model = new VitalSignsModel(options.model);
			}

			PCNG.setTitle("Vital Attributes - " + this.model.get("name") + " - Edit");

		},

		events: {
			"click .go-back": "goBack",
			"click :submit": "updateAttribute"
		},

		render: function() {

			if (_.isUndefined(this.model.get("attributes"))) {
				var result = this.model.waitFetch({
					error: function(response){
						alert("Could not find attribute.");
						PCNG.goBack();
					}
				});

				if (result === false) {
					return false;
				}

				window.cache.vitalSigns.push(this.model.attributes);
			}

			var attributes = _.findWhere(this.model.get("attributes"), {id: parseInt(this.id)});
			this.attributeModel = new VitalSignsAttributeModel(attributes);

			var data = {
				model: this.model.attributes,
				currentAttribute: attributes,
				canWrite: bootstrappedData.permissionLevel == "full",
				types: [
					{id: 1, field: "Primary"},
					{id: 2, field: "Secondary"}
				]
			};

			this.$el.html(this.template(data));

			return this;
		},

		updateAttribute: function(event) {
			if (this.processing === true) {
				return;
			}

			var form = AdminSearchModule.serializeForm("vital-signs-edit");
			form.code = "0";

			this.attributeModel.set(form);

			if(!this.attributeModel.isValid()) {
				alert(this.attributeModel.validationError);
				return;
			}
			this.processing = true;

			var self = this;
			this.attributeModel.sync("update", this.attributeModel, {
				success: function(model) {
					self.processing = false;

					self.attributeModel.set(model);
					self.model.updateAttribute(model);

					_.each(window.cache.vitalSigns, function(vitalSign, index, originalArray) {
						if (vitalSign.id == self.model.get("id")) {
							originalArray[index] = self.model.attributes;
						}
					});


					self.goBack();
				},
				error: function(model, response, options) {
					self.processing = false;
					alert("Could not update attribute.");
				}
			});
		},

		// Trigger Attributes view
		goBack: function(event) {
			location.hash = "Attributes?" + this.model.get("name");
			this.triggerRenderView("attributes");
		}
	});

	return EditView;
});
