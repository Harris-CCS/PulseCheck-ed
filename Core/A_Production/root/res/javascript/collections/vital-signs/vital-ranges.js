define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var VitalRangeModel = require("models/vital-signs/vital-range-model");

  var VitalRangeCollection = Backbone.Collection.extend({
    model: VitalRangeModel,
    url: '/pcng/api/vitalrange',
    initialize: function() {
      this.fetch({async: false});
    },

    getGroups: function() {

      return this.groupBy(function(item){
        return item.get("type").name;
      });

    },

    updateValue: function(id, value) {
      this.get(id).set({value: value});
    },

    saveValues: function() {
      var changedModels = [];

      _.each(this.models, function(model) {
        if (model.hasChanged()){
          changedModels.push(model.attributes);
        }
      });

      
      if (changedModels.length == 0) {
        window.history.back();
        return true;
      }

      var data = {
        vitalRanges: changedModels
      };

      var self = this;
      var status = false;
      
      $.ajax({
        url: this.url,
        type: 'PUT',
        contentType: 'application/json',
        data: JSON.stringify(data),
        async: false,
        success: function(response) {
          if (response == changedModels.length) {
            status = true;
          }
          else {
            status = false;
          }
        },
        error: function(response) {
          status = false;
        }
      });

      return status;
    }
  });
  return VitalRangeCollection;
});
