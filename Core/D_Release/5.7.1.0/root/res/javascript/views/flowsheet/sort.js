define(function(require) {

    var $ = require("jquery");
    var PCNG = require("lib/pcng");
    var Templates = require("lib/templates");
    var BaseView = require("views/base-view");
    var Handlebars = require("handlebars");

    require("lib/helpers/math-helpers");
    require("jqueryui");

    var SortView = BaseView.View.extend({
        template: Templates.getTemplate("flowsheet.admin-assessments-sort-template"),
        initialize: function(options) {
            PCNG.setTitle("Flowsheet Editor - Sort");
            this.listenTo(this.collection, "sync", this.render);
        },

        events: {
            "click :submit": "updateOrder",
            "click .go-back": "goBack"
        },

        render: function() {
            this.$el.html(this.template(this.collection.toJSON()));

            this.$("ul#assessments-list").sortable({
                tolerance: "pointer",
                containment: "#sort",
                revert: 300,
                axis: "y",
                zIndex: 1000
            });

            return this;
        },

        updateOrder: function(event){
            this.pending = {};

            var that = this;
            var assessmentIds = this.$("ul#assessments-list").sortable("toArray");
            _.each(assessmentIds, function(id, position) {
              var model = this.collection.get(id);
              var data = {position: position};
              model.set(data);
              if (model.hasChanged()) {
                this.pending[model.get("id")] = "pending";
                model.save(data, {
                  wait: true,
                  success: function(model) {
                    that.pending[model.get("id")] = "saved";
                    that.checkPending();
                  },
                  error: function(model) {
                    that.pending[model.get("id")] = "failed";
                    that.checkPending();
                  }
                });
              }
            }, this);
            this.collection.sort();
            this.checkPending();
        },

        checkPending: function() {
          if (_.contains(this.pending, "pending")) {
            return;
          }
          if (_.contains(this.pending, "failed")) {
            alert("Could not update sort order.");
          }
        },

        goBack: function() {
          location.hash = "";
          this.triggerRenderView("list");
        }
    });

    return SortView;
});
