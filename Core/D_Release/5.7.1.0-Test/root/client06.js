var queryField;
var searchURL;
var resultsxmlhttp = null;
var queryValue = "";
var searchVal = "";
var _cache = {};
var $queryDiv;
var hiddenField;
var cur;
var searchIndicator;
var activeSpan;
var selectedResultNum = -1;
var callFunction;
var indicatorTimer;
var initFinished = false;
var overDiv = false;
var onlyAllowResults = false;
var selVal = null;
var displayedResults = 0;
var pid;

var _formatCache = {'rev':{},'std':{}};

// These should be kept the same as the HTML_ESCAPE constant in IBEX::Escape.
var _replacements = [
  [ '&', '&amp;'  ],
  [ '"', '&quot;' ],
  [ '>', '&gt;'   ],
  [ '<', '&lt;'   ],
  [ "'", '&#39;'  ],
  [ '`', '&#96;'  ],
];

var _UP_ARROW = 38;
var _DOWN_ARROW = 40;
var _ENTER = 13;
var _TAB = 9;

var _showMeta;

if (window.location.pathname === '/ibex1s.ibx') {
  loadJS('res/assets/jquery-ui-1.10.4.min.js');
  loadCSS('res/assets/jquery-ui/css/jquery-ui-1.10.4.custom.min.css');
} else {
  require(['jqueryui']);
}

loadCSS('res/stylesheets/super-search.css');
/* TODO:
  1) Make this code readable again
  2) Get rid of selectedResultNum, use internal positioning of results and
     highlight/unhighlight to keep track of selected result
  3) Add some comments
  4) Minimize globals or make this object-oriented
  5) showMeta only works when meta is a string
  6) callF needs to handle functions that will have different parameters
*/
function InitQueryCode(qFI, lURLP, sIID, hID, callF, oAR, showMeta) {
  if (typeof qFI == "object") {
    queryField = qFI;
    qFI = queryField.id;
  } else {
    queryField = document.getElementById(qFI);
  }

  if (!queryField) {
    alert("Query field " + qFI + " is missing.  Cancelling.");
    return false;
  }
  _showMeta = showMeta == 1 ? 'abnormal right' : showMeta;

  hiddenField = null;
  if (hID) {
    hiddenField = document.getElementById(hID);
    if (!hiddenField) {
      alert("Hidden field for dropdown values " + hID + " is missing.  Cancelling.");
      return false;
    }
    _setHiddenValue('');
  }

  searchURL = lURLP;

  if (initFinished) { queryField.lookupValue = null; }
  callFunction = callF ? callF : null;

  var staticSearch = (typeof(searchURL) == "object") ? true : false;
  if (staticSearch) {
    if (queryField.value) { queryField.lookupValue = queryField.value; }
    setTimeout("query('')", 50);
  } else {
    addToCache("", new Array({'value':'','meta':'','key':''}));
  }

  if (cur == qFI) {
    pid = setTimeout("queryListener()",(staticSearch ? 10 : 500));
    return true;
  } else {
    cur = qFI;
  }

  searchIndicator = null;
  if (sIID != null) {
    searchIndicator = document.getElementById(sIID);
    if (searchIndicator && !searchIndicator.originalHTML) {
      searchIndicator.originalHTML = searchIndicator.innerHTML;
    }
  }

  startSearch = function(evt) {
    clearTimeout(pid);
    var wait = staticSearch ? 10 : (this.value.length > 1) ? 300 : 600;
    pid = setTimeout("queryListener()",wait);
  };

  activeSpan = document.getElementById("fixed_content") || document.body;
  eventAttach(activeSpan, 'scroll', _redraw);
  queryField.autocomplete = "off";
  eventAttach(queryField, 'blur', hideResultsDiv);

  jQuery(queryField).addClass('super-search-input').off('keydown.c06 keyup.c06 change.c06').on('keydown.c06 change.c06', keyHandler).on('keyup.c06', startSearch);
  eventAttach(window, 'resize', _redraw);
  eventAttach(window, 'scroll', _redraw);

  getDiv();
  initFinished = true;
  onlyAllowResults = oAR ? oAR : false;
}

function addToCache(searchValue, results) {
  var cacheKey = queryField.id + ',' + searchValue.toLowerCase() + ',' + searchURL;
  if (!pullFromCache(queryField.id, searchValue, searchURL)) {
    _cache[cacheKey] = results;
  }
}

function ajax_callback() {
  if (resultsxmlhttp.readyState == 4) {
    if (resultsxmlhttp.status == 200) {
      var response = eval('(' + resultsxmlhttp.responseText + ')');
      if (typeof response == 'object') {
        showQueryDiv(queryValue, response);
      }
      $queryDiv.scrollTop(0);
    }
    if (searchIndicator) {
      searchIndicator.style.visibility = "hidden";
      clearTimeout(indicatorTimer);
      indicatorTimer = -1;
    }
  }
}

function checkStatus() {
  if (indicatorTimer != -1) {
    var msg = 'Error: Results could not be retrieved';
    if (searchIndicator) {
      searchIndicator.innerHTML = "<img src='rmi/images/error.gif' title='" + msg + "'>";
      searchIndicator.style.visibility = "visible";
    } else {
      window.status = msg;
    }
  }
}

function clearOverDiv() {overDiv = false}

function getDiv() {
  if (!$queryDiv) {
    $queryDiv = jQuery('<div id="queryDiv" class="super-search-results"></div>')
      .hide()
      .blur(hideResultsDiv)
      .appendTo(activeSpan);
  }

  var resWidth = jQuery(queryField).parent().width();
  if(typeof(searchURL) == "object") {
    resWidth += 16;
  }

  $queryDiv.css({
    'min-width': resWidth + "px",
  });

  return $queryDiv;
}

function selectResult() {_selectResult(this)}
function setOverDiv()   {overDiv = true}

function showQueryDiv(searchValue, results) {
  selVal = (typeof(searchURL) == "object") ? queryField.value : null;
  getDiv();
  $queryDiv
  .empty()
  .mouseover(setOverDiv)
  .mouseout(clearOverDiv);

  /* Only display 150 results at a time.  If the desired result cannot
     be found within that number of results, the user will have to enter a
     more specific search

     TODO: Make it obvious that more results exist
  */
  var maxLen = (results.length > 150) ? 150 : results.length;
  displayedResults = 0;
  var resultDisplays = [];
  for(var i = 0; i < maxLen; i++) {
    if (results[i]['value'] == null) {
      continue;
    }
    if (!/\S/.test(results[i]['value']) || !/\S/.test(results[i]['key'])) {
      if (/\S/.test(results[i]['value']) || /\S/.test(results[i]['key'])) {
        continue;
      }
    }

    displayedResults++;

    var vResult = String(results[i].value);

    var $resultDisp = jQuery('<li class="super-search-result"></li>')
    .on('mousedown', selectResult)
    .on('mouseover', highlightResult)
    .on('mouseout', unhighlightResult)
    .data({
      itemNumber: i,
      displayValue: vResult
    });
    var resultText = jQuery('<a><span class="'+(results[i].className || '')+'">'+_htmlEncode(vResult)+'</span></a>');

    if (typeof results[i].meta != 'undefined') {
      var metaData = results[i].meta;
      $resultDisp.data('metaValue', metaData);
      if (_showMeta && typeof metaData == 'string') {
        var $meta = jQuery('<span class="super-search-result-extra '+_showMeta+'">'+metaData+'</span>').appendTo(resultText);
        if ($meta.css('float') != 'none') {
          resultText.prepend($meta);
        }
      }
    }

    if (typeof results[i].key != 'undefined') {
      $resultDisp.data('keyValue', results[i].key);
    }
    resultDisplays.push($resultDisp.append(resultText));
  }
  var ulWidth = jQuery('<ul>').append(resultDisplays).appendTo($queryDiv).width();
  $queryDiv.width(ulWidth + "px");

  addToCache(searchValue, results);
  showDiv(displayedResults > 0);
  _setHiddenValue('');
}

function formatData(txt, reverseFormat) {
  var cType = reverseFormat ? 'rev' : 'std';
  var origText = txt;
  if (!_formatCache[cType][txt]) {
    var repList = reverseFormat ? (_replacements.reverse()) : _replacements;
    for(var i in repList) {
      if (typeof(repList[i]) == 'object') {
        var f = repList[i][0];
        var r = repList[i][1];
        if (reverseFormat) {
          f = repList[i][1];
          r = repList[i][0];
        }
        txt = txt.replace(new RegExp(f, 'g'), r);
      }
    }
    _formatCache[cType][origText] = txt;
  }
  return _formatCache[cType][origText];
}

function fireChange(field) {
  if (document.all) {
    field.fireEvent('onchange');
  } else {
    var changeEvent = document.createEvent("HTMLEvents");
    changeEvent.initEvent("change", true, true);
    field.dispatchEvent(changeEvent);
  }
}

function hideResultsDiv() {
  if (!$queryDiv) { return true; }
  if (overDiv) { return false; }
  var $resultRows = $queryDiv.find('li');
  if ($resultRows.length) {
    queryField.value = queryField.value.replace(/\s+$/, '');

    /* Reverse HTML-escaping of field value because it may have been HTML-
       escaped by the calling screen, but options are never HTML-escaped. */
    var formattedFieldValue = formatData(queryField.value.toLowerCase(), true);

    /* If the user typed a query that matches a result in the list, but there
       are multiple results that match, pick out the one that matches and
       populate it into the query field. */
    $resultRows.each(function(i) {
      if (jQuery(this).data('displayValue').toLowerCase() == formattedFieldValue) {
        _selectResult(this);
        return false;
      }
    });

    if (onlyAllowResults && !_validResult(selVal)) {
      /* If the user typed a query that returns only one result, populate that
         result into the query field if the result starts with the query field
         value. */
      if (formattedFieldValue && $resultRows.length == 1 && $resultRows.data('displayValue').match(new RegExp('^'+escapeRegExp(formattedFieldValue), 'i'))) {
        _selectResult($resultRows[0]);
      }
    }
  }
  if (!_validResult(queryField.value)) {
    if (onlyAllowResults) {
      _endWithoutValidResult();
    }
    else {
      _endWithFreeTextResult();
    }
  }

  jQuery(queryField).off('change.c06');
  _unhighlightResult($queryDiv.get(0));
  showDiv(false);
}

function highlightResult() {_highlightResult(this)}

function keyHandler(evt) {
  var key = evt.which;

  if (key == 0) {
    if (!/\S/.test(queryField.value)) {
      _endFunc('', '', '', queryField);
    }
    return;
  }

  if (key != _UP_ARROW && key != _DOWN_ARROW && key != _ENTER && key != _TAB) {
    return true;
  }

  if (key != _ENTER && key != _TAB) {
    var lastSpanNum = (displayedResults > 0) ? displayedResults - 1 : -1;
    var selSpan;
    if ((key == _UP_ARROW) && (selectedResultNum > 0)) {
      selSpan = setSelectedResult(selectedResultNum - 1);
    } else if ((key == _DOWN_ARROW) && (selectedResultNum < lastSpanNum)) {
      selSpan = setSelectedResult(selectedResultNum + 1);
    }
    if (selSpan) {
      $queryDiv.scrollTop(selSpan.offsetTop - ($queryDiv.offset().height/displayedResults));
    }
  } else {
    if (onlyAllowResults) {
      _selectResult(setSelectedResult(selectedResultNum));
    }
    if (key == _ENTER) {
      evt.cancelBubble = true;
      return false;
    }
  }
  return true;
}

function localQuery(searchValue) {
  if (typeof(searchURL) == "object") {
    var results = new Array();
    var newsearchValue = searchValue.replace(/([.*+?|(){}[\]\\])/g, '\\$1');
    var re = new RegExp(newsearchValue, "i");
    for(var i = 0; i < searchURL.length; i++) {
      var key = searchURL[i]['id'];
      var nam = searchURL[i]['name'];
      var meta = searchURL[i]['meta'];
      if (re.test(nam)) {
        results.push({'value':nam,'key':key,'meta':meta})
      }
    }
    showQueryDiv(queryValue, results);
  }
}

function pullFromCache(fieldId, searchVal, searchURL) {
  return _cache[fieldId + ',' + searchVal.toLowerCase() + ',' + searchURL];
}

function query(searchValue) {
  if (typeof(searchURL) == "object") {
    localQuery(searchValue);
  } else {
    remoteQuery(searchValue);
  }
}

function queryListener() {
  queryValue = queryField.value;

  if (queryField.lookupValue != queryValue && /\S/.test(queryValue)) {
    searchVal = queryValue;
    var cachedResult = pullFromCache(queryField.id, queryValue.toLowerCase(), searchURL);
    if (searchIndicator) {
      searchIndicator.innerHTML = searchIndicator.originalHTML;
    }
    queryField.lookupValue = queryValue;
    if (cachedResult) {
      if (searchIndicator) {
        searchIndicator.style.visibility = "hidden";
      }
      showQueryDiv(queryValue, cachedResult);
    } else {
      query(queryValue);
    }
  }
  return true;
}

function remoteQuery(searchValue) {
  if (/\S/.test(searchValue)) {
    resultsxmlhttp = null;
    if (window.XMLHttpRequest) {
      // If IE7, Mozilla, Safari, and so on: Use native object.
      resultsxmlhttp = new XMLHttpRequest();
    } else {
      try {
        resultsxmlhttp = new ActiveXObject("Msxml2.XMLHTTP.6.0");
      } catch(e) {
        try {
          resultsxmlhttp = new ActiveXObject("Msxml2.XMLHTTP");
        } catch(e) { }
      }
    }

    if (resultsxmlhttp != null) {
      try {
        if (searchIndicator) {
          clearTimeout(indicatorTimer);
          indicatorTimer = setTimeout("checkStatus()", 5000);
          searchIndicator.style.visibility = "visible";
        }

        resultsxmlhttp.onreadystatechange = ajax_callback;
        var srchVal = encodeURIComponent(searchValue);

        resultsxmlhttp.open("GET", searchURL+srchVal, true);
        resultsxmlhttp.send(null);
      } catch(e) { }
    }
  }
}

function setSelectedResult(index) {
  var theSelectedSpan;
  var resultRows = $queryDiv.find('li').get();

  if ((selectedResultNum != index) && (resultRows[selectedResultNum])) {
    _unhighlightResult(resultRows[selectedResultNum]);
  }

  if (resultRows[index]) {
    _highlightResult(resultRows[index]);
    theSelectedSpan = resultRows[index];
  }
  return theSelectedSpan;
}

function showDiv(shw) {
  getDiv();

  if (!shw) {
    $queryDiv.hide().empty();
    return;
  }

  var resultsDivHeight = $queryDiv.children().first().outerHeight();
  var putResultsAboveQueryField = false;

  var extraSpacing     = (activeSpan.scrollWidth > activeSpan.clientWidth) ? 31 : 15;
  var container        = jQuery(queryField).parent();
  var queryFieldHeight = container.outerHeight();

  var bottomSpace = (jQuery(window).height() + window.pageYOffset - container.position().top - queryFieldHeight);

  var positionOffset = "";
  var resultsList = $queryDiv.children('ul');
  $queryDiv.css("visibility", "hidden").show();
  // vertical buffer
  if (bottomSpace >= 90) {
    resultsDivHeight = bottomSpace - extraSpacing;
    var resultsListHeight = resultsList.height();
    if (resultsListHeight < resultsDivHeight) {
      resultsDivHeight = resultsListHeight;
    }
    else {
      resultsList.height(resultsDivHeight + "px");
    }
    $queryDiv.height(resultsDivHeight + "px");
  }
  else {
    // position above the input
    positionOffset = "-" + (queryFieldHeight + resultsList.outerHeight()) + "px";
  }

  $queryDiv.position({my: "left top" + positionOffset, at: "left bottom", of: container}).css("visibility", "visibile");
}

function showOptions(fieldId) {
  var field = document.getElementById(fieldId);
  if (field) {
    field.focus();
  }
}

function unhighlightResult() {_unhighlightResult(this)}

function _endFunc(val, meta, key, field) {
  if (typeof(callFunction) == "function") {
    callFunction(val, meta, key, field);
  }
}

function _endWithFreeTextResult() {
  fireChange(queryField);
  _endFunc(queryField.value, '', '', queryField);
}

function _endWithoutValidResult() {
  queryField.value = "";
  fireChange(queryField);
  _setHiddenValue('');
  _endFunc('', '', '', queryField);
}

function _highlightResult(item) {
  selectedResultNum = jQuery(item).addClass('active').data('itemNumber');
}

function _redraw() {
  showDiv(true);
}

function _setHiddenValue(val) {
  if(hiddenField) {
    hiddenField.value = val;
  }
}

function _validResult(val) {
  if (val == null) {
    return true;
  }

  var results, valField, hidField;
  if (typeof(searchURL) == "object") {
    results = searchURL;
    valField = 'name';
    hidField = 'id';
  } else {
    results = pullFromCache(queryField.id, searchVal, searchURL);
    valField = 'value';
    hidField = 'key';
  }

  var hiddenVal = "";
  var validResult = false;
  if (results && results.length > 0) {
    val = formatData(val.toString().toLowerCase(), true);
    for (var i=0; i<results.length; i++) {
      if (formatData(results[i][valField].toString().toLowerCase(), true) == val) {
        hiddenVal = results[i][hidField];
        validResult = true;
        break;
      }
    }
  }

  if (queryField.value != "" || (validResult && hiddenVal == "")) {
    _setHiddenValue(hiddenVal);
  }

  return validResult;
}

function _selectResult(item) {
  var $item = jQuery(item);
  var currentValue = queryField.value;
  var meta = $item.data('metaValue') || '';
  var key = $item.data('keyValue');

  if ($item.data('displayValue')) {
    queryField.value = $item.data('displayValue');
    if (queryField.value != currentValue) {
      fireChange(queryField);
    }
    selVal = $item.children('span').html();
  }
  if ($item.data('metaValue')) {
    meta = $item.data('metaValue');
  }
  _setHiddenValue(key);
  _endFunc(queryField.value, meta, key, queryField);

  queryField.lookupValue = queryValue = queryField.value;
  showDiv(false);
  return;
}

function _unhighlightResult(item) {
  jQuery(item).removeClass('active');
  selectedResultNum = -1;
}

function _htmlEncode(value) {
  return jQuery('<div/>').text(value).html();
}
