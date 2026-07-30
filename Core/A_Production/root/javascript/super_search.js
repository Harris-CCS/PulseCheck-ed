// Object:  SuperSearch
// Purpose: Do a search as you type in input fields
// Methods: SuperSearch
//          changeValue
//          getContainer
//          openWidget
//          placeWidget
//          removeScroll
//          searchRemote
//          setScroll
//          updateHidden
loadJS('/javascript/jquery-ui.1.9.2/jquery-ui.1.9.2.min.js');

loadCSS('/stylesheet/jquery-ui/jquery-ui-1.9.2.custom.min.css');
loadCSS('/stylesheet/super_search.css');

var _SScache = {};

// Method:  SuperSearch
// Purpose: constructor
// Params:  inputElement - input DOM object or id of <input>
//          params       - parameters to override the defaults
//                         cacheResults - true
//                                      - boolean indicating the results should be cached
//                         displayAdditional - {}
//                                           - object of additional fields and styles to display beneath the label
//                                             (key is field, value is object appropriate for jQuery.css())
//                         hidden - {}
//                                - hash of {DOM id: result key} used for updating hidden <input> tags
//                         indicatorId - null
//                                     - id of element used to indicate an ajax search is happening
//                         minLength - 1
//                                   - minimum number of characters the field should have before searching
//                         minWidth - width of the input
//                                  - minimum width for the display
//                         paramsFunction - null
//                                        - function to get the parameters to append to searchUrl
//                         resultsClass - null
//                                      - CSS class to apply to the results
//                         resultsOnly - false
//                                     - blank out the input if a user types something not in the results
//                         searchAll - false
//                                   - search all of searchList, regardless of input value
//                         searchList - null
//                                    - array with values to be searched
//                         searchUrl - null
//                                   - url used for an ajax search
//                         selectResult - updateHidden(event, ui)
//                                      - function to run when a result option is selected
//                         prefixClass - null
//                                     - class info for prefixId when it is supplied
//                         prefixField - null
//                                     - key of an additional field in the returning object
//                                       to be displayed before the item info the results
//                         severeClass - null
//                                     - class info for severeField when it is supplied
//                         severeField - null
//                                     - key of an additional field in the returning object
//                                       to be displayed to the right in the results
//          selectResult - a function to execute when a result is selected
//
// Returns: SuperSearch object
function SuperSearch(inputElement, params, selectResult) {
  var $input = typeof inputElement == "object" ? jQuery(inputElement) : jQuery('#' + inputElement);

  if ($input.data('SuperSearch')) {
    return $input.data('SuperSearch');
  }

  if (typeof params.searchUrl == 'undefined' && typeof params.searchList == 'undefined') {
    alert('searchUrl or searchList must be provided');
  }

  if ($input.attr('placeholder')) {
    if (!/\S/.test($input.val())) {
      $input.val($input.attr('placeholder'));
      $input.toggleClass('placeholder_text', true);
    } else if ($input.val() == $input.attr('placeholder')) {
      $input.val('');
      $input.toggleClass('placeholder_text', false);
    }
    $input
    .on("focus.autocomplete", function(event) {
      $input.toggleClass('placeholder_text', false);
      if ($input.val() == $input.attr('placeholder')) {
        $input.val('');
      }
    })
    .on("blur.autocomplete", function(event) {
      if (!/\S/.test($input.val())) {
        $input.val($input.attr('placeholder'));
        $input.toggleClass('placeholder_text', true);
      }
    });
  }

  var options = {
    cacheResults: true,
    displayAdditional: {},
    hidden: {},
    indicatorId: null,
    minLength: 1,
    minWidth: 0,
    paramsFunction: null,
    resultsClass: null,
    resultsOnly: false,
    searchAll: false,
    searchList: null,
    searchUrl: null,
    searchParam: 'search',
    open: function() {},
    onPlace: function() {},
    prefixClass: '',
    prefixId: null,
    severeClass: '',
    severeField: null,
    labelField: 'label',
    valueField: 'value'
  };
  jQuery.extend(options, params);

  // default to updateHidden
  if (typeof selectResult != "function") {
    selectResult = this.updateHidden;
  }

  this.$input  = $input;
  this.height  = $input.height();
  this.width   = $input.width();
  this.options = options;
  this.pending = 0;

  var searcher = this;

  var searchSource = options.searchList;
  if (!searchSource) {
    searchSource = searcher.searchRemote;
  }
  else if (options.searchAll) {
    searchSource = function(request, response) {
      response(options.searchList);
    };
  }

  $input
    .data('SuperSearch', this)
    .autocomplete({
      change: searcher.changeValue,
      close: searcher.removeScroll,
      minLength: options.minLength,
      open: searcher.openWidget,
      select: selectResult,
      source: searchSource
    });

  // even though _renderItem is private, it's what the jQuery UI documenation (as well as Google results)
  // shows should be used
  var options = searcher.options;
  var show = true;
  $input.data("ui-autocomplete")._renderItem = function(ul, item) {
    if (options.valueField != 'value') {
      item.value = item[options.valueField];
    }
    if (options.labelField != 'label') {
      item.label = item[options.labelField];
    }
    else if (!item.label) {
      item.label = item.value;
    }
    if (!item.key) {
      item.key = item.value;
    }

    var prefixSpan = '';
    var severeSpan = '';
    if (options.prefixField && item[options.prefixField]) {
      prefixSpan = '<span style="padding-left:5px;" class="' + options.prefixClass + '">' + item[options.prefixField] + '</span>&nbsp;&nbsp;&nbsp;';
    }
    if (options.severeField && item[options.severeField]) {
      severeSpan = '<span style="padding-left:5px;" class="' + options.severeClass + '">' + item[options.severeField] + '</span>';
    }
    var resultsData = prefixSpan + '<span class="' + options.resultsClass + '">' + item[options.labelField] + '</span>' + severeSpan;
    for (var additionalField in options.displayAdditional) {
      if (item[additionalField]) {
        resultsData += '<br>' + jQuery('<span style="display:inline-block">' + item[additionalField] + '</span>').css(options.displayAdditional[additionalField]).html();
      }
    }

    var $a = jQuery("<a></a>").html(resultsData);
    return jQuery("<li></li>")
      .data("item.autocomplete", item)
      .append($a)
      .appendTo(ul);
  }

  var $widget = $input.autocomplete("widget");
  if ($input.attr('id')) {
    $widget.attr('id', $input.attr('id') + '_super_search');
  }
  this.$widget = $widget;

  //handle the z-index issue in IE
  if (isMSie && ieVersion < 8) {
    var $iframe = jQuery('<iframe id="' + $input.attr('id') +'_iframe" />').appendTo('body');
    $input
    .on("autocompleteclose.super_search_iframe", function(event, ui) {
      $iframe.hide();
    })
    .on("autocompleteopen.super_search_iframe", function(event, ui) {
      $iframe.show();
    });
    this.$iframe = $iframe;
  }

  if ($input.parent().hasClass('super_search')) {
    $input.parent().on('click.super_search', function() {
      $input.autocomplete("search");
    });
  }
  else {
    $input.on('click.super_search', function() {
      $input.autocomplete("search");
    });
  }

  return this;
}

// Method:  changeValue
// Purpose: handler when the value of the input element is blurred and has changed
//          Clear out the input (and any hidden) values when only results are allowed
// Params:  event - the fired autocompleteopen event
//          ui - the dropdown list (ui.item is the selected result)
// Returns: none
SuperSearch.prototype.changeValue = function(event, ui) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  var options = searcher.options;
  /* If the entered value has not yet been looked up, force a search so that
     the value can be kept or removed based on whether or not it is valid. */
  if (options.resultsOnly && /\S/.test(searcher.$input.val())) {
    var info = searcher.lookupInfo(searcher.$input.val());
    if (!(info[1] in _SScache)) {
      if (searcher.pending < 1) {
        searcher.pending++;
        searcher.$input.autocomplete("search");
      }
      return true;
    }
  }

  /* If an option from the search results was not chosen, but there is an
     option that matches what the user typed, pick it for them. */
  if (ui && !ui.item) {
    var $widget = searcher.$widget;
    var inputVal = searcher.$input.val().toLowerCase();
    $widget.children().each(function() {
      var item = jQuery(this);
      var autoComplete = item.data('item.autocomplete');
      if (autoComplete) {
        if (autoComplete.label.toLowerCase() == inputVal || autoComplete.key.toLowerCase() == inputVal) {
          ui.item = item;
          return false;
        }
      }
    });
  }
  if (ui && !ui.item) {
    if (options.resultsOnly) {
      searcher.$input.val('');
    }
    for (var hiddenId in searcher.options.hidden) {
      jQuery('#' + hiddenId).val('');
    }
  }
}

// Method:  getContainer
// Purpose: get the element containing the searcher (most likely fixed_content)
// Params:  none
// Returns: the jQuery-fied version of the containing element
SuperSearch.prototype.getContainer = function() {
  var searcher = jQuery(this).data('SuperSearch') || this;

  if (typeof searcher.$container == 'undefined') {
    var $container = jQuery('#fixed_content');
    if ($container.size() == 0) {
      $container = jQuery(document.body);
    }
    searcher.$container = $container;
  }
  return searcher.$container;
}

// Method:  lookupInfo
// Purpose: get the URL and cache key used for looking up search term results
// Params:  term - the search term
// Returns: the full lookup URL and the cache key
SuperSearch.prototype.lookupInfo = function(term) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  var totalUrl = searcher.options.searchUrl;
  if (searcher.options.paramsFunction) {
    var func = searcher.options.paramsFunction
    if (typeof func == "string" && typeof window[func] == "function") {
      func = window[func];
    }
    if (typeof func == "function") {
      totalUrl += func();
    }
  }
  var cacheKey = (totalUrl + term).toLowerCase();
  return [totalUrl, cacheKey];
}

// Method:  minWidth
// Purpose: get/set the minimum width for the display
// Params:  minWidth - the minimum width for the display
// Returns: the source for the object's searchList
SuperSearch.prototype.minWidth = function(newList) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  if (newList) {
    searcher.options.searchList = newList;
  }
  return searcher.options.searchList;
}

// Method:  openWidget
// Purpose: open (and size) the widget
// Params:  event - the fired autocompleteopen event
//          ui - the dropdown list (ui.item is the selected result)
// Returns: none
SuperSearch.prototype.openWidget = function(event, ui) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  var $widget = searcher.$widget;
  searcher.options.open();

  // if there is only one result, focus on the result
  if ($widget.children().size() == 1) {
    $widget.data('menu').next(new jQuery.Event('mouseover'));
  }
  // find the widest result element, counting the widths of any <a> tags in the results' children
  var biggestWidth = searcher.width;
  if (searcher.options.minWidth > biggestWidth) {
    biggestWidth = searcher.options.minWidth;
  }
  $widget.children()
    .each(function() {
      var resultWidth = jQuery(this).find('a').outerWidth(true);

      if (resultWidth > biggestWidth) {
        biggestWidth = resultWidth;
      }
    })
    .width(biggestWidth);
  $widget.width(biggestWidth + 17).scrollTop(0);
  searcher.placeWidget();
  searcher.setScroll();
}

// Method:  placeWidget
// Purpose: Position and size the SuperSearch widget
// Params:  None
// Returns: None
SuperSearch.prototype.placeWidget = function() {
  var searcher = jQuery(this).data('SuperSearch') || this;
  var $input = searcher.$input;
  if(!$input.is(':focus')) {
    $input.autocomplete("close");
    return false;
  }

  var $container = searcher.getContainer();

  var spaceAbove = $input.offset().top - $container.offset().top - jQuery('body').scrollTop();
  var $widget = searcher.$widget;

  //Get the height of all of the children to make that the total height
  //Otherwise, it will be the height we set it to
  var widgetHeight = 0;
  $widget.children().each(function() {
    widgetHeight += jQuery(this).outerHeight();
  });

  var spaceBelow = $container.height() - spaceAbove - searcher.height;
  var widgetPosition = {
    my: "left top",
    at: "left bottom",
    of: $input,
    collision: "none"
  };

  var availableSpace = spaceBelow;
  if (spaceAbove > spaceBelow && spaceBelow < 150) {//150 is a random number for a good size
    availableSpace = spaceAbove;
    widgetPosition.my = "left bottom";
    widgetPosition.at = "left top";
  }

  var usableSpace = availableSpace - 30;//add a little bit of room
  $widget.css({
    height: (usableSpace <= widgetHeight ? usableSpace + 'px' : 'auto'),
    'z-index': 500
  });

  if (searcher.$iframe) {
    var $iframe = searcher.$iframe;
    var widgetHeight = $widget.height() + 6;
    var widgetWidth = $widget.width() + 6;
    var iframeZindex = $widget.css('z-index') - 1;
    $iframe.css({height:widgetHeight, width:widgetWidth, 'z-index':iframeZindex});
    $iframe.position(widgetPosition);
  }

  $widget.position(widgetPosition);
  
  searcher.options.onPlace(searcher)
}

// Method:  removeScroll
// Purpose: remove the onscroll for the container to position the widget
// Params:  None
// Returns: None
SuperSearch.prototype.removeScroll = function(event, ui) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  searcher.getContainer().off('scroll.super_search' + searcher.$input.attr('id'));
}

// Method:  searchRemote
// Purpose: do an ajax search
// Params:  request - the object that contains the field term which is the users input
//          response - the function that takes the data and calls the render
//                     function of the autocomplete
// Returns: none
SuperSearch.prototype.searchRemote = function(request, response) {
  var searcher = this.element.data('SuperSearch') || this;
  var searchTerm = request.term
  var info = searcher.lookupInfo(searchTerm);
  var totalUrl = info[0];
  var cacheKey = info[1];
  var $indicator = jQuery('#' + searcher.options.indicatorId);
  if (cacheKey in _SScache) {
    response(_SScache[cacheKey]);
    $indicator.hide();
    return;
  }
  var data = {};
  data[searcher.options.searchParam] = searchTerm;

  return jQuery.ajax({
    beforeSend: function() {$indicator.show();},
    cache: false,
    data: data,
    datatype: 'json',
    error: function() {
      searcher.pending--;
      var msg = 'Error: Results could not be retrieved';
      if (searcher.options.indicatorId) {
        $indicator.replaceWith(
          jQuery('<img>').attr({title:msg, src:'rmi/images/error.gif'})
        );
        $indicator.show();
      }
      else {
        window.status = msg;
      }
    },
    success: function(data) {
      searcher.pending--;
      _SScache[cacheKey] = data;
      response(data);
      $indicator.hide();
    },
    url: totalUrl
  });
}

// Method:  setScroll
// Purpose: set the onscroll for the container to position the widget
// Params:  None
// Returns: None
SuperSearch.prototype.setScroll = function() {
  var searcher = jQuery(this).data('SuperSearch') || this;

  searcher.getContainer().on('scroll.super_search' + searcher.$input.attr('id'), function() {
    searcher.placeWidget();
  });
}

// Method:  source
// Purpose: get/set the source for the object's searchList
// Params:  newSource - the new source for the object's searchList
// Returns: the source for the object's searchList
SuperSearch.prototype.searchList = function(newList) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  if (newList) {
    searcher.options.searchList = newList;
  }
  return searcher.options.searchList;
}

// Method:  updateHidden
// Purpose: update the hidden fields in this.options.hidden
// Params:  event - the fired autocompleteselect event
//          ui - the dropdown list (ui.item is the selected result)
// Returns: none
SuperSearch.prototype.updateHidden = function(event, ui) {
  var searcher = jQuery(this).data('SuperSearch') || this;

  var result = ui.item;
  for (var hiddenId in searcher.options.hidden) {
    jQuery('#' + hiddenId).val(result[searcher.options.hidden[hiddenId]]).change();
  }
}
