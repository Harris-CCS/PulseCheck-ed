/*  client10.js...  Handles the storage and display of interaction warnings
    for medications and prescriptions.  Replaces most of the functionality
    in the various CheckOrder() functions.

    The programmer should only need to call four or five functions in this
    library.

      setInitialInteractions: Store the entire list of interactions present
        for a specific med.  This function would be called when the user
        clicks on the group med's checkbox, or a short list med's checkbox,
        or the "Write prescription" checkbox

      setMedNames: Store the entire list of medication/prescription names.
        This is optional...  But if provided, the med/rx name will precede
        any interactions for that med.

      setRationale: Set or clear a single rationale.  Called from
        checkboxes via an onclick, and called from text inputs via an
        onchange.

      applyToRest: Applies or clears a rationale flag on all interaction
        warnings following the warning stored in a specified position.
        Optionally stops applying the rationale flag at a specified end
        position.

      displayInteractions: Show the final list of interactions before
        submitting the form to the server.
*/

/*  Stores the interactions list
      _interactionsList format:
        Array(Array(),
              Array(),
              Array());

      First-level array stores interactions for each group med on screen
      Second-level arrays store interactions for each med within the group

      On screens where the user is only presented with one med to give,
      the group number is assumed to be zero.
*/
var _interactionsList = new Array();

/* Same structure as _interactionsList, stores whether or not a rationale
   has been applied for a particular interaction.  This is to avoid having
   to pass the interaction text each time a rationale is cleared.
*/
var _appliedRationales = new Array();

/* Store the checkbox positions that are used to set values for checkboxes that
   follow when "Apply to All" is checked. List of lists where sublists contain
   a true/false flag for apply status in position 0, and position 1 contains a
   number representing the last interaction that the overrides should be
   applied to.
*/
var _applyToAllList = new Array();

// Store the medication names
var _medNamesList = new Array();


/*  Stores the initial list of interactions present for a drug.  This function
    should be called automatically on screens where only one drug is present,
    and called based on user actions (when a checkbox next to a med is clicked)
    on screens where there are multiple drugs present.

    Parameters:
      interactionsList: The list of interactions for this med
      groupNumber:      The med's position within all other meds on the page
      callObj:  The object that was clicked (checkbox.)  Not provided in
        automatic calls.

    Returns:
      Nothing
*/
function setInitialInteractions(interactionsList, groupNumber, callObj) {

  // Always eliminate duplicates within this group
  var groupArray = new Array();
  var dupStore = new Object();
  for (var i = 0; i < interactionsList.length; i++) {
    if (dupStore[interactionsList[i]]) {
      continue;
    }
    dupStore[interactionsList[i]] = true;
    groupArray.push(interactionsList[i]);
  }

  // Default to group 0 if not provided (single med on screen)
  if (!groupNumber) {
    groupNumber = 0;
  }

  // Set or clear the list if the user checks or unchecks a checkbox
  if (callObj) {
    if (callObj.checked && interactionsList.length > 0) {
      _interactionsList[groupNumber] = interactionsList;
    } else if (!callObj.checked) {
      _interactionsList[groupNumber] = new Array();
    }
  } else {
    _interactionsList[groupNumber] = interactionsList;
  }
  _appliedRationales[groupNumber] = new Array();
}


/*  Stores the medication/prescription names present on the page.  This
    function need not be called to use this library.  This is just a nicety
    that allows you to display drug names before each drug's list of
    interactions that do not have a rationale applied.

    If a single string is passed to this function, it will be split apart
    on colons (possibly) surrounded by spaces, and the resulting first
    array item will be stored as the name.  If an array is passed to this
    function, the list will remain as sent.

    Parameters:
      medNames: Either a single string (makes things easier if there is only
        one drug), or an array of strings.

    Returns:
      Nothing
*/
function setMedNames(medNames) {
  if (typeof(medNames) == "object") {
    _medNamesList = medNames;
  } else {
    medNames = medNames.split(/\s?:\s?/)[0];
    _medNamesList = new Array();
    _medNamesList.push(medNames);
  }
}


/*  Stores or clears a rationale applied flag for a specific interaction when
    the user clicks on a checkbox or enters text.

    Parameters:
      callObj:  The object that was clicked (checkbox) or changed (text input)
      overridePosition: The interaction's position within the group
      groupNumber:      The med's position within all other meds on the page

    Returns:
      Nothing
*/
function setRationale(callObj, overridePosition, groupNumber) {

  var applyRationale = false;

  // Checkbox handling
  if (callObj.type == "checkbox") {
    var textName = callObj.name.replace("override", "othertext");
    applyRationale = (_rationale(callObj.name) || _rationale(textName));

  // Text input handling
  } else if (callObj.type == "text") {
    var cbxName = callObj.name.replace("othertext", "override");
    applyRationale = (_rationale(cbxName) || _rationale(callObj.name));

  // Everything else (for future use?)
  } else {
    return;
  }

  _doOverrideOperation(applyRationale, overridePosition, groupNumber);
}


/*  Applies a true or false rationale flag to all interactions in a
    specific group in the range 1 .. lastOverride, inclusive.  Uses the
    rationale flag applied to the interaction in position 0 to set the
    rationales on interactions that follow accordingly.  Group number
    is assumed to be zero if group number is not specified.  lastOverride
    is assumed to be the last element in the list if not specified.

    Rationale application behavior is overridden with clearing of rationales
    if callObj is not checked.

    Whether or not the rationale is applied is dependent on whether or
    not the interaction stored at overridePosition position has a rationale
    applied.

    Parameters:
      callObj:  The object that was clicked (checkbox)
      groupNumber:  The med's position within all other meds on the page
      lastOverride: The final element that a rationale will be applied to

    Returns:
      Nothing
*/
function applyToRest(callObj, groupNumber, lastOverride) {

  // Default to group number 0 if not provided
  if (!groupNumber) {
    groupNumber = 0;
  }

  // Default to last element in group if lastOverride is not provided
  if (!lastOverride) {
    lastOverride = _interactionsList[groupNumber].length - 1;
  }

  /* Applied rationale flag for the interaction immediately preceding the
     interactions to override. */
  var applyR = false;
  if (callObj.checked) {
    applyR = _appliedRationales[groupNumber][0];
  }

  /* Store this setting so that if the user clicks "Apply to All", then clicks
     the rationale for the previous checkbox (reverse order of expected use,) we
     know to update the rationales that follow it. */
  if (!_applyToAllList[groupNumber]) {
    _applyToAllList[groupNumber] = new Array();
  }
  _applyToAllList[groupNumber][0] = [callObj.checked, lastOverride];

  // Apply or remove rationales for specified range of interactions
  for (var i = 1; i <= lastOverride; i++) {
    _doOverrideOperation(applyR, i, groupNumber);
  }
}


/*  This function displays the interactions list in either the alert or confirm
    box as the CheckOrder() function used to do, and returns a boolean for
    whether or not the user thinks its OK to enter the drugs with the
    interactions.

    Parameters:
      eliminateDuplicates: Allows you to eliminate duplicates from the
        "Reason for override is required/Enter with interactions" popup list of
        interactions.  "Duplicates" here are defined as two or more drugs that
        have the same displayed name and the same interaction severity level.
        Values:
          true:   Duplicates are eliminated
          false:  Duplicates are not eliminated
      rationaleFlag: Replaces the value of the 'rationale' variable in old
        CheckOrder() function.
        Values:
          1:      User is shown the "Reason for override is required" alert
                  box and this function returns false unless all interactions
                  have a rationale provided for them.
          Not 1:  Users is shown the "Enter with interactions: xxx?" confirm
                  box and this function returns true or false based on whether
                  the user hits the "OK" or "Cancel" button.
*/
function displayInteractions(eliminateDuplicates, rationaleFlag) {
  if (_interactionsList.length < 1) {
    return true;
  } else {
    var intersString = _createInteractionList(eliminateDuplicates);
    if (intersString != null) {
      // Do the rationale required alert, or the rationale present confirm
      if (rationaleFlag == 1) {
        alert('Reason for override is required to enter with interactions' + ':\n' + intersString);
        return false;
      } else {
        return (confirm('Enter with interactions'+ '\n' + intersString));
      }
    }
  }
  return true;
}


/*  PRIVATE FUNCTION!!
    This function creates the text representation of the stored interactions
    created by the users actions

    Parameters:
      eliminateDuplicates: Allows you to eliminate duplicates from the
        "Reason for override is required/Enter with interactions" popup list of
        interactions.  "Duplicates" here are defined as two or more drugs that
        have the same displayed name and the same interaction severity level.
        Values:
          true:   Duplicates are eliminated
          false:  Duplicates are not eliminated

      overridePosition: If provided, will only return the interaction in the
        specified position (or a null string if that interaction had a
        rationale applied to override it.)  If this is provided without a
        group number, you will get back each interaction in the specified
        position of each group, which is dumb.

      groupNumber: If provided, will only return the interactions in the
        specified group number (or a null string if the interactions all had
        a rationale applied to override them.)

      All positions use an initial index of 0.

    Returns:
      A string representation of the interactions list, or null if there are no
        interactions to display
*/
function _createInteractionList(eliminateDuplicates, overridePosition,
                                groupNumber) {

  // Quit right here if there are not any interactions to display
  if (_interactionsList.length < 1) {
    return null;
  }

  /*  Holds all displayed interactions, with each element being the list
      of interactions for a specific group, joined together by ', ' */
  var allIntersList = new Array();

  // Possibly eliminate duplicates (ONLY ACROSS MULTIPLE MEDS)
  var dupStore = new Object();

  // Loop through all stored interactions
  for (var i = 0; i < _interactionsList.length; i++) {

    // The new list of interactions, to be joined together and displayed
    var newInterList = new Array();

    /* Skip if this spot is empty, or if we have a group number and this one
       is not it */
    if ((typeof(_interactionsList[i]) != "object") ||
        (groupNumber != null && i != groupNumber))  {
      continue;
    }

    // Go through each of the interactions in the group
    for (var j = 0; j < _interactionsList[i].length; j++) {

      /* Skip if this interaction has a rationale, or if we have an override
         position and this one is not it. */
      if (_appliedRationales[i][j] ||
          (overridePosition != null && j != overridePosition)) {
        continue;
      }

      // The current interaction, sans extra whitespace
      var curInter = _interactionsList[i][j] || "";
      curInter = curInter.replace(/^\s+|\s+$/g, "");

      // Skip if we are eliminating duplicates and have seen this one
      if (eliminateDuplicates && dupStore[curInter]) {
        continue;
      }
      dupStore[curInter] = true;

      // We want to display this one if we get here and it has a length
      if (curInter.length > 0) {
        newInterList.push(curInter);
      }
    }

    // Join a meds interactions with commas, eliminating extra whitespace
    var newInterString = newInterList.join(", ");
    newInterString = newInterString.replace(/^\s+|\s+$/g, "");

    // Prepend the med name if we have it
    if (_medNamesList[i]) {
      var medName = _medNamesList[i];
      medName = medName.replace(/^\s+|\s+$/g, "");
      if (medName.length > 0 && newInterString.length > 0) {
        newInterString = '* ' + medName + ':\n  ' + newInterString;
      }
    }

    // Add the new string to the list of strings to display
    allIntersList.push(newInterString);
  }

  /* Create the interactions list string from the array of strings generated
     above, and return it or null */
  var returnString = allIntersList.join('\n');
  returnString = returnString.replace(/^\s+|\s+$/g, "");

  if (returnString.length > 0) {
    return returnString;
  } else {
    return null;
  }
}


/*  PRIVATE FUNCTION!!
    Looks at checkboxes and text inputs with a specific name to determine
    whether or not a drug interaction has been overridden, either by the user
    checking a checkbox or entering some text in a text input.

    Parameters:
      objectName: The name of the object (or group of objects) to examine

    Returns:
      True if a rationale appears to have been provided for the interaction
*/
function _rationale(objectName) {

  var rationaleObject = document.getElementsByName(objectName);

  /*  Assume that the interaction should be overridden if the object specified
      cannot be found, since you cannot expect the user to provide a rationale
      for an interaction if the interaction is missing its checkboxes or text
      inputs.  This should not happen! */
  if (rationaleObject.length < 1) {
    return true;
  }

  // Checkbox handling
  if (rationaleObject.item(0).type == "checkbox") {

    /*  Look at all of the checkboxes with this name, return true (interaction
        has been overridden with a rationale) if one of the checkboxes is
        checked. */
    for (var i = 0; i < rationaleObject.length; i++) {
      if (rationaleObject[i].checked) {
        return true;
      }
    }
    return false;

  // Text input handling
  } else if (rationaleObject.item(0).type == "text") {

    var val = rationaleObject.item(0).value;
    val = val.replace(/^\s+|\s+$/g, "");
    return (val.length > 0);

  // Everything else (for future use?)
  } else {
    return true;
  }
}


/*  PRIVATE FUNCTION!!
    Handles the actual storing or clearing of rationales for interactions.

    Parameters:
      applyRationale: Whether or not the interaction should be cleared
      overridePosition: The interaction's position within the group
      groupNumber:      The med's position within all other meds on the page

    Returns:
      Nothing
*/
function _doOverrideOperation(applyRationale, overridePosition, groupNumber) {

  // Default to group number 0 if not provided
  if (!groupNumber) {
    groupNumber = 0;
  }

  // Need to create these if they don't exist yet, to avoid errors
  if (!_interactionsList[groupNumber]) {
    _interactionsList[groupNumber] = new Array();
    _appliedRationales[groupNumber] = new Array();
  }

  if (!_applyToAllList[groupNumber]) {
    _applyToAllList[groupNumber] = new Array();
  }
  if (typeof(_applyToAllList[groupNumber][overridePosition]) != "object") {
    _applyToAllList[groupNumber][overridePosition] = new Array();
  }

  _appliedRationales[groupNumber][overridePosition] = applyRationale;

  /* If this is the first element in a group and the "Apply to All" checkbox
     is checked, loop through all of the interactions that follow as part of
     the "Apply to All" list and set their override flags to whatever flag is
     being applied to the current position. */
  if (overridePosition == 0 && _applyToAllList[groupNumber][overridePosition][0]) {
    for (var i = 1; i <= _applyToAllList[groupNumber][overridePosition][1]; i++) {
      _appliedRationales[groupNumber][i] = applyRationale;
    }
  }
}