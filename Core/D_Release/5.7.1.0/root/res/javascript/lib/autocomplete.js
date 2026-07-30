/*
  Convert an input field to use the Autocomplete feature of JQuery UI
*/
define(["lib/templates", "lib/stylesheets", "jquery", "jqueryui"],
function(Templates,       CSS,               $) {
  CSS.load('autocomplete');
  // Namespace for autocomplete functions
  var autocomplete = {
    // Initialize the autocomplete input box
    init : function ($element) {
      var options = $element.data("options");
      var autocomplete_options = {
        minLength: options.min_length,
        autoFocus: true,
        appendTo: "#" + options.name + "_" + options.results_div,
        delay: options.delay,
        source: function(request, add) {
          if (options.data_location == 'local') {
            autocomplete.local_data(request, add, options);
          }
          else {
            autocomplete.api_call(request, add, options);
          }
        },
        select: function(event, ui) {
          var value = ui.item[options.value_key];
          if (options.select_action) {
            if (typeof options.select_action == 'function') {
              value = options.select_action.call($element.get(0), event, ui, options);
            }
            else {
              value = eval(options.select_action).call($element.get(0), event, ui, options);
            }
          }
          if (options.multiple) {
            autocomplete.select_multiple(ui.item, $element, options);
          }
          else {
            $element.val(autocomplete.decode_special_chars(value));
          }
          return false;
        },
        change: function(event, ui) {
          if (ui.item) {
            $element.trigger("autocompleteselect", [event, ui]);
          }
          if (options.input_restriction == 1) {
            autocomplete.restrict_input(options, $element);
          }
          if (typeof options.change_action == 'function') {
            options.change_action.call($element.get(0), event, ui, options);
          }
        },
        close: function(event, ui) {
          // detach window scroll and resize event handlers for this menu since its closed
          autocomplete.unbind_handlers(options);
        }
      };
      // Apply a select event handler if select_action is set
      if (typeof options.select_action != 'undefined' && typeof options.select_action != 'function') {
        options.select_action = autocomplete.extract_function( options.select_action );
      }

      // Apply a change event handler if the input is restricted and/or a change handler is set
      if (typeof options.change_action != 'undefined' && typeof options.change_action != 'function') {
        options.change_action = autocomplete.extract_function( options.change_action );
      }

      var autocomplete_box = $element.autocomplete( autocomplete_options );

      // Add a click handler to show the results in the input box
      autocomplete_box.click(function(event){
        $element.autocomplete("search");
      });

      // Apply a data event handler if the presentation type is present
      if (typeof options.presentation_type != undefined) {
        autocomplete_box.data( "ui-autocomplete" )._renderItem = function( ul, item ){
          var template = Templates.getTemplate(options.presentation_type);

          var context = {};
          // Remap item keys to template keys
          if (typeof options.presentation_keys != undefined) {
            $.each(options.presentation_keys, function(index, e){
              context[e.template] = item[e.item];
            });
          } else {
            context = item; // template is written and mapped according to item
          }

          var html = template(context);
          return $( "<li></li>" ).data( "item.autocomplete", context ).append( html ).appendTo( ul );
        };
      }

      autocomplete_box.data( "ui-autocomplete" )._renderMenu = function( ul, items ){
        var that = this;
        $.each( items, function( index, item ) {
          that._renderItemData( ul, item );
        });

        // Make sure the menu is now shown to calculate heights and etc (menu is now rendered, position rendering next)
        $(ul).appendTo(autocomplete_options.appendTo || 'body').show().parent().show();

        var ul_width = options.width < 200 ? '200px' : options.width + 'px';
        $(ul).width(ul_width);

        autocomplete.resize(ul, options);
        autocomplete.create_dropdown_handlers(ul, options);
      };

      if (options.multiple) {
        $element.after('<div class="supersearch-multiple-results"><ul id="' + options.name + '_list"/><select multiple="true" name="' + options.name + '_select" style="display:none"></select></div>');
        $('#' + options.name+'_list').on('click', 'div.remover', function() {
          var item = $(this).parent();
          $('select[name=' + options.name + '_select]').find('[value=' + item.data('value') + ']').remove();
          item.remove();
        });
      }
    },

    select_multiple: function(item, $element, options) {
      $element.val('');
      var value = item[options.value_key];
      $('#' + options.name + '_list').append('<li data-value="' + value + '"><div class="text">' + item.description + ' (' + value + ')</div><div class="remover"></div></li>');
      $('select[name=' + options.name + '_select]').append('<option value="' + value + '" selected></option>');
    },

    // Run the autocomplete api_call
    api_call : function(request, add, options) {
      // Show the searching icon/gif
      autocomplete.toggle_search_icon(options.name, false);
      var remote_params = autocomplete.get_remote_params(request, options);

      // Clear the cache if the remote params have changed
      if (autocomplete.did_remote_params_change(remote_params, options.last_remote_params, options.search_term)) {
        autocomplete.clearCache(options);
      }

      // Clear the cache if the api path has changed
      if (autocomplete.did_api_path_change(options)) {
        autocomplete.clearCache(options);
      }

      remote_params[options.search_term] = request.term;

      if (!autocomplete.checkCache(options, request, add)) {
        var api_path = autocomplete.get_api_path(options);

        if (options.search_term_only) {
          remote_params = {};
          api_path += request.term;
        }
        // term was not in cache, ajax call
        autocomplete.getData(api_path, remote_params, options, request, add);
      }
      else if (options.dropdown == '1') {
        var results = autocomplete.filterByTerm(request.term, autocomplete.cache[options.name][""], options.search_key);
        add(results);
      }

      options.last_remote_params = remote_params;
    },

    // Returns the remote params object by either calling a function or returning options.remote_params
    get_remote_params : function(request, options) {
      // this is a function
      if (typeof options.remote_params == 'string') {
        var remote_params_function = autocomplete.extract_function(options.remote_params);
        return remote_params_function(request, options);
      }

      return options.remote_params;
    },

    // Return api path if string or call function and return function results (calculated api path)
    get_api_path : function(options) {
      var api_path_function = autocomplete.extract_function(options.api_path);

      if (typeof api_path_function == 'function') {
        return api_path_function(options);
      }

      return options.api_path;
    },

    // Return true if api path changed since last call, false if the same
    //    Should clear cache if api path has changed
    did_api_path_change : function (options) {
      if (options.last_api_path == null) {
        return false;
      }
      return (options.last_api_path !== autocomplete.get_api_path(options));
    },

    did_remote_params_change : function(remote_params, last_remote_params, search_key) {
      // Have not made a request yet, no need to check
      if (last_remote_params == null || last_remote_params == undefined) {
         return false;
      }

      // Remove the search term key because it will be different since user is typing something differnt from last entry
      if (remote_params[search_key] != undefined) {
        delete(remote_params[search_key]);
      }

      if (last_remote_params[search_key] != undefined) {
        delete(last_remote_params[search_key]);
      }

      return (JSON.stringify(remote_params) !== JSON.stringify(last_remote_params));
    },

    getData : function (api_path, params, options, request, add) {
      $.getJSON(api_path, params, function(data, textStatus, xhr) {
        var results = [];
        $.each(data, function(index, val) {
          /* iterate through array or object */
          results.push(val);
        });

        autocomplete.addToCache(request, results, options);

        add(results);
        autocomplete.toggle_search_icon(options.name, true);
      }).error(function(){
        autocomplete.toggle_search_icon(options.name, true);
      });

      options.last_api_path = api_path;
    },

    clearCache : function (options) {
      if (options.use_cache != '1') {
        return;
      }
      autocomplete.cache[options.name] = [];
    },

    checkCache : function(options, request, add) {
      var term = options.dropdown == '1' ? "" : request.term;
      if (options.use_cache == '1'
          && autocomplete.cache[options.name] != undefined
          && autocomplete.cache[options.name][term] != undefined
          && autocomplete.cache[options.name][term].length >= 1
      ) {
        add(autocomplete.cache[options.name][term]);
        // Cache limit reached, reset cache
        if (autocomplete.cache[options.name].length > options.cache_limit) {
          var current_cache_term = autocomplete.cache[options.name][term];
          autocomplete.cache[options.name] = [];
          autocomplete.cache[options.name][term] = current_cache_term;
        }
        autocomplete.toggle_search_icon(options.name, true);
        return true;
      }
      return false;
    },

    addToCache : function(request, results, options) {
      if (options.use_cache != '1') {
        return;
      }
      if (autocomplete.cache[options.name] == undefined) {
        autocomplete.cache[options.name] = [];
      }
      var term = options.dropdown == '1' ? "" : request.term;
      autocomplete.cache[options.name][term] = results;
    },

    toggle_search_icon : function(field_id, toggle) {
      // Show regular icon
      if (toggle) {
        $("#" +  field_id).css('background-image', 'url("/rmi/images/autocomplete.png")');
      } else {
        // Show searching icon
        $("#" + field_id).css('background-image', 'url("/rmi/images/progress_indicator.gif")');
      }
    },

    cache : [],

    restrict_input : function(options, $parent) {
      if ($parent.val().toString().length == 0) {
        return;
      }

      var source = [];
      if (options.data_location == 'remote') {
        $("#" + options.name + "_" + options.results_div).find('p.main-text').each(function(i, element){
          source.push($(element).text().replace(/\s+$/, ''));
        });
      }
      else if (typeof window[options.local_data][0] == "object") {
        source = jQuery.map(window[options.local_data], function(n, i) {
          return n[options.search_key];
        });
      }
      else {
        // Local data
        source = window[options.local_data];
      }

      var matches = $.grep(source, function(n, i){
        return $parent.val().toLowerCase() == n.toLowerCase();
      });

      if (!matches.length) {
        $parent.val("");
      }
    },

    decode_special_chars : function(value) {
      if (value) {
        return value.toString().replace('&lt;', '<').replace('&gt;', '>');
      }
      return value;
    },

    // Search through local data and return list
    local_data : function (request, add, options) {
      var search_terms;
      // local data is either a pointer to the data or the data itself
      if (typeof options.local_data == 'string') {
       search_terms = window[options.local_data];
      } else {
        search_terms = options.local_data;
      }
      var search_key = options.search_key; // Key of local object to use for comparing and searching

      var results = autocomplete.filterByTerm(request.term, search_terms, search_key);

      // Show all data like a dropdown if using local data (and no search results/empty term)
      if (results.length == 0 || request.term == undefined) {
        add(search_terms);
      } else {
        results.sort( function(a, b) {
          if (a[search_key] < b[search_key]) { return -1;}
          if (a[search_key] > b[search_key]) { return 1; }
          return 0;
        });
        add(results);
      }
    },

    filterByTerm : function(term, allResults, search_key) {
      var results = [];
      var regex = new RegExp('.*' + term.replace(/[$-\/?[-^{|}]/g, '\\$&') + '.*', 'i');
      $.each(allResults, function(index, element) {
        if (regex.test(element[search_key])) {
          results.push(element);
        }
      });

      return results;
    },

    // Return the function to call depending on the namesapce
    extract_function : function (function_name) {
      if (typeof function_name == 'undefined' || function_name == '0') {
        return;
      }
      if (typeof function_name == 'function') {
        return function_name;
      }

      var getType = {};
      if (function_name && getType.toString.call(function_name) === '[object Function]' || typeof window[function_name] == "function") {
        return window[function_name];
      }

      return function_name;
    },

    create_dropdown_handlers : function (ul, options) {
      // Unbind previous autocomplete scroll handler
      $("#fixed_content").off('scroll').on('scroll',function(event){
          autocomplete.resize(ul, options);
      });

      $(window).off('resize').on('resize', function(event){
          autocomplete.resize(ul, options);
      });
    },

    unbind_handlers : function (options) {
      // Unbind previous autocomplete scroll handler
      $("#fixed_content").off('scroll');
      $(window).off('resize');
    },

    getViewportHeight : function () {
      var viewportHeight;
      // the more standards compliant browsers (mozilla/netscape/opera/IE7) use
      // window.innerWidth and window.innerHeight
      if (typeof window.innerHeight != 'undefined') {
        viewportHeight = window.innerHeight;
      }
      // IE6 in standards compliant mode (i.e. with a valid doctype as the first
      // line in the document)
      else if (typeof document.documentElement != 'undefined'
          && typeof document.documentElement.clientHeight !=
          'undefined' && document.documentElement.clientHeight != 0)
      {
        viewportHeight = document.documentElement.clientHeight;
      }
      // older versions of IE
      else {
        viewportHeight = document.getElementsByTagName('body')[0].clientHeight;
      }

      return viewportHeight;
    },

    resize : function(ul, options) {
      var height;

      // If the height of the results is smaller than the space available, set the height to the results height
      var ul_height = 0;
      $(ul).find('li').each(function(i, element){
          ul_height += $(element).height();
      });

      // Make the height the full height available below the input box but above the window cut off
      // Move the dropdown above the input box if there is not enough room below the input box
      var $parent = $("#" + options.name);
      var padding = 25; // arbitrary number to prevent dropdown from hitting the window border in either direction
      var bottom_distance = autocomplete.getViewportHeight() - ($parent.offset().top + $parent.height()) - padding;

      var bottom_limit = 200;

      var ul_position = {
                          my: "left top",
                          at : "left bottom",
                          of: $parent,
                          collision: 'none'
                        };

      height = bottom_distance;


      if (bottom_distance < bottom_limit) {
        // If header bar exists, add it to the space unavailable at the top
        var $headerBar = $("#fixed_header");
        var headerHeight = 0;
        if ($headerBar.length) {
          headerHeight = $headerBar.height();
        }

        var top_distance = $parent.offset().top - headerHeight - padding;
        height = top_distance;
        ul_position.my = "left bottom";
        ul_position.at = "left top";
      }

      // We have room to show the entire dropdown results without a scrollbar
      if (ul_height < height) {
        height = 'auto';
      }

      // Position below or above parent depending on space
      $(ul).position(ul_position);
      // Update the position in the autopmplete object also
      $parent.autocomplete( "option", "position", ul_position);

      $(ul).css({height: height == 'auto' ? height : height + 'px'});
    }
  };

  $(function() {
    $(".autocomplete_field").each(function(index, element){
      autocomplete.init($(this));
    });
  });

  return autocomplete;
});
