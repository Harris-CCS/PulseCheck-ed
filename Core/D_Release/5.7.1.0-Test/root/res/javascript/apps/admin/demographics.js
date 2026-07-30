define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var BaseApp = require("apps/base-app");

  var CSS = require("lib/stylesheets");

  var DemographicsCollection = require("collections/demographics/demographics");

  var ActionsView = require("views/elements/actions-view");
  var ListView = require("views/demographics/list");
  var EditView = require("views/demographics/edit");
  var AddView = require("views/demographics/add");
  var UploadView = require("views/demographics/upload");
  var SortView = require("views/demographics/sort");

  var demographicsCollection = new DemographicsCollection();
  CSS.load("admin/demographics");

  var Demographics = BaseApp.App.extend({
    defaultView: 'list',
    initialize: function() {
      var view = PCNG.getView();

      this.listenTo(PCNG.events, "actions.click", this.renderView);
      this.listenTo(PCNG.events, "toast", this.toast);

	  this.refreshList = false;
      this.renderView(view);
    },
    renderActionsView: function(view) {
      if (this.actionsView) {
        this.actionsView.remove();
      }
      var links = ["add", "list"];
      if (bootstrappedData.demoSort) {
        links.push("sort");
      }
      if (bootstrappedData.demoUpload) {
        links.push("upload", "extract");
      }
      this.actionsView = new ActionsView({
        href: "",
        links: links,
        currentView: view
      });
      $("#app-links").html(this.actionsView.render().el);
    },
    actions: {
      list: function() {
        this.renderActionsView("list");

		if (this.refreshList) {
			demographicsCollection = new DemographicsCollection();
			this.refreshList = false;
		}
		
        this.view = new ListView({
          collection: demographicsCollection
        });
      },
      edit: function(code) {
        this.refreshList = true;
        this.renderActionsView("edit");
        var demographicsModel = demographicsCollection.findCode(code);
        var editView = new EditView({
          model: demographicsModel
        });
        if (!demographicsModel) {
          this.listenToOnce(demographicsCollection, "sync", function(collection) {
            this.renderView("edit");
          });
        }
        this.view = editView;
      },
      add: function() {
        this.refreshList = true;
        this.renderActionsView("add");
        this.view = new AddView({
          collection: demographicsCollection
        });
      },
      extract: function() {
        window.location = "?action=extract&t=" + bootstrappedData.demoCode;
      },
      upload: function() {
		this.refreshList = true;
        this.renderActionsView("upload");
        this.view = new UploadView();
      },
      sort: function() {
        this.renderActionsView("sort");
        this.view = new SortView({
          collection: demographicsCollection
        });
      }
    }
  });

  return Demographics;
});
