define(function(require) {
    var _ = require("underscore");
    var $ = require("jquery");
    var PCNG = require("lib/pcng");
    var Templates = require("lib/templates");
    var BaseView = require("views/base-view");
    require("lib/helpers/row-helpers")
    require("lib/helpers/math-helpers")

    var ListView = BaseView.View.extend({
        template: Templates.getTemplate("flowsheet.admin-flowsheet-assessments-template"),
        initialize: function(options) {
            PCNG.setTitle("Flowsheet Editor");
            this.listenTo(this.collection, "sync", this.render);
        },

        events: {
            "click .assessment a": "renderEditView",
            "click .actions": "triggerAction"
        },

        render: function() {
            var data = {
              assessments: this.collection.map(function(model) {
                var assessment = model.toJSON();
                assessment.measurements = model.getMeasurements();
                return assessment;
              })
            };

            this.$el.html(this.template(data));
            return this;
        },

        renderEditView: function(event) {
            this.triggerRenderView("Edit");
        }


    });

    return ListView;
});
