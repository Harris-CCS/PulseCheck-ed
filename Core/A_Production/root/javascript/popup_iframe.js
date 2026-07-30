/* JavaScript library to create, display, and manipulate popup iframes
   Methods:
     1) popup: Create new iframe popup object
       2) close: Close the iframe popup
       3) resize: Resize the iframe popup
       2) show: Show the iframe popup
       5) setContent: Set the content of the iframe popup
       6) setURL: Set the URL for the content of the iframe popup
     2) closePopup: Close a provided iframe popup
     3) sizePopup: Size a provided iframe popup

   Function: popup
   Purpose: Create a new popup iframe object
   Parameters:
     1) Hash of setup parameters (all lowercase keys, values must be strings)
        - url: URL of content to display (can be changed with setURL())
        - content: Optional content to load into iframe. This and 'url' are
                   mutually exclusive. (can be changed with setContent())
        - scrolling: Scrolling attribute of iframe (defaults to auto)
        - parent: ID of element where object will be attached
                  (defaults to fixed_header)
        - display: Display attribute of iframe (defaults to inline)
        - padding: Number of pixels for padding between popup and window
                   borders (defaults to 5)
        - titlebar: ID of element to use as titlebar for popup. If not provided
                    and popup is a minimum size popup, an 'X' icon will be added
                    for a close button.
        - size: Use variables below - set displayed size of the popup
        - width: Desired width of popup
        - height: Desired height of popup
        - blanketOpacity: Desired end opacity of the blanket (defaults to 90%)
        - animated: Boolean, when set, animates a minimum size popup
        - id: Set the id of the generated popup
        - frameBorder: Border of popup (defaults to 0).
        - on[event]: Specify event handler function names for the
                     popup.  eg, onblur, onfocus, onclick
        - ignoreRedirect: Boolean, indicates redirects should not cause the
                          iFrame to close and change the main window's url
        - coverHeader: cover headerbar (default: false)
        - noClose: don't show close X (default: false)
   Returns: popup iframe object or null on failure, which is reported
            with alerts.
*/

var POPUP_FULL = 'full';   // Default size - make popup occupy entire available space
var POPUP_MINIMUM = 'min'; // Make popup only large enough to display its content

function popup(params) {
  var _errors = new Array();
  var popup = null;

  // Must have setup parameter hash
  if (typeof(params) != 'object') {
    _errors.push('Setup parameters are required');
  } else {
    // Create a new object
    popup = document.createElement('iframe');

    // Check provided parameters
    for (var p in params) {
      if (typeof params[p] != "string" && typeof params[p] != "boolean") {
        _errors.push(p + ' parameter value must be a string, not a ' + typeof(params[p]));
      } else if (/^on\w+/.test(p) && typeof(parent[params[p]]) == "function") {
        popup[p] = parent[params[p]];
      }
    }

    // Must have a URL or content
    if (!params['url'] && !params['content']) {
      _errors.push('URL or content must be provided');
    }
  }

  // Error out if errors were encountered
  if (_errors.length > 0) {
    alert('Popup iframe setup problems:\n' + _errors.join('\n'));
    return null;
  } else {
    // Set attributes
    _paramDefault(params, 'scrolling', 'auto');
    _paramDefault(params, 'parent', null);
    _paramDefault(params, 'display', 'inline');
    _paramDefault(params, 'padding', '5');
    _paramDefault(params, 'id', null);
    _paramDefault(params, 'size', POPUP_FULL);
    _paramDefault(params, 'animated', false);
    _paramDefault(params, 'frameBorder', '0');
    _paramDefault(params, 'ignoreRedirect', false);
    _paramDefault(params, 'url', '');
    _paramDefault(params, 'content', '');
    _paramDefault(params, 'blanketOpacity', '.9');
    _paramDefault(params, 'coverHeader', false);
    _paramDefault(params, 'noClose', false);

    popup.style.zIndex = 13;
    popup.style.position = "absolute";
    popup.frameBorder = params['frameBorder'];

    popup.size = params['size'];
    popup.desiredHeight = params['height'];
    popup.desiredWidth = params['width'];
    popup.scrolling = params['scrolling'];
    popup.outsidePadding = parseInt(params['padding']);
    popup.displayType = params['display'];
    popup.popupURL = params['url'];
    popup.popupContent = params['content'];
    popup.animated = params['animated'];
    popup.ignoreRedirect = params['ignoreRedirect'];
    popup.blanketOpacity = params['blanketOpacity'];
    popup.coverHeader = params['coverHeader'];
    popup.noClose = params['noClose'];

    // Figure out where to put the popup
    var fc = document.getElementById('fixed_content');
    popup.baseElement = fc ? fc : document.body;
    var parentElem = document.getElementById(params['parent']);
    if (!parentElem) {
      parentElem = document.body;
    }

    if (params.url) {
      popup.src = params.url;
    }

    parentElem.appendChild(popup);
    popup.parentElem = parentElem;
    popup.style.display = 'none';

    if (params['id'] != null) {
      popup.id = params['id'];
    }

    // Create the background, shadowed div for a minimum size popup
    if (popup.size == POPUP_MINIMUM) {
      var backgroundDiv = document.createElement('div');
      backgroundDiv.className = 'shadow';
      backgroundDiv.style.color = 'white';
      backgroundDiv.style.backgroundColor = 'white';
      backgroundDiv.style.position = 'absolute';
      backgroundDiv.style.zIndex = '12';
      popup.parentElem.appendChild(backgroundDiv);
      popup.bgdiv = backgroundDiv;
    }

    // Add the semi-transparent 'blanket' if it does not already exist
    if (!popup.parentElem.blanket) {
      var blanketDiv = document.createElement('div');
      blanketDiv.style.backgroundColor = '#AAAAAA';
      blanketDiv.style.zIndex = '11';
      blanketDiv.style.position = 'absolute';
      blanketDiv.onclick = function(){return false;};
      blanketDiv.style.display = 'none';
      popup.parentElem.appendChild(blanketDiv);
      popup.parentElem.blanket = blanketDiv;
    }

    popup.parentElem.blanket.style.left = 0;
    popup.parentElem.blanket.style.width = '100%';

    // Create close button for minimum size popup
    if (popup.size == POPUP_MINIMUM) {
      if (!popup.noClose) {
        var closeImg = document.createElement('img');
        jQuery(closeImg)
          .attr({
            'src'   : "/rmi/images/close_box_blue.png",
            'title' : 'Click to Close (or press Esc)'
          })
          .css({
            'cursor'   : 'pointer',
            'z-index'  : 18,
            'display'  : 'none'
          })
          .click(function(evt) {
            evt.stopPropagation();
            jQuery(popup).triggerHandler('manualClose');
            closePopup(popup);
          });
        popup.parentElem.appendChild(closeImg);
        popup.closeImg = closeImg;
      }
    // Otherwise set the titlebar object if provided
    } else if (params['titlebar']) {
      var titleBarElem = document.getElementById(params['titlebar']);
      if (titleBarElem) {
        titleBarElem.style.zIndex = 18;

        /* Need to move title bar into fixed_header to ensure appropriate
           positioning and behavior */
        if (titleBarElem.offsetParent && titleBarElem.offsetParent.id != 'fixed_header') {
          var oldParent = titleBarElem.offsetParent;
          var fh = document.getElementById('fixed_header');
          if (fh) {
            fh.appendChild(titleBarElem);
            for(elem in oldParent.childElements) {
              if (elem == titleBarElem) {
                oldParent.removeChild(elem);
                break;
              }
            }
          }
        }
        popup.titlebarBorderWidth = 0;
        if (titleBarElem.style.borderWidth) {
          var borderWidth = titleBarElem.style.borderWidth;
          borderWidth = borderWidth.replace(/\D/g, '');
          popup.titlebarBorderWidth = parseInt(borderWidth);
        }
        popup.titlebar = titleBarElem;
      }
    }

    popup._hasScrollBarWidth = false;

    // Set up methods
    popup.close = _closePopup;
    popup.resize = _sizePopup;
    popup.show = _showPopup;
    popup.setContent = _setContent;
    popup.setURL = _setURL;
    popup.reposition = _centerPopup;
    popup.changeDisplay = _changeDisplay;
  }

  // Set URL, bring up popup, size it, and return it to calling code
  if (params['url']) {
    popup.setURL(params['url']);
  } else {
    popup.setContent(params['content']);
  }
  popup.show();

  return popup;
}

// Close a given popup
function closePopup(popup) {
  popup.contentWindow.location = 'about:blank';
  popup.style.display = 'none';
  popup._isClosed = true;
  jQuery(document).off('keyup.popup_iframe');
  jQuery(popup.contentWindow.document).off('keyup.popup_iframe');
  popup.parentElem.blanket.style.display = popup.style.display;
  var elems = ['titlebar', 'closeImg', 'bgdiv'];
  for (var i=0; i<elems.length; i++) {
    if (popup[elems[i]]) {
      popup[elems[i]].style.display = popup.style.display;
    }
  }
  if (popup.onclose) {
    popup.onclose();
  }

  if (popup.parentElem.blanket) {
    popup.parentElem.removeChild(popup.parentElem.blanket);
    popup.parentElem.blanket = null;
  }
  if (popup.bgdiv) {
    popup.parentElem.removeChild(popup.bgdiv)
  }
  if (popup.closeImg) {
    popup.parentElem.appendChild(popup.closeImg);
  }
  popup.parentElem.removeChild(popup);
}

// Public popup sizing routine
function sizePopup(popup, scale) {
  if (popup._isClosed) {
    return;
  }

  if (scale == undefined || scale >= 100 || !popup.animated) {
    scale = 100;
  }

  var d = _getContent(popup);

  // Redirect if popup ends up somewhere other than the requested location
  // Don't redirect if ignoreRedirect is set, unless going to an error page (i.e. ibex00)
  if (/\S/.test(popup.popupURL)) {
    var curPath = ("" + d.location.pathname).replace(/^\W+/, '');
    if (curPath.indexOf('ibex00') > -1 || (!popup.ignoreRedirect && popup.popupURL.indexOf(curPath) < 0)) {
      window.parent.location = d.location;
      return;
    // Remove 'Back' button from edit check screen
    } else if (/edit_check_message/.test(d.body.innerHTML)) {
      var btn = d.getElementsByTagName('input').item(0);
      if (btn) {
        popupHeight -= btn.offsetHeight;
        btn.style.display = 'none';
      }
    }
  }

  popup.style.display = popup.displayType;
  var topOffset, leftOffset, popupHeight, popupWidth;
  var padding = popup.outsidePadding;

  var fcPadding = parseInt(jQuery('#fixed_content').css('padding-top'));

  var blanketHeight = jQuery('body').height() - fcPadding;
  if (!popup.coverHeader) {
    blanketHeight = popup.baseElement.clientHeight
  }
  jQuery(popup.parentElem.blanket).css({height: blanketHeight});


  var $popup = jQuery(popup);
  if (popup.size == POPUP_MINIMUM) {
    var desiredHeight = (popup.desiredHeight && popup.scrolling != 'no') ? popup.desiredHeight : d.body.scrollHeight - fcPadding + 1;//add 1 to avoid adding a scrollbar the exact size of the iframe
    var desiredWidth  = (popup.desiredWidth  && popup.scrolling != 'no') ? popup.desiredWidth  : d.body.scrollWidth;

    popupHeight = (desiredHeight * (scale / 100));
    if (popupHeight > popup.baseElement.clientHeight) {
      popupHeight = popup.baseElement.clientHeight * .85;
    }
    popupWidth = (desiredWidth * (scale / 100));

    if (scale == 100) {
      if (popup.scrolling != 'no' && !popup._hasScrollBarWidth) {
        popupWidth += 24;// Add more width for possible future scrollbar
        popup._hasScrollBarWidth = true;
      }
    }

    topOffset = popup.parentNode.offsetHeight + ((popup.baseElement.clientHeight / 2) - (popupHeight / 2)) + (padding / 2) + (popupHeight * ((100 - scale) / 100));

    if (topOffset < 70) {
      topOffset = 70;
    }
    leftOffset = (popup.baseElement.clientWidth / 2) - (popupWidth / 2) + padding + (popupWidth * ((100 - scale) / 100));
  }
  else {
    popupHeight = popup.baseElement.clientHeight - (padding * 2);
    popupWidth = popup.baseElement.offsetWidth - (padding * 2);
    topOffset = popup.parentNode.offsetHeight + padding - 1;
    leftOffset = padding;
    
    if (popup.titlebar) {
      popup.titlebar.style.display = popup.displayType;
      popup.titlebar.style.left = leftOffset + 'px';
      popup.titlebar.style.top = topOffset - padding + 'px';
      popup.titlebar.style.width = popupWidth + 'px';
      popupHeight -= popup.titlebar.offsetHeight + topOffset + topOffset;
      topOffset += popup.titlebar.offsetHeight;
      popup.style.top = topOffset + 'px';
    }
  }

  popupHeight += 20;
  jQuery(popup.parentElem.blanket).height('100%');
  var $parent = jQuery(popup.parentElem);
  require(['jqueryui'], function(jQuery){
    jQuery(popup.parentElem.blanket).position({
      my: "left top",
      at: "left " + (popup.coverHeader ? "top" : "bottom"),
      of: (popup.titlebar) ? jQuery(popup.titlebar) : jQuery('#fixed_header')
    });
    popup.reposition();
  });
  _setBlanketOpacity(popup.parentElem.blanket, (popup.blanketOpacity * (scale / 100)));

  loadJS('/res/assets/jquery-ui-1.10.4.min.js');

  
  //PC-24662 and PC-24674, change the top of the popup to not be flush up against the header.
  //We need to account for that distance when setting the height of the popup.
  //We only need to do this if it's a really tall popup.
  //Smaller ones (that aren't as tall as the page height) are fine.
  //Only make the adjustment if the scroll height is larger than the blanket height.
  //Winston Murdock, 03/27/2019.
  if (blanketHeight < d.body.scrollHeight)
  {
    //The scroll height is greater than the blanket height.
    
    //Calculate how far down we shifted the top of the popup.
    var header_adjustment = jQuery("#fixed_header").height();
    var scrollpos = window.pageYOffset || document.documentElement.scrollTop;
    
    //Only add the scrollpos to the adjustment if it's less than the height of the window.
    if (scrollpos < window.innerHeight)
    {
      header_adjustment += scrollpos;
    } //end if (scrollpos < window height?)
    
    //As a final check, make sure we do have a value for header adjustment.
    //If it is less than 1, then hardcode it to 50 pixels.
    //We have at least one place where the popup is still loading at the top.
    //Having this last check should prevent that.
    //Winston Murdock, 04/01/2019.
    if (header_adjustment < 1)
    {
      header_adjustment = 50;
    } //end if
    
    //Now that we've calculated the adjustment, decrease the height of the popup by that amount.
    popupHeight -= header_adjustment;
    
    //This causes the bottom to be exactly at the bottom, which doesn't look great.
    //I'm going to add in a small adjustment so that there's a tiny bit of space
    //between the bottom of the popup and the bottom of the page.
    popupHeight -= 50;
  } //end if (is the blanket height larger than the scroll height of the body?)
  
  $popup.height(popupHeight + (blanketHeight > d.body.scrollHeight ? fcPadding : 0)).width(popupWidth);
  jQuery(popup.bgdiv).width(popupWidth).height($popup.height());
  popup.parentElem.blanket.style.display = popup.displayType;

  if (scale < 100) {
    setTimeout(function(){sizePopup(popup, (scale + 25))}, 1);
  } else if (d.location.hash) {
    var scrollElem = d.location.hash.substring(1);
    var elems = d.getElementsByName(scrollElem);
    if (elems) {
      var content = (d.getElementById('fixed_content')) ? d.getElementById('fixed_content') : d.body;
      var $elem = jQuery(elems.item(0));
      content.scrollTop = $elem.offset().top;
    }
  }

  /* After an animated window has loaded for the first time, clear the
     animated flag so that subsequent content changes do not reanimate the
     whole thing, when all that is needed is a simple resize. */
  if (scale == 100 && popup.animated) {
    if (popupHeight < 1) {
      sizePopup(popup, 1);
    }
    else {
      popup.animated = false;
    }
  }
}

function _centerPopup() {
  var popup = this;
  var $popup = jQuery(popup);
  var $parent = jQuery(popup.parentElem);
  
  //Per PC-24662 and PC-24674, we need the popup to not load at the top but to load a little bit lower.
  //Greg says that we want to increase the top value by the height of the fixed_header element.
  //Winston Murdock, 03/26/2019.
  var header_adjustment = 0;

  //Calculate how far down we need to shift the top.
  header_adjustment = jQuery("#fixed_header").height();
  var scrollpos = window.pageYOffset || document.documentElement.scrollTop;
  
  //Only add the scrollpos to the adjustment if it's less than the height of the window.
  if (scrollpos < window.innerHeight)
  {
    header_adjustment += scrollpos;
  } //end if (scrollpos < window height?)
  
  //As a final check, make sure we do have a value for header adjustment.
  //If it is less than 1, then hardcode it to 50 pixels.
  //We have at least one place where the popup is still loading at the top.
  //Having this last check should prevent that.
  //Winston Murdock, 04/01/2019.
  if (header_adjustment < 1)
  {
    header_adjustment = 50;
  } //end if
  
  $popup
    .position({
      my: "center top",
      at: "center top+" + header_adjustment,
      of: jQuery(popup.parentElem.blanket)
    });

  jQuery(popup.bgdiv)
    .css('display', popup.displayType)
    .position({
      my: "left top",
      at: "left top",
      of: $popup
    });

  jQuery(popup.closeImg)
    .css('display', popup.displayType)
    .position({
      my: "center center",
      at: "right top",
      of: $popup
    });
}

function _changeDisplay(displayType) {
  this.style.display = this.displayType = displayType;
  jQuery(this.bgdiv).css('display', displayType);
  jQuery(this.closeImg).css('display', displayType);
}

// Close the popup
function _closePopup() {
  closePopup(this);
}

// Get the content window/document for a popup
function _getContent(popup) {
  var d;
  try {
    d = popup.contentWindow ? popup.contentWindow.document : popup.contentDocument;
  } catch (e) { }

  return d;
}

// Default parameter values
function _paramDefault(params, p, defVal) {
  if (typeof(params[p]) == "undefined") {
    params[p] = defVal;
  }
}

// Set the screen 'blanket' opacity
function _setBlanketOpacity(blanketDiv, newOpacity) {
  blanketDiv.style.opacity = newOpacity;
  blanketDiv.style.filter = 'alpha(opacity=' + (newOpacity * 100) + ')';
}

// Set the popup content
function _setContent(content) {
  this.popupContent = content;
}

// Set the popup URL
function _setURL(url) {
  this.popupURL = url;
}

// Show the popup
function _showPopup() {
  var p = this;
  p._isClosed = false;

  if (!p.noClose) {
    function _keyHandler(evt) {
      if (evt.which == 27) {
        jQuery(p).triggerHandler('manualClose');
        p.close();
      }
    }

    jQuery(document).on('keyup.popup_iframe', _keyHandler);
    jQuery(p).on('load.popup_iframe_keyup', function() {
      jQuery(_getContent(p)).on('keyup.popup_iframe', _keyHandler);
    });
  }
  jQuery(p).on('load.popup_iframe', function() {
    if (p.animated) {
      setTimeout(function(){sizePopup(p, 1)}, 200);
    }
    else {
      sizePopup(p);
    }
  });

  if (this.popupContent) {
    var otherHead = window.parent.document.getElementsByTagName("head").item(0);
    var css = []
    var styleNodes = otherHead.getElementsByTagName('style');
    for(var i=0; i<styleNodes.length; i++) {
      css.push(styleNodes.item(i).outerHTML);
    }
    var scripts = otherHead.getElementsByTagName("script");
    var cssRE = /loadCSS\(['"]?(.*?)['"]?\)/g;
    for(var i=0; i<scripts.length; i++) {
      var match = cssRE.exec(scripts.item(i).innerHTML);
      while (match != null) {
        css.push('<link rel="stylesheet" type="text/css" href="' + match[1] + '">') ;
        match = cssRE.exec(scripts.item(i).innerHTML);
      }
    }

    var doc = this.contentWindow.document;
    var content = css.join("\n") + '<body class="' + window.parent.document.body.className + '" style="font-size:' + window.parent.document.body.style.fontSize + '">' + this.popupContent;
    doc.open();
    doc.write(content);
    doc.close();
  }
}

// Size the popup
function _sizePopup(h, w) {
  if (h) {
    this.desiredHeight = h;
  }
  if (w) {
    this.desiredWidth = w;
  }
  sizePopup(this);
}
