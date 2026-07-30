define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var OverrideModel = require("models/duration-override/override");

  var staticActions = bootstrappedData.staticActions;

  var OverrideCollection = Backbone.Collection.extend({
    model: OverrideModel,
    url: function() {
      var overrideModel = new OverrideModel();
      return overrideModel.url();
    },
    initialize: function() {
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
        .value();
      return sortedModels;
    },
    getNextPosition: function() {
      return {
        position: this.length + staticActions.length
      };
    }
  });
  return OverrideCollection;
});
