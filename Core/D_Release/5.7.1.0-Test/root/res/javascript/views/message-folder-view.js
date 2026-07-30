define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var Templates = require("lib/templates");

  var MessagesCollection = require("collections/messages-collection");
  var MessageRowView = require("views/message-row-view");
  var MessageDetailView = require("views/message-detail-view");
  var MessageComposeView = require("views/message-compose-view");

  var MessageFolderView = Backbone.View.extend({
    template: Templates.getTemplate("message-center.messages-folder"),
    initialize: function(options) {
      this.tab = options.tab;
      this.def = options.def;
      this.collection = new MessagesCollection([], {folder: this.tab.title});
      this.actionList = {};
      this.listViews = {};
      this.messageView;

      this.listenTo(this.collection, 'add', this.addOne);
      this.listenTo(this.collection, 'remove', this.removeOne);
      this.listenTo(this.collection, 'sync', this.sort);
      this.listenTo(this.collection, 'selected', this.showMessage);
      this.listenTo(this.collection, 'checked', this.selectMessage);
    },
    events: {
      "mouseover .message-list-display" : "hideToolbars",
      "click .message-toolbar-link"     : "toolbarClick"
    },
    hideToolbars: function() {
      this.$(".message-list-toolbar").children().menu("blur").menu("collapseAll");
    },
    toolbarClick: function(event) {
      var $li = $(event.target).closest("li");
      var $ul = $li.closest("ul.message-toolbar-menu");
      if ($ul.hasClass("message-list-action")) {
        var action = $li.data("action");
        if (!action) {
          return;
        }
        else if (action == "status") {
          _.each(this.actionList, function(message) {
            message.save({status: $li.data("value")},{validate:false});
          }, this);
        }
        else if (action == "print") {
          var url = "ibex7o.ibx?" +
          _.chain(this.actionList)
            .keys()
            .map(function(id) {return "message_id="+id})
            .value()
            .join("&");
          $.ajax(url);
        }
        _.each(this.actionList, function(message) {
          this.listViews[message.get("id")].uncheck();
        }, this);
      }
      else if ($ul.hasClass("message-list-filter")) {
        var value = $li.data("value");
        if (value == "refresh") {
          this.collection.fetch();
          return;
        }
        var filter = $li.data("filter");
        if (!filter) {
          return;
        }
        $ul.find(".message-list-filtered").html(filter);
        this.collection.setFilter(value);
      }
      else if ($ul.hasClass("message-list-sort")) {
        var name = $li.data("name");
        if (!name) {
          return;
        }
        var $current = $ul.children().first();
        var field = $li.data("field");
        var order = !!$li.data("order");
        if ($current.data("field") == field) {
          order = !$current.data("order");
        }
        else {
          $current.data("field", field);
        }
        $current.data("order", order);

        $current.find(".message-list-sort-icon-down").toggle(order);
        $current.find(".message-list-sort-icon-up").toggle(!order);
        $current.find(".message-list-sorted").html(name);
        this.collection.setSort(field,order);
      }
    },
    render: function() {
      var data = {
        folder: this.tab.title,
        states: this.getStates(),
        sorts:  this.getSorts()
      };
      this.setElement(this.template(data));

      this.$(".message-toolbar-menu").menu({
        position:{my: "left top", at: "left bottom"},
        icons: {submenu: "ui-icon-carat-1-s"}
      });

      this.showMessage();

      if (this.collection.length) {
        this.collection.each(this.addOne, this);
        this.sort();
      }
      return this;
    },
    addOne: function(message) {
      var view = new MessageRowView({model: message, def: this.def});
      this.listViews[message.get('id')] = view.render();

      this.placeMessage(message);
    },
    removeOne: function(message) {
      var messageId = message.get('id');
      if (this.listViews[messageId]) {
        this.listViews[messageId].remove();
        delete this.listViews[messageId];
        this.selectMessage(message, false);
      }
    },
    sort: function() {
      this.collection.each(this.placeMessage, this);
    },
    placeMessage: function(message) {
      var $row = this.listViews[message.get('id')].$el;

      var at = this.collection.indexOf(message);
      var $list = this.$(".message-list-display");
      var $next = $list.find('li:eq('+at+')');

      if ($next.length) {
        if ($row.get(0) != $next.get(0)) {
          $next.before($row);
        }
      }
      else {
        $list.append($row);
      }
    },
    showFolder: function(show) {
      this.$el.toggle(show);
    },
    showMessage: function(message) {
      if (message && message.get("more")) {
        this.collection.fetchMore();
        return;
      }
      if (this.messageView) {
        this.stopListening(this.messageView);
        this.messageView.remove();
      }

      this.messageView = new MessageDetailView({model:message, states: this.getStates()});
      this.listenTo(this.messageView, "closeMessage", this.showMessage);

      this.$el.append(this.messageView.render().el);
    },
    selectMessage: function(message, checked) {
      if (checked) {
        this.actionList[message.get("id")] = message;
      }
      else {
        delete this.actionList[message.get("id")];
      }
      var hideActions = !_.size(this.actionList);
      this.$(".message-list-filter").toggle(hideActions);
      this.$(".message-list-sort").toggle(hideActions);
      this.$(".message-list-action").toggle(!hideActions);
    },
    getStates: function() {
      var states = [];
      _.each(this.tab.states , function(state) {
        states.push(_.extend({value: state}, this.def.states[state]));
      }, this);
      return states;
    },
    getSorts: function() {
      var sorts = [];
      _.each(this.tab.sorts, function(sort, i) {
        sorts.push(_.extend({field: sort}, this.def.sorts[sort]));
      }, this);
      return sorts;
    }
  },
  {
    tabs: ["inbox","sent"],
    folders: {
      inbox: {
        states: ['A','U','I'],
        sorts:  ['datetime','sender','subject','status']
      },
      sent: {
        states: ['A','I'],
        sorts:  ['datetime','subject','status']
      }
    },
    states: {
      A: {
        action: "Acknowledge",
        filter: "Acknowledged"
      },
      U: {
        action: "Unacknowledge",
        filter: "Unacknowledged"
      },
      I: {
        action: "Archive",
        filter: "Archived"
      }
    },
    sorts: {
      datetime: {
        name: "Date",
        order: 1
      },
      sender: {
        name: "From",
        order: 0
      },
      subject: {
        name: "Subject",
        order: 0
      },
      status: {
        name: "Status",
        order: 0
      }
    }
  });

  return MessageFolderView;
});
