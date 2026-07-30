define(function(require){

	var $ = require("jquery");
	var _ = require("underscore");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");

	var Templates = require("lib/templates");

	var NACRSCodeSetModel = require("models/nacrs-code-set/nacrs-code-set-model");

	var EditView = Backbone.View.extend({
		template: Templates.getTemplate("nacrs-code-set.edit-template"),
		initialize: function(options) {
			this.model = options.model;

		},

		events: {
			"click #go-back": "goBack",
			"click #update-nacrs-code-set": "updateComplaint",
			"click #delete-nacrs-code-set": "deleteComplaint"
		},

		render: function() {
			this.$el.html(this.template({codes: this.model.attributes, didSearch: !_.isUndefined(window.cache)}));

			return this;
		},

		goBack: function(event) {
			if (event != null) {
				event.preventDefault();
			}

			location.hash = "Search";
			PCNG.events.trigger("actions.click", "search");
		},

		updateComplaint: function(event) {

			var attributes = {
				complaint: this.$el.find("#complaint").val(),
				status: this.$el.find("#status").val(),
			};

			this.model.set(attributes);
			// Need to switch the id back to code from id
			this.model.id = this.model.get("code");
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
			this.model.id = this.model.get("id");
		},

		deleteComplaint: function(event) {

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

			cachedCode.complaint = model.get("complaint");
			cachedCode.status = model.get("status");

			_.each(window.cache.codes, function(code, index) {

				if (code.id == model.get("id")) {
					window.cache.codes[index].complaint = model.get("complaint");
					window.cache.codes[index].status = model.get("status");
				}
			});
		}

	});

	return EditView;

});
