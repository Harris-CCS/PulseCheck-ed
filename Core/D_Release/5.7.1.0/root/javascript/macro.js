function ifile(f) {
	if(f.form.elements["hfilename"].value=="") {
		alert("Pick a filename");
		return(false);
	}
	document.forms[0].submit();
}

function switch_sign_link() {
	var link_obj = document.getElementById("mnu_sign_link");
	if(link_obj && typeof(link_obj) != "undefined"){ link_obj.className = "tabbed_link_select"; }
	return(true);
}

function selectAll() {
	var selBoxes = document.getElementsByName("mac_use");
	for (var i=0; i<selBoxes.length; i++) {
		if(document.getElementById("selectOp").checked) {
			selBoxes[i].checked = true;
		} else {
			selBoxes[i].checked = false;
		}
	}
}

function chkSave() {
	var selGrp = document.forms[0].grplst;
	var saveGrp = document.forms[0].savgrp;
	var macroName = document.forms[0].f;
	if (countChecked("mac_use") < 1) {
		alert("Please select at least one documentation item to save");
		return false;
	}
	if(saveGrp && saveGrp.checked == true && selGrp.value == "") {
		alert("Select Group Name");
		return false;
	} else {
		if(selGrp && selGrp.value != "" && saveGrp.checked == false) {
			alert("Select the Save in Group option");
			return false;
		} else {
			if (macroName.value == "" || macroName.value == "Name View") {
				alert("Type Name of Macro");
				return false;
			}
		}
	}
	document.forms[0].submit();
}

function macManage(ele,func,num) {
	var macsel = "";
	var url;
	if(ele.length > 0) {
		for (var i=0; i<ele.length; i++) {
			if(ele[i].checked == true) {
				macsel += ele[i].value + "^";
			}
		}
	} else {
		macsel = ele.value;
	}
	if (!macsel) {
		var msg = (func == "e") ? "Please select at least one macro to export" : "Please select at least one macro to delete";
		alert(msg);
		return false;
	}
	if(func == "e") {
		window.location="ibex2n.ibx?w=m&m=e&p=" + num + "&e=" + macsel;
	} else if(func == "d") {
		sendRequest("ibex5a.mpex?w=m&m=v&p=" + num + "&ff=" + macsel,handle_macro);
	}
}

var macWindow;
function macInfo(ele,num) {
	var urltxt = "ibex5a.mpex?w=m&m=ue&p=" + num + "&info=1&f=" + escape(ele);
	
	macWindow=window.open("","lmr",'toolbar=0,location=0,status=0,menubar=no,scrollbars=yes,resizable=yes,height=500,width=800,alwaysRaised=yes');
	macWindow.document.writeln("<HTML><HEAD><TITLE>Macro Info</TITLE></HEAD>");
	macWindow.document.writeln("<FRAMESET ROWS=0,* BORDER=0><FRAME NAME=hidn></FRAME><FRAME NAME=view SRC=" + urltxt + "></FRAME>");
	macWindow.document.writeln("</FRAMESET></HTML>");
	macWindow.document.close();
	macWindow.frames[0].document.writeln("<HTML><HEAD></HEAD><BODY></BODY></HTML>");
	macWindow.frames[0].document.close();
	macWindow.frames[0].focus();

  eventAttach(window, 'unload', function() { macWindow.close(); })
	
	return false;
}

function editGroup(ele) {
	if(ele.name == "newgrp") { document.forms[0].new_group.value=1; }
	if(ele.name == "savegrp") { document.forms[0].save_groups.value=1; }
	document.forms[0].submit();
}

function selectMacro(mac,edt,num) {
	var ele = document.formb.m;
	if(ele.length > 0) {
		for (var i=0; i<ele.length; i++) {
			if(ele[i].value == mac) {
				ele[i].checked = true;
				break;
			}
		}
	} else {
		if(ele.value == mac) {
			ele.checked = true;
		}
	}
	enterMacro('enter_mac',edt,num);
}

function enableMacroButtons(enableFlag) {
  var cursorStyle = enableFlag ? 'pointer' : 'none';

  if (document.formb.app_mac) {
    document.formb.app_mac.disabled = !enableFlag;
    document.formb.app_mac.style.cursor = cursorStyle;
  }

  if (document.formb.enter_mac) {
    document.formb.enter_mac.disabled = !enableFlag;
    document.formb.enter_mac.style.cursor = cursorStyle;
  }
}

function enterMacro(ele,edt,num) {
	document.formb.appmac.value = "";
	document.formb.entermac.value = "";
  enableMacroButtons(false);
	if (edt != 0) {
		var mac = document.formb.m;
		var macsel = "";
		if(mac.length > 0) {
			for (var i=0; i<mac.length; i++) {
				if(mac[i].checked == true) {
					macsel = mac[i].value;
					break;
				}
			}
		} else {
			macsel = mac.value;
		}
		var mode = "ue";
		if(ele.name == "app_mac") { mode = "ae"; }
		var mi = "N";
		if(document.formb.macignore.checked == true) {
			mi = "Y";
		}
		window.location = "ibex5a.mpex?p=" + num + "&w=m&m=" + mode + "&f=" + escape(macsel) + "&mac_ignore=" + mi;
	} else {
		if(ele.name == "app_mac") { document.formb.appmac.value=1; }
		if(ele.name == "enter_mac") { document.formb.entermac.value=1; }
		document.formb.submit();
	}
}

function handle_macro(xmlhttp1) {
	var arrText = eval('(' + xmlhttp1.responseText + ')');
	if (arrText) {
		for (var i=0; i<arrText.length; i++) {
			var d = document.getElementById(arrText[i]);
			d.parentNode.removeChild(d);
		}
	}
}

function countChecked(elemName) {
	var items = document.getElementsByName(elemName);
	var count = 0;
	for(i=0; i<items.length; i++) {
		if (items[i].checked) {
			count++;
		}
	}
	return count;
}

function changeFile(hiddenInputId, visibleInputId) {
  var hiddenElem  = document.getElementById(hiddenInputId);
  var visibleElem = document.getElementById(visibleInputId);
  if (hiddenElem && visibleElem) {
    hiddenElem.value = visibleElem.value;
  }
}

function selFile(hiddenInputId) {
  var hiddenElem = document.getElementById(hiddenInputId);
  if (hiddenElem) {
    hiddenElem.select();
  }
}

function goTo(mode,num) {
	window.location="ibex5a.mpex?w=m&m=" + mode + "&p=" + num;
}

function cancelEvt() {
	event.cancelBubble=true;
}
