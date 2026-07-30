define(function(require) {
  var _ = require("underscore");
  var BaseModel = require("models/base-model");

  var IndicationModel = BaseModel.Model.extend({
    urlRoot: "pcng/api/admin/medicationindicationlist",
    defaults: function() {
      var defaults = {};
      return defaults;
    },
    validate: function(attrs, options) {
      var errors = [];
      return errors.join("\n");
    },
    getData: function() {
      var categories = {}, sortedCats = [];
      _.each(bootstrappedData.catList, function(catInfo) {
        if (catInfo.is_cat) {
          catInfo.subCats = [];
          categories[catInfo.cat] = catInfo;
          sortedCats.push(catInfo);
        }
        else {
          catInfo.selected = bootstrappedData.medList[catInfo.sub_cat];
          categories[catInfo.cat].subCats.push(catInfo);
        }
      });
      return {
        model: sortedCats
      };
     }
  });
  return IndicationModel;
});
