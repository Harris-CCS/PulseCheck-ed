define(["handlebars", "jquery", "url-args"],
function(Handlebars,   $,        urlArgs) {
  var cache = {};
  var $templates = $('#handlebars-templates');

  Handlebars.registerHelper('ifEquals', function(me, you, options) {
    if (me == you) {
      return options.fn(this);
    }
    return options.inverse(this);
  });

  // Ability to imbed another handlebars template in a template
  Handlebars.registerHelper('includeTemplate', function(templateName, parameters){
    var template = Templates.getTemplate(templateName);
    var html = template(parameters);

    return new Handlebars.SafeString(html);
  });

  var Templates = {};
  Templates.getTemplate = function(name) {
    name = name.replace(/[\.\/\\]/g, '_');
    if (typeof cache[name] == 'undefined') {
      var html;
      var $template = $templates.children('#'+name);
      if ($template.length) {
        html = $template.html();
      }
      else {
        var path = name.replace(/_/g, '/');
        $.ajax("/res/templates/"+path+".handlebars"+urlArgs,{
          async: false,
          dataType: 'html',
          success: function(data) {
            html = data;
          },
          error: function(jqXHR, textStatus) {
            html = "<!-- "+textStatus+" -->";
          }
        });
      }
      cache[name] = Handlebars.compile(html);
    }
    return cache[name];
  };
  return Templates;
});
