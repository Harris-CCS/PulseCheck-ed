define(function(require) {

	var $ = require("jquery");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

	require('lib/helpers/row-helpers');


	var ListView = Backbone.View.extend({
		template: Templates.getTemplate("vital-signs.list-template"),
		initialize: function(options) {
			PCNG.setTitle("Vital Attributes");
		},

		events: {
			"click .attributes": "triggerAttributeView"
		},

		render: function() {

			var data = {
				vitalSignTypes: bootstrappedData.vitalSignTypes
			};

			this.$el.html(this.template(data));
			return this;
		},

		triggerAttributeView: function(event) {
			setTimeout(function(){
				PCNG.events.trigger("actions.click", "attributes");
			}, 10);
		}
		
	});


	return ListView;
});