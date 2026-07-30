define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");

  var MedicationIndicationCollection = require("collections/medication-indication/indication");
  var MedicationIndicationListCollection = require("collections/medication-indication/indicationlist");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/medication-indication/list");
  var EditView = require("views/medication-indication/edit");
  var AddView = require("views/medication-indication/add");
  var SortView = require("views/medication-indication/sort");
  var MedicationsView = require("views/medication-indication/medications");

  var medicationIndicationCollection = new MedicationIndicationCollection();
  var medicationIndicationListCollection = new MedicationIndicationListCollection();
  CSS.load("admin/medication-indication");

  var MedIndication = BaseApp.App.extend({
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
        links: ["add", "list", "sort", "medications"],
        currentView: view
      });
      $("#app-links").html(this.actionsView.render().el);
    },
    actions: {
      list: function() {
        this.renderActionsView("list");
        this.view = new ListView({
          collection: medicationIndicationCollection
        });
      },
      edit: function(code) {
        this.renderActionsView("edit");
        var medIndicationModel = medicationIndicationCollection.findCode(code);
        var editView = new EditView({
          model: medIndicationModel
        });
        if (!medIndicationModel) {
          this.listenToOnce(medicationIndicationCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.renderActionsView("add");
        this.view = new AddView({
          collection: medicationIndicationCollection
        });
      },
      sort: function() {
        this.renderActionsView("sort");
        this.view = new SortView({
          collection: medicationIndicationCollection
        });
      },
      medications: function() {
        this.renderActionsView("medications");
        this.view = new MedicationsView({
          collection: medicationIndicationListCollection
        });
      }
    }
  });

  return MedIndication;
});
