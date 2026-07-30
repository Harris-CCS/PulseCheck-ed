define(function(require) {
  var $ = require("jquery");
  require("jqueryui");
  var _ = require("underscore");

	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");
	var BaseView = require("views/base-view");
	var TableColumnsModule = require("lib/modules/tableColumns");

	require('lib/helpers/row-helpers');

	var CustomIndicatorsCollection = require("collections/custom-indicators/custom-indicators");

  var SortView = BaseView.View.extend({
    template: Templates.getTemplate("custom-indicators.sort"),
    initialize: function(options) {
      this.listenTo(this.collection, "sync", this.render);
    },
    events: {
	    "click .add": "addOpt",
	    "click .update": "updateOpts",
	    "click .up": "moveUp",
	    "click .down": "moveDown",
      "click .go-back": "goBack",
      "click :submit": "updateOrder"
    },
    render: function() {
      var data = {
        models: this.collection.getSortedList(),
        write: bootstrappedData.write
      };
      this.$el.html(this.template(data));
      this.$el.find(".sortable").sortable({
        tolerance: "pointer",
        containment: "#custom-indicators-sort",
        cancel: ".ui-state-disabled",
        revert: 300,
        axis: "y",
        dropOnEmpty: true,
        zIndex: 1000
      });
      this.$el.find(".sortable li").disableSelection();
      return this;
    },
	addOpt: function() {
		
	},
	updateOpts: function() {
		
	},
	moveUp: function() {
		
	},
	moveDown: function() {
		
	},
    /* updateOrder: function() {
      this.pending = {};
      var that = this;
      var code = this.collection.firstStaticCode;
      var sortedList = this.$el.find(".sortable").sortable("toArray");
      _.each(sortedList, function(item, position) {
        var def = item.split("-");
        if (def[0] == "code") {
          code = def[1];
        }
        else {
          var model = that.collection.get(def[1]);
          var data = {
            place: code,
            position: position
          };
          model.set(data);
          if (model.hasChanged()) {
            that.pending[model.id] = "pending";
            model.save(data,{
              wait:true,
              success: function(model) {
                that.pending[model.id] = "saved";
                that.checkPending();
              },
              error: function(model) {
                that.pending[model.id] = "failed";
                that.checkPending();
              }
            });
          }
        }
      });
      this.checkPending();
    }, */
    checkPending: function() {
      if (_.contains(this.pending, "pending")) {
        return;
      }
      if (_.contains(this.pending, "failed")) {
        alert("Could not update sort order.");
      }
    },
    goBack: function() {
      location.hash = "";
      this.triggerRenderView("list");
    }
  });

  return SortView;
});
