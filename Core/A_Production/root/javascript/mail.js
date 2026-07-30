function accordian(img_id) {
  var idList = new Array();
  var divObj, shrink;

  if (typeof(img_id) != "object") {
    img = document.getElementById(img_id);
    if (!img) {
      return;
    }
    shrink = /down\.gif$/.test(img.src);
    idList.push(img_id);
  } else {
    idList = document.getElementById('ids').value.split(/,/);
    shrink = /expand/.test(img_id.src);
    img_id.src = "/rmi/images/button_" + (shrink ? "collapse" : "expand") + "_all.gif";
    img_id.title = (shrink ? "Expand" : "Collapse") + " All";
  }

  var imgSrc = "down.gif";
  var displayStyle = "block";
  if (shrink) {
    imgSrc = "up.gif";
    displayStyle = "none";
  }

  for(var i = 0; i < idList.length; i++) {
    var ctr = 0;
    var img = document.getElementById(idList[i]);
    divObj = document.getElementById(idList[i] + "_" + ctr);
    if (!img || !divObj) {
      continue;
    }
    img.src = "/rmi/images/" + imgSrc;
    while (divObj) {
      divObj.style.display = displayStyle;
      ctr++;
      divObj = document.getElementById(idList[i] + "_" + ctr);
    }
  }
}

function checkEnter() {
  var df = document.forms["forma"];
  var gcheck = false;
  var recipientType = 'Recipient User or Group';
  for(var i = 0; i < df.length; i++) {
    if(df.elements[i].checked) {
      gcheck = true;
      break;
    }
  }
  
  // If checkboxes were not checked, this might be for dashboard mailing
  if (!gcheck) {
    var emailField = document.getElementById('email');
    var pmField = document.getElementById('pm');
    var mlField = document.getElementById('ml');
    if (emailField || pmField || mlField) {
      var types = [];
      if (emailField) {
        types.push('Email');
      }
      if (pmField) {
        types.push('PulseCheck Mail');
      }
      if (mlField) {
        types.push('Mail List');
      }
      recipientType = types.join(' or ') + ' Recipient';
      var fields = document.getElementsByName('u');
      for(var i=0; i<fields.length; i++) {
        if(/\S/.test(fields.item(i).value)) {
          gcheck = true;
          break;
        }
      }
    }
  }
  
  var msgs = [];
  if(!gcheck) {
    msgs.push(recipientType);
  }
  if(!/\S/.test(df.subject.value)) {
    msgs.push('Subject');
  }
  
  return messageDisplay(msgs);
}

function checkMailList(actionElem) {  
  var df = document.forms["forma"];
  var msgs = [];
  var gcheck = false;
  var fields = document.getElementsByName('u');
  for(var i=0; i<fields.length; i++) {
    if (fields.item(i).checked) {
      gcheck = true;
      break;
    }
  }
  if (!gcheck) {
    var typefields = document.getElementsByName('t');
    for(var i=0; i<typefields.length; i++) {
      if (typefields.item(i).checked) {
        gcheck = true;
        break;
      }
    }
  }

  if (actionElem.name == 'aml') {
    if (!/\S/.test(df.mln.value)) {
      msgs.push('Mail List Name');
    }
    if (!gcheck) {
      msgs.push('Recipient(s)');
    }
  } else if (!gcheck) {
    msgs.push('Mail List');
  }

  return messageDisplay(msgs);
}

function clearSearch(elem) {
  if (elem.value == elem.placeholder) {
    elem.value = '';
    elem.style.color = ''; 
  }
}

function openMailLists() {
  newWindow = window.open("ibex1z.ibx","ibex1z",'toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,resizable=no,height=400,width=550,alwaysRaised=yes');
}

function messageDisplay(msgs) {
 if(msgs.length > 0) {
    alert("The following field(s) are required:\n" + msgs.join('\n'));
    return false;
  }
  return true;
}


function resetSearch(val, meta, key, field) {
  if (!/\S/.test(field.value)) {
    field.value = field.placeholder;
    field.style.color = '#aaaaaa'; 
  }  
}

function scrollDown(cbx) {
  if (cbx.checked) {
    location.replace('\#end');
  }
}
