define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");


  var AdminAssessmentModel = require("models/flowsheet/admin-assessment-model");

  var FlowsheetAdminAssessments = Backbone.Collection.extend({
    model: AdminAssessmentModel,

    comparator: "position",

    url: function() {
      var adminAssessmentModel = new AdminAssessmentModel();
      return adminAssessmentModel.url();
    },

    initialize: function() {
      this.fetch();
    },

    findName: function(name) {
      return this.find(function(model) {
        var modelName = model.get("name");
        if (!_.isString(modelName)) {
          modelName = modelName.toString();
        }
        return modelName.toUpperCase() === name.toUpperCase();
      });
    },

    getSortedList: function() {
      return _.chain(this.toJSON())
        .where({status: "A"})
        .sortBy("position")
        .value();
    }

  });
  return FlowsheetAdminAssessments;
});
