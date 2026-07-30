define(function(require) {
  var $ = require("jquery");
  var _ = require("underscore");
  var Backbone = require("backbone");
  var Handlebars = require("handlebars");

  var PCNG = require("lib/pcng");
  var Templates = require("lib/templates");
  var DateTime = require("lib/date-time");

  var MessageModel = require("models/message-model");

  var mimeTypeMap = {
    "application/ccd+xml" : "document",
    "application/pdf"     : "pdf",
    "image/gif"           : "image",
    "image/png"           : "image",
    "image/jpeg"          : "image"
  };

  Handlebars.registerHelper("getAttachmentIcon", function(mimeType) {
    if (_.isUndefined(mimeTypeMap[mimeType])) {
      return "paperclip";
    }
    return mimeTypeMap[mimeType];
  });

  var MessageDetailView = Backbone.View.extend({
    template: Templates.getTemplate("message-center.message-detail"),
    initialize: function(options) {
      this.states = options.states;
    },
    events: {
      "mouseover .message-detail-display" : "hideToolbars",
      "click .message-toolbar-link"       : "toolbarClick"
    },
    hideToolbars: function() {
      this.$(".message-detail-toolbar").children().menu("blur").menu("collapseAll");
    },
    toolbarClick: function(event) {
      var $li = $(event.target).closest("li");
      var $ul = $li.closest("ul.message-toolbar-menu");
      if ($ul.hasClass("message-detail-compose") || $ul.hasClass("message-detail-reply")) {
        var messageData = {
          recipients: [],
          subject: "",
          body: ""
        };
        if (!$ul.hasClass("message-detail-compose")) {
          var message = this.model;
          var value = $li.data("value");
          var recipients = [];
          if (value.match(/^reply/)) {
            messageData.recipients.push({
              fullName: message.get("senderName"),
              directAddress: message.get("senderDirectAddress")
            });
            messageData.subject = "RE: ";
          }
          else if (value == "forward") {
            messageData.subject = "FW: ";
          }
          if (value == "reply-all") {
            _.each(message.get("recipients"), function(person) {
              messageData.recipients.push({
                fullName: person.name,
                directAddress: person.directAddress
              });
            });
          }
          messageData.subject += this.model.get("subject");
          messageData.body = "\n\n"+Array(100).join("-")+"\n"+this.getTextView();
        }
        PCNG.events.trigger("composeMessage", new MessageModel(messageData));
      }
      else if ($ul.hasClass("message-detail-close")) {
        this.trigger("closeMessage");
      }
      else if ($ul.hasClass("message-detail-action")) {
        var action = $li.data("action");
        if (!action) {
          return;
        }
        else if (action == "status") {
          this.model.save({status: $li.data("value")},{validate:false});
        }
        else if (action == "print") {
          var url = "ibex7o.ibx?message_id="+this.model.get("id");
          $.ajax(url);
        }
      }
    },
    getTextView: function() {
      var message = this.model;
      var sender = message.get("senderName") || message.get("senderDirectAddress");
      var recipients = [];
      _.each(message.get("recipients"), function(person) {
        var name = person.name || person.directAddress;
        recipients.push(name);
      });
      var body = [
        "From: "+sender,
        "Sent: "+DateTime.toLongDateTime(message.get("messageDateTime")),
        "To: "+recipients.join(";"),
        "Subject: "+message.get("subject"), "",
        message.get("body")
      ];
      return body.join("\n");
    },
    render: function() {
      var data;
      if (this.model) {
        data = this.model.toJSON();
        data.states = this.states;
        this.listenTo(this.model, "change:status", this.statusChange);
      }
      else {
        data = {empty: true};
      }
      this.setElement(this.template(data));

      this.$(".message-toolbar-menu").menu({
        position:{my: "left top", at: "left bottom"},
        icons: {submenu: "ui-icon-carat-1-s"}
      });
      return this;
    },
    statusChange: function(message) {
      var status = message.get("status");
      var state = _.findWhere(this.states, {value: status});
      var $ul = this.$(".message-detail-action");
      $ul.find(".message-detail-status").html(state.filter);
      $ul.find("ul span.ui-icon-check").removeClass("ui-icon-check").addClass("ui-icon-blank");
      $ul.find("ul li[data-value='"+status+"'] span.ui-icon").addClass("ui-icon-check").removeClass("ui-icon-blank");
    }
  });

  return MessageDetailView;

});
