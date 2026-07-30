require.config({
  baseUrl: "/res/javascript",
  paths: {
    ajaxForm:   "../assets/jquery.form.min",
    backbone:   "../assets/backbone-min",
    bootstrap: "../assets/bootstrap.min",
    formatDate: "../assets/formatDate",
    handlebars: "../assets/handlebars-v3.0.0",
    iziModal: "../assets/iziModal.min",
    jqueryui:   "../assets/jquery-ui-1.10.4.min",
    knockout: "../assets/knockout-3.4.0",
    magicSuggest: "../assets/jquery-plugins/magicSuggest/magicSuggest-1.3.1",
    moment: "../assets/moment.min",
    "signalr.core": "../assets/jquery.signalR-2.2.3.min",
    "signalr.hubs": "../assets/signalr/js?",
    underscore: "../assets/underscore-min",
    vue: "../assets/vue.min"
  },
  shim: {
    backbone: {
      deps: ["underscore", "jquery"],
      exports: "Backbone"
    },
    "signalr.core": {
      deps: ["jquery"],
      exports: "$.connection"
    },
    "signalr.hubs": {
      deps: ["signalr.core"]
    },
    bootstrap: {
      deps: ["jquery"]
    },
    underscore: {
      exports: "_"
    },
    handlebars: {
      exports: "Handlebars"
    },
    iziModal: {
      deps: ["lib/stylesheets", "jquery"],
      init: function(CSS, $) {
        CSS.loadAsset("stylesheets/iziModal.min");
        return $;
      }
    },
    jqueryui: {
      deps: ["lib/stylesheets", "jquery"],
      init: function(CSS, $) {
        CSS.loadAsset("jquery-ui/css/jquery-ui-1.10.4.custom.min");
        return $;
      }
    },
    magicSuggest: {
      deps: ["lib/stylesheets", "jquery"],
      init: function(CSS, $) {
        CSS.loadAsset("jquery-plugins/magicSuggest/magicSuggest-1.3.1");
        return $;
      }
    },
    vue: {
      exports: 'Vue'
    }
  }
});
