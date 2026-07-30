define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var CustomStatusModel = require("models/medsvc-custom-status/custom-status");

  var staticActions = bootstrappedData.staticActions;

  var CustomStatusesCollection = Backbone.Collection.extend({
    model: CustomStatusModel,
    url: function() {
      var customStatusModel = new CustomStatusModel();
      return customStatusModel.url();
    },
    initialize: function() {
      this.firstStaticCode = staticActions[0].code;
      this.fetch();
    },
    comparator: function(model) {
      return model.get("description");
    },
    findCode: function(code) {
      code = code.toUpperCase();
      return this.find(function(model) {
        var modelCode = model.get("code");
        if (!_.isString(modelCode)) {
          modelCode = modelCode.toString();
        }
        return modelCode.toUpperCase() === code.toUpperCase();
      });
    },
    getSortedList: function() {
      var sortedModels = _.chain(this.toJSON())
        .where({status: "A"})
        .sortBy("position")
        .groupBy("place")
        .value();
      var sortedList = [];
      _.each(staticActions, function(staticAction) {
        if (staticAction.code != this.firstStaticCode) {
          sortedList.push(staticAction);
        }
        if (sortedModels[staticAction.code]) {
          sortedList = sortedList.concat(sortedModels[staticAction.code]);
        }
      },this);
      return sortedList;
    },
    getNextPosition: function() {
      return {
        place: staticActions[staticActions.length-1].code,
        position: this.length + staticActions.length
      };
    }
  });
  return CustomStatusesCollection;
});
