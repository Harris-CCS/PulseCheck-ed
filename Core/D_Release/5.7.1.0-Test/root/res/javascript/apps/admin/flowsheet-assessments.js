define(function(require) {

    var $ = require("jquery");

    var PCNG = require("lib/pcng");
    var BaseApp = require("apps/base-app");

    var CSS = require("lib/stylesheets");

    var ActionsView = require("views/elements/actions-view");
    var ListView = require("views/flowsheet/list");
    var EditView = require("views/flowsheet/edit");
    var SortView = require("views/flowsheet/sort");
    var AddView = require("views/flowsheet/add");

    var FlowsheetAssessmentCollection = require("collections/flowsheet/admin-assessments");
    var AdminAssessmentModel = require("models/flowsheet/admin-assessment-model");

    var flowsheetAssessmentCollection = new FlowsheetAssessmentCollection();
    CSS.load("admin/flowsheet-assessments");

    var Flowsheet = BaseApp.App.extend({
        defaultView: 'list',

        initialize: function() {
          var view = PCNG.getView();

          this.listenTo(PCNG.events, "actions.click", this.renderView);
          this.listenTo(PCNG.events, "toast", this.toast);

          this.renderView(view);
        },

        renderActionsView: function(view) {
          if (this.actionsView) {
            this.actionsView.remove();
          }

          this.actionsView = new ActionsView({
            href: "",
            links: ["add", "list", "sort"],
            currentView: view
          });
          $("#app-links").html(this.actionsView.render().el);
        },

        actions: {
          list: function() {
            this.renderActionsView("list");
            this.view = new ListView({
              collection: flowsheetAssessmentCollection
            });
          },

          edit: function(id) {
            this.renderActionsView("edit");
            var adminAssessmentModel = flowsheetAssessmentCollection.get(id);
            var editView = new EditView({
              model: adminAssessmentModel
            });
            if (!adminAssessmentModel) {
              this.listenToOnce(flowsheetAssessmentCollection, "sync", function(collection) {
                this.renderView("edit");
              });
            }
            this.view = editView;
          },

          sort: function() {
            this.renderActionsView("sort");
            this.view = new SortView({
              collection: flowsheetAssessmentCollection
            });
          },

          add: function() {
            this.renderActionsView("add");
            this.view = new AddView({
              collection: flowsheetAssessmentCollection
            });
          }
        }
    });


    return Flowsheet;
});
