define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");
  var DateTime = require("lib/date-time");

  var DemographicsModel = require("models/demographics/demographics");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("demographics.edit"),
    initialize: function(options) {
      PCNG.setTitle("Edit " + bootstrappedData.demoType  + " Codes");
      if (this.model) {
        this.listenTo(this.model, "invalid", this.invalid);
        this.listenTo(this.model, "sync", this.saved);
        this.listenTo(this.model, "error", this.error);
      }
    },
    events: {
      "click :submit": "update"
    },
    render: function() {
      PCNG.setTitle("Edit " + bootstrappedData.demoType  + " Codes");
      if (this.model) {
        this.$el.html(this.template(this.model.getData()));
      }
      return this;
    },
    update: function() {
      var data = AdminSearchModule.serializeForm("demographics-edit", DemographicsModel.required, false);
	  data.id = this.model.get("code");
	  data.standardCode = data.standards;
      this.model.set(data);
      if (this.model.hasChanged()) {
        this.model.save(data,{wait:true});
      }
      else {
        this.goBack();
      }
    },
    saved: function(model) {
      this.goBack();
    },
    error: function(model) {
      alert("Could not update Demographics.");
    },
    goBack: function() {
      location.hash = "";
      this.triggerRenderView("list");
    },
    invalid: function(model, error) {
      alert(error);
    }
  });

  return EditView;
});
