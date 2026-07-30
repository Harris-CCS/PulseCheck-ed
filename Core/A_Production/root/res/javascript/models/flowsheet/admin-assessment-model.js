define(function(require) {
  var _ = require("underscore");
  var $ = require("jquery");
  var Backbone = require("backbone");
  var BaseModel = require("models/base-model");

  var DateTime = require("lib/date-time");

  var AdminAssessmentModel = BaseModel.Model.extend({
    urlRoot: "pcng/api/admin/flowsheet/assessments",

    defaults: function() {
      return {
        name: "",
        position: 0,
        status: "A",
        measurements: "[]"
      };
    },

    parse: function(response) {
      response.createdDate = DateTime.fromSQL(response.createdDate);
      response.modifiedDate = DateTime.fromSQL(response.modifiedDate);
      return response;
    },

    getMeasurements: function() {
      var measurements = [];
      try {
        var parsed = $.parseJSON(this.get("measurements"));
        if (_.isArray(parsed)) {
          measurements = parsed;
        }
      } catch (error) {}
      return measurements;
    },

    validate: function(attributes){
      var errors = [];

      if (_.isUndefined(attributes.name) || attributes.name == "" || attributes.name.toString().length > 100) {
        errors.push("Assessment name is required and must be less than 100 characters");
      }

      var measurements = this.getMeasurements();
      if (_.isUndefined(measurements) || measurements.length < 1) {
        errors.push("At least 1 measurement must exist");
      }

      if (errors.length) {
        return "- " + errors.join("\n- ");
      }

    }
  });

  return AdminAssessmentModel;
});
