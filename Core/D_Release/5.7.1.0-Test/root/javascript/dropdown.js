function replaceValue(fieldValue, fieldMeta, fieldKey, fieldObj) {
  if (!fieldValue.match(/\S/)) {
    fieldObj.value = fieldObj.initialValue;
    var hiddenInp = document.getElementById(fieldObj.id.replace(/\|disp/, ''));
    hiddenInp.value = hiddenInp.initialValue;
  } else {
    var defaultValues = {
      'drs'   : { 'hidden' : '', 'display' : 'Attending' },
      'drsoo' : { 'hidden' : '', 'display' : 'Ordering Only' }
    };
    var otherId = (fieldObj.id == 'drs|disp') ? 'drsoo|disp' : 'drs|disp';
    var otherField = document.getElementById(otherId);
    if (otherField && otherField.initialValue) {
      var hiddenId = otherId.replace(/\|disp/, '');
      var otherHidden = document.getElementById(hiddenId);
      otherField.value = defaultValues[hiddenId]['display'];
      otherHidden.value = defaultValues[hiddenId]['hidden'];
    }
  }
}

//createDocDD
//takes a json list and creates a fancy dropdown on the drsType + '|disp' object
function createDocDD(drsJsonList, drsType) {
  var disp = document.getElementById(drsType + '|disp');
  if (disp == null)
    return;

  var hiddenInp = document.getElementById(drsType);

  // Store initial values, so that if the user types in an invalid value, we can
  // go back to what the initial values were.
  if (!disp.initialValue) {
    disp.initialValue = disp.value;
  }
  if (!hiddenInp.initialValue) {
    hiddenInp.initialValue = hiddenInp.value;
  }

  // As of 2/12/10, InitQueryCode is in client06.js, so that needs to be pulled in
  // If there is no hidden value, it means the dropdown says "Attending" or "Ordering Only" and should be cleared out
  var initFunc = function() { if (!hiddenInp.value.match(/\S/)) { disp.value = ''; } InitQueryCode(disp,drsJsonList,null,drsType,replaceValue,true) };

  eventAttach(disp, 'focus', initFunc);

  // If the user clears out the value, we want to replace it with the "blank" value, which should
  // be the first in the list.
  var showBlank = function() {if (!disp.value.match(/\S/)) { disp.value = drsJsonList[0].name; }};

  eventAttach(disp, 'blur', showBlank);
}

//createDropDowns
//Takes a json hash with two json lists: drs and drsoo and creates the
// fancy dropdowns with them
function createDropDowns(jsonLists) {
  createDocDD(jsonLists["drs"], "drs");
  createDocDD(jsonLists["drsoo"], "drsoo");
}

//getDocDropDowns
//Takes a site number and a boolean indicating if the users must have a hosp id
//Then calls createDropDowns
function getDocDropDowns(site, requireHospId) {
  if (document.getElementById('drs|disp') != null) {
    var url = '/pcng/api/orderingphysicians/';
    if (requireHospId) {
      url = url + 'Orders';
    }
    else {
      url = url + 'MedSvc';
    }
    sendRequest(url, {handler: createDropDowns, type:'json'});
  }
}

function createQueryCodesetSearch(searchID, codeset, svccs, ddoo, mnemonic, service, gender) {
  //dropdown or other doesn't use the hidden field, just the value in the text box
  var hiddenInpId = null;
  if (!ddoo) {
    hiddenInpId = searchID + '|hidden';
    searchID += '|disp';
  }

  var searchBox = document.getElementById(searchID);
  //The query needs to start looking at the current search box
  // as soon as possible so the dropdown will display on the
  // correct box, instead of the previous box.
  InitQueryCode(searchBox, "", null, hiddenInpId, null, !ddoo);

  function doSearch(codesList) {
    function initFunc() {
      InitQueryCode(searchBox, codesList, null, hiddenInpId, null, !ddoo);
    }

    searchBox.onfocus = initFunc;
    initFunc();
  }

  var isDropDown = ddoo ? 1 : 0;

  sendRequest('ibex6z.ibx?mode=codesetjson&site=' + svccs +
                        '&codeset=' + codeset +
                        '&mnemonic=' + mnemonic +
                        '&service=' + service +
                        '&gender=' + gender,
              {handler: doSearch, type:'json'})
}