// Object:  PageSearch
// Purpose: Search within a page/selectors for a given string, highlighting
//          matches or hiding non-matches
// Methods: PageSearch

// Method:  PageSearch
// Purpose: constructor
// Params:  inputElement - input DOM object or id of <input>
//          params - parameters to override the defaults
//            afterSearch  - null
//                         - function to run after a search is performed
//            beforeSearch - null
//                         - function to run before a search is performed
//            matchCount   - null
//                         - id of element used to display match counts after searching
//            matchLinking - false
//                         - boolean flag for whether the match count should be a link
//                           that allows the user to scroll to the next result by clicking
//                           on the link. (Requires 'matchCount').
//            matchType    - highlight
//                         - type of matching to be performed. Supported options are
//                           'highlight' and 'show'. 'highlight' will highlight text matches.
//                           'show' will hide non-matches and leave matches visible on the
//                           page.
//            minLength    - 0
//                         - minimum number of characters the field should have before searching
//            selectors    - empty string
//                         - jQuery selector string specifying which elements search will be
//                           performed on
// 
function PageSearch(inputElement, params) {
  var $input = typeof inputElement == "object" ? jQuery(inputElement) : jQuery('#' + inputElement);

  // Placeholder handling
  if ($input.attr('placeholder')) {
    if (!/\S/.test($input.val())) {
      $input.val($input.attr('placeholder'));
      $input.toggleClass('placeholder_text', true);      
    } else if ($input.val() == $input.attr('placeholder')) {
      $input.val('');
      $input.toggleClass('placeholder_text', false);      
    }
    $input.bind("focus", function(event) {
      $input.toggleClass('placeholder_text', false);
      if ($input.val() == $input.attr('placeholder')) {
        $input.val('');
      }
    });
    $input.bind("blur", function(event) {
      if (!/\S/.test($input.val())) {
        $input.val($input.attr('placeholder'));
        $input.toggleClass('placeholder_text', true);        
      }
    });
  }

  // Delay search action while user is typing, unless they hit enter in which
  // case run the search right away
  $input.bind("keyup", function(event) {
    if ($input.search) {
      clearTimeout($input.search);
    }
    if (event.which == 13) {
      $input.perform_search();
      return false;
    } else {
      $input.search = setTimeout($input.perform_search, 500);
    }
  });
  $input.bind("keydown", function(event) {
    if ($input.search) {
      clearTimeout($input.search);
    }
    if (event.which == 13) {
      return false;
    }
  });
  
  // Default options
  var options = {
    afterSearch: null,
    beforeSearch: null,
    matchCount: null,
    matchLinking: false,
    matchType: 'highlight',
    minLength: 0,
    selectors: ""
  };  
  jQuery.extend(options, params);  
  options['matchType'] = options['matchType'].toLowerCase();
  
  this.$input = $input;
  this.options = options;
  $input.data('PageSearch', this);

  // Actual search routine  
  $input.perform_search = function(event) {
    var searcher = jQuery(this).data('PageSearch') || this;  
    var $input = searcher.$input;
 
    // Matching is not case-sensitive. Remove leading/trailing whitespace.
    var phrase = $input.val().toLowerCase().replace(/^\s+|\s+$/g, "");

    // If the user has not entered enough characters for the search to run,
    // treat it as an empty input, because that will revert the page back to its
    // original state. (Not highlighting if a search is less than the minimum
    // length, but removing highlighting as the user backspaces to a point where
    // the search term is too short.
    if (phrase.length < searcher.options['minLength']) {
      phrase = '';
    } else {
      // Remove trailing ',' or '.' to improve matching in charting.
      phrase = phrase.replace(/[,.]$/, '');
    }
    
    // Don't search if this is the same search that was just run
    if (phrase == $input.data('lastSearch')) {
      return;
    } 
  
    // Special character handling
    var searchRe = phrase.replace(/([.*+?|(){}[\]\\\$!^])/g, '\\$1');
    var nonWS = (/\S/.test(phrase));
    
    // Run beforeSearch function if specified and the user has entered a
    // search. (This is not run if they clear out the search field)
    if (nonWS && searcher.options['beforeSearch']) {
      var func = searcher.options['beforeSearch'];
      if (typeof func == "string" && typeof window[func] == "function") {
        func = window[func];
      }
      if (typeof func == "function") {
        func();
      }
    }

    var $matches; // Holds matched elements
    var re = new RegExp(searchRe, "gi");

    // Record the search in the audit log if the phrase has something.
    if (phrase.length > 0) {
      $.ajax({
        type: 'POST',
        url: '/chart_search_ajax.ibx',
        cache: false,
        data: {
          'ibex': currentPatient['IBEX'],
          'search_text': phrase
        },
        dataType: 'json',
        success: function(data) {}
      });
    }
    
    // Do a highlight search
    if (searcher.options['matchType'] == 'highlight') {
      
      // Run this on each matched element from the selectors
      jQuery(searcher.options['selectors']).each(function(i, v) {
        var $block = jQuery(v);
        
        // Storing the original HTML of the block to make restoring it easier
        // when it no longer has matches
        if (!$block.data('originalHTML')) {
          $block.data('originalHTML', $block.html());
        }
        var curHTML = $block.html();
        var newHTML = $block.data('originalHTML');
        
        // Determine what to highlight
        if (nonWS) {
          var m = null;
          var off = 0;
          while (m = re.exec($block.text())) {
            var rep = htmlEncode(m.toString());
            
            // htmlEncode encodes ' and ", but we don't want that. Reverse it.
            rep = rep.replace(/&#39;/g, "'").replace(/&quot;/g, '"');
            var end = rep + '</span>';
            
            // Replacement moves along through the string, increasing offset to avoid
            // performing multiple replacements on the same match.
            var start = newHTML.substr(0, off);
            newHTML = start + newHTML.substr(off).replace(rep, '<span class="text_highlight">' + end);
            off = newHTML.indexOf(end, off) + end.length;    
          }
        }
        
        // If the HTML has changed, update the block.
        if (newHTML != curHTML) {
          $block.html(newHTML);
        }
      });
      $matches = jQuery('span.text_highlight');
      
    // Do a hide/show search
    } else if (searcher.options['matchType'] == 'show') {
      
      // Run this on each matched element from the selectors
      jQuery(searcher.options['selectors']).each(function(i, v) {
        var $block = jQuery(v);
        
        // Reset the block to being visible and non-matched
        $block.parent().removeClass('cloaked');
        $block.parent().removeAttr('matched');
        
        // Determine what to hide
        if (nonWS) {
          var m = null;
          var mCount = 0;
          while (m = re.exec($block.text())) {
            mCount++;
          }
          if (!mCount) {
            $block.parent().addClass('cloaked'); 
          } else {
            $block.parent().attr('matched', 1);
          }
        }
      });
      $matches = jQuery('[matched]');  
    }

    var $fc = jQuery('#fixed_content');
    var matchMessage = '';
    
    // Set the match message if appropriate
    if (nonWS) {
      if ($matches.length > 0) {
        
        // Always scroll to the first match if highlighting.
        // TODO: This might not always want to use fixed_content.
        if(searcher.options['matchType'] != 'show') {
          $fc.scrollTop($matches.first().offset().top - $fc.offset().top + $fc.scrollTop());
        }
        matchMessage = $matches.length + " match";
        if ($matches.length > 1) {
          matchMessage += "es";
        }
      } else {
        matchMessage = "No matches found";
      }
    }
    
    // Display the match message 
    if (searcher.options['matchCount']) {
      var $resultsElement = jQuery('#' + searcher.options['matchCount']);
      $resultsElement.unbind('mouseup');
      
      // Match count is only a link if there are multiple matches
      if (searcher.options['matchLinking'] && $matches.length > 1) {
        
        // Keep track of which match is the 'current' match to make scrolling easier.
        var matchNum = 1;
        var $prevElem = $matches.first();
        $prevElem.addClass('current_match');
        var $matchLink = jQuery('<a href="#" class="standard_link" title="Scroll to next match"></a>').html(matchMessage);
        $resultsElement.html($matchLink);
        
        // Handle scrolling from one match to the next and highlighting the current match
        $resultsElement.bind('mouseup', function(event){
          var $elem;
          if ($prevElem) {
            $prevElem.removeClass('current_match');
          }
          if (matchNum + 1 <= $matches.length) {
            $elem = $matches.slice(matchNum, matchNum + 1);
            matchNum++;
          } else {
            $elem = $matches.first();
            matchNum = 1;
          }
          $elem.addClass('current_match');
          $fc.scrollTop($elem.offset().top - $fc.offset().top + $fc.scrollTop());
          $prevElem = $elem;
        });
        
      // We don't want match linking - just show the message
      } else {
        $resultsElement.text(matchMessage);
      }
    }

    $input.data('lastSearch', phrase);
    
    // Run afterSearch function if specified. (This is always run)
    if (searcher.options['afterSearch']) {
      var func = searcher.options['afterSearch'];
      if (typeof func == "string" && typeof window[func] == "function") {
        func = window[func];
      }
      if (typeof func == "function") {
        func();
      }
    }
  };
}
