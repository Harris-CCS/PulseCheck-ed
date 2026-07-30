define(function(require) {
  var _ = require("underscore");
  var $ = require("jquery");
  var Backbone = require("backbone");
  var BaseModel = require("models/base-model");

  var DateTime = require("lib/date-time");

  var fields = {
    code:             { required: true, length: 10 },
    description:      { required: true, length: 255 },
    template:         { required: false },
    patientDisplay:   { required: false },
    indicatorDisplay: { required: false },
    archivePullthru:  { required: true, values: [
                        {value: "Y", text: "Pull Thru"},
                        {value: "N", text: "Do Not Pull Thru"}
                      ] },
    status:           { required: true, values: [
                        {value: "A", text: "Active"},
                        {value: "I", text: "Inactive"}
                      ] },
    imageFiles:       bootstrappedData.imageFiles
  };

  var CustomIndicatorsModel = BaseModel.Model.extend({
    urlRoot: "pcng/api/admin/customindicators",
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
      response.createdDate = DateTime.fromSQL(response.createdDate);
      response.modifiedDate = DateTime.fromSQL(response.modifiedDate);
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

      return {
        model: data,
        write: bootstrappedData.write,
        fields: fields
      };
    }
  });
  return CustomIndicatorsModel;
});
