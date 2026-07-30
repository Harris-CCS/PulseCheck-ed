define(function(require) {

    var $ = require("jquery");
    var PCNG = require("lib/pcng");
    var Templates = require("lib/templates");
    var BaseView = require("views/base-view");
    var AdminSearchModule = require("lib/modules/adminSearch");

    var AssessmentModel = require("models/flowsheet/admin-assessment-model");

    require("jqueryui");


    var AddView = BaseView.View.extend({
        template: Templates.getTemplate("flowsheet.admin-assessments-edit-template"),

        initialize: function(options) {
            this.setTitle("Add Assessment");
        },

        setTitle: function(name) {
            PCNG.setTitle("Flowsheet Editor - " + name);
        },

        events: {
            "click .go-back": "goBack", 
            "click .status-toggle": "removeMeasurement",
            "click :submit": "createAssessment",
            "click .add-new": "addMeasurement"
        },

        render: function() {
            this.model = new AssessmentModel({
                position: this.collection.length
            });
            this.listenTo(this.model, "sync", this.saved);
            this.listenTo(this.model, "error", this.error);
            this.listenTo(this.model, "invalid", this.invalid);

            this.$el.html(this.template({}));

            this.$("ul#measurements-list").sortable({
                tolerance: "pointer",
                containment: ".admin-form",
                revert: 300,
                axis: "y",
                zIndex: 1000,
                placeholder: "ui-state-highlight"
            });

            this.measurementsCount = 0;

            return this;
        },

        addMeasurement: function() {
          var $newMeasurement = $(this.$("span#new-measurement").html())
            .attr("id", "measurement-"+this.measurementsCount++);

          this.$("ul#measurements-list")
            .append($newMeasurement)
            .sortable("refresh");
        },

        removeMeasurement: function(e) {
          $(e.currentTarget).parent().remove();
          this.$("#measurement-list").sortable("refresh");
        },

        createAssessment: function() {
          if (this.processing === true) {
            return;
          }
          var form = AdminSearchModule.serializeForm("edit");
          var matching = this.collection.findName(form.name || "");
          if (matching) {
            alert("Name "+form.name+" already exists.");
            return;
          }

          var data = {
            name: form.name,
            measurements: JSON.stringify(
              _.chain(this.$("ul#measurements-list").sortable("toArray"))
                .map(function(id, position) {return $("li#"+id).find("input").val();})
                .filter(function(measurement) {return /\S/.test(measurement);})
                .value()
            )
          };

          this.processing = true;
          this.model.set(data);
          this.collection.create(this.model, {wait: true});
        },

        saved: function(model) {
          this.processing = false;
          this.render();
        },

        error: function(model) {
          this.processing = false;
          alert("Could not create "+model.get("name")+".");
        },

        invalid: function(model, error) {
          this.processing = false;
          alert(error);
        },

        goBack: function() {
          location.hash = "";
          this.triggerRenderView("list");
        }
    });

    return AddView;
});
