//
// This file contains a method to generate a pop-up to be used to copy info to the clipboard
//
// Objects:
//   N/A
//
// Methods:
//   clipboardCopy
//   _makeButton
//

//
// Method:
//   clipboardCopy
//
// Purpose:
//   generate the pop-up to allow the user to do a copy/past on the displayed text
//   or copy the text to the clipboard using the button
//
// Parameters:
//   1) the title which will have ': ' appended
//   2) a url with protocol://host information or a ? to extract the url from the location
//   3) the target text to be appended to the url
//
// Returns:
//   n/a
//
function clipboardCopy(title,url,target) {
  if ( url == "?" ) {
    url = document.location.protocol + "//" + document.location.host + "/";
  }

  var copyButton = _makeButton('Copy to Clipboard');
  copyButton.setAttribute('onclick', "window.clipboardData.setData('Text', '" + url +  target + "'); parent.copyIFrame.close()");
  copyButton.style.marginTop = 15;

  var newDiv = document.createElement("div");
  newDiv.style.textAlign = "center";
  newDiv.style.width = parseInt(document.body.clientWidth / 2.5) + 'px';
  newDiv.appendChild(document.createTextNode( title + ": " + url +  target ));
  newDiv.appendChild(document.createElement('br'));
  if (window.clipboardData) { // IE
    newDiv.appendChild(copyButton);
  }

  if (typeof popup == 'undefined') {  
    loadJS('javascript/popup_iframe.js');
  }

  var content = newDiv.outerHTML || new XMLSerializer().serializeToString(newDiv);
  parent.copyIFrame = popup({'scrolling' : 'no', 'padding' : '0', 'content' : '<script type="text/javascript" src="/javascript/popup_iframe.js"></script><script type="text/javascript" src="/javascript/utilities.js"></script>' + content, 'size' : POPUP_MINIMUM, 'animated' : false});
}

//
// Method:
//  _makeButton
//
// Purpose:
//   generate a button
//
// Parameters:
//   1) The label for the button
//
// Returns:
//   A new button input type="button" element
//
function _makeButton(buttonLabel) {
  var btn = document.createElement('input');
  btn.type = 'button';
  btn.value = buttonLabel;
  btn.className = "btn size_mlrg Blank_mlrg_normal";
  btn.setAttribute('onmousedown', "btnMouseDown(this)");
  return btn;
}
