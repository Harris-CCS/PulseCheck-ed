define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  require("lib/helpers/form-helpers");

  var Templates = require("lib/templates");
  var CustomDiagnosisModel = require("models/custom-diagnosis/custom-diagnosis-model");

  var EditCustomDiagnosisView = PCNG.App.extend({
    template: Templates.getTemplate("custom-diagnosis.edit-template"),
    initialize: function(options) {

      this.model = new CustomDiagnosisModel({code: options.code});

      this.code_maxlength = options.code_maxlength;
      this.description_maxlength = options.description_maxlength;

      PCNG.setTitle("Edit " + bootstrappedData.title);

      var that = this;

      // This is not an async request, we need the model to render the template
      $.ajax({
          url: "pcng/api/customdiagnosis/" + this.model.get("code"),
          type: "GET",
          async: false,
          success: function(response) {
            that.model.set(response);
          },
          error: function(response) {
            alert("Could not find code.");
          }
      });


    },

    events: {
      "click #edit-custom-diagnosis": "update",
      "click #Activate-custom-diagnosis": "toggleStatus",
      "click #Inactivate-custom-diagnosis": "toggleStatus"
    },

    render: function(){

      var status = "Inactivate";
      if (this.model.get("status") == "I") {
        status = "Activate";
      }

      var data = {
        diagnosis: this.model.attributes,
        status: status,
        code_maxlength: this.code_maxlength,
        description_maxlength: this.description_maxlength
      };



      this.$el.html(this.template(data));
      return this;

    },

    update: function(event) {

      var description = $("#description").val();
      var status = $("#status").val();

      this.model.set({
          name: description, 
          status: status
      });

      this.model.save(this.model.attributes, {
        success: function(model) {

        },
        error: function(model, response, options) {
          alert("Could not update.");
        },
        code_maxlength: this.code_maxlength,
        description_maxlength: this.description_maxlength
      });
    }

  });
  return EditCustomDiagnosisView;
});


