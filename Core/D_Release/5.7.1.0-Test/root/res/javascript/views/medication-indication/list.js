define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");
  var BaseView = require("views/base-view");
  var TableColumnsModule = require("lib/modules/tableColumns");

  var IndicationCollection = require("collections/medication-indication/indication");

  require("lib/helpers/row-helpers");

  var ListView = BaseView.View.extend({
    template: Templates.getTemplate("medication-indication.list"),
    initialize: function(options) {
      this.listenTo(this.collection, "sync", this.render);
    },
    events: {
      "click .toggle-active": "toggleActiveEntries",
      "click .action-link": "triggerAction"
    },
    render: function() {
      var data = {
        models: TableColumnsModule.dataToMultipleColumns(this.filterStickySetting(this.collection.toJSON()),3),
        toggleStatus: this.getToggleLinkText(),
        write: bootstrappedData.write
      };

      this.$el.html(this.template(data));
      return this;
    }
  });
  return ListView;
});
