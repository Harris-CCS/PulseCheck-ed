define(function(require) {
  var _ = require("underscore");
  var $ = require("jquery");
  var Backbone = require("backbone");
  var BaseModel = require("models/base-model");

  var DateTime = require("lib/date-time");

  var fields = {
    code:          { required: true, length: 10 },
    description:   { required: true, length: 80 },
    status:        { required: true, values: [
                                              {value: "A", text: "Active"},
                                              {value: "I", text: "Inactive"}
                                             ] },
    alternateCode: { required: false, length: bootstrappedData.demoAltLabel != "SNOMED Code" ? 10 : 20 },
  };

  var demoData = {
    type:         bootstrappedData.demoType,
    code:         bootstrappedData.demoCode,
	site:         bootstrappedData.demoSite,
	altLabel:     bootstrappedData.demoAltLabel,
	standard:     bootstrappedData.demoStandard,
  };

  var DemographicsModel = BaseModel.Model.extend({
	urlRoot: "pcng/api/demographics/" + demoData.code,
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

      // Only get the standard info for race
      if (demoData.code == 'R') {
        $.ajax({
          url: 'pcng/api/demographicsstandards/' + demoData.code,
          method: 'GET',
          dataType: 'JSON',
          async: false,
          cache: false,  
          success: function(response) {
            var demoStandards = [];
            _.each(response, function(standards) {
              var hash = {code: standards.code, description: standards.description};
              if (standards.status == 'A') {
                demoStandards.push(hash);
              }
            });
            data.standards = demoStandards;
          },
          error: function(response) {
              alert("Could not complete your request.");
          }
        });
      }

      return {
        model: data,
        write: bootstrappedData.write,
        fields: fields,
        demoData: demoData
      };
    }
  });
  return DemographicsModel;
});
