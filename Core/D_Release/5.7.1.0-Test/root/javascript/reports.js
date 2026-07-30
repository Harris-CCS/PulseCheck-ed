// Checkout #6

function bookmarkReturn(data) {
  try {
    var result = eval('(' + data.responseText + ')');
    if (/\S/.test(result['status'])) {
      var ibex = result['IBEX'];
      var bookmark = document.getElementById('bookmark_' + ibex);
      if (bookmark) {
        bookmark.style.display = (result['status'] == 'd' ? 'none' : '');
      }
    }
  }
  catch(e) { }
}

function checkSubmit(rad) {
  var dfc = document.forms[0].elements[rad];
  var cnt=0;
  if (dfc) {
    if(!dfc.length) {
      if(dfc.checked==true) { return true; }
    } else {
      for(i=0;i<dfc.length;i++) {
        if(dfc[i].checked==true) { return true; }
      }
    }
  }
  alert("Select a radio button before drilling down");
  return false;
}

function checkSelection(rad) {
 
  var res = rad.split("");

 for (i=0; i<res.length;i++) 
 {
   var dfc = document.forms[0].elements[res[i]];
  
 
   if (dfc) {
     if(!dfc.length) {
       if(dfc.checked) {  return true; }
     } else {
       for(j=0;j<dfc.length;j++) {
         if(dfc[j].checked) {  return true; }
       }
     }
    }
  }
  
  alert("Select a radio button before drilling down");
  return false;
}

function checkIndicatorSelection(str) {

  var res = str.split("^");

  for (i=0; i<res.length;i++) 
  {
    var dfc = document.forms[0].elements[res[i]];
    if (dfc) {
       if(!dfc.length) {
         if(dfc.checked) {  return true; }
       } else {
         for(j=0;j<dfc.length;j++) {
           if(dfc[j].checked) {  return true; }
         }
       }
    }
  }
  
  alert("Select a radio button before drilling down");
  return false;
}

function checkTextDigits() {
	var msg = "Please enter a valid number of days.";
  if (document.getElementById('btw').checked) {
  	var elems = document.getElementsByName('btwval');
    if (!/\S/.test(elems.item(0).value)) {
    	elems.item(0).focus()
      alert(msg);
      return false;
    }
  }
  for (i = 0; i < document.forms["forma"].elements.length; i++) {
    var elem = document.forms["forma"].elements[i];
    if (elem.type == "text" && elem.value.match(/\D/)) {
    	elem.focus();
      alert(msg);
      return false;
    }
  }
}

function checkUploadfile() {
 if ( !/\S/.test(document.forms["forma1"].hfilename.value) ) {
  alert ( "Enter or Search for a Plugin Report to Upload" );
  return false;
 }
 deleteCookie ( "UploadAlert" );
 return true;
}

var prevRow;
$("table").delegate("tr", "click", function() {
  var curRow = $(this);
  if (!/^tr_\d{14}$/.test(curRow.attr('id'))) {
    return;
  }
  if (!curRow.attr('oldClass')) {
    curRow.attr('oldClass', curRow.attr('class'));
  }
  curRow.attr('class', 'urgency_highlight');
  var ibexNumber = curRow.attr('id');
  ibexNumber = ibexNumber.replace(/^tr_/, '');
  var radios = curRow.find('input[name=ibex]:radio');
  if (radios.length) {
    radios[0].checked = true;
  }
  updateCurrentPatient(ibexNumber);
  if (prevRow && prevRow.html() != curRow.html()) {
    prevRow.attr('class', prevRow.attr('oldClass'));
  }
  prevRow = curRow;
});

function doAction(act) {
  document.location.href = 'rep03.ibx?r=' + act;
}

var list;
function dragDropPIR(lstnum, cont, topval, urlval, listval) {
  list = document.getElementById("list" + lstnum);
  if (cont) {
    list.style.background="#eeeeee";
  }
  DragDrop.makeListContainer(list,cont,topval,urlval,listval);
  list.onDragOver = function() {
    this.style.border = "1px dashed #AAA";
    if (cont) {
      this.style.background="#F0F7FE";
    }
  };
  list.onDragOut = function() {
    this.style.border = "none"
    if (cont) {
      this.style.background="#eeeeee";
    }
  };
}

function show_graph(gridf, col_num) {
  window.open("rep48.ibx?dogrid="+gridf+"&col="+col_num,"chart","height=400,width=400,menubar=yes,resizable=yes,scrollbars=no,status=no,toolbar=no");
}

var tblWidth = 0;
function doExpandCollapseAll(srcImg, tblId) {
  var tbl = document.getElementById(tblId);
  if (tbl) {
    _setTableWidth(tbl);
    var lsts = _getExpandCollapseHeaders(tbl);
    var lstCount = lsts.length;
    if (lstCount) {
      var mainState = /collapse/.test(srcImg.src);
      for(var i=0; i<lstCount; i++) {
        var thisState = /(down|arrow_expanded)\.gif/.test(lsts[i].src);
        if (thisState != mainState) {
          var n = lsts[i];
          while(!n.onclick) {
            n = n.parentNode;
          }
          n.onclick(); 
        }
      }
    }
    tbl.style.width = tblWidth;
  }
}

function expandCollapse(rowObj) {
  _setTableWidth(rowObj);
  var newDisplayStyle = _flipHeaderArrow(rowObj);
  var tableRows = rowObj.parentNode.parentNode.rows;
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
  rowObj.parentNode.parentNode.style.width = tblWidth;  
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

  doExpandCollapseAll(img, tblId);
  img.src = newSrc;
  img.title = newTitle;
}

function saveGroupState(tblId) {
  var tbl = document.getElementById(tblId);
  
  if (!tbl) {
    return;
  }
  
  var groups = [];
  var lsts = _getExpandCollapseHeaders(tbl);
  var lstCount = lsts.length;
  if (lstCount) {
    var statesChanged = false;
    for(var i=0; i<lstCount; i++) {
      var isCollapsed = /up\.gif$/.test(lsts[i].src);
      var n = lsts[i];
      while(!/^group_/.test(n.id)) {
        n = n.parentNode;
      }
      var wasCollapsed = (n.getAttribute('startCollapsed') == 'true');        
      if (isCollapsed) {
        if (!wasCollapsed) {
          statesChanged = true;
        }
        var grpId = n.id;
        grpId = encodeURIComponent(grpId.replace(/^group_/, ''));
        groups.push(grpId);
      } else if (wasCollapsed) {
        statesChanged = true; 
      }
    } 

    // Only send the request if group states have changed
    if (statesChanged) {
      var queryString = 'ajax=1&c=' + groups.join('&c=');
      var url = 'rep03.ibx?' + queryString;
      sendRequest(url, {'type':'text', 'method':'POST', 'content':queryString, 'async': false})
    }
  }
}

function setExtraParams(elem, params) {
  var parentElem;
  if (elem) {
    parentElem = elem.parentNode;
    while(parentElem && parentElem.tagName != 'FORM') {
      parentElem = parentElem.parentNode;
    }      
  }
  if (!parentElem) {
    parentElem = document.body;
  }
  
  var paramList = params.split('&');
  for(var i=0; i<paramList.length; i++) {
    var parts = paramList[i].split('=');
    var pName = parts[0];
    var pVal  = parts[1];
    
    var inputElem = document.getElementById(pName);
    if (!inputElem) {
      inputElem = document.createElement('input');
      parentElem.appendChild(inputElem);
      inputElem.style.display = 'none';
      inputElem.id = pName;
      inputElem.setAttribute('name', pName);
    }
    inputElem.value = pVal;
  }
}

function _getExpandCollapseHeaders(tbl) {
  var imgs = tbl.getElementsByTagName('img');
  var lsts = [];
  if (imgs) {
    for(var i=0; i<imgs.length; i++) {
      if (imgs[i].name.toLowerCase() != 'lst') {
        continue;
      }
      lsts.push(imgs[i]);
    }
  }
  
  return lsts;
}

function _flipHeaderArrow(rowObj, newDisplayStyle) {
  var img = rowObj.getElementsByTagName('img').item(0);
  if (!img) {
    return;
  }
  var newSrc = '/rmi/images/arrow_expanded';

  if (newDisplayStyle == undefined) {
    newDisplayStyle = '';
    if (!/up\.gif$/.test(img.src)) {
      newSrc += '_up';
      newDisplayStyle = 'none';
    }
  } else {
    newSrc += (newDisplayStyle == 'none') ? '_up' : '';
  }
  img.src = newSrc + '.gif';

  return newDisplayStyle;
}

function _setTableWidth(widthElem) {
  if (!tblWidth) {
    tblWidth = widthElem.offsetWidth;
  }
}

function checkMultipleRequiredFields(fields) {  
  var dispValue = [];
  for (var i = 0; i < fields.length; i++) {
    var fieldIsChecked = false;
    var elems = fields[i].elements;
    for (var j = 0; j < elems.length; j++) {
      if (jQuery("input[name=" + elems[j] + "]:checked").size() > 0) {
        fieldIsChecked = true;
        break;
      }
    }
    if (!fieldIsChecked) {
      dispValue.push(fields[i].display.join(' or ') + ' is required.'); 
    }
  }
  
  if (dispValue.length > 0){
    alert(dispValue.join("\n"));
    return false;
  }
  
  return true;
}

function selectCheckboxes(cbxToMatch, otherCbxName) {
  jQuery('input[name=' + otherCbxName + ']').prop('checked', jQuery(cbxToMatch).prop('checked'));
}

