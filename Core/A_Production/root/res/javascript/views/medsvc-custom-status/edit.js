define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");
  var DateTime = require("lib/date-time");

  var CustomStatusModel = require("models/medsvc-custom-status/custom-status");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("medsvc-custom-status.edit"),
    initialize: function(options) {
      this.templateCounter = 0;
      if (this.model) {
        this.listenTo(this.model, "invalid", this.invalid);
        this.listenTo(this.model, "sync", this.saved);
        this.listenTo(this.model, "error", this.error);
      }
    },
    events: {
      "click #add-template": "addTemplate",
      "click .ui-icon-close": "removeTemplate",
      "click :submit": "update"
    },
    render: function() {
      if (this.model) {
        this.$el.html(this.template(this.model.getData()));
        this.$("ul#template-list").sortable({
          tolerence: "pointer",
          containment: "#custom-status-edit",
          revert: 300,
          axis: "y",
          zIndex: 1000
        });

        var templateList = [];
        var freetext = false;
        try {
          var template = $.parseJSON(this.model.get('template'));
          templateList = template.list;
          freetext = template.freetext;
        } catch (error) {}
        _.each(templateList, function(item) {
          this.addTemplate(item);
        }, this);
        this.$("input#include-freetext").prop("checked", freetext);
      }
      return this;
    },
    update: function() {
      var data = AdminSearchModule.serializeForm("custom-status-edit", CustomStatusModel.required, false);
      data.template = JSON.stringify({
        list: _.chain(this.$("ul#template-list").sortable("toArray"))
          .map(function(id) {return $("#"+id).find("input").val();})
          .filter(function(value) {return /\S/.test(value);})
          .value(),
        freetext: this.$("input#include-freetext").prop("checked")
      });
      this.model.set(data);
      if (this.model.hasChanged()) {
        this.model.save(data,{wait:true});
      }
      else {
        this.goBack();
      }
    },
    saved: function(model) {
      $.get("/create_interface_trigger.ibx?action=medsvc_custom_status&code=" + model.get("code"));
      this.goBack();
    },
    error: function(model) {
      alert("Could not update Custom Status.");
    },
    addTemplate: function(value) {
      var $newTemplate = $(this.$("span#new-template").html())
        .attr("id", "template-"+this.templateCounter++);
      if (_.isString(value)) {
        $newTemplate.find("input").val(value);
      }

      this.$("ul#template-list")
        .append($newTemplate)
        .sortable("refresh");
    },
    removeTemplate: function(e) {
      $(e.currentTarget).parent().detach();
      this.$("ul#telplate-list").sortable("refresh");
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
