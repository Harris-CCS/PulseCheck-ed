define(function(require){

	var $ = require("jquery");
	var _ = require("underscore");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");

	var Templates = require("lib/templates");

	var PreferredDiagnosisModel = require("models/preferred-diagnosis/preferred-diagnosis-model");

	var EditView = Backbone.View.extend({
		template: Templates.getTemplate("preferred-diagnosis.edit-template"),
		initialize: function(options) {
			this.model = options.model;

		},

		events: {
			"click #go-back": "goBack",
			"click #update-preferred-diagnosis": "updateDiagnosis",
			"click #delete-preferred-diagnosis": "deleteDiagnosis"
		},

		render: function() {
			this.$el.html(this.template({diagnosis: this.model.attributes, didSearch: !_.isUndefined(window.cache)}));

			return this;
		},

		goBack: function(event) {
			if (event != null) {
				event.preventDefault();
			}

			location.hash = "Search";
			PCNG.events.trigger("actions.click", "search");
		},

		updateDiagnosis: function(event) {


			var attributes = {
				name: this.$el.find("#description").val(),
				snomed: this.$el.find("#snomed").val()
			};

			this.model.set(attributes);
			var self = this;

			if (!this.model.isValid()) {
				alert(this.model.validationError);
			}

			this.model.save(this.model.attributes, {
				success: function(model) {
					self.model = model;
					self.updateCache(model);
				},
				error: function(model, response, options) {
					alert("Could not update.");
				}
			});

		},

		deleteDiagnosis: function(event) {

			// Need to switch the id back to id from code
			this.model.id = this.model.get("id");

			var self = this;

			this.model.destroy({
				success: function(model) {
					self.updateCache(model, true);
					self.goBack();

				},
				error: function(model) {
					alert("Could not delete entry");
				}
			});

			this.model.id = this.model.get("code");
		},

		updateCache: function(model, deleteItem) {

			if (_.isUndefined(window.cache)) {
				return;
			}

			deleteItem = _.isUndefined(deleteItem) ? false : deleteItem;

			if (deleteItem) {
				var newCache = _.reject(window.cache.codes, function(code) {
					if (code.code == model.get("code") && code.id == model.get("id")) {
						return true;
					}
					return false;
				});

				window.cache.codes = newCache;

				return;
			}


			var cachedCode = _.findWhere(window.cache.codes, {id: model.get("id")});

			if (_.isUndefined(cachedCode)) {
				return;
			}


			cachedCode.name = model.get("name");
			cachedCode.snomed = model.get("snomed");

			_.each(window.cache.codes, function(code, index) {
				if (code.code == model.get("code")) {
					window.cache.codes[index].snomed = model.get("snomed");
				}

				if (code.id == model.get("id")) {
					window.cache.codes[index].name = model.get("name");
				}
			});
		}

	});

	return EditView;

});
