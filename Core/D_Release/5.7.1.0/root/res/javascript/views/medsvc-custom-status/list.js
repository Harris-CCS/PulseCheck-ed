define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");

  var CustomStatusesCollection = require("collections/medsvc-custom-status/custom-statuses");

  var TableColumnsModule = require("lib/modules/tableColumns");
  require("lib/helpers/row-helpers");

  var ListView = BaseView.View.extend({
    template: Templates.getTemplate("medsvc-custom-status.list"),
    initialize: function(options) {
      this.listenTo(this.collection, "sync", this.render);
    },
    events: {
      "click .toggle-active": "toggleActiveEntries",
      "click .action-link":   "triggerAction"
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
