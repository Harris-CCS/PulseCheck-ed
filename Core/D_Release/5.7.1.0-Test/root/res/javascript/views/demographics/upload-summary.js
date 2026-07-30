// Checkout #4

define(function(require) {
  var $ = require("jquery");
  var _ = require("underscore");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");

  require("lib/helpers/row-helpers");
  require("lib/helpers/upload-table-helpers");


  var UploadSummaryView = Backbone.View.extend({
    template: Templates.getTemplate("demographics.upload-summary-template"),
    initialize: function(options) {
      this.options = options;

      PCNG.setTitle("Upload Summary " + options.title);
    },

    events: {
      "click #go-back": "goBack"
    },

    render: function(){
        _.each(this.options.columnMapping, function(column) {
          if (column.column == "skip") {
            column.column = bootstrappedData.skipReplace;
          }
        });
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


