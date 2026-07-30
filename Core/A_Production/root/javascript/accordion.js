// javascript variables supplied by the perl program
//  script - the name of the perl script saveing the changed states of the accordions
//  accordion - a hash of name/state info
// 
// tblId: the 'id' assigned to the table tag
// headerClass: the class used in the header row in the table to hide/show its content
// useCurrentIndicator: true = collapse/expand all headers, false = expand the selected section
// newDisplayStyle = show/hide state for all sections unless 'accordion' based on a table with C/E flags based on sections 'id'
var tblWidth = 0;
function doExpandCollapseAll(tblId, headerClass, useCurrentIndicator, newDisplayStyle) {
  var tbl = document.getElementById(tblId);
  if (tbl) {
    if (!tblWidth) {
      tblWidth = tbl.offsetWidth;
    }
    var tableRows = tbl.getElementsByTagName('tr');
    var rowCount = tableRows.length;
    var foundHeader = false;
    var accordionChanged = false;
    for(var i=0; i<rowCount; i++) {
      if (tableRows[i].className == ( headerClass + '_header' ) && tableRows[i].cells[0].tagName.toLowerCase() == 'td') {
        foundHeader = true;
        var headerId = tableRows[i].id;
        if ( useCurrentIndicator == 'accordion' ) {
          newDisplayStyle = accordion[headerId] == 'E' ? '' : 'none';
          _flipHeaderArrow(tableRows[i], newDisplayStyle);
        }
        else if (!useCurrentIndicator) {
          _flipHeaderArrow(tableRows[i], newDisplayStyle);
        } else if ( !newDisplayStyle ) {
          newDisplayStyle = _shouldExpand(tableRows[i]) ? '' : 'none';
        }
        var newState = newDisplayStyle == '' ? 'E' : 'C';
        if ( accordion && newState != accordion[headerId] ) {
          accordion[headerId] = newState;
          accordionChanged = true;
        }
      } else if (foundHeader && tableRows[i].className != 'template_footer') {
        tableRows[i].style.display = newDisplayStyle;
      }
    }
    if ( accordionChanged ) saveAccordion();
    tbl.style.width = tblWidth;
  }
}

function expandCollapse(rowObj) {
  var newDisplayStyle = _flipHeaderArrow(rowObj);
  var tableRows = rowObj.parentNode.parentNode.rows;
  var rowCount = tableRows.length;
  var foundRow = false;
  for(var i=0; i<rowCount; i++) {
    if (tableRows[i] == rowObj) {
      foundRow = true;
      if ( accordion ) {
        accordion[tableRows[i].id] = newDisplayStyle == '' ? 'E' : 'C';
        saveAccordion();
      }
    } else if (foundRow) {
      if (tableRows[i].className != 'template_header' && tableRows[i].className != 'template_footer') {
        tableRows[i].style.display = newDisplayStyle;
      } else {
        break;
      }
    }
  }
}

function expandCollapseAll(img, tblId, headerClass) {
  var newSrc = '/rmi/images/button_expand_all.gif';
  var newTitle = 'Collapse All';
  var newDisplayStyle = '';
  if (!/collapse/.test(img.src)) {
    newSrc = '/rmi/images/button_collapse_all.gif';
    newTitle = 'Expand All';
    newDisplayStyle = 'none';
  }
  doExpandCollapseAll(tblId, headerClass, null, newDisplayStyle);
  img.src = newSrc;
  img.title = newTitle;
}

function saveAccordion() {
  if ( ! script ) return;
  
  var headers = [];
  for (var key in accordion) {
    headers.push( key + '=' + accordion[key] );
  }
  sendRequest( script, 
    { type: 'json',
      method: 'POST',
      content : headers.join( '&' ),
      handler: function(data) {}
    }
  );
}

function _flipHeaderArrow(rowObj, newDisplayStyle) {
  var img = rowObj.getElementsByTagName('img').item(0);
  var newSrc = '/rmi/images/';

  if (newDisplayStyle == undefined) {
    newDisplayStyle = '';
    if (!/up\.gif$/.test(img.src)) {
      newSrc += 'up';
      newDisplayStyle = 'none';
    } else {
      newSrc += 'down';
    }
  } else {
    newSrc += (newDisplayStyle == 'none') ? 'up' : 'down';
  }
  img.src = newSrc + '.gif';

  return newDisplayStyle;
}

function _shouldExpand(rowObj) {
  var img = rowObj.getElementsByTagName('img').item(0);
  return (/down\.gif/.test(img.src));
}