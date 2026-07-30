define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");

  var DemographicsStandardsModel = require("models/demographics-standards/demographics-standards");
  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("demographics-standards.edit"),
    initialize: function(options) {
      if (!bootstrappedData.write) {
        this.goBack();
      }
    },
    events: {
      "click :submit": "add"
    },
    render: function() {
      PCNG.setTitle("Add OMB Standards Code");
      this.model = new DemographicsStandardsModel(this.collection.length);
      this.listenTo(this.model, "invalid", this.invalid);
      this.listenTo(this.model, "sync", this.saved);
      this.listenTo(this.model, "error", this.error);
      this.$el.html(this.template(this.model.getData()));

      this.$(".input-code")
        .keyup(function() {
          $(this).change()
        })
        .change(function() {
          $(this).val($(this).val().toUpperCase().replace(/[^A-Z_0-9-]/g,''));
        });
      return this;
    },
    add: function() {
      var data = AdminSearchModule.serializeForm("demographics-standards-edit", DemographicsStandardsModel.required, false);
      var matching = this.collection.findCode(data.code);
      if (matching) {
        alert("Code "+data.code+" is already assigned to "+matching.get("description")+".");
        return;
      }
      var descripmatch = this.collection.findDescription(data.description);
      if (descripmatch) {
        alert("Description "+data.description+" is already assigned to "+descripmatch.get("code")+".");
        return;
      }
	  data.type = bootstrappedData.demoCode;
	  data.site = bootstrappedData.demoSite;
	  data.altCode = data.altcode; // hack until figure out what's up with altcode
      this.model.set(data);

      this.collection.create(this.model, {wait: true});
    },
    saved: function(model) {
      this.render();
    },
    error: function(model) {
      alert("Could not create "+model.get("description")+".");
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
