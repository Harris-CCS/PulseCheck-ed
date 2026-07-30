define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");

  var CustomStatusModel = require("models/medsvc-custom-status/custom-status");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("medsvc-custom-status.edit"),
    initialize: function(options) {
      this.templateCounter = 0;
      if (!bootstrappedData.write) {
        this.goBack();
      }
    },
    events: {
      "click #add-template": "addTemplate",
      "click .ui-icon-close": "removeTemplate",
      "click :submit": "add"
    },
    render: function() {
      this.model = new CustomStatusModel(this.collection.getNextPosition());
      this.listenTo(this.model, "invalid", this.invalid);
      this.listenTo(this.model, "sync", this.saved);
      this.listenTo(this.model, "error", this.error);
      this.$el.html(this.template(this.model.getData()));
      this.$("ul#template-list").sortable({
        tolerence: "pointer",
        containment: "#custom-status-edit",
        revert: 300,
        axis: "y",
        zIndex: 1000
      });

      this.$(".input-code")
        .keyup(function() {
          $(this).change()
        })
        .change(function() {
          $(this).val($(this).val().toUpperCase().replace(/[^A-Z_0-9]/g,''));
        });
      return this;
    },
    add: function() {
      var data = AdminSearchModule.serializeForm("custom-status-edit", CustomStatusModel.required, false);
      var matching = this.collection.findCode(data.code);
      if (matching) {
        alert("Code "+data.code+" is already assigned to "+matching.get("description")+".");
        return;
      }
      data.template = JSON.stringify({
        list: _.chain(this.$("ul#template-list").sortable("toArray"))
          .map(function(id) {return $("#"+id).find("input").val();})
          .filter(function(value) {return /\S/.test(value);})
          .value(),
        freetext: this.$("input#include-freetext").prop("checked")
      });
      this.model.set(data);
      this.collection.create(this.model, {wait: true});
    },
    saved: function(model) {
      $.get("/create_interface_trigger.ibx?action=medsvc_custom_status&code=" + model.get("code"));
      this.render();
    },
    error: function(model) {
      alert("Could not create "+model.get("description")+".");
    },
    addTemplate: function() {
      var $newTemplate = $(this.$("span#new-template").html())
        .attr("id", "template-"+this.templateCounter++);
      this.$("ul#template-list")
        .append($newTemplate)
        .sortable("refresh");
    },
    removeTemplate: function(e) {
      $(e.currentTarget).parent().detach();
      this.$(".sortable").sortable("refresh");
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
