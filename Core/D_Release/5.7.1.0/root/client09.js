// Global variables

// Holds default values for all date/time entry fields
var _defaultValues = new Object();

/* Holds the name of the date/time entry group currently being modified by
   the user. */
var _currentGroup = null;

// Used to fire validation events on a specific interval
var _validateTimer = null;

// Holds the default number of days in each month.
var _daysInMonth = {'01':31, '02':28, '03':31, '04':30, '05':31, '06':30,
                    '07':31, '08':31, '09':30, '10':31, '11':30, '12':31};

// Holds the current year
var _currentYear = null;

/* Global that can be set on a page-by-page basis to allow the user to enter
   years in the future without failing validation. */
var allowFutureYears = false;

/* Map field types to the substring positions that they occupy within
   the date/time group's value field. */
var _posMappings = {'mm'   : [4,5],
                    'dd'   : [6,7],
                    'hh'   : [8,9],
                    'min'  : [10,11],
                    'yy'   : [0,3],
                    'cent' : [0,1],
                    'y1'   : [2,2],
                    'y2'   : [3,3]};

// Validation error messages and the types of fields to return to
var _outOfRange = {

  // User entered a date that comes before the set minimum date
  1 : {'msg':'The date you have entered falls before the earliest allowable date.'+'\n'+'Your time has been adjusted to the earliest allowable time:'},

  // User entered a date that comes after the set maximum date
  2 : {'msg':'The date you have entered falls after the latest allowable date.'+'\n'+'Your time has been adjusted to the latest allowable time:'},

  3 : {'msg':'Invalid month','type':'mm'},
  4 : {'msg':'Invalid day of the month','type':'dd'},
  5 : {'msg':'Invalid year','type':'yy'},

  // User did not enter a full date (When month,day and yr are required.)
  6 : {'msg':'Enter a valid date'},

  // User entered an hour that is outside the valid range (0-23)
  7 : {'msg':'Hour cannot be less than 0 or greater than 23','type':'hh'},

  // User entered a minute that is outside the valid range (0-59)
  8 : {'msg':'Minute cannot be less than 0 or greater than 59','type':'min'}
};

/* Global flag that gets set and cleared based on whether or not the structured
   time passes validation.  Forms that do onSubmits or onClicks should check
   the status of this flag before continuing with their processing so as to
   avoid the submission of a structured time that does not pass validation. */
var formSubmittable = true;


/* Validate user's data entry (remove non-digits) and move the cursor for them

   Parameters:
     fieldObj:      Field object that holds the value changed by the user
     nextFieldName: The name of the field that focus should move to if we
                    believe that the user just finished entering data into
                    fieldObj.
     evt:           Event object
*/
function valid(fieldObj, nextFieldName, evt) {

  // Remove non-digits from field content
  if (/\D/.test(fieldObj.value)) {
    fieldObj.value = fieldObj.value.replace(/\D/g,"");
  }

  // Move/select if this field has been filled out by the user
  if (fieldObj.value.length == fieldObj.size && nextFieldName != '') {

    evt = (window.event) ? window.event : evt;

    // Allow tab/shift+tab from field to field
    if (evt.keyCode == 9) {
      return evt.shiftKey;
    }

    // 48-57 and 96-105 are number keys.  The rest can be ignored.
    if ((evt.keyCode < 48) ||
        (evt.keyCode > 57 && evt.keyCode < 96) ||
        (evt.keyCode > 105)) {
      return false;
    }

    // Select all field content
    nextObj = document.getElementById(nextFieldName);
    if (nextObj) {

      /* Need a slight delay here or else automatic selection of the next
         field may skip over the next field if it is already filled out
         and the user is a fast typer... */
      setTimeout("nextObj.select()",100);
    }
  }
}

/* Highlight all of the text within a date/time entry field.  Also stores the
   value for the field as the default value, if it has not already been stored.

   Parameters:
     fieldObj: Field object that holds the text to highlight
*/
function hlight(fieldObj) {

  // Store default value
  if (!_defaultValues[fieldObj.name]) {
    _defaultValues[fieldObj.name] = fieldObj.value;
  }

  // Select the field contents if this is not a select box
  if (fieldObj.type.indexOf("select") < 0) {
    fieldObj.select();
  }

  _currentGroup = fieldObj.getAttribute('prefix');
}

// Cancel the validation event timer.
function cancelVTimer() {
  formSubmittable = true;
  clearTimeout(_validateTimer);
  _validateTimer = null;
}

/* Restores the default value of a date/time entry field if the field is empty,
   or adjusts the data and pads it out with zeroes if the field is not empty.

   Parameters:
     fieldObj: Field object that holds the value that should be adjusted
*/
function restore(fieldObj) {
  var prefix = fieldObj.getAttribute('prefix');
  var suffix = fieldObj.name.replace(prefix, "");

  // This only applies to text fields
  if (fieldObj.type == "text") {

    // Set the current year if it has not already been set
    if (_currentYear == null) {
      _currentYear = new Date().getFullYear();
    }

    /* Pad it with zeroes to the appropriate size, unless it's a four-digit
       year field. */
    if (fieldObj.value.length > 0) {
      if (suffix != 'yy') {
        _padOut(fieldObj, fieldObj.size);

      /* If it is a four-digit year field, attempt to complete the missing
         digits based on the current value and the current year and century.
      */
      } else {
        if (fieldObj.value.length == 2) {
          // Get the current year, current century, and previous century
          currentCentury = Math.round(_currentYear / 100);
          prevCent = currentCentury - 1;

          /* If the field's value added to the current century results in a
             year more than two years in the future, assume that it should be
             the previous century. */
          if (_fieldValue(fieldObj) + (currentCentury*100) > (_currentYear+2)) {
            fieldObj.value = prevCent + fieldObj.value;

          // Otherwise assume that it should be the current century
          } else {
            fieldObj.value = currentCentury + fieldObj.value;
          }
        } else {
          _padOut(fieldObj, 4);
        }
      }
    }
  }

  // Update the group's value field
  _setValue(fieldObj, prefix, suffix);

  /* Kludge for deselecting previous field's value when the user skips from
     one field to another. */
  if (fieldObj.type == "text") {
    fieldObj.value = fieldObj.value;
  }

  if (fieldObj.value != "") {
    clearUnknown(prefix);
  }

  // Start validation timer
  formSubmittable = false;
  _validateTimer = setTimeout(function(){validateRanges(prefix);},10);
  _currentGroup = null;
}

/* Ensure that the user's entries fall between the specified minimum and
   maximum ranges for this group.  If they do not, alert the user and return
   them to the last field that they were working with in the failed group.

   Parameters:
     prefix:  Field prefix
     fromCal: Boolean for whether or not this validation was called from the
              calendar widget.  If it was, the calendar widget pops back up
              if validation fails.
*/
function validateRanges(prefix, fromCal) {
  formSubmittable = true;

  // Set the current year if it has not already been set
  if (_currentYear == null) {
    _currentYear = new Date().getFullYear();
  }

  // Only perform validation if the user has moved out of the current group
  if (prefix != null && prefix != _currentGroup) {

    // Group value field, max, and min range fields
    totField = document.getElementById(prefix + "_val");
    minField = document.getElementById(prefix + "_min");
    maxField = document.getElementById(prefix + "_max");
    var maxDate = parseInt(maxField.value,10);

    // Make sure the value never exceeds 14 characters
    if (totField.value.length > 14) {
      totField.value = totField.value.substr(0,14);
    }

    var unknownField = document.getElementById(prefix + "_unknown");
    if (unknownField && unknownField.value == totField.value) {
      return;
    }

    var messageFlags = new Array();

    // Set error messages for date/time being outside of the valid range
    // Default date.  Uses server time in case client time is way off.
    var defField = document.getElementById(prefix + "_def_time");
    var defDate = parseInt(defField.value, 10);

    // The date/time that the user entered.  In ibex number format (14 digits)
    var enteredDate = _fieldValue(totField);

    /* If this widget is not showing hours and/or minutes, do not include
       them in the enteredDate calculation. */
    var hourField = document.getElementById(prefix + "hh");
    var hasHours = (hourField != null) ? true : false;
    var minsField = document.getElementById(prefix + "min");
    var hasMinutes = (minsField != null) ? true : false;

    if (!hasHours) {
      enteredDate = enteredDate.toString();
      enteredDate = enteredDate.substring(0,_posMappings['hh'][0]) +
                    '00' +
                    enteredDate.substring(_posMappings['hh'][1] + 1);
    }
    if (!hasMinutes) {
      enteredDate = enteredDate.toString();
      enteredDate = enteredDate.substring(0, _posMappings['min'][0]) +
                    '00' +
                    enteredDate.substring(_posMappings['min'][1] + 1);
    }

    var minFlag = false;
    var maxFlag = false;
    var minFieldValue = _fieldValue(minField);
    var canBeBlank = (typeof blankEntries != 'undefined' && blankEntries[prefix] == true);
    if (canBeBlank && parseInt(enteredDate, 10) < 60) {
      minFieldValue = "";
    }

    cancelVTimer();

    // Check to that the required fields are filled
    var filledField = false;
    var emptyField = false;
    var mustHave = typeof requiredFields != 'undefined' ? requiredFields[prefix] : '1';
    var allowPartial = typeof partialDates != 'undefined' ? partialDates[prefix] : false;

    var dateFields = getDateTimeFields(prefix,true);

    // loop in reverse to check that the most significant digits are filled
    for (var i=dateFields.length-1; i>=0; i--) {
      var fld = dateFields[i];
      var fldType = fld.name.replace(prefix,'');
      var fldVal = _fieldValue(fld);
      var hasValue = /\d/.test(fldVal);

      if (allowPartial) {
        // if we encounter the required field or a filled field, all following
        // fields must be filled
        if (mustHave == fldType || mustHave == '1' || hasValue) {
          filledField = true;
        }

        // if the field is not filled, but should be, set the flag
        else if (!hasValue && filledField) {
          emptyField = true;
        }
      } else {
        if (hasValue) {
          filledField = true;
        } else {
          emptyField = true;
        }
      }
    }

    // either the loop above found an empty field
    // or there is an empty date and date cannot be blank
    if ((emptyField && allowPartial) ||
        (filledField && emptyField && !allowPartial) ||
        (minFieldValue == '' && !canBeBlank)) {
      messageFlags.push(_outOfRange[6]);
    }
    else {
      // Make sure they've entered a valid month
      var monthField = document.getElementById(prefix + "mm");
      var monthFieldValue = _fieldValue(monthField);
      if (monthFieldValue < 1 || monthFieldValue > 12) {
        messageFlags.push(_outOfRange[3]);
      }

      /* Make sure that the entered year is a valid format, and make sure that
         the entered year is not more than 130 years ago. Range checking will
         be performed later on. */
      if (/\S/.test(totField.value) && !/^0+$/.test(totField.value)) {
        enteredYear = parseInt(totField.value.substring(0,4),10);
        if ((enteredYear.toString().length != 4) || (enteredYear < (_currentYear - 130))) {
          messageFlags.push(_outOfRange[5]);
        }
      }

     // Make sure they've entered a valid day of the month
      if (disableDays(prefix)) {
        messageFlags.push(_outOfRange[4]);
      }

      /* If using text input fields, make sure that hours and minutes are
         within valid ranges. */
      if (hasHours) {
        if (hourField.type.indexOf("select") < 0) {
          var hoursFieldValue = _fieldValue(hourField);
          var minsFieldValue = _fieldValue(minsField);
          if (hoursFieldValue < 0 || hoursFieldValue > 23) {
            messageFlags.push(_outOfRange[7]);
          }
          if (minsFieldValue < 0 || minsFieldValue > 59) {
            messageFlags.push(_outOfRange[8]);
          }
        }
      }
    }

    /* If we get to this point with entries in messageFlags, basic validation
       has failed.  We should not continue, and should not give the user the
       ability to ignore these failures. */
    if (messageFlags.length > 0) {
      var returnToField;
      formSubmittable = false;
      var msgs = new Array();
      for(var i=0; i<messageFlags.length; i++) {
        msgs.push(messageFlags[i]['msg']);
      }
      var fldType = messageFlags[0]['type'];
      for(var i=0; i<dateFields.length; i++) {
        if (!fldType && !/\S/.test(dateFields[i].value)) {
          returnToField = dateFields[i];
          break;
        } else {
          var prefix = dateFields[i].getAttribute('prefix');
          var currentFieldType = dateFields[i].name.replace(prefix, '');
          if (fldType == 'yy') {
            if (currentFieldType != 'mm' && currentFieldType != 'dd' &&
                currentFieldType != 'hh' && currentFieldType != 'min') {
              returnToField = dateFields[i];
              break;
            }
          } else if (currentFieldType == fldType) {
            returnToField = dateFields[i];
            break;
          }
        }
      }

      alert('Please correct the following error(s)' + ":\n" + msgs.join("\n"));
      if (!fromCal) {
        if (returnToField) {
           returnToField.focus();
        }
      }
      return false;
    }

    // Below minimum acceptable date/time error message
    if (minFieldValue && enteredDate < minFieldValue) {
      var minFieldStr = document.getElementById(prefix+"_min_datestr").value.replace(/\\n/g,"\n  ");
      if (allowPartial) {
        var dateString = typeof enteredDate == 'string' ? enteredDate : enteredDate.toString();
        var length = dateString.length-2;
        while (dateString.substr(length) == '00') {
          dateString = dateString.substr(0,length);
          minFieldValue = minFieldValue.toString().substr(0,length);
          length -= 2;
        }
        enteredDate = dateString;
      }
      if (enteredDate < minFieldValue) {
        messageFlags.push({'msg':_outOfRange[1]['msg'] + '\n  ' + minFieldStr});
        minFlag = true;
      }
    }
    /* Make sure the user has not entered a date/time that's more than 30
       minutes in the future.  Allow it to be 30 minutes and 59 seconds since the
       user cannot manipulate seconds. This validation is only performed
       if we are not allowing future years to be entered, since allowing
       future years to be entered would negate the need to check for a
       date/time 30 minutes in the future or some other time in the future. */
    else if (!allowFutureYears) {
      var maxFieldValue = parseInt(_fieldValue(maxField).toString().substr(0,14),10);
      if (typeof enteredDate == 'string') {
        maxFieldValue = maxFieldValue.toString();
      }
      var maxFieldStr = document.getElementById(prefix+"_max_datestr").value.replace(/\\n/g,"\n  ");
      /* If there's a maximum field value specified, make sure that the user
         has not entered a date/time that comes after the maximum. */
      if (maxFieldValue && enteredDate > maxFieldValue) {
        messageFlags.push({'msg':_outOfRange[2]['msg'] + '\n  ' + maxFieldStr});
        maxFlag = true;
      }
    }

    // Alert if out of range
    if (minFlag || maxFlag) {
      var msgs = new Array();
      for(var i=0; i<messageFlags.length; i++) {
        msgs.push(messageFlags[i]['msg']);
      }
      var setDate = confirm('Please correct the following error(s)' + ":\n" + msgs.join("\n")) ? minFlag ? minField.value : maxField.value : defField.value;
      setDateTimeFields(prefix,setDate,1);
      return _successfulEnd(prefix, 1);
    }
    return _successfulEnd(prefix, 0);
  }
}

/* Called upon successful validation of fields, optionally calls the
   appropriate finish function for this field prefix if it is available.

   Parameters:
     prefix: Field prefix
     errors: If any errors, prevent successful end from running
*/
function _successfulEnd(prefix, errors) {
  if (typeof(errors) != "undefined" && errors == 1) {
    return false;
  }

  formSubmittable = true;
  var valField = document.getElementById(prefix + "_val");
  var timeVal;
  if (valField) {

    // Clear out value field if it starts with 12 or more 0s
    if (/^0{12,}/.test(valField.value)) {
      valField.value = "";
    }
    timeVal = valField.value;
  }
  if (typeof(callFunctions) != "undefined") {
    var callFunction = callFunctions[prefix];
    if (callFunction && typeof(window[callFunction]) == "function") {
      window[callFunction](prefix, timeVal);
    }
  }

  return true;
}

/* Given a field object, return its value (proper way of retrieving value from
   either a select box or a text field.

   Parameters:
     fieldObj:  Field object with value to retrieve
     keepZeros: Boolean to keep leading zeros in the return val
*/
function _fieldValue(fieldObj,keepZeros) {
  if (!fieldObj) {
    return "1";
  } else {
    if (fieldObj.type.indexOf("select") >= 0) {
      tempVal = fieldObj.options[fieldObj.options.selectedIndex].value;
    } else {
      tempVal = fieldObj.value;
    }
  }
  if (keepZeros) {
    return tempVal;
  } else {
    return parseInt(tempVal,10);
  }
}

/* Modify the date/time group's value field (<prefix>_val) after the user
   loses focus from the current date/time entry group.

   Parameters:
     fieldObj:       Field object that holds the value changed by the user
     fieldGroupName: The base name of the field (same for all date/time entry
                     fields in a group.)
     fieldType:      The field type, from the following:
                       mm:   Month
                       dd:   Day
                       hh:   Hour
                       min:  Minute
                       yy:   Year
                       cent: Century (first two digits of four-digit year)
                       y1:   Tens place in four-digit year (third digit)
                       y2:   Ones place in four-digit year (fourth digit)
*/
function _setValue(fieldObj, fieldGroupName, fieldType) {
  // Group value field
  var totField = document.getElementById(fieldGroupName + "_val");
  if (fieldObj != null && fieldType != null) {
    // Get the value out of the field
    var fieldVal = _fieldValue(fieldObj,true);

    //If the Unknown checkbox is selected and we didn't change a date,
    //  don't try setting the value
    var unknownField = document.getElementById(fieldGroupName + "_unknown");
    if (unknownField && unknownField.value == totField.value && fieldVal.length < 1) {
      return;
    }

    // Substring ranges for given field type
    var indexParts = _posMappings[fieldType];
    // Update the group value
    var totFieldVal = totField.value;

    /* Value placement is done via substrings, so we have to make sure that
       we have something in the field. */
    if (totFieldVal == "") {
      totFieldVal = "00000000000000";
    }

    /* If this is a text field and the user left it blank, set the value to
       the appropriate number of zeros for the field. */
    if (fieldObj.type.indexOf("select") < 0) {
      if (!/\d/.test(fieldVal)) {
        fieldVal = "0000".substr(0,fieldObj.getAttribute("maxlength"));
      }
    }

    /* If they've selected an empty option or entered an empty value, be sure
       to replace the appropriate portion of the value field with zeroes. */
    if (fieldVal.length < 1) {
      totField.value = "" +totFieldVal.substring(0,parseInt(indexParts[0])) +
                           "0000".substring(0,(parseInt(indexParts[1]) -
                                               parseInt(indexParts[0]))+1) +
                           totFieldVal.substring(parseInt(indexParts[1])+1,14);
    }
    /* Otherwise if the field's value is 1, 2 or 4 characters, set the
       value in the appropriate portion of the value field. */
    else if (fieldVal.length == 1 ||
               fieldVal.length == 2 ||
               fieldVal.length == 4) {
      totField.value = "" +totFieldVal.substring(0, parseInt(indexParts[0])) +
                           fieldVal +
                           totFieldVal.substring(parseInt(indexParts[1])+1,14);
    }
    // This is a reports hour field, it takes up 6 digits instead of 2
    else if (fieldType == "hh" && fieldVal.length == 6) {
      totField.value = "" +totField.value.substring(0,parseInt(indexParts[0]))+
                           fieldVal;
    }

    // Make sure the value never exceeds 14 characters
    if (totField.value.length > 14) {
      totField.value = totField.value.substr(0,14);
    }

    // Add DateTime parameter value if defined
    if (document.getElementById(fieldGroupName + "_dt") != null) {
      document.getElementById(fieldGroupName + "_dt").value =
        totField.value.substr(0,4) + '-' + totField.value.substr(4,2)
        + '-' + totField.value.substr(6,2) + ' ' + totField.value.substr(8,2)
        + ':' + totField.value.substr(10,2) + ':' + totField.value.substr(12,2);
    }
  }
  // fire the hidden field's onchange if it has one
  if (totField.onchange) {
    totField.onchange();
  }
}

/* Pad a field value with '0' to the left of the value until
   the value reaches the specified length.

   Parameters:
      fieldObj: Field object that holds the value to be padded
      len:      Length to reach
*/
function _padOut(fieldObj, len) {
  while (fieldObj.value.length < len) {
    fieldObj.value = "0" + fieldObj.value;
  }
}

/* Populate appropriate input fields when the user selects a date
   from the calendar.

   Parameters:
     calObj: The calendar object that the user just closed

   Note that this function is meant to be used with the new calendar
   widget (the more colorful one that includes time and comes from
   dynarch.com).  Using it with the old calendar widget (blue and
   white and does not include time) will break stuff, which is why
   this function has a different name than the similar function
   (onCalExit) for the older calendar widget.
*/
function onNewCalExit(calObj) {
  var dateStr = calObj.params.inputField.value;
  var prefix = (calObj.params.inputField.name).replace("_val","");

  if (/^0+$/.test(dateStr)) {
    dateStr = "";
  }

  setDateTimeFields(prefix,dateStr,1);
  _currentGroup = null;
  _setValue(null, prefix, null);
  passedValidation = validateRanges(prefix, true);
  if (passedValidation) {
    calObj.hide();
    calObj.destroy();
  }
}

/* Removes days from the day selection drop down in a date/time entry
   group based on the selected month and year (it takes leap years into
   consideration.)

   Side note: This routine would be a whole lot less complex if IE supported
   the "disabled" attribute for option elements.  Since it does not, option
   elements are removed and reinserted as needed, instead of simply being
   disabled...

   Parameters:
     fieldObj: The field object calling this function.  Must have a prefix
               attribute (used to find day, month, and year fields
               associated with this group.)  OR in the case of this routine
               being called from the validateRanges routine, fieldObj is
               actually the field prefix string.  This difference is handled
               in the first line of code within this routine.
*/
function disableDays(fieldObj) {
  prefix = (typeof(fieldObj) == 'object') ? fieldObj.getAttribute('prefix') : fieldObj;
  daysField = document.getElementById(prefix + "dd");
  yearsField = document.getElementById(prefix + "yy");
  monthField = document.getElementById(prefix + "mm");
  chosenMonth = null;
  chosenYear = null;

  // If the regular year selection field exists, get the year
  if (yearsField != null) {
    chosenYear = yearsField.value;

  // Full years field does not exist.  See if we're using broken down years
  } else {
    centField = document.getElementById(prefix + "cent");
    y1Field = document.getElementById(prefix + "y1");
    y2Field = document.getElementById(prefix + "y2");

    // If all broken down years fields exist, concatenate them and get the year
    if (centField && y1Field && y2Field) {
      chosenYear = centField.value + y1Field.value + y2Field.value;
    }
  }

  // Get the month if possible
  if (monthField != null) {
    chosenMonth = monthField.value;
  }

  // If we've got the days field, and the user has selected a month...
  if ((daysField != null) && (chosenMonth != null)) {

    /* Figure out how many days need to be removed from the days field, based
       on the chosen year (is it a leap year?) and the chosen month.  If the
       year has not yet been selected, just assume it is not a leap year. */
    if (chosenMonth == '02') {
      disableFrom = 3;
      if (chosenYear != null) {
        if (_isLeapYear(chosenYear)) {
          disableFrom--;
        }
      }
    } else {
      disableFrom = (31 - _daysInMonth[chosenMonth]);
    }

    /* If dealing with select boxes, manipulate the available options in the
       days drop down menu.  */
    if (daysField.type.indexOf("select") >= 0) {

      /* If the first row is blank, actual positions of option values need
         to be offset by one. */
      addOffset = (daysField.options[0].value == "") ? 1 : 0;

      /* Restore any day options that may have been removed by a previous
         year/month choice. */
      if (daysField.originalOptions != null) {

        for (i = 28; i <= 30; i++) {
          endIndex = (i + addOffset);

          // Only put a day option back in if it's not already there
          if ((daysField.originalOptions[endIndex]) &&
              (daysField.options.length == endIndex)) {
            daysField.options[endIndex] = new Option(
                      daysField.originalOptions[endIndex].text,
                      daysField.originalOptions[endIndex].value);
          }
        }

      /* If no changes have been made to this days field yet, create an
         original options arrray to store options that are removed.
         This way they can be easily restored in the future. */
      } else {
        daysField.originalOptions = new Array(31);
      }

      // Remove the appropriate days in the days field
      for(i = 0; i < disableFrom; i++) {

        /* Be sure to store the original option being removed, if it has not
           already been stored. */
        pos = (30 + addOffset) - i;
        if (!daysField.originalOptions[pos]) {
          daysField.originalOptions[pos] = daysField.options[pos];
        }

        /* Move the user's selected day back by one if we are about to remove
           whatever option they have currently selected. */
        if (daysField.options.selectedIndex == pos) {
          daysField.options[pos - 1].selected = true;
        }

        // Remove the option
        daysField.options[pos] = null;
      }

      /* Be sure to update the hidden field's value because the value that was
         originally chosen by the user may have changed. */
      _setValue(daysField, prefix, 'dd');

      // Return false at this point if the chosen option is an empty row
      if (daysField.options[daysField.options.selectedIndex].value == "") {
        return false;
      }

    /* Otherwise we're dealing with text boxes.  Make sure that the day entered
       is within the valid range of days in the month and return true or false
       based on that. */
    } else {
      var daysFieldValue = _fieldValue(daysField);
      if (daysFieldValue < 1 || daysFieldValue > (31 - disableFrom)) {
        return true;
      } else {
        return false;
      }
    }
  }
}

/* Figure out if a given year is a leap year

   Parameters:
     yy: The year (four digit format)
*/
function _isLeapYear(yy) {
  return ((yy != "") &&
          ((yy % 4 == 0) &&
           ((yy % 100 != 0) || (yy % 400 == 0))
          ));
}

/* The ubiquitous accordian function, modified slightly to make it a lot more
   concise.

   Parameters:
     img:        The image object that triggers this function and changes based
                 on its state when clicked.
     divid:      The ID of the div/span/what have you that contains the content
                 to show or hide.
     expandFlag: Set to true to override swap behavior and guarantee an
                 expansion (and display) of content.
*/
function superCoolAccordian(imgid,divid,expandFlag) {
  var img = document.getElementById(imgid);
  if (img != null) {
    var shrink = /left2\.gif$/.test(img.src);
    if (expandFlag) {
      shrink = false;
    }
    img.src = "/rmi/images/" + (shrink ? "right2" : "left2") + ".gif";
  }
  divObj = document.getElementById(divid);
  if (divObj != null) {
    divObj.style.display = shrink ? "none" : "inline";
  }
}

/* Set the default date in the value hidden field when the calendar is opened.
   Also forces population of fields visible to the user with the date/time
   values specified by the default date string.

   Parameters:
     calObj: Calendar object calling this function
*/
function setDefaultDate(calObj) {
  var prefix = calObj.getAttribute('prefix');
  valField = document.getElementById(prefix + "_val");

  /* Only overwrite date value if it is empty.  This prevents changing back
     to the default date/time each time the calendar is opened. */
  if (valField.value == "") {
    valField.value = document.getElementById(prefix + "_def_time").value;
  }
}

/* Get a date object that is set with the year, month, day, hour, minute,
   and second from a provided timestamp.

   Parameters:
     d: The date string (14-digit ibex number format)
*/
function parseDate(d) {
  var retVal = new Date();
  d = d.toString();
  if (/\S/.test(d)) {
    retVal.setYear(parseInt(d.substr(0,4),10));
    retVal.setMonth(parseInt(d.substr(4,2),10)-1);
    retVal.setDate(parseInt(d.substr(6,2),10));
    retVal.setHours(parseInt(d.substr(8,2),10));      // Hour
    retVal.setMinutes(parseInt(d.substr(10,2),10));   // Minute
    retVal.setSeconds(((d.length > 12) ? parseInt(d.substr(12,2),10) : '00'));  // Second
  }
  return retVal;
}

/* When called, this function will populate the month, day, and year fields
   for a date/time entry group with the month, day, and year from the server
   timestamp (assuming that the fields are currently empty.)  Also updates
   hidden timestamp field for each field that is changed.

   While this is currently only used for text fields, it should work with
   select boxes as well.

   Parameters:
     fieldObj: Field object calling this function
*/
function completeMDY(fieldObj) {
  var prefix = fieldObj.getAttribute('prefix');
  var defDate = document.getElementById(prefix + "_def_time").value;
  var dateFields = getDateTimeFields(prefix);

  for (i=0; i<dateFields.length; i++) {
    fld = dateFields[i];
    var fldType = fld.name.replace(prefix,"");
    var rangeAry = _posMappings[fldType];
    var start = rangeAry[0];
    var len = (rangeAry[1] - rangeAry[0]) + 1;
    var fldVal = _fieldValue(fld);

    if (!/\d/.test(fldVal)) {
      if (fld.type.indexOf("select") >= 0) {
        setSelectValue(fld,defDate.substr(start, len));
      } else {
        fld.value = defDate.substr(start, len);
      }
      _setValue(fld, prefix, fldType);
    }
  }
}

/* This function returns a list of all date/time fields present for a
  particular group.

   Parameters:
     prefix:      Field prefix
     includeTime: Flag to force the inclusion of time fields.
*/
function getDateTimeFields(prefix,includeTime) {
  var dateFields = new Array();

  var types = new Array('cent', 'yy', 'y1', 'y2', 'mm', 'dd');
  if (includeTime) {
    types.push('hh', 'min');
  }
  for(var i=0; i<types.length; i++) {
    var fld = document.getElementById(prefix + types[i]);
    if (fld) {
      dateFields.push(fld);
    }
  }
  return dateFields;
}

/* Function to easily set the value of a select field

   Parameters:
     fieldObj: Select field that should have value set
     newVal:   Value to set
*/
function setSelectValue(fieldObj, newVal) {
  // Go through the options and find the matching option
  for(i = 0; i < fieldObj.options.length; i++) {

    // If it's an exact match, select it and end the loop
    if (fieldObj.options[i].value == newVal) {
      fieldObj.options.selectedIndex = i;
      break;

    /* Otherwise, if the option values we're looking at are 6
       characters long, this is a report hours select box and we
       only need to match the hour. */
    } else if (fieldObj.options[i].value.length == 6) {
      if (fieldObj.options[i].value.substr(0,2) == newVal) {
        fieldObj.options.selectedIndex = i;
        break;
      }
    }
  }
}

/*  Function to set the values of all the Date Fields

    Parameters:
      prefix:   Field prefix
      dateStr:  The date string
      hidval:   Flag to set the hidden date fields
*/
function setDateTimeFields(prefix,dateStr,hidval) {
  var unknownDateInput = document.getElementById(prefix + "_unknown");
  var unknownValue = false;
  if (unknownDateInput) {
    if (/\D/.test(dateStr)) {
      unknownValue = dateStr == unknownDateInput.value;
      dateStr = '';
    }
    unknownDateInput.checked = unknownValue;
  }
  // Set date values in the appropriate fields
  for (key in _posMappings) {
    var rangeAry = _posMappings[key];
    start = rangeAry[0];
    len = (rangeAry[1] - rangeAry[0]) + 1;
    var val = dateStr.substr(start,len);
    var obj = document.getElementById(prefix + key);
    if (obj != null && obj.type != null) {

      // If we're dealing with a select box...
      if (obj.type.indexOf("select") >= 0) {

        // Set the select field's value
        setSelectValue(obj,val);

      // Otherwise just put the value in the text field
      } else {
        obj.value = val;
      }
      if(hidval == 1) { _setValue(obj, prefix, key); }
    }
  }
  if (hidval && unknownValue) {
    var totField = document.getElementById(prefix + '_val');
    totField.value = unknownDateInput.value;
  }
}


function clearDateSelects(prefix) {
  var dateSelects = getDateTimeFields(prefix, true);

  for (var dateSelect in dateSelects) {
    dateSelects[dateSelect].selectedIndex = 0;
  }
  var totField = document.getElementById(prefix + '_val');
  var unknownDateInput = document.getElementById(prefix + '_unknown');
  if (unknownDateInput) {
    totField.value = unknownDateInput.checked ? unknownDateInput.value : '';
  }
}

function clearUnknown(prefix) {
  var unknownDateInput = document.getElementById(prefix + "_unknown");

  if (unknownDateInput && unknownDateInput.checked) {
    unknownDateInput.checked = false;
    var totField = document.getElementById(prefix + '_val');
    totField.value = totField.value.replace(/\D/g,'0');
  }
}
