define(function(require) {

  var $ = require("jquery");
  var Backbone = require("backbone");
  var Templates = require("lib/templates");
  var Handlebars = require("handlebars");
  var PCNG = require("lib/pcng");

  var Message = require("models/message-model");
  var MagicSuggest = require("magicSuggest");


  Handlebars.registerHelper("Message-formatRecipientInfo", function(recipient){
    var formatted = "";

    if (recipient.last != "" && recipient.last != null) {
      formatted += capitalize(recipient.last);
    }

    if (recipient.first != "" && recipient.first != null) {
      if (formatted != "") {
        formatted += ", ";
      }

      formatted += capitalize(recipient.first);
    }

    if (recipient.direct_address != "" && recipient.direct_address != null) {
      if (formatted != "") {
        formatted += " ";
      }
      formatted += "<" + recipient.direct_address + ">";
    }

    return formatted;
  });

  function capitalize(string) {
    return string.charAt(0).toUpperCase() + string.slice(1);
  }

  var MessageComposeView = Backbone.View.extend({
    template: Templates.getTemplate("message-center.message-compose-template"),
    context : null,
    initialize: function(options) {
      this.model = options.model;

      this.context = options.bootstrappedData != null ? options.bootstrappedData : false;

      this.listenTo(PCNG.events, "addRecipient", this.addRecipient);

    },
 
    events : {
        "click #followup-contacts li" : "addFollowUp",
        "click .message-toolbar-link" : "toolbarClick"
    },

    render: function() {
      var followUps = null;
      var patientContext = false;
      var withdraw = null;

      if (this.context !== false ) {
        followUps = [];
        $.each(this.context.followUps, function(index, followup){
          if (followup.direct_address == null) {
            return true; // continue/next;
          }

          followUps.push(followup);
        });

        patientContext = true;
        withdraw = this.context.withdraw == "Y";

      }

      this.setElement(this.template({
        patientContext: patientContext,
        followUps: followUps,
        withdraw: withdraw,
        message: this.model.attributes
      }));
      this.$(".message-compose-toolbar").children().menu();

      var recipients_box = this.$el.find("input[name='recipients']").magicSuggest({
          data: "/pcng/api/addressbook/contacts",
          dataUrlParams: {
              resultLimit: 50,
              requireDirectAddress: true
          },
          id: "message-compose-recipients",
          displayField : "fullName",
          emptyText: "Enter direct address",
          hideTrigger: true,
          method: "GET",
          minChars: 2,
          name: 'to',
          noSuggestionText: "No address found",
          queryName: "name",
          style: "margin-top: 5px",
          valueField : "directAddress",
          width: '100%',
          delimiters: "59, 9, 13", // semicolon, tab, enter
          renderer : function(obj) {
            return (obj.fullName + " &lt;" + obj.directAddress + "&gt;");
          },
          selectionRenderer : function(obj) {
            if (obj.fullName == obj.directAddress){
              // User entered direct address only
              obj.fullName = "";
            }
            else {
              // User entered name and direct address [put space to seperate them in the display]
              obj.fullName += " ";
            }

            if (obj.directAddress.indexOf("&lt;") > -1) {
              // direct address already rendered properly with enclosing escaped values for <>
              return obj.fullName + obj.directAddress;

            } else if (obj.directAddress.indexOf("<") > -1) {
              // convert direct address with enclosing <> to escaped values
              obj.directAddress = obj.directAddress.replace("<", "&lt;").replace(">", "&gt;");
              return obj.fullName + obj.directAddress;

            } else {
              // direct address does not have enclosing brackets, render them
              return (obj.fullName + " &lt;" + obj.directAddress + "&gt;");

            }

          },
          valueFieldFormat : function (obj) {
            if (obj.fullName == obj.directAddress) { 
              obj.fullName = "";
            }
            return {name: obj.fullName, directAddress: obj.directAddress};
          }

      });

      var prefill = [];
      if (this.context !== false && this.context.withdraw == "N") {
          $.each(followUps, function(index, followup){
              if (followup.direct_address == null) {
                return true; // continue;
              }

              prefill.push({
                fullName: followup.last + ", " + followup.first,
                directAddress: followup.direct_address
              });
          });
      }
      else if (this.model.get("recipients") != null) {
        prefill = this.model.get("recipients");
      }
      setTimeout(function() {recipients_box.addToSelection(prefill)}, 1);

      this.recipients_box = recipients_box;

      return this;
    },

    calculatePosition : function() {
      this.calculateWidth();
      this.calculateHeight();
    },

    recipients_box : null,

    addRecipient : function(recipient) {
      this.recipients_box.addToSelection(recipient);
    },

    addFollowUp : function(event) {
      var $followup = $(event.target);

      if ($followup.prop("tagName") == "li") {
        $followup = $followup.find("pre");
      }

      var json = $followup.data("values");


      this.addRecipient({
        fullName: this.formatFullName(json),
        directAddress: json.directAddress
      });

      $followup.parent().remove();

    },

    formatFullName : function (person) {
      var formatted = "";

      if (person.last != "") {
        formatted += person.last;
      }

      if (person.first != "") {
        formatted += formatted == "" ? person.first : ", " + person.first;
      }

      return formatted;
    },
    toolbarClick: function(event) {
      var $li = $(event.target).closest("li");
      var $ul = $li.closest("ul.message-toolbar-menu");
      if ($ul.hasClass("message-compose-send")) {
        this.sendMessage();
      }
      else if ($ul.hasClass("message-compose-cancel")) {
        this.trigger("close", this);
      }
    },
    sendMessage: function($button) {
      var recipientsRaw = this.$el.find("input[name='recipients']").val() || '[]';

      var attr = {
        body : this.$el.find("textarea").val(),
        subject : this.$el.find("input[name='subject']").val(),
        recipients : $.parseJSON(recipientsRaw)
      };

      // patient context
      if (this.context !== false) {
        attr.patientId = this.context.patientId;
        if (this.$el.find("#ccda").hasClass('checked'))  {
          attr.attachments = {
            mimeType: "application/ccd+xml",
            generate: true
          };
        }
      }

      var response = this.model.save(attr, {
        success: function(model) {
          model.trigger("sent");
        },
        error: function(model, response, options) {
          alert("There was an error while sending the message.");
          return;
        }
      });

      if (!response) {
        alert(this.model.validationError);
        return;
      }

      this.trigger("close", this);
    },
    showFolder: function(show) {
      this.$el.toggle(show);
    }
  });


  return MessageComposeView;

});
