define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");

  var ActionsView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.actions-template"),
    initialize: function(options) {
      this.links = options.links;
    },

    events: {
      "click .action-link": "triggerChangeView"
    },

    render: function() {

      this.$el.html(this.template({links: this.links}));
      return this;
      
    },

    triggerChangeView: function(event) {

      var view = event.target.id;
      PCNG.events.trigger("actions.click", view);
    }
  });

  return ActionsView;
});
