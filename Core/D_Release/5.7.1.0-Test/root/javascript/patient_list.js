var tblWidth = 0;
function doExpandCollapseAll(tblId, useCurrentIndicator, newDisplayStyle) {
  var tbl = document.getElementById(tblId);
  if (tbl) {
    if (!tblWidth) {
      tblWidth = tbl.offsetWidth;
    }
    var tableRows = tbl.rows;
    var rowCount = tableRows.length;
    var foundHeader = false;
    for(var i=0; i<rowCount; i++) {
      if (tableRows[i].className == 'template_header' && tableRows[i].cells[0].tagName.toLowerCase() == 'td') {
        foundHeader = true;
        if (!useCurrentIndicator) {
          _flipHeaderArrow(tableRows[i], newDisplayStyle);
        } else {
          newDisplayStyle = _shouldExpand(tableRows[i]) ? '' : 'none';
        }
      } else if (foundHeader && tableRows[i].className != 'template_footer') {
        tableRows[i].style.display = newDisplayStyle;
      }
    }
    tbl.style.width = tblWidth;
  }
}

function expandCollapse(rowObj) {
  var newDisplayStyle = _flipHeaderArrow(rowObj);
  var tableRows = rowObj.parentNode.rows;
  var rowCount = tableRows.length;
  var foundRow = false;
  for(var i=0; i<rowCount; i++) {
    if (tableRows[i] == rowObj) {
      foundRow = true;
    } else if (foundRow) {
      if (tableRows[i].className != 'template_header' && tableRows[i].className != 'template_footer') {
        tableRows[i].style.display = newDisplayStyle;
      } else {
        break;
      }
    }
  }
}

function expandCollapseAll(img, tblId) {
  var newSrc = '/rmi/images/button_expand_all.gif';
  var newTitle = 'Collapse All';
  var newDisplayStyle = '';
  if (!/collapse/.test(img.src)) {
    newSrc = '/rmi/images/button_collapse_all.gif';
    newTitle = 'Expand All';
    newDisplayStyle = 'none';
  }

  doExpandCollapseAll(tblId, null, newDisplayStyle);
  img.src = newSrc;
  img.title = newTitle;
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

function setCheckbox(id) {
	var show = document.getElementById(id);
	if (show) {
	  show.checked = true;
  }
}

function enable(type, num) {
  jQuery('#' + type + '_' + num).css('visibility', 'visible').focus();
}

function enable_or(id) {
  jQuery.each(['or', 'text', 'label'], function() {
    jQuery('#' + id + '_' + this).css('visibility', 'visible');
  });
}

function clearSearch() {
	var search = document.getElementById('rptname');
	if (search.value == search.placeholder) {
		search.value = '';
	}
}

function processDate(elem, dateval) {
	var index_from = elem.indexOf("_from");
	var index_to   = elem.indexOf("_to");
	if (index_from) {
		setCheckbox(elem.substring(0,index_from) + '_show');
	} else {
		if (index_to) {
			setCheckbox(elem.substring(0,index_to) + '_show');
		}
  }
}

function processText(id, range) {
	var new_id = id;
	if (range) {
		new_id = id + '_' + range;
	}
	var str = document.getElementById(new_id);
	if (str.value) {
		if (id == "fromage" || id == "toage") {
		id = "age";
	  }
		setCheckbox(id + '_show');
	}
}

function processMultiSelect(id) {
	var str = document.getElementById(id);
	setCheckbox(id + '_show');
}

function processSuperSearch(name, num) {
	var str = document.getElementById(name + '_' + num);
	if (document.getElementById(name + '_show')) {
		name = name + '_show';
	}
	if (str.value) {
		setCheckbox(name);
	}
}