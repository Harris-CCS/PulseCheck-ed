define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");

  var DurationOverrideCollection = require("collections/duration-override/override");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/duration-override/list");
  var EditView = require("views/duration-override/edit");
  var AddView = require("views/duration-override/add");
  var SortView = require("views/duration-override/sort");

  var durationOverrideCollection = new DurationOverrideCollection();
  CSS.load("admin/duration-override");

  var DurOverride = BaseApp.App.extend({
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
          collection: durationOverrideCollection
        });
      },
      edit: function(code) {
        this.renderActionsView("edit");
        var durOverrideModel = durationOverrideCollection.findCode(code);
        var editView = new EditView({
          model: durOverrideModel
        });
        if (!durOverrideModel) {
          this.listenToOnce(durationOverrideCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.renderActionsView("add");
        this.view = new AddView({
          collection: durationOverrideCollection
        });
      },
      sort: function() {
        this.renderActionsView("sort");
        this.view = new SortView({
          collection: durationOverrideCollection
        });
      }
    }
  });

  return DurOverride;
});
