define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");
  var DateTime = require("lib/date-time");

  var DemographicsStandardsModel = require("models/demographics-standards/demographics-standards");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("demographics-standards.edit"),
    initialize: function(options) {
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
      PCNG.setTitle("Edit OMB Standard Codes");
      if (this.model) {
        this.$el.html(this.template(this.model.getData()));
      }
      return this;
    },
    update: function() {
      var data = AdminSearchModule.serializeForm("demographics-standards-edit", DemographicsStandardsModel.required, false);
	  data.code = this.model.get("code");
	  data.id = this.model.get("code");
	  data.altCode = data.altcode; // hack until figure out what's up with altcode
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
      alert("Could not update Demographics Standards.");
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
