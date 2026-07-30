define(["backbone"],
function(Backbone) {
  var Message = Backbone.Model.extend({
    urlRoot: "/pcng/api/customdiagnosis",
    idAttribute: "code",
    validate : function(attrs, options) {
      var errors = [];

      if (_.isUndefined(attrs.code) || attrs.code.length == 0) {
        errors.push("Code is required");
      }
      else if (attrs.code.length > options.code_maxlength) {
      	errors.push("Code must be less than " + options.code_maxlength + " characters.");
      }

      if (_.isUndefined(attrs.name) || attrs.name.length == 0) {
        errors.push("Description is required");
      }
      else if (attrs.name.length > options.description_maxlength) {
      	errors.push("Description must be less than " + options.description_maxlength + " characters.");
      }




      if (errors.length) {
      	return errors.join("\n");
      }
    },

  });
  return Message;
});
