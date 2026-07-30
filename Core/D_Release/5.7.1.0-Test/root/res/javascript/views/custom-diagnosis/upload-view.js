define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");
  var AjaxSubmit = require("ajaxForm");

  require("lib/helpers/row-helpers");
  var UploadMappingView = require("views/custom-diagnosis/upload-mapping-view");
  var UploadSummaryView = require("views/custom-diagnosis/upload-summary-view");


  var UploadCustomDiagnosisView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.upload-template"),
    initialize: function() {
      PCNG.setTitle("Upload " + bootstrappedData.title);
      this.uploadMappingView = null;
      this.summaryView = null;

      this.listenTo(PCNG.events, "go-back", this.render);
      this.listenTo(PCNG.events, "upload-summary", this.renderSummaryView);
      this.listenTo(PCNG.events, "update-count", this.update_count);
    },

    events: {
      "click #clear": "confirmClearingData",
      "click #upload-btn": "upload"
    },

    render: function(){
      if (this.uploadMappingView != null) {
        this.uploadMappingView.remove();
      }

      if (this.summaryView != null) {
        this.summaryView.remove();
      }

      var data = {
        title: bootstrappedData.title
      };

      // Get the count and cache it, don't cache if we get an error
      if (bootstrappedData.diagnosisCount == null || bootstrappedData.diagnosisCount == "Unable to determine") {
        $.ajax({
          url: 'pcng/api/customdiagnosis/count',
          type: 'GET',
          success: function(response) {
            PCNG.events.trigger("update-count", response);
            bootstrappedData.diagnosisCount = response;
          },
          error: function(response) {
            PCNG.events.trigger("update-count", response);
            bootstrappedData.diagnosisCount = "Unable to determine.";
          }
        });
      }

      data.total = bootstrappedData.diagnosisCount;

      this.$el.html(this.template(data));

      return this;

    },

    update_count: function(total) {
      $("#total-entry-count").text('Total entries: ' + total);
    },

    renderSummaryView: function(response) {
      if (this.uploadMappingView != null) {
        this.uploadMappingView.remove();
      }

      this.summaryView = new UploadSummaryView(response);

      this.$el.html(this.summaryView.render().el);
    },

    renderMappingView: function(response) {
      $("input[type='submit']").removeAttr('disabled');
      if (response.error == 1) {
        if (response.error_message != null) {
          alert(response.error_message);
        }
        return;
      }
      this.uploadMappingView = new UploadMappingView(response);

      this.$el.html(this.uploadMappingView.render().el);
    },

    confirmClearingData: function(event) {

      if (event.target.checked === false) {
        // This is an uncheck, no need to do anything
        return;
      }

      var message = "Total entries in " + bootstrappedData.title + " = " + bootstrappedData.diagnosisCount + ".";
      message += "\nThis will erase all " + bootstrappedData.title + " entries.";

      if(confirm(message) === false) {
        event.target.checked = false;
      }
    },

    upload: function(event) {
      event.preventDefault();

      var $button = $(event.target);
      $button.attr('disabled', 'disabled');

      var $form = $button.closest("form");
      var self = this;


      $form.ajaxSubmit({
        dataType: 'json',
        url: 'custom_diagnosis.ibx?action=upload',
        success: $.proxy(this.renderMappingView, this),
        error: function(response) {
          $button.removeAttr('disabled');
          alert('Could not upload file');
        }
      });


    }

  });
  return UploadCustomDiagnosisView;
});


