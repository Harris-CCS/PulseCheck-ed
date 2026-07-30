// This file contains methods that can be used to strip prohibited characters
// from HTML text inputs.
//
// Objects:
//   N/A
//
// Purpose:
//   Allow html text objects to strip characters that match characters passed
//   in as a string. The cursor position is maintained as the characters are
//   stripped.
//
// Note:
//   The characters are stripped using a regex match. ( i.e. /[|^]/ where
//   the | and ^ are to be stripped). This means that characters in the list
//   passed in must have proper escaping applied.
//
// Methods:
//   CharFilter
//   doGetCaretPosition
//   doSetCaretPosition
//

// Method:
//   CharFilter
// Parameters:
//   1) html text object
//   2) character string for regex defining which character(s) to strip
// Returns:
//   n/a
function CharFilter(ctrl,chars) {
   var cursorPos = doGetCaretPosition(ctrl);
   // Translate the [ and ] to control characters for the filter
  chars = chars.replace( /\[/g, '\01' );
  chars = chars.replace( /\]/g, '\02' );
  var myRegExp = new RegExp('['+chars+'\]');
  // Remove control characters to be used for [ or ] if they exist
  // They 
  var str = ctrl.value;
  str = str.replace( /\01/g, "" );
  str = str.replace( /\02/g, "" );
  // translate the [ and ] to control characters
  str = str.replace( /\[/g, '\01' );
  str = str.replace( /\]/g, '\02' );
  ctrl.value = str;
  // Done in a loop to move the cursor 1 position for each stripped match
  while (ctrl.value != undefined && myRegExp.test( ctrl.value )) {
   var str = ctrl.value;
    ctrl.value = str.replace ( myRegExp, "" );
    cursorPos--;
  }
  // Translate back to the [ and ]
  str = str.replace( /\01/g, "[" );
  str = str.replace( /\02/g, "]" );
  ctrl.value = str;
  console.log( cursorPos );
  doSetCaretPosition( ctrl, cursorPos + 1 );
  console.log( "-" );
}

function restrictCharacters($element, regex) {
    $element.keyup(function(event){
        var whichKey = (event.keyCode || event.which);
        if (whichKey == 37 || whichKey == 38 || whichKey == 39 || whichKey == 40) { // ignore arrow keys
            return;
        }

        var initialInput = $(this).val();
        var validInput = $(this).val().replace(new RegExp('[^' + regex + ']', 'g'), '');
        $(this).val(validInput);

        if (initialInput != validInput) {
            alert('You have entered an invalid character in this field. Only the characters [' + regex + '] are permitted in this field.');
        }
    });
}

// Method:
//   doGetCaretPosition
// Parameters:
//   1) html text object
// Returns:
//   index of the character position of the cursor
function doGetCaretPosition (ctrl) {
	var CaretPos = 0;	// IE Support
  if (ctrl.selectionStart || ctrl.selectionStart == '0')
		CaretPos = ctrl.selectionStart;
	return (CaretPos);
}

// Method:
//   doSetCaretPosition
// Parameters:
//   1) html text object
//   2) position of the character to be stripped
// Returns:
//   n/a
function doSetCaretPosition(ctrl, pos){
	if(ctrl.setSelectionRange)
	{
		ctrl.focus();
		ctrl.setSelectionRange(pos,pos);
	}
	else if (ctrl.createTextRange) {
		var range = ctrl.createTextRange();
		range.collapse(true);
		range.moveEnd('character', pos);
		range.moveStart('character', pos);
		range.select();
	}
}
