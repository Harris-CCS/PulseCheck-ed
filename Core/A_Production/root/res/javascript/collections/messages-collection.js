define(function(require) {
  var $ = require("jquery");
  var _ = require("underscore");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");

  var MessageModel = require("models/message-model");

  var MessagesCollection = Backbone.Collection.extend({
    model: MessageModel,
    url: function() {
      var message = new MessageModel();
      return message.url();
    },
    initialize: function(models, options) {
      this.folder = options.folder;
      this.more = true;
      this.query = {};
      if (options.filter) {
        this.query.status = options.filter;
      }
      this.listenTo(this, "change:status", this.statusChange);
    },
    fetch: function(options) {
      options = options || {}
      options.count = options.count || MessagesCollection.loadCount;

      options.data = _.extend({folder: this.folder}, this.query);
      options.data.resultLimit = options.count+1;

      return Backbone.Collection.prototype.fetch.call(this, options);
    },
    fetchMore: function() {
      if (this.more) {
        this.pop();
        this.fetch({count: this.length+MessagesCollection.loadCount});
      }
    },
    parse: function(response, options) {
      this.more = response.length > options.count;
      if (this.more) {
        response.pop();
        response.push({more:true});
      }
      return response;
    },
    setFilter: function(filter) {
      if (this.query.status != filter) {
        if (filter) {
          this.query.status = filter;
        }
        else if (!_.isUndefined(this.query.status)) {
          delete this.query.status;
        }
        this.fetch();
      }
    },
    setSort: function(field, order) {
      order = order ? "DESC" : "ASC";
      if (this.query.sortField != field || this.query.sortOrder != order) {
        this.query.sortField = field;
        this.query.sortOrder = order;
        this.fetch();
      }
    },
    statusChange: function(message) {
      if (!_.isUndefined(this.query.status)) {
        if (this.query.status != message.get("status")) {
          this.remove(message);
        }
      }
    }
  },
  {
    loadCount: 20
  });

  return MessagesCollection;
});
