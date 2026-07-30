define(["jquery", "url-args"],
function($,        urlArgs) {
  var loaded = {};
  var $header = $("head");

  // First check already loaded CSS
  $header.find("link").each(function() {
    var $link = $(this);
    if ($link.attr("rel") == "stylesheet") {
      var file = $link.attr("href");
      var name = file.replace(/^\//, "").replace(/\.css.*$/, '').replace(/[\/\\]/g, '_');
      loaded[name] = true;
    }
  });

  function load(name) {
    name = name.replace(/[\/\\]/g, '_');
    if (!loaded[name]) {
      var file = "/"+name.replace(/_/g, '/')+".css";
      $header.append('<link rel="stylesheet" type="text/css" href="'+file+urlArgs+'">');
      loaded[name] = true;
    }
  }

  var CSS = {};
  CSS.load = function(name) {
    load("res/stylesheets/"+name);
  };

  CSS.loadAsset = function(name) {
    load("res/assets/"+name);
  };

  return CSS;
});
