// define jquery to use the already loaded global jQuery
// Look in IBEX::MasterPage::Base to update the version
define('jquery', [], function() { return jQuery; });
// pull urlArgs from script tag for require.js
define('url-args', ["jquery"], function($) { return $("script[src*='/res/assets/require.js']").attr("src").replace(/^[^\?]+/, ''); });

// Helper functions
function get_modules() {
  var moduleNames = [];

  if (typeof singlePageApp.modules === "string") {
    moduleNames.push({
      moduleName: singlePageApp.modules,
      element: 'main-content'
    });
  }
  else if (typeof singlePageApp.modules === "object") {
    moduleNames.push(singlePageApp.modules);
  }
  else {
    moduleNames = singlePageApp.modules;
  }

  return moduleNames;
}


// Init point
if (location.pathname.match(/pcng/)) {
  var moduleName = location.hash.replace(/^#/,"");
  if (moduleName) {
    require(["jquery", "apps/" + moduleName],
    function( $,       Module ) {
      $(function() {
        // This should eventually be changed to use Backbone.Router
        var module = new Module({
          el: $("#main-content")
        });
        var options = {};
        if (typeof bootstrappedData != "undefined") {
          options = bootstrappedData;
        }
        module.start(options);
      });
    });
  }
}
else if (typeof singlePageApp !== "undefined" && singlePageApp.enabled == 1) {
  var moduleNames = get_modules();

  var moduleName;
  var element;
  for (var i = 0; i < moduleNames.length; i++) {
    moduleName = moduleNames[i].moduleName;
    element = moduleNames[i].element !== undefined ? moduleNames[i].element : 'main-content';

    require(["jquery", "apps/" + moduleName],
      function( $,       Module ) {
        $(function() {
          // This should eventually be changed to use Backbone.Router
          var module = new Module({
            el: $("#" + element)
          });
          var options = {};
          if (typeof bootstrappedData != "undefined") {
            options = bootstrappedData;
          }
          module.start(options);
        });
      }
    );
  }
}