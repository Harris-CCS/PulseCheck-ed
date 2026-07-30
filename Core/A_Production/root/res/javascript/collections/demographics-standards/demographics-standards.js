define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var DemographicsStandardsModel = require("models/demographics-standards/demographics-standards");

  var staticActions = bootstrappedData.staticActions;

  var DemographicsStandardsCollection = Backbone.Collection.extend({
    model: DemographicsStandardsModel,
    url: function() {
      var demographicsStandardsModel = new DemographicsStandardsModel();
      return demographicsStandardsModel.url();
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
    findDescription: function(description) {
      description = description.toUpperCase();
      return this.find(function(model) {
        var modelDescription = model.get("description");
        if (!_.isString(modelDescription)) {
          modelDescription = modelDescription.toString();
        }
        return modelDescription.toUpperCase() === description.toUpperCase();
      });
    },
  });
  return DemographicsStandardsCollection;
});
