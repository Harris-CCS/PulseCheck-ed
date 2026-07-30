define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");


  var CustomDiagnosisModel = require("models/custom-diagnosis/custom-diagnosis-model");

  var AddCustomDiagnosisView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.add-custom-diagnosis-template"),
    initialize: function(options) {
      this.code_maxlength = options.code_maxlength;
      this.description_maxlength = options.description_maxlength;

      PCNG.setTitle("Add " + bootstrappedData.title);
    },

    events: {
      "click #add-custom-diagnosis": "createNewDiagnosis"
    },

    render: function() {

      this.$el.html(this.template({
        code_maxlength: this.code_maxlength,
        description_maxlength: this.description_maxlength
      }));
      return this;
      
    },


    createNewDiagnosis: function(event) {
      event.preventDefault();

      var $code = this.$el.find("#code");
      var $description = this.$el.find("#description");


      this.model = new CustomDiagnosisModel();
      this.model.set({code: $code.val(), name: $description.val()});

      if (!this.model.isValid()) {
        alert(this.model.validationError);
        return;
      }

      var response = this.model.sync("create", this.model, {
        success: function(model) {
          $code.val('');
          $description.val('');
        },
        error: function(model, response, options) {
          alert("Could not create entry, code already exists.");
        }
      });

    }

  });

  return AddCustomDiagnosisView;
});
