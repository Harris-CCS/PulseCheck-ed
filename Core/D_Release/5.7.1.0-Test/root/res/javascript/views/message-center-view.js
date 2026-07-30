define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");

  var MessageFolderView = require("views/message-folder-view");

  var MessageCenterView = Backbone.View.extend({
    template: Templates.getTemplate("message-center.message-center"),
    initialize: function(options) {
      this.def = options.def;
      this.tabs = {};
      this.views = {};
      this.tabIndex = 0;
    },
    events: {
      "click .message-center-tabs li" : "selectFolder"
    },
    render: function() {
      this.setElement(this.template());
      return this;
    },
    addTab: function(tab, view, select) {
      var tabName = tab.title+'-'+this.tabIndex++;
      this.tabs[tabName] = tab;
      $('<li id="message-center-tab-'+tabName+'">')
        .data("name", tabName)
        .html(tab.title)
        .appendTo(this.$(".message-center-tabs"));
      if (view) {
        this.addView(tabName, view);
      }
      if (select) {
        this.selectFolder(tabName);
      }
    },
    addView: function(tabName, view) {
      this.listenTo(view, "close", this.removeTab);
      this.$("#message-center-folders").append(view.render().el);
      this.views[tabName] = view;;
    },
    removeView: function(tabName) {
      this.stopListening(this.views[tabName]);
      this.views[tabName].remove();
      delete this.views[tabName];
    },
    removeTab: function(tabName) {
      if (tabName instanceof Backbone.View) {
        _.each(this.views, function(view, name) {
          if (view == tabName) {
            tabName = name;
          }
        });
      }
      this.$("li#message-center-tab-"+tabName).remove();
      delete this.tabs[tabName];

      this.removeView(tabName);
      var $firstTab = this.$(".message-center-tabs").children().first();
      if ($firstTab.length) {
        this.selectFolder($firstTab.data("name"));
      }
      else {
        PCNG.events.trigger("composeMessage");
      }
    },
    selectFolder: function(tabName) {
      if (_.isObject(tabName)) {
        tabName = $(tabName.target).data('name');
      }

      var $tabs = this.$(".message-center-tabs");
      $tabs.children().each(function() {
        var $tab = $(this);
        if ($tab.data('name') == tabName) {
          $tab.addClass('selected');
        }
        else {
          $tab.removeClass('selected');
        }
      });

      if (_.isUndefined(this.views[tabName])) {
        var view = new MessageFolderView({tab: this.tabs[tabName], def: this.def});
        this.addView(tabName, view);
        view.collection.fetch();
      }
      _.each(this.views, function(view, name) {
        view.showFolder(name == tabName);
      });
    },
    hideTabs: function() {
      this.$(".message-center-tabs").hide();
    }
  });

  return MessageCenterView;
});
