define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var DemographicsModel = require("models/demographics/demographics");

  var staticActions = bootstrappedData.staticActions;

  var DemographicsCollection = Backbone.Collection.extend({
    model: DemographicsModel,
    url: function() {
      var demographicsModel = new DemographicsModel();
      return demographicsModel.url();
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
      _.each(sortedModels, function(sortedModel) {
        sortedModel.id = sortedModel.code;
      });
      return sortedModels;
    },
    getNextPosition: function() {
      return {
        position: this.length + staticActions.length
      };
    }
  });
  return DemographicsCollection;
});
