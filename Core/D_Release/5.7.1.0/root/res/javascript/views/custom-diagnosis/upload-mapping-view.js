define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");

  require("lib/helpers/form-helpers");
  require("lib/helpers/math-helpers");

  var UploadMappingView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.upload-mapping-template"),
    initialize: function(options) {
      this.options = options;
      this.options.title = bootstrappedData.title;

      PCNG.setTitle("Upload " + bootstrappedData.title);
    },

    events: {
      "click #go-back": "goBack",
      "click :submit": "upload"
    },

    render: function(){
      this.$el.html(this.template(this.options));

      return this;
    },

    toggleButton: function($button) {
      if($button.is(":disabled")) {
        $button.removeAttr("disabled");
      } else {
        $button.attr("disabled", "disabled");
      }
    },

    goBack: function(event) {
      PCNG.events.trigger("go-back");
    },

    upload: function(event){
      var $button = $(event.target);

      $("select").removeClass("error");

      this.toggleButton($button);
      var data = {
        action: "process_upload",
        numberOfColumns: $("select").length,
        deleteTable: this.options.deleteTable == true ? 1 : 0,
      };

      var takenColumns = [];
      var error = false;
      $("select").each(function(index, select) {
        if (_.indexOf(takenColumns,select.value) !== -1) {
          alert("Mappings must be unique");
          $(select).addClass("error");
          error = true;
          return false;
        }
        data[select.name] = select.value;

        if (select.value != "skip") {
          takenColumns.push(select.value);
        }
      });

      if (error) {
        this.toggleButton($button);
        return;
      }


      $.ajax({
        url: 'custom_diagnosis.ibx',
        type: 'POST',
        data: data,
        dataType: 'json',
        success: function(response){
          PCNG.events.trigger("upload-summary", response);
        },
        error: function(response) {
          alert("Could not process upload");
        }
      })
      .complete(function(){
        $button.removeAttr('disabled');
      });

    }

  });
  return UploadMappingView;
});


