define(["backbone", "jquery", "underscore", "lib/stylesheets"],
function(Backbone,   $,        _,            CSS) {

  CSS.load("pcng");

  var PCNG = {};


  // App is really an extended View
  PCNG.App = Backbone.View.extend({
    start: function(options) {
      PCNG.resetFixedContentHeight();
      this.listenTo(PCNG.events, "window.resize", PCNG.resetFixedContentHeight);
    },
    stop: function(options) {},
    setTitle: function(title) {
      document.title = "PulseCheck ED "+title;
      $("#page_title").html(title);
    },
    toast: function(message) {
      $('<div class="toast-message">').html(message)
        .appendTo(this.$el)
        .delay(2000)
        .fadeOut(400, function() {
          $(this).remove();
        });
    }

  });

  // Create a global event stack
  PCNG.events = _.extend({}, Backbone.Events);

  // Create window event listeners in the global event stack and relay them to any listening views
  PCNG.windowEvents = ['resize', 'scroll'];
  _.each(PCNG.windowEvents, function(ev) {
      $(window).on(ev, function(){
        PCNG.events.trigger("window." + ev);
      });
  });

  _.extend(PCNG, {
    getRemainingHeight : function($el) {
      var top_offset = 0;
      top_offset = $el.offset().top;

      return $(window).height() - top_offset;
    },

    // Get the view from the hash, remove the get params if any ie #search?param returns search
    getView: function() {

      var getParamsIndex = _.indexOf(location.hash, "?");
      var viewName;
      if (getParamsIndex > -1) {
        viewName = location.hash.slice(1, getParamsIndex);
      }
      else {
        viewName = location.hash.slice(1);
      }

      return viewName.toLowerCase().replace(/-/g, '_');

    },

    // Parse any get params after the hash tag ie #search?param returns param
    parseGetParams: function(){

      if (_.indexOf(location.hash, "?") === -1) {
        return null; // No params
      }

      var hash = location.hash.slice(1);
      var paramString = hash.slice(_.indexOf(hash, "?") + 1);

      // param string is simply the value

      // param string is simply the value (1 param no key)
      if (_.indexOf(paramString, "=") === -1) {
        var paramsArray = paramString.split("/");

        if (paramsArray.length == 1) {
          return paramString;
        } else {
          return paramsArray;
        }
      }
      var params = {};

      // One param with key=value
      if (_.indexOf(paramString, "&") === -1) {
        var pieces = paramString.split("=");
        params[pieces[0]] = pieces[1];
        return params;
      }

      // Multiple key=value pairs
      var pairs = paramString.split("&");

      _.each(pairs, function(pair) {
        var pieces = pair.split("=");

        params[pieces[0]] = params[1];
      });

      return params;
    },

    // Router stack - manages push state views
    history: [],

    updateHistory: function(viewName, defaultView) {
      if (this.history.length == 0) {
        this.history.push({
          page: defaultView,
          args: '' // default view should not have any args
        });
      }

      if (PCNG.getView() == viewName) {
        return false;
      }

      var page = PCNG.getView();
      if (page == "" || _.isUndefined(page)) {
        page = defaultView;
      }

      this.history.push({
          page: page,
          args: PCNG.parseGetParams()
      });

    },


    goBack: function() {
      var lastView = this.history.pop();

      if (_.isUndefined(lastView)) {
        window.history.back(); // No more views to pop in this single page app
        return;
      }

      var hash = lastView.page[0].toUpperCase() + lastView.page.slice(1);

      // Re-serialize GET params
      if (!_.isUndefined(lastView.args) && lastView.args != "") {
        hash += "?";
        if (typeof lastView.args == "string") {
          hash += lastView.args;
        }
        else if (_.isObject(lastView.args)) {
          var keys = _.keys(lastView.args);
          var params = [];
          _.each(keys, function(key) {
            params.push(key + "=" + lastView.args[key]);
          });

          hash += params.join("&");
        }
      }

      if (_.indexOf("?", hash) > -1) {
          if (_.indexOf("?", hash) == hash.length -1) {
            hash = hash.slice(0, hash.length - 1);
          }
      }

      window.location.hash = hash;
      PCNG.events.trigger("actions.click", lastView.page);
    },

    // Set the title in PCNG var so views can access this function
    setTitle: function(title) {
      document.title = "PulseCheck ED - "+title;
      $("#page_title").html(title);
    },

    // Return true if current browser is IE
    isBrowserIE: function() {
      return _.indexOf(navigator.userAgent, 'MSIE') !== -1;
    },

    resetFixedContentHeight: function() {
      var $fixedHeader = $("#fixed_header");
      var $fixedContent = $("#fixed_content");

      if ($fixedHeader.length) {

        $fixedContent.css({
          top: ($fixedHeader.height() + 5) + 'px',
          height: ($(window).height() - $fixedHeader.height() - 5) + 'px'
        });

      }
    }

  });



  return PCNG;
});
