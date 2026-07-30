/* JavaScript for creating stylized tip text (TITLE attribute replacement) */

var cache = {}; // Cache of tooltip contents when using AJAX
var toolTipObj;
var timerId;

/* Base function for displaying stylized tool tips.
 * Arguments:
 *   1. textVal: HTML to display in tool tip.
 *                 Note that if this HTML contains ".ibx|.mpex" it is assumed that
 *                 you are specifying a URL for AJAX-based content retrieval,
 *                 rather than the actual content you want to display.
 *   2. obj:     Object calling tool tip display (use unquoted 'this' in
 *               function call.)
 *   3. e:       Window event.  Optional in IE, necessary in other browsers
 *
 * Usage:
 *   Standard link with standard tool tip:
 *     <A HREF="Foo.html" TITLE="Bar!">Foobar</A>
 *   Same link with stylized tool tip:
 *     <A HREF="Foo.html" onmouseover="toolTip('Bar!',this);">Foobar</A>
 *   Same link with AJAX-retrieved content from ibex1o:
 *     <A HREF="Foo.html" onmouseover="toolTip('ibex1o.mpex?mode=link',this);">Foobar</A>
 */
function toolTip(textVal, obj, e) {
  var _evt = e || window.event;
  
  if (!toolTipObj) {
    toolTipObj = document.createElement('div');
    toolTipObj.setAttribute('id', 'toolTipBox');
    if ($('#header_title').length) { // use this if it exists
      $('#header_title').append(toolTipObj);
    } else { // otherwise just use body
      $('body').append(toolTipObj);
    }
    $(toolTipObj)
      .on('mouseout', function() { $(this).hide() })
      .on('mouseover', function() { if (timerId) { clearTimeout(timerId) } });
  }
  
  $(_evt.target).on('mouseout', function(evt) {
    timerId = setTimeout(function() { $('#toolTipBox').hide() }, 400);
  });
  
  // Set value of tool tip
  if (/\.(ibx|mpex)/.test(textVal)) {
    toolTipObj.setAttribute('data-url', textVal);
    if (cache[textVal]) {
      toolTipObj.innerHTML = cache[textVal];
      _updatettPos(_evt);
      $('#toolTipBox').show();
    } else {
      toolTipObj.name = textVal;
      _getDisplayContent(textVal, _evt);
    }
  } else if (typeof textVal == "string") {
    toolTipObj.innerHTML = textVal;
    // Position and display tool tip
    _updatettPos(_evt);
    $('#toolTipBox').show();
  }
  
  return toolTipObj;
}

/* Function to position and display a tool tip
 * Arguments: None
 */
function _updatettPos(evt) {
  require(['jqueryui'], function($) {
    var tip = $('#toolTipBox')
      .position({
        my: "left center",
        at: "right+5 center",
        of: $(evt.target)
      })
      .css('z-index', 99999);
    /* Set a static width style to force a repositioning of text within the tool
     tip and ensure that the text takes up all horizontal space alloted. */
    if (tip.width() > 300) {
      tip.width(300);
    }
  });
}

function _getDisplayContent(targetURL, evt) {
  $.ajax({
    type: "GET",
    url: targetURL,
    success: function(data) {
      cache[targetURL] = data;
      var tip = $('#toolTipBox').html(data);
      _updatettPos(evt);
      tip.show();
    }
  });
}
