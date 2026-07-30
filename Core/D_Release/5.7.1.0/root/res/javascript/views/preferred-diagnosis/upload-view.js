define(function(require){

	var $ = require("jquery");
	var Backbone = require("backbone");
	var _ = require("underscore");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

 	var AjaxSubmit = require("ajaxForm");
 	var UploadMappingView = require("views/elements/upload-mapping-view");
 	var UploadSummaryView = require("views/elements/upload-summary-view");

	var UploadView = Backbone.View.extend({
		template: Templates.getTemplate("elements.upload-template"),
		initialize: function(options) {

			PCNG.setTitle("Upload Preferred Diagnoses");

			this.listenTo(PCNG.events, "go-back", this.render);
			this.listenTo(PCNG.events, "upload-summary", this.renderSummaryView);
		},

		events: {
			"click #clear": "confirmClearingData",
			"click #upload-btn": "upload",
			"click #go-back": this.render
		},

		render: function() {
		
			PCNG.setTitle("Upload Preferred Diagnoses");

			if (_.isUndefined(bootstrappedData.codeSetCount) || bootstrappedData.codeSetCount == "Unable to determine") {
				$.ajax({
					url: 'pcng/api/preferreddiagnosis/count',
					type: 'GET',
					async: false,
					success: function(response) {
						bootstrappedData.codeSetCount = response;
					},
					error: function(response) {
						bootstrappedData.codeSetCount = "Unable to determine";
					}
				});
			}


			var data = {
				id: 'preferred-diagnosis',
				title: 'Preferred Diagnosis',
				total: bootstrappedData.codeSetCount
			};

			this.$el.html(this.template(data));

			return this;
		},

		confirmClearingData: function(event) {

	      if (event.target.checked === false) {
	        // This is an uncheck, no need to do anything
	        return;
	      }

	      var message = "Total entries in Preferred Diagnosis List = " + bootstrappedData.codeSetCount + ".";
	      message += "\nThis will erase all Preferred Diagnosis List entries.";

	      if(confirm(message) === false) {
	        event.target.checked = false;
	      }
		},

		upload: function(event) {
			event.preventDefault();

			var $button = $(event.target);
			$button.attr('disabled', 'disabled');

			var $form = $button.closest("form");

			$form.ajaxSubmit({
			dataType: 'json',
			url: 'preferred_diagnosis.ibx?action=upload',
			success: $.proxy(this.renderMappingView, this),
			error: function(response) {
			  $button.removeAttr('disabled');
			  alert('Could not upload file');
			}
			});
		},

		renderMappingView: function(response) {
			$("input[type='submit']").removeAttr('disabled');
			  if (response.error == 1) {
			    if (response.error_message != null) {
			      alert(response.error_message);
			    }
			    return;
			  }

			  response.id = "preferred-diagnosis";
			  response.url = "preferred_diagnosis.ibx";

			  this.uploadMappingView = new UploadMappingView(response);

			  this.$el.html(this.uploadMappingView.render().el);
		},

		renderSummaryView: function(response) {
			response.id = "preferred-diagnosis";
			response.title = "Preferred Diagnosis";
			response.existingTotal = bootstrappedData.codeSetCount;
			bootstrappedData.codeSetCount = response.totalRows;

			this.uploadSummaryView = new UploadSummaryView(response);

			this.$el.html(this.uploadSummaryView.render().el);
		}

	});

	return UploadView;
});