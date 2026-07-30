define(function(require) {

	var $ = require("jquery");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var BaseView = require("views/base-view");
	var TableColumnsModule = require("lib/modules/tableColumns");

	var VitalSignsModel = require("models/vital-signs/vital-signs-model");

	require('lib/helpers/row-helpers');


	var AttributesView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.attributes-template"),
		initialize: function(options) {
			PCNG.setTitle("Vital Attributes - " + options.type);

			var vitalSignType = _.findWhere(bootstrappedData.vitalSignTypes, {name: options.type});

			if (_.isUndefined(vitalSignType)) {
				return false;
			}

			this.model = new VitalSignsModel({id: vitalSignType.id});
		},

		events: {
			"click .go-back": "goBack",
			"click .toggle-active": "toggleActiveEntries",
			"click .view-actions a": "triggerAction",
			"click .action-link": "triggerAction"
		},


		render: function() {

			var cachedModel = _.findWhere(window.cache.vitalSigns, {id: this.model.get("id")});

			if (_.isUndefined(cachedModel)) {
				var result = this.model.waitFetch({
					error: function(response) {
						alert("Could not find attributes.");
						PCNG.goBack();
					}
				});

				if (result === false) {
					return false;
				}

				window.cache.vitalSigns.push(this.model.attributes);
			}
			else {
				this.model.set(cachedModel);
			}

			if (!_.isArray(this.model.get("attributes"))) {
				var attrs = this.model.get("attributes");
				attrs = _.isUndefined(attrs) ? [] : [attrs];
				this.model.set("attributes", attrs);
			}

			var data = {
				model: this.model.attributes,
				types: [
					{type: "Primary", attributes: this.getSortedData(1)},
					{type: "Secondary", attributes: this.getSortedData(2)}	
				],
				toggleStatus: this.getToggleLinkText(),
				canWrite: bootstrappedData.permissionLevel == "full"
			};

			this.$el.html(this.template(data));

			return this;
		},

		getSortedData: function(type) {
			var attributes = this.filterStickySetting(this.model.get("attributes"));

			var data = _.where(attributes, {type: type});
			data = _.sortBy(data, function(attr){ return ("" + attr.name).toLowerCase(); });
			return TableColumnsModule.dataToMultipleColumns(data, 3);
		}

		
	});


	return AttributesView;
});