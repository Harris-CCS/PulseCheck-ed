define(function(require) {
  var _ = require("underscore");
  var Backbone = require("backbone");

  var CustomIndicatorsModel = require("models/custom-indicators/custom-indicators");

  var staticActions = bootstrappedData.staticActions;

  var CustomIndicatorsCollection = Backbone.Collection.extend({
    model: CustomIndicatorsModel,
    url: function() {
      var customIndicatorsModel = new CustomIndicatorsModel();
      return customIndicatorsModel.url();
    },
	initialize: function() {
      this.fetch();
    },
    comparator: function(model) {
      return model.get("description");
    },
    checkCode: function(code) {
      code = code.toUpperCase();
      var ret = "";
      _.each(bootstrappedData.codes, function(codes) {
        if (!_.isString(codes.code)) {
          codes.code = codes.code.toString();
        }
        if (codes.code.toUpperCase() === code) {
          ret = codes.description;
          return false;
        }
      });
      return ret;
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
/* 	findTemplateCode: function(templateCode) {
	  return this.find(function(model) {
	    var template = $.parseJSON(model.get('template'));
        var templateList = template.list;
		var matching = 0;
		_.each(templateList, function(item)) {
		  var code = item.find("[name='c']").val();
		  if (code.toUpperCase() == templateCode.toUpperCase()) {
			matching = 1;
			return 1;
		  }
		}
		return 0 if (matching == 0);
	  });
	},
 */    getSortedList: function() {
      var sortedModels = _.chain(this.toJSON())
        .where({status: "A"})
        .sortBy("description")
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
    }/* ,
    getNextPosition: function() {
      return {
        position: this.length + staticActions.length
      };
    } */
  });
  return CustomIndicatorsCollection;
});
