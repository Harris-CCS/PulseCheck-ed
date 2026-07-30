define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");

	var Templates = require("lib/templates");

	require("lib/helpers/math-helpers");

	var ListView = Backbone.View.extend({
		template: Templates.getTemplate("complaints.list-template"),
		initialize: function(options) {

		
			PCNG.setTitle("Patient Complaints");
		},

		events: {
			"click .edit-link": "triggerEditView",
			"click .add-link": "triggerAddView",
			"click .toggle-active": "toggleActiveEntries"
		},

		render: function() {

			var complaints = bootstrappedData.complaints;

			if (bootstrappedData.stickySetting == 'A') {
				complaints = _.reject(complaints, function(complaint){
						return complaint.status == "I";
					});
			}


			complaints = this.dataToTwoColumns(complaints);			

			var data = {
				toggleStatus: bootstrappedData.stickySetting == "A" ? "Show All" : "Show Active",
				complaints: complaints,
				canWrite: bootstrappedData.permissionLevel == "full"
			};


			this.$el.html(this.template(data));

			return this;
		},

		dataToTwoColumns: function(data) {
			var convertedData = [];


			// Split data into 2 columsn but keep them alphabetical per column not row
			var rows = Math.ceil(data.length / 2);
			for (var i=0; i<rows; i++) {
				var tempData = [];

				tempData.push(data[i]);
				if (_.isUndefined(data[i + rows])) {
					tempData.push({});
				} else {
					tempData.push(data[i + rows]);
				}

				convertedData.push(tempData);
			}

			return convertedData;
		},

		toggleActiveEntries: function(event) {
			event.preventDefault();

			var $link = $(event.target);

			if ($link.text() == "Show Active") {
				// Show all now - A
				bootstrappedData.stickySetting = 'A';
				$link.text("Show All");
			}
			else {
				// Show active only - I
				bootstrappedData.stickySetting = 'I';
				$link.text("Show Active");
			}

			// Update sticky setting
			 $.ajax({
			 	url: 'complaints.ibx',
			 	type: 'POST',
			 	data: {
			 		action: 'update_sticky_setting',
			 		sticky_setting: bootstrappedData.stickySetting
			 	}
			 });

			this.render();
		},

		triggerEditView: function(event) {
			setTimeout(function(){
          		PCNG.events.trigger("actions.click", "edit");
			}, 10);

		},

		triggerAddView: function(event) {
			setTimeout(function(){
          		PCNG.events.trigger("actions.click", "add");
			}, 10);
		}



		
	});


	return ListView;
});