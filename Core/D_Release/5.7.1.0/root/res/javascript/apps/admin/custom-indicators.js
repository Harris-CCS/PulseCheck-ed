define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");
  var Templates = require("lib/templates");

  var CustomIndicatorsCollection = require("collections/custom-indicators/custom-indicators");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/custom-indicators/list");
  var EditView = require("views/custom-indicators/edit");
  var AddView = require("views/custom-indicators/add");
  var SortView = require("views/custom-indicators/sort");
  var UploadView = require("views/custom-indicators/upload");

  var customIndicatorsCollection = new CustomIndicatorsCollection();
  CSS.load("admin/custom-indicators");

  var CustomIndicators = BaseApp.App.extend({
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
        links: ["add", "list", "sort", "upload"],
        currentView: view
      });
      $("#app-links").html(this.actionsView.render().el);
    },
    actions: {
      list: function() {
        this.renderActionsView("list");
        this.view = new ListView({
          collection: customIndicatorsCollection
        });
      },
      edit: function(code) {
        this.renderActionsView("edit");
        var customIndicatorsModel = customIndicatorsCollection.findCode(code);
        var editView = new EditView({
          model: customIndicatorsModel
        });
        if (!customIndicatorsModel) {
          this.listenToOnce(customIndicatorsCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.renderActionsView("add");
        this.view = new AddView({
          collection: customIndicatorsCollection
        });
      },
      sort: function() {
        //this.renderActionsView("sort");
        //this.view = new SortView({
        //  collection: customIndicatorsCollection
        //});
        //// Redirect to the perl page
        window.location = "?action=sort";
      },
      upload: function() {
        //// Redirect to the perl page
        window.location = "ibex7v.ibx";
      }
    }
  });

  return CustomIndicators;
});
