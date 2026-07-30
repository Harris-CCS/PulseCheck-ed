define(function(require) {
    var $ = require("jquery");
    var PCNG = require("lib/pcng");
    var Templates = require("lib/templates");
    var BaseView = require("views/base-view");
    var DateTime = require("lib/date-time");
    var AdminSearchModule = require("lib/modules/adminSearch");
    var Handlebars = require("handlebars");

    require("lib/helpers/row-helpers")
    require("lib/helpers/form-helpers");
    require("jqueryui");

    Handlebars.registerHelper('formatName', function(firstname, lastname) {
        firstname = Handlebars.Utils.escapeExpression(firstname);
        lastname = Handlebars.Utils.escapeExpression(lastname);

        if (lastname == "") {
            return firstname;
        }

        if (firstname == "") {
            return lastname;
        }

        return lastname + ", " + firstname;
    });

    var EditView = BaseView.View.extend({
        template: Templates.getTemplate("flowsheet.admin-assessments-edit-template"),

        initialize: function(options) {
          this.measurementsCount = 0;
          if (this.model) {
            this.listenTo(this.model, "sync", this.saved);
            this.listenTo(this.model, "error", this.error);
            this.listenTo(this.model, "invalid", this.invalid);
            this.setTitle(this.model.get("name"));
          }
        },

        setTitle: function(name) {
            PCNG.setTitle("Flowsheet Editor - " + name);
        },

        events: {
            "click .go-back": "goBack", 
            "click .status-toggle": "removeMeasurement",
            "click :submit": "updateAssessment",
            "click .add-new": "addMeasurement",
        },

        render: function() {
          if (this.model) {
            this.$el.html(this.template(this.model.toJSON()));

            this.$("ul#measurements-list").sortable({
                tolerance: "pointer",
                containment: ".admin-form",
                revert: 300,
                axis: "y",
                zIndex: 1000,
                placeholder: "ui-state-highlight"
            });

            var measurements = this.model.getMeasurements();;
            _.each(measurements, function(measurement){
              this.addMeasurement(measurement);
            }, this);

          }
          return this;
        },

        addMeasurement: function(measurement) {
          var $newMeasurement = $(this.$("span#new-measurement").html())
            .attr("id", "measurement-"+this.measurementsCount++);
          if (_.isString(measurement)) {
            $newMeasurement.find("input").val(measurement);
          }

          this.$("#measurements-list")
            .append($newMeasurement)
            .sortable("refresh");
        },

        removeMeasurement: function(e) {
          $(e.currentTarget).parent().remove();
          this.$('ul#measurement-list').sortable("refresh");
        },

        updateAssessment: function(event) {
            if (this.processing === true) {
                return;
            }

            var form = AdminSearchModule.serializeForm("edit");

            var typeId = this.model.get("id");
            var data = {
              name: form.name,
              status: form.status,
              measurements: JSON.stringify(
                _.chain(this.$("ul#measurements-list").sortable("toArray"))
                  .map(function(id, position) {return $("li#"+id).find("input").val();})
                  .filter(function(measurement) {return /\S/.test(measurement);})
                  .value()
              )
            };

            this.model.set(data);
            if (this.model.hasChanged()) {
              this.processing = true;
              this.model.save(data, {wait:true});
            }
            else {
              this.goBack();
            }
        },

        saved: function(model) {
          this.processing = false;
          this.goBack();
        },

        error: function(model) {
          this.processing = false;
          this.model.set(this.model.previousAttributes());
          alert("Cound not update assessment: "+model.get("name")+".");
        },

        invalid: function(model, error) {
          this.processing = false;
          this.model.set(this.model.previousAttributes());
          alert(error);
        },

        goBack: function() {
          location.hash = "";
          this.triggerRenderView("list");
        }
    });

    return EditView;
});
