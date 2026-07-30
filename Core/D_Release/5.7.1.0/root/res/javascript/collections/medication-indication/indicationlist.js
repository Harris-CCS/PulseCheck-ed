define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var IndicationModel = require("models/medication-indication/indicationlist");

  var medList = bootstrappedData.medList;

  var IndicationCollection = Backbone.Collection.extend({
    model: IndicationModel,
    url: function() {
      var indicationModel = new IndicationModel();
      return indicationModel.url();
    },
    initialize: function() {
      this.fetch();
    }
  });
  return IndicationCollection;
});
