define(function(require) {
  var $ = require("jquery");
  require("jqueryui");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");
  var CSS = require("lib/stylesheets");
  var Templates = require("lib/templates");
  var DateTime = require("lib/date-time");

  var MessageModel = require("models/message-model");
  var MessageCenterView = require("views/message-center-view");
  var MessageComposeView = require("views/message-compose-view");
  
  CSS.load("message-center");

  var data = {
    states: {
      A: { action:  "Acknowledge",   display: "Acknowledged" },
      U: { action:  "Unacknowledge", display: "Unacknowledged" },
      I: { action:  "Archive",       display: "Archived" }
    },
    sorts: {
      datetime: { name: "Date",    order: 1 },
      sender:   { name: "From",    order: 0 },
      subject:  { name: "Subject", order: 0 },
      status:   { name: "Status",  order: 0 }
    }
  };
  var tabs = [
  {
    title:  "inbox",
    type:   "folder",
    states: ["A","U","I"],
    sorts:  ['datetime','sender','subject','status']
  },
  {
    title:  "sent",
    type:   "folder",
    states: ['A','I'],
    sorts:  ['datetime','subject','status']
  }
  ];
  var MessageCenter = PCNG.App.extend({
    initialize: function() {
      this.setTitle("Message Center");
      this.view = new MessageCenterView({
        def: data
      });
      this.$el.append(this.view.render().el);

      this.setHeight();
      this.listenTo(PCNG.events, 'window.resize', this.setHeight);
      this.listenTo(PCNG.events, 'composeMessage', this.composeMessage);
    },
    start: function(options) {
      this.options = options || {};
      if (options.patientId) {
        this.view.hideTabs();
        this.composeMessage();
      }
      else {
        _.each(tabs, function(tab) {
          this.view.addTab(tab);
        }, this);
        this.view.selectFolder(tabs[0].title+"-0");
      }
    },
    composeMessage: function(message) {
      message = message || new MessageModel();
      options = {
        model: message,
      };
      if (this.options.patientId) {
        options.bootstrappedData = this.options;
        message.once("sent", function() {
          this.toast("Message Sent");
          top.frames["left"].location = "ibex4c.mpex?p="+currentPatient.IBEX+"&n=240&scrollto=DIRECTMESSAGE";
        },this);
      }
      var messageComposeView = new MessageComposeView(options);
      this.view.addTab({title: "compose"}, messageComposeView, true);
    },
    setHeight: function() {
      var $el = this.$el;
      setTimeout(function(){
        $el.height($(window).height()-$el.offset().top);
      }, 1);
    }
  });
  return MessageCenter;
});


