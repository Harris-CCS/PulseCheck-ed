define(function(require) {
  var $ = require("jquery");
  require("jqueryui");
  var _ = require("underscore");

  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");
  var BaseView = require("views/base-view");
  var TableColumnsModule = require("lib/modules/tableColumns");

  require('lib/helpers/row-helpers');

  var DemographicsCollection = require("collections/demographics/demographics");

  var SortView = BaseView.View.extend({
    template: Templates.getTemplate("demographics.sort"),
    initialize: function(options) {
      this.listenTo(this.collection, "sync", this.render);
    },
    events: {
      "click .go-back": "goBack",
      "click :submit": "updateOrder"
    },
    render: function() {
      PCNG.setTitle("Sort " + bootstrappedData.demoType  + " Codes");
      var data = {
        models: this.collection.getSortedList(),
        write: bootstrappedData.write
      };
      this.$el.html(this.template(data));
      this.$el.find(".sortable").sortable({
        tolerance: "pointer",
        containment: "#demographics-sort",
        cancel: ".ui-state-disabled",
        revert: 300,
        axis: "y",
        dropOnEmpty: true,
        zIndex: 1000
      });
      this.$el.find(".sortable li").disableSelection();
      return this;
    },
    updateOrder: function() {
      var that = this;
      var sortedList = this.$el.find(".sortable").sortable("toArray");
      _.each(sortedList, function(item, position) {
        var def = item.split("-");
        var model = that.collection.findCode(def[1]);
        var data = {
          position: position
        };
        model.set(data);
        if (model.hasChanged()) {
          model.save(data,{
            wait:true,
            success: function(model) {
              model.set({position:position});
            },
            error: function(model) {
              alert("Could not update sort order.");
            }
          });
        }
      });
    },
    goBack: function() {
      location.hash = "";
      this.triggerRenderView("list");
    }
  });

  return SortView;
});
