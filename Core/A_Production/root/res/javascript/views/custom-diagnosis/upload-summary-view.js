define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");

  require("lib/helpers/row-helpers");
  require("lib/helpers/upload-table-helpers");


  var UploadSummaryView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.upload-summary-template"),
    initialize: function(options) {
      this.options = options;
      this.options.title = bootstrappedData.title;
      this.options.existingTotal = bootstrappedData.diagnosisCount;

      bootstrappedData.diagnosisCount = options.totalRows;

      PCNG.setTitle("Upload Summary " + bootstrappedData.title);
    },

    events: {
      "click #go-back": "goBack"
    },

    render: function(){
      this.$el.html(this.template(this.options));

      return this;
    },

    goBack: function(event) {
      event.preventDefault();
      PCNG.events.trigger("go-back", "Upload");
    }

  });
  return UploadSummaryView;
});


