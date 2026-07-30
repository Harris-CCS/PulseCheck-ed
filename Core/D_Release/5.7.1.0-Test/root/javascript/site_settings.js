var settings = {
	init : function() {
		this.diagnosis_code_type.init();
	},
	diagnosis_code_type : {
		init: function(){
			this.add_handler();
			this.toggle_title_field();
      this.check_none_option();
		},

		add_handler : function() {
			$("#custom_diagnosis").click(this.toggle_title_field);
      $("select[name='opt_26']").change(this.check_none_option);
		},
		
		toggle_title_field : function() {
			if($("#custom_diagnosis").is(":checked")) {
				$("#custom_diagnosis_title_wrapper").show();
			} else {
				$("#custom_diagnosis_title_wrapper").hide();
			}
		},

    check_none_option: function() {
        var $selection = $("select[name='opt_26']");

        if ($selection.val() == 'O') {
          var $customDiagnosis = $("#custom_diagnosis");

          if (!$customDiagnosis.is(":checked")) {
            $("#custom_diagnosis").prop('checked', true);
          }

          $selection.after('<span id="diag-warning">&nbsp;At least 1 code system must be loaded.</span>');
          $customDiagnosis.attr('disabled', 'disabled');
          
        } else {
          if ($("#diag-warning").length) {
            $("#diag-warning").remove();
          }
          $("#custom_diagnosis").removeAttr('disabled');
        }
    }
	}

};


settings.init(); 


var tblWidth = 0;
function doExpandCollapseAll(tblId, useCurrentIndicator, newDisplayStyle) {
  var tbl = document.getElementById(tblId);
  if (tbl) {
    if (!tblWidth) {
      tblWidth = tbl.offsetWidth;
    }
    var tableRows = tbl.getElementsByTagName('tr');
    var rowCount = tableRows.length;
    var foundHeader = false;
    for(var i=0; i<rowCount; i++) {
      if (tableRows[i].className == 'template_header' && tableRows[i].cells[0].tagName.toLowerCase() == 'td') {
        foundHeader = true;
        if (!useCurrentIndicator) {
          _flipHeaderArrow(tableRows[i], newDisplayStyle);
        } else {
          newDisplayStyle = _shouldExpand(tableRows[i]) ? '' : 'none';
        }
      } else if (foundHeader && tableRows[i].className != 'template_footer') {
        tableRows[i].style.display = newDisplayStyle;
      }
    }
    tbl.style.width = tblWidth;
  }
}

function expandCollapse(rowObj) {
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

  doExpandCollapseAll(tblId, null, newDisplayStyle);
  img.src = newSrc;
  img.title = newTitle;
}

function hideShowOpts(elem) {
  var elemName = elem.name;
  if (/\S/.test(elemName)) {
    var containerElem = document.getElementById(elemName + '_opts');
    if (containerElem) {
      containerElem.style.display = (elem.value == 'Y') ? '' : 'none';
    }
  }
}

function mdlvl(txt){
  if (txt != 'NEW') {
    if(document.site.elements["mdvisitsvc"].options[document.site.elements["mdvisitsvc"].selectedIndex].value == " ") {
      alert ( "For section: Level Service - MD\nSelect 'None' or a 'group' - Group elements are indented" );
      return ( false );
    }
  }
  return ( true );
}

function checkRemovalText() {
  if($("input[name='removal_text']").val() == "") {
    alert("The following field is required: Phrasing for Remove from ED");
    return(false);
  }
  else if ($("input[name='custom_insurance_id_label']").val() != "" && $("input[name='custom_insurance_short_label']").val() == ""){
    alert("The following field is required: Short Label");
    return(false);
  }
  return(true);
}

function ow(parm){
  var urltxt='rep42.ibx?f=ibex32&k=' + parm;
  newWindow=window.open(urltxt,'new','toolbar=0,location=0,status=0,menubar=yes,scrollbars=yes,resizable=yes,height=300,width=500,alwaysRaised=yes');
}

function _flipHeaderArrow(rowObj, newDisplayStyle) {
  var img = rowObj.getElementsByTagName('img').item(0);
  var newSrc = '/rmi/images/';

  if (newDisplayStyle == undefined) {
    newDisplayStyle = '';
    if (!/up\.gif$/.test(img.src)) {
      newSrc += 'up';
      newDisplayStyle = 'none';
    } else {
      newSrc += 'down';
    }
  } else {
    newSrc += (newDisplayStyle == 'none') ? 'up' : 'down';
  }
  img.src = newSrc + '.gif';

  return newDisplayStyle;
}

function _shouldExpand(rowObj) {
  var img = rowObj.getElementsByTagName('img').item(0);
  return (/down\.gif/.test(img.src));
}