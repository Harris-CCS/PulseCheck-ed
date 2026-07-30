function disableTabsAndSubmits(elemId) {
  _toggleTabsAndSubmits(elemId, true);
}

function enableTabsAndSubmits(elemId) {
  _toggleTabsAndSubmits(elemId, false);
}

function _toggleTabsAndSubmits(elemId, disableState) {
  var $elem = jQuery('#' + elemId);
  if ($elem.is('form')) {
    $elem.find(':submit').toggleDisabled(disableState);
    $elem.find('a.tab, a.tab_select, span.tab, span.tab_select, span.tab-ql').find('a').toggleDisabled(disableState);
    if (disableState) {
      $elem.on('keypress.disEnter', function(evt) {
        if ((evt.keyCode || evt.which) == 13) {
          return false; 
        }
      });
    }
    else {
      $elem.off('keypress.disEnter'); 
    }
  } else if ($elem.is('input')) {
    $elem.toggleDisabled(disableState);
  }
}

(function($) {
  $.fn.toggleDisabled = function(disableState) {
    var $all = this;
    return $all.each(function() {
      var $this = $(this);
      // Ideally, we would just disable them, but that may prevent the initial onclick event in IE.
      // So, we'll handle that by making them look disabled and then actually disabling with onmousedown,
      // which will disable it before an onclick can fire.
      if (disableState) {
        $this
          .on('mousedown.disabled', function(evt) { $all.prop('disabled', true); return false; })
          .addClass('disabled_submit');
      }
      else {
        $this
          .off('mousedown.disabled')
          .prop('disabled', false)
          .removeClass('disabled_submit'); 
      }
    });
  };
})(jQuery);

(function($) {
  $.fn.adjustSize = function() {
    return this.each(function() {
      var $this = $(this);
      $this.prop('size', $this.val().length);
    });
  };
})(jQuery);