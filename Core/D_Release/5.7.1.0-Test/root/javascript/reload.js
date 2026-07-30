var MESSAGE = 'The F5 key is being pressed continuously for 3 or more seconds.\n'+
              'To prevent performance issues, this refresh action has been disabled.\n\n'+
              'Click "OK" to refresh the current page.\n'+
              'Click "Cancel" to return to ED PulseCheck.';
var COVERCOLOR = '#ffffff';
var refreshMsgPID;
var reloadPID;
var clearCache;

function checkKey(e) {
  if (!e) {
    e = window.event;
  }
  var key = e.keyCode;
  var down = e.type == 'keydown';
  if (key == 17) {//F5 key
    clearCache = down;
    if (down) {
      document.onkeyup = checkKey;
    }
    else if (!refreshMsgPID) {
      document.onkeyup = null;
    }
  }
  else if (key == 116) {//ctrl key
    if (down) {
      if (e.preventDefault) {
        e.preventDefault();
      }
      else {
        e.keyCode = 0;
        e.returnValue = false;
      }
      if (reloadPID) {
        clearTimeout(reloadPID);
        reloadPID = '';
      }
      if (!refreshMsgPID) {
        refreshMsgPID = setTimeout('coverScreen()', 3000);
        document.onkeyup = checkKey;
        if (typeof stopRefresh == 'function') {
          stopRefresh();
        }
      }
    }
    else {
      clearTimeout(refreshMsgPID);
      refreshAllPages(clearCache);
    }
  }
  else if (key == 13) {//enter key
    var ele = e.srcElement ? e.srcElement : e.target;
    if (down) {
      if (ele.nodeName == 'A') {
        var entered = ele.getAttribute('entered');
        if (entered==true) {
          if (e.preventDefault) {
            e.preventDefault();
          }
          else {
            e.keyCode = 0;
            e.returnValue = false;
          }
        }
        else {
          ele.setAttribute('entered',true);
        }
      }
      else if (typeof ele.onblur == 'function' && ele.tagName.toUpperCase() != 'TEXTAREA') {
        ele.onblur(e);
      }
    }
  }
}

function refreshAllPages(clear) {
  var pageFrames = getAllFrames();
  var outerFrames;
  for (var x=0; x<pageFrames.length; x++) {
    var frames = pageFrames[x].document.getElementsByTagName('FRAME');
    if (!frames.length) {
      var page = pageFrames[x].location;
      if (page.search || !outerFrames) {
        page.reload(clear);
      }
      else {
        for (var y=0; y<outerFrames.length; y++) {
          if (outerFrames[y].name == pageFrames[x].name) {
            page.href = outerFrames[y].src;
            continue;
          }
        }
      }
    }
    else {
      outerFrames = frames;
    }
  }
}

function coverScreen() {
    var pageFrames = getAllFrames();
    var pageCovers = [];
    for (var x=0; x<pageFrames.length; x++) {
        pageCovers.push(coverPage(pageFrames[x].document));
    }
    if (confirm(MESSAGE)) {
        reloadPID = setTimeout('refreshAllPages(true)', 50);
    }
    document.onkeyup = null;
    refreshMsgPID = '';
    for (var x=0; x<pageCovers.length; x++) {
        var cover = pageCovers[x];
        if (cover.parentNode) {
            cover.parentNode.removeChild(cover);
        }
    }
    if (typeof resetRefresh == 'function') {
        resetRefresh(true);
    }
}

function getAllFrames() {
  var frames = [top.window];
  for (var x=0; x<frames.length; x++) {
    for (var y=0; y<frames[x].frames.length; y++) {
      if (frames[x].frames[y].frameElement.nodeName == 'FRAME') {
        frames.push(frames[x].frames[y]);
      }
    }
  }
  return frames;
}

function coverPage(pageDoc) {
    var cover = pageDoc.getElementById('pageCover');
    if (!cover) {
        cover = pageDoc.createElement('div');
        cover.id = 'pageCover';
        cover.style.position = 'absolute';
        cover.style.left = '0px';
        cover.style.top = '0px';
        cover.style.width = '100%';
        cover.style.height = '100%';
        cover.style.zIndex = 100;
        cover.style.backgroundColor = COVERCOLOR;
        cover.style.opacity = 0.5;
        cover.style.filter = 'alpha(opacity=50)';
        pageDoc.body.insertBefore(cover,pageDoc.body.firstChild);
    }
    return cover;
}

document.onkeydown = checkKey;
