define(function(require) {
  var _ = require("underscore");
  var $ = require("jquery");
  var Backbone = require("backbone");
  var BaseModel = require("models/base-model");
  var TableColumnsModule = require("lib/modules/tableColumns");

  var DateTime = require("lib/date-time");

  var fields = {
    code:          { required: true, length: 10 },
    description:   { required: true, length: 80 },
    altcode:       { required: false, length: 10 },
    status:        { required: true, values: [
                                              {value: "A", text: "Active"},
                                              {value: "I", text: "Inactive"}
                                             ] }
  };
  var demoData = {
    type:         bootstrappedData.demoType,
    code:         bootstrappedData.demoCode,
	site:         bootstrappedData.demoSite,
	ombName:      "OMB Standards Code"
  };

  var DemographicsStandardsModel = BaseModel.Model.extend({
	urlRoot: "pcng/api/demographicsstandards/" + bootstrappedData.demoCode,
	idAttribute: "id",
    defaults: function() {
      var defaults = {};
      _.each(fields, function(def, field) {
        if (def.values && def.required) {
          defaults[field] = def.values[0].value;
        }
        else {
          defaults[field] = "";
        }
      });
      return defaults;
    },
    parse: function(response) {
      response.id = response.code;
      return response;
    },
    validate: function(attrs, options) {
      var required = [];
      var invalid = [];
      _.each(fields, function(def, field) {
        var value = _.isUndefined(attrs[field]) ? "" : attrs[field];
        var isEmpty = _.isString(value) && !value.length;
        if (def.required && isEmpty) {
          required.push(field);
        }
        if (def.values) {
          var valid = false;
          if (!def.required && isEmpty) {
            valid = true;
          }
          else {
            valid = !!_.find(def.values, function(option) {return value == option.value;});
          }
          if (!valid) {
            invalid.push(field);
          }
        }
      });
      var errors = [];
      if (required.length) {
        errors.push("Required fields: "+required.join(", "));
      }
      if (invalid.length) {
        errors.push("Invalid fields: "+invalid.join(", "));
      }
      return errors.join("\n");
    },
    getData: function() {
      var data = this.toJSON();
      data.template = data.template ? $.parseJSON(data.template) : [];
      data.altcode = data.altCode; // hack until figure out what's up with altcode
	  var type = typeof data.demoDescriptions;
	  var size = type == "string" ? 1 : (type == "undefined" ?  0 : data.demoDescriptions.length);
	  size = size > 2 ? 3 : size;
	  if (size > 1) {
        data.demoDescriptions = TableColumnsModule.dataToMultipleColumns(data.demoDescriptions, size);
	  }

      return {
        model: data,
        write: bootstrappedData.write,
        fields: fields,
        demoData: demoData
      };
    }
  });
  return DemographicsStandardsModel;
});
