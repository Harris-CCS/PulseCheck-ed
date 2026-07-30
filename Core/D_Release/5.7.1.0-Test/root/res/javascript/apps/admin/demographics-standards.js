define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");

  var DemographicsStandardsCollection = require("collections/demographics-standards/demographics-standards");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/demographics-standards/list");
  var EditView = require("views/demographics-standards/edit");
  var AddView = require("views/demographics-standards/add");

  var demographicsStandardsCollection = new DemographicsStandardsCollection();
  CSS.load("admin/demographics-standards");

  var DemographicsStandards = BaseApp.App.extend({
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
        links: ["add", "list"],
        currentView: view
      });
      $("#app-links").html(this.actionsView.render().el);
    },
    actions: {
      list: function() {
        this.renderActionsView("list");
        this.view = new ListView({
          collection: demographicsStandardsCollection
        });
      },
      edit: function(code) {
        this.renderActionsView("edit");
        var demographicsStandardsModel = demographicsStandardsCollection.findCode(code);
        var editView = new EditView({
          model: demographicsStandardsModel
        });
        if (!demographicsStandardsModel) {
          this.listenToOnce(demographicsStandardsCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.renderActionsView("add");
        this.view = new AddView({
          collection: demographicsStandardsCollection
        });
      },
    }
  });

  return DemographicsStandards;
});
