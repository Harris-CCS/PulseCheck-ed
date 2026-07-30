define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");

  var CustomIndicatorsModel = require("models/custom-indicators/custom-indicators");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("custom-indicators.edit"),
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
      this.model = new CustomIndicatorsModel(this.collection.length);
      this.listenTo(this.model, "invalid", this.invalid);
      this.listenTo(this.model, "sync", this.saved);
      this.listenTo(this.model, "error", this.error);
      this.$el.html(this.template(this.model.getData()));
      this.$("ul#template-list").sortable({
        tolerence: "pointer",
        containment: "#custom-indicators-edit",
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
      var data = AdminSearchModule.serializeForm("custom-indicators-edit", CustomIndicatorsModel.required, false);
      var matching = this.collection.checkCode(data.code);
      if (matching) {
        alert("Code "+data.code+" is already assigned to "+matching+".");
        return;
      }
	  
	  data.patientDisplay = data.patientDisplay ? "Y" : "N";
	  data.indicatorDisplay = data.indicatorDisplay ? "Y" : "N";
	 
	  var $arr = _.chain(this.$("ul#template-list").sortable("toArray")).map(function(id) {var $li = $("#"+id); return ( $li.find("[name='c']").val());}).value();
	  var duplicates = $arr.reduce(function(acc, el, i, arr) {
	    if (arr.indexOf(el) !== i && acc.indexOf(el) < 0) acc.push(el); 
	      return acc;
      }, []);
	  var msg = "";
      if (duplicates.length == 1) {
	    msg = "Code " + duplicates + " is assigned more than once.";
	  }
	  else if (duplicates.length > 1) {
	    msg = "Codes " + duplicates + " are assigned more than once.";
	  }
	  if (msg) {
	    alert(msg);
	    return;
	  }
	  
	  data.template = JSON.stringify({
        list: _.chain(this.$("ul#template-list").sortable("toArray"))
		  .map(function(id) {var $li = $("#"+id); return ({code: $li.find("[name='c']").val(), description: $li.find("[name='desc']").val(), image: $li.find("[name='filenum']").val(), status: 'A'});})
		  .filter(function(value) {return (/\S/.test(value.code) && /\S/.test(value.description));})
		  .value()
      });
      this.model.set(data);
      this.collection.create(this.model, {wait: true});
    },
    saved: function(model) {
      //$.get("/create_interface_trigger.ibx?action=medsvc_custom_status&code=" + model.get("code"));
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
      this.$(".input-c")
        .keyup(function() {
          $(this).change()
        })
        .change(function() {
          $(this).val($(this).val().toUpperCase().replace(/[^A-Z_0-9]/g,''));
        });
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
