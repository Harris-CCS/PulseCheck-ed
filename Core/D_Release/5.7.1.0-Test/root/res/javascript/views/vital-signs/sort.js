define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var BaseView = require("views/base-view");
	var TableColumnsModule = require("lib/modules/tableColumns");

	var VitalSignsModel = require("models/vital-signs/vital-signs-model");

	require('lib/helpers/row-helpers');


	var AttributesView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.sort-template"),
		initialize: function(options) {
			PCNG.setTitle("Vital Attributes - " + options.type + " - Sort");

			var vitalSignType = _.findWhere(bootstrappedData.vitalSignTypes, {name: options.type});

			if (_.isUndefined(vitalSignType)) {
				return false;
			}

			this.model = new VitalSignsModel({id: vitalSignType.id});
		},

		events: {
			"click .go-back": "goBack",
			"click .toggle-active": "toggleActiveEntries",
			"click :submit": "updateAttributes"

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

			_.each(this.$el.find("#Primary, #Secondary"), function(element){
				var $element = $(element);

				$(element).sortable({
					connectWith: '.sortable',
					tolerance: "pointer",
					containment: "#vital-signs-sort",
					revert: 300,
					axis: "y",
					dropOnEmpty: true,
					zIndex: 1000
				});
			});

			return this;
		},

		getSortedData: function(type) {
			var attributes = this.filterStickySetting(this.model.get("attributes"), true);

			var data = _.where(attributes, {type: type});
			data = _.sortBy(data, function(attr){ return attr.position; });
			return data;
		},

		goBack: function(event) {
			if (!_.isUndefined(event)) {
				event.preventDefault();
			}
			location.hash = "Attributes?" + this.model.get("name");
			this.triggerRenderView("attributes");
		},

		updateAttributes: function(event) {
			if (this.processing === true) {
				return;
			}
			this.processing = true;

			var originalAttributes = this.filterStickySetting(this.model.get("attributes"));
			var attributes = [];
			var lists = [
				{id: 1, field: "Primary"},
				{id: 2, field: "Secondary"}
			]


			_.each(lists, function(list){
				var $list = $("#" + list.field);
				var sortedAttributes = $list.sortable("toArray");
				if (sortedAttributes.length == 0) {
					return;
				}

				var type = list.id

				_.each(sortedAttributes, function(attributeId, index) {
					var attribute = _.findWhere(originalAttributes, {id: parseInt(attributeId)});

					if (_.isUndefined(attribute)) {
						return;
					}

					attribute.position = index;
					attribute.type = type;

					attributes.push(attribute);
				});
			});

			this.model.set({attributes: attributes});
			var self = this;

			this.model.save(this.model.attributes, {
				success: function(response) {
					self.processing = false;
					window.cache.vitalSigns = [];

					self.goBack();
				},
				error: function(response) {
					self.processing = false;
					alert("Could not update selection order");
				}
			});
		
		}

		
	});


	return AttributesView;
});
