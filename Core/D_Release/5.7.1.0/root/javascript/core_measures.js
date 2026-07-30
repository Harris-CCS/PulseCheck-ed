function popupSearch(searchUrl, resultsInputId) {
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }
  var $resultsInput = jQuery('#' + resultsInputId);
  var usedValues = new Object();
  jQuery.each($resultsInput.val().split('|'), function(index, value) {
    if (value.match(/\S/)) {
      usedValues[value] = true;
    }
  });

  var searchPopup = popup({'url' : searchUrl, 'size' : POPUP_MINIMUM, 'ignoreRedirect' : true});
  var addedTitle = 'This code has been added to the report.';
  jQuery(searchPopup).bind({
    'addLinkClicked' : function(event, link) {
      var resultsValue = $resultsInput.val();
      var $link = jQuery(link);
      var linkHtml = $link.html();
      var linkVal = $link.prop('code') || linkHtml;
      if (!(linkVal in usedValues)) {
        $resultsInput.val(resultsValue.replace(new RegExp("\\|*$"), "|" + linkVal));
        usedValues[linkVal] = true;
      }
      $link.replaceWith('<span title="' + addedTitle + '">' + linkHtml + '</span>');
    },
    'load.core_measures' : function() {
      var search_anchor_class = 'a.search_results';
      jQuery(this.contentWindow.document).delegate(search_anchor_class, 'click', function(event){        
        event.preventDefault();
        parent.jQuery(searchPopup, parent.document).triggerHandler('addLinkClicked', this);        
      })
      .contents().find(search_anchor_class).each(function() {
        var $link = jQuery(this);
        var linkHtml = $link.html();
        var linkVal = $link.prop('code') || linkHtml;
        if (linkVal in usedValues) {
          $link.replaceWith('<span title="' + addedTitle + '">' + linkHtml + '</span>');
        }
      });
    }
  });
}