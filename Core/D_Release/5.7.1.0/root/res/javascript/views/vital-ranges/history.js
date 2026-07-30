define(function(require) {

	var $ = require("jquery");
	var Backbone = require("backbone");
	var _ = require("underscore");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var BaseView = require("views/base-view");


	require('lib/helpers/row-helpers');

	var HistoryView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.admin-ranges-history-template"),
		initialize: function(options) {
			PCNG.setTitle("Vital Sign Ranges - Record History");
			this.processing = false
			var self = this;

			this.recordHistory = options.collection;
		},

		events: {
			"click .goBack": "goBack"
		},

		render: function() {
			if (bootstrappedData.recordChangePermission != 1) {
				return;
			}

			var data = {
				history: this.recordHistory.toJSON()
			};


			this.$el.html(this.template(data));

			return this;
		}

	});

	return HistoryView;
});