define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");

  var MedicationModel = require("models/medication-indication/indicationlist");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("medication-indication.medications"),
    initialize: function(options) {
      if (this.model) {
        this.listenTo(this.model, "invalid", this.invalid);
        this.listenTo(this.model, "sync", this.saved);
        this.listenTo(this.model, "error", this.error);
      }
    },
    events: {
      "click [type=checkbox]": "update",
      "click .collapsed, .expanded": "accordian",
      "click .collapsed-all": "expand",
      "click .expanded-all": "collapse",
      "click #indication-medications span.link": "displaySubCatDrugs"
    },
    render: function() {
      this.model = new MedicationModel(this.collection);
      if (this.model) {
        this.$el.html(this.template(this.model.getData()));
        setTimeout(function() {
          $('#indication-medications').find('input[type=checkbox]:checked').each(function() {
            $(this).parent().parent().find('span.collapsed').click();
          });
        }, 500);
      }
      return this;
    },
    update: function(evt) {
      var cbk = $(evt.target);
      if (cbk.data('is_cat')) {
        var ul = cbk.parent();
        ul.find('.collapsed').click();
        if (cbk.is(':checked')) {
          cbk.attr('title', "Deselect all " + cbk.data('name'));
          ul.find('li input[type=checkbox]:not(:checked)').click();
        }
        else {
          cbk.attr('title', "Select all " + cbk.data('name'));
          ul.find('li input[type=checkbox]:checked').click();
        }
      }
      else {
        if (cbk.is(':checked')) {
          this.model.save(
            {id: evt.target.value},
            {success: function(model, response) {
              cbk.data('id', response.id);
              bootstrappedData.medList[response.subCat] = response.id;
            }}
          );
        }
        else {
          this.model.set('id', cbk.data('id'));
          this.model.destroy();
          delete bootstrappedData.medList[this.model.attributes.subCat];
        }
        var data = AdminSearchModule.serializeForm("indication-medications", MedicationModel.required, false);
        this.model.set(data);
      }
    },
    accordian: function(evt) {
      $(evt.target)
        .toggleClass('collapsed')
        .toggleClass('expanded')
        .parent().find('li')
          .toggle();
    },
    displaySubCatDrugs: function(evt) {
      var subCat = $(evt.target);
      var newWindow=window.open('/meds_in_sub_category.ibx?sub_cat=' + subCat.data('subcat') + "&title=" + encodeURIComponent(subCat.text()),'new','toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,resizable=yes,height=300,width=500,alwaysRaised=yes');
    },
    saved: function(model) {
      this.goBack();
    },
    error: function(model) {
      alert("Could not update Indication.");
    },
    goBack: function() {
      location.hash = "";
      this.triggerRenderView("list");
    },
    invalid: function(model, error) {
      alert(error);
    },
    collapse: function(evt) {
      $(evt.target).toggleClass("expanded-all").toggleClass("collapsed-all");
      $('#indication-medications span.expanded').click();
    },
    expand: function(evt) {
      $(evt.target).toggleClass("expanded-all").toggleClass("collapsed-all");
      $('#indication-medications span.collapsed').click();
    }
  });

  return EditView;
});
