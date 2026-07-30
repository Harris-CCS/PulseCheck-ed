define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");
	var Handlebars = require("handlebars");

	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

	require("lib/helpers/form-helpers");

	var AdminSearchModule = require("lib/modules/adminSearch");
	var SearchView = require("views/complaints/search-view");

	var ComplaintModel = require("models/complaints/complaint-model");

	var AddView = Backbone.View.extend({
		template: Templates.getTemplate("complaints.add-template"),
		initialize: function(options) {

			PCNG.setTitle("Add Patient Complaint");
		},

		events: {
			"click .add-code": "renderSearchView",
			"click .go-back": "goBack",
			"click #add": "add"
		},

		render: function() {
		
			this.$el.html(this.template({
				statuses: bootstrappedData.statuses,
				codeSystems: bootstrappedData.codeSystems
			}));

			return this;
		},

		renderSearchView: function(event) {
			event.preventDefault();

			var $target = $(event.target);

			var codeSystem = _.findWhere(bootstrappedData.codeSystems, {id: $target.data("type")});

			var searchView = new SearchView({
				codeSystem: codeSystem
			});

			$(".search-view").html(searchView.render().el);

		},

		goBack: function(event) {
			if (event != null) {
				event.preventDefault();
			}

			location.hash = "List";
			PCNG.events.trigger("actions.click", "List");
		},

		add: function(event) {
			if (this.processing === true) {
				return;
			}

			this.processing = true;

			var form = AdminSearchModule.serializeForm("add-form");

			this.model = new ComplaintModel(form);

			this.model.set({
				name: form.name,
				status: form.status
			});

			var codes = [];
			var self = this;

			_.each(bootstrappedData.codeSystems, function(codeSystem) {
				if (!_.isUndefined(form[codeSystem.display])) {
					codes.push({
						codeSystem: codeSystem,
						complaintId: self.model.get("id"),
						site: self.model.get("site"),
						code: form[codeSystem.display]
					});
				}
			});
		
			this.model.set({codes: codes});

			if (!this.model.isValid()) {
				alert(this.model.validationError);
				this.processing = false;
				return;
			}

			var self = this;
			this.model.save(this.model.attributes, {
				success: function(model) {
					self.processing = false;

					var codes = {};
					
					if (_.isUndefined(model.get("codes").length)) {

						codes[model.get("codes").codeSystem.id] = {
							code: model.get("codes").code,
							code_system: model.get("codes").codeSystem.id
						};

					} else {

						_.each(model.get("codes"), function(code) {
							codes[code.codeSystem.id] = {
								code: code.code,
								code_system: code.codeSystem.id
							};
						});			

					}


					model.set({codes: codes});

					self.model.set(model.attributes);

					// Find out where to insert the model in alphabetical order
					var index = _.sortedIndex(bootstrappedData.complaints, model.attributes, 'name');


					bootstrappedData.complaints.splice(index, 0, self.model.attributes);

					self.goBack();
				},
				error: function(model, response, options) {
					self.processing = false;
					alert("Could not create complaint");
				}
			});
		}

		
	});


	return AddView;
});
