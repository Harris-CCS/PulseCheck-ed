define(function(require){

	var $ = require("jquery");
	var Backbone = require("backbone");
	var _ = require("underscore");
	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

 	var AjaxSubmit = require("ajaxForm");
 	var UploadMappingView = require("views/elements/upload-mapping-view");
 	var UploadSummaryView = require("views/demographics/upload-summary");

	var UploadView = Backbone.View.extend({
		template: Templates.getTemplate("demographics.upload-template"),
		initialize: function(options) {

			PCNG.setTitle("Upload " + bootstrappedData.demoType + " Codes");

			this.listenTo(PCNG.events, "go-back", this.render);
			this.listenTo(PCNG.events, "upload-summary", this.renderSummaryView);
		},

		events: {
			"click #upload-btn": "upload",
			"click #go-back": this.render
		},

		render: function() {
		
			PCNG.setTitle("Upload " + bootstrappedData.demoType + " Codes");

			if (_.isUndefined(bootstrappedData.codeSetCount) || bootstrappedData.codeSetCount == "Unable to determine") {
				$.ajax({
					url: 'pcng/api/demographics/' + bootstrappedData.demoCode + '/count',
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
				id: 'demographics',
				title: bootstrappedData.demoType + ' Codes',
				total: bootstrappedData.codeSetCount
			};

			this.$el.html(this.template(data));

			return this;
		},

		upload: function(event) {
			event.preventDefault();

			var $button = $(event.target);
			$button.attr('disabled', 'disabled');

			var $form = $button.closest("form");

			$form.ajaxSubmit({
			dataType: 'json',
			url: 'demographics.ibx?action=upload&t=' + bootstrappedData.demoCode,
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

			  response.id = "demographics";
			  response.url = "demographics.ibx?t=" + bootstrappedData.demoCode;

			  this.uploadMappingView = new UploadMappingView(response);

			  this.$el.html(this.uploadMappingView.render().el);
		},

		renderSummaryView: function(response) {
			response.id = "demographics";
			response.title = bootstrappedData.demoType + " Codes";
			response.existingTotal = bootstrappedData.codeSetCount;
			bootstrappedData.codeSetCount = response.totalRows;

			this.uploadSummaryView = new UploadSummaryView(response);

			this.$el.html(this.uploadSummaryView.render().el);
		}

	});

	return UploadView;
});