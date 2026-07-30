define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");
  var Templates = require("lib/templates");

  var CustomStatusesCollection = require("collections/medsvc-custom-status/custom-statuses");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/medsvc-custom-status/list");
  var EditView = require("views/medsvc-custom-status/edit");
  var AddView = require("views/medsvc-custom-status/add");
  var SortView = require("views/medsvc-custom-status/sort");

  var customStatusesCollection = new CustomStatusesCollection();
  CSS.load("admin/medsvc-custom-statuses");

  var MedsvcCustomStatus = BaseApp.App.extend({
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
          collection: customStatusesCollection
        });
      },
      edit: function(code) {
        this.renderActionsView("edit");
        var customStatusModel = customStatusesCollection.findCode(code);
        var editView = new EditView({
          model: customStatusModel
        });
        if (!customStatusModel) {
          this.listenToOnce(customStatusesCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.renderActionsView("add");
        this.view = new AddView({
          collection: customStatusesCollection
        });
      },
      sort: function() {
        this.renderActionsView("sort");
        this.view = new SortView({
          collection: customStatusesCollection
        });
      }
    }
  });

  return MedsvcCustomStatus;
});
