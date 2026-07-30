define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");
  var DateTime = require("lib/date-time");

  var VitalRangeAdminModel = require("models/vital-signs/vital-range-admin-model");

  var VitalRangeAdminCollection = Backbone.Collection.extend({
    model: VitalRangeAdminModel,
    url: '/pcng/api/vitalrange/history/all',

    initialize: function() {
      this.fetch({async: false});
    },

    parse: function(response, options){
      _.each(response, function(model, index, models){
          model.changeDate = DateTime.toFormatFromSQL(model.changeDate, '%B %d, %Y %R');
          model.changedData = model.changedData.replace(/\n/g, "<br />");
          models[index] = model;
      });
     
      return response;
    }

  });
  return VitalRangeAdminCollection;
});
