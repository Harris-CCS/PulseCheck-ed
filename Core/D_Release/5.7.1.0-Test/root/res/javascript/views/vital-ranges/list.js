define(function(require) {

	var $ = require("jquery");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var Handlebars = require("handlebars");
	var BaseView = require("views/base-view");

	require("jqueryui");
	require('lib/helpers/row-helpers');



	Handlebars.registerHelper('getVitalRangeTypes', function(values){
		var html = '';
		_.each(values, function(value){
			html += '<th>' + Handlebars.Utils.escapeExpression(value.rangeType.name) + '</th>';
		});

		if (values.length < 4) {
			var count = values.length;

			while (count < 4) {
				count++;
				html += '<th>[None]</th>';
			}
		}

		return new Handlebars.SafeString(html);
	});

	Handlebars.registerHelper('getAgeRange', function(startAge, endAge){

		return getAgeUnit(startAge) + ' to ' + getAgeUnit(endAge);
	});

	Handlebars.registerHelper('padTD', function(renderedCount, totalCount) {
		var html = '';

		// renderedCount is the index so ++
		renderedCount++;

		while (renderedCount < totalCount) {
			renderedCount++;
			html += '<td></td>';
		}

		return new Handlebars.SafeString(html);

	});

	function getAgeUnit(age) {
		if (age >= 1441) {
			age = parseInt(age / 365);

			if (age > 1) {
				age += ' years';
			}
			else {
				age += ' year';
			}
		}
		else if (age >= 30) {
			age = parseInt(age / 30);

			if (age > 1) {
				age += ' months';
			} else {
				age += ' month';
			}
		}
		else {
			age += ' days';
		}

		return age;
	}


	var ListView = BaseView.View.extend({
		template: Templates.getTemplate("vital-signs.admin-ranges-template"),
		initialize: function(options) {
			PCNG.setTitle("Vital Sign Ranges");
			this.processing = false

			this.vitalRanges = options.collection;
			this.changeRecord = options.changeRecord;
			this.vitalTypes = options.types;

			this.listenTo(PCNG.events, "toggle-section", this._toggle_section, this);
		},

		events: {
			"change .range-value": "updateCollection",
			"click :submit": "saveCollection",
			"click .show-record-history": 'showRecordHistory'
		},

		render: function() {

			var groups = this.vitalRanges.getGroups();

			_.each(this.vitalTypes, function(type, index, vitalTypes){
				type.values = [];

				_.each(groups[type.name], function(groupItem){
					type.values.push(groupItem.attributes); // Convert from model to json
				});


				type.values = _.groupBy(type.values, function(item){
					return item.ageStart;
				});

				vitalTypes[index] = type;
			});



			var data = {
				vitalTypes: this.vitalTypes,
				changeRecord: _.isUndefined(this.changeRecord) ? false : this.changeRecord.attributes
			};



			this.$el.html(this.template(data));

			this.$el.find(".section-header th").click(function(event){
				PCNG.events.trigger("toggle-section", event);
			});

			return this;
		},

		_toggle_section: function(event) {
			var $section = $(event.target).closest('tr.section-header');
			$section.next().fadeToggle();
			var rows = $section.nextUntil(".section-header").filter('tr.content').fadeToggle();
		
			var $icon = $section.children().find("span");
			if ($icon.hasClass("ui-icon-triangle-1-s")) {
				$icon.removeClass("ui-icon-triangle-1-s")
					 .addClass("ui-icon-triangle-1-e");
			} else {
				$icon.removeClass("ui-icon-triangle-1-e")
					 .addClass("ui-icon-triangle-1-s");
			}
		},
		
		updateCollection: function(event) {
			var $input = $(event.target);

			this.vitalRanges.updateValue($input.data("id"), $input.val());
		},

		saveCollection: function(event) {
			if (this.processing === true) {
				return;
			}
			this.processing = true;
			var status = this.vitalRanges.saveValues();
			this.processing = false;

			if (status) {
				this.clearCache('vitalRanges');

				alert("Successfully saved Vital Sign Ranges");
				this.triggerRenderView("list");
			}
		},

		showRecordHistory: function(event) {
			this.triggerRenderView('history');
		}

	});

	return ListView;
});