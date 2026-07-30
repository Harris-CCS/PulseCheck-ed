define(function(require){

	var $ = require("jquery");
	var Templates = require("lib/templates");
	var PCNG = require("lib/pcng");
	var BaseView = require("views/base-view");

	var AdminSearchModule = require("lib/modules/adminSearch");

	var VitalSignsModel = require("models/vital-signs/vital-signs-model");
	var AttributeModel = require("models/vital-signs/attribute-model");

	var AddView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.add-template"),
		initialize: function(options) {
			this.parentModel = new VitalSignsModel(options.vitalSignModel);

			if (_.isUndefined(this.parentModel.get("attributes"))) {
				this.parentModel.waitFetch();
				window.cache.vitalSigns.push(this.parentModel.attributes);
			}

			this.model = new AttributeModel({
					type: 1,
					parentId: this.parentModel.get("id")
				});

			PCNG.setTitle("Vital Attributes - " + this.parentModel.get("name") + " - Add");

		},

		events: {
			"click :submit": "createAttribute",
			"click .go-back": "goBack"
		} ,


		render: function() {
			var data = {
				canWrite: bootstrappedData.permissionLevel == "full",
				model: this.model.attributes,
				parentModel: this.parentModel.attributes,
				types: [
					{id: 1, field: "Primary"},
					{id: 2, field: "Secondary"}
				]
			};

			this.$el.html(this.template(data));

			return this;
		},

		createAttribute: function(event) {
			if (this.processing === true) {
				return;
			}

			var form = AdminSearchModule.serializeForm("vital-signs-add", undefined, false);

			form.code = form.code.toUpperCase();
			
			// Codes are unique per attribute parent

			var existingCode = false;
			var message;
			_.each(this.parentModel.get("attributes"), function(existingAttribute){
				if (existingAttribute.code.toString() == form.code) {
					existingCode = true;
					message = "Code " + form.code + " is already assigned to " + existingAttribute.name;
				}
			})

			if (existingCode) {
				alert(message);
				return;
			}


			this.model.set(form);

			if (!this.model.isValid()) {
				alert(this.model.validationError);
				return;
			}

			this.processing = true;
			var self = this;

			this.model.save(this.model.attributes, {
				success: function(model){
					self.processing = false;
					self.model.set(model.attributes);
					
					_.each(window.cache.vitalSigns, function(vitalSign, index, origin){
						if (vitalSign.id == self.parentModel.get("id")) {
							self.parentModel.addAttribute(self.model.attributes);
							origin[index] = self.parentModel.attributes;
						}
					});

			   		self.model = new AttributeModel({
					  	type: model.get("type"),
					  	parentId: self.parentModel.get("id")
			  		});
          			self.render();
				},
				error: function(model, response, options){
					self.processing = false;
				}
			});

		},

		goBack: function(event) {
			this.triggerRenderView("attributes");
		}
	});

	return AddView;

});
