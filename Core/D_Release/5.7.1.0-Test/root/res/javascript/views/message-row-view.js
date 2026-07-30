define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var Templates = require("lib/templates");
  var DateTime = require("lib/date-time");

  var MessageRowView = Backbone.View.extend({
    template: Templates.getTemplate("message-center.message-row"),
    initialize: function(options) {
      this.def = options.def;
      this.listenTo(this.model, "change:status", this.statusChange);
    },
    events: {
      "click" : "selected"
    },
    render: function() {
      var data = this.model.toJSON();
      if (!this.model.get("more")) {
        data.statusDisplay = this.def.states[this.model.get("status")].display;
      }
      this.setElement(this.template(data));
      return this;
    },
    selected: function(event) {
      var $el = $(event.target)
      if ($el.hasClass("action-checkbox")) {
        this.model.trigger("checked", this.model, $el.hasClass("checked"));
      }
      else {
        this.model.trigger("selected", this.model);
      }
    },
    statusChange: function() {
      var oldStatus = this.model.previous("status");
      var newStatus = this.model.get("status");
      this.$(".action-status-area")
        .removeClass("status-"+oldStatus)
        .addClass("status-"+newStatus)
        .attr("title", this.def.states[newStatus].display)
        .children(".action-checkbox")
        .removeClass("checked");
      this.$(".subject")
        .removeClass("subject-status-"+oldStatus)
        .addClass("subject-status-"+newStatus);
    },
    uncheck: function() {
      this.selected({target: this.$(".action-checkbox").removeClass("checked")});
    }

  });

  return MessageRowView;
});
