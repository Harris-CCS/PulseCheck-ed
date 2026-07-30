define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");
	var Handlebars = require("handlebars");

	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

	require("lib/helpers/form-helpers");
	var DateTime = require("lib/date-time");

	var AdminSearchModule = require("lib/modules/adminSearch");

	var SearchView = require("views/complaints/search-view");


	Handlebars.registerHelper("get-code", function(codeSystem, model) {

		if (_.isUndefined(model.codes[codeSystem])) {
			return "";
		}

		return model.codes[codeSystem].code;

	});

	var EditView = Backbone.View.extend({
		template: Templates.getTemplate("complaints.edit-template"),
		initialize: function(options) {
			this.model = options.model;



			PCNG.setTitle("Edit Patient Complaint");

		},

		events: {
			"click .add-code": "renderSearchView",
			"click .go-back": "goBack",
			"click #update": "update"
		},

		render: function() {

			if (_.isUndefined(this.model.get("drsAddFirst"))) {
				var self = this;

				$.ajax({
					url: 'pcng/api/complaints/' + self.model.get("id"),
					type: 'GET',
					async: false,
					success: function(response) {
						self.model.set(response);

						if (_.isUndefined(response.codes)) {
							return; // No codes, so no need to data translate
						}

						var codes = {};

						if (_.isUndefined(response.codes.length)) {
							codes[response.codes.codeSystem.id] = {
								code: response.codes.code,
								code_system: response.codes.codeSystem.id
							};
						} else {
							_.each(response.codes, function(code){
								codes[code.codeSystem.id] = {
									code: code.code,
									code_system: code.codeSystem.id
								};
							});
						}

						self.model.set({codes: codes});
					},
					error: function(response) {
						self.goBack();
						alert("Could not find complaint");
					}
				});

			}



			this.model.set({
				dateAdd:  DateTime.fromSQL(this.model.get("dateAdd"))
			});

			if (!_.isNull(this.model.get("dateChange")) && !_.isUndefined(this.model.get("dateChange"))) {
				this.model.set({
					dateChange: DateTime.fromSQL(this.model.get("dateChange"))
				});
			}


			this.$el.html(this.template({
				model: this.model.attributes,
				statuses: bootstrappedData.statuses,
				codeSystems: bootstrappedData.codeSystems,
				canWrite: bootstrappedData.permissionLevel == 'full'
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

		update: function(event) {
			if (this.processing === true) {
				return;
			}

			this.processing = true;

			var form = AdminSearchModule.serializeForm("edit-form");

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
			this.model.sync("update", this.model, {
				success: function(model) {
					self.processing = false;


					_.each(bootstrappedData.complaints, function(complaint, index) {
						if (complaint.id == model.id) {
							var codes = {};

							if (_.isArray(model.codes)) {
								_.each(model.codes, function(code) {
									
									codes[code.codeSystem.id] = {
										code: code.code,
										code_system: code.codeSystem.id
									};
								});
							} else if (!_.isUndefined(model.codes)) {
								codes[model.codes.codeSystem.id] = {
									code: model.codes.code,
									code_system: model.codes.codeSystem.id
								};
							}


							complaint.codes = codes;
							complaint.dateChange = model.dateChange;
							complaint.status = model.status;
							complaint.userChange = model.userChange;
							complaint.drsChgFirst = model.drsChgFirst;
							complaint.drsChgLast = model.drsChgLast;

							bootstrappedData.complaints[index] = complaint;
						}
					});

					self.goBack();
				},
				error: function(model, response, options) {
					self.processing = false;
					alert("Could not update complaint");
				}
			});
		}

		
	});


	return EditView;
});
