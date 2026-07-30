define(["backbone", "lib/date-time"],
function(Backbone,   DateTime) {
  var Message = Backbone.Model.extend({
    urlRoot: "/pcng/api/messages",
    parse: function(response) {
      if (response.messageDateTime) {
        response.messageDateTime = DateTime.fromSQL(response.messageDateTime);
      }
      if (!_.isArray(response.recipients)) {
        response.recipients = [response.recipients];
      }
      if (!_.isUndefined(response.attachments) && !_.isArray(response.attachments)) {
        response.attachments = [response.attachments];
      }
      return response;
    },
    validate : function(attrs, options) {
      var errors = [];
      if (!attrs.recipients || !attrs.recipients.length) {
        errors.push("- Please enter at least 1 recipient.");
      }
      if (attrs.subject == "") {
        errors.push("- Please enter a subject.");
      }
      if (attrs.body == "") {
        errors.push("- Please enter in a message.");
      }

      if (errors.length) {
      	return errors.join("\n");
      }
    },

  });
  return Message;
});
