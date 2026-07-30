function checkAdd(elem) {
  var $frm = jQuery(elem).closest('form');
  var $inputs = $frm.find('input[type=text]');
  var errs = [];
  $inputs.each(
    function(i) {
      var fldDisplay = (this.getAttribute('display')) ? this.getAttribute('display') : '';
      if (/\S/.test(fldDisplay) && !/\S/.test(this.value)) {
        errs.push(fldDisplay);
      }
    }
  );  
  if (errs.length > 0) {
    alert("The following field(s) are required:\n" + errs.join('\n'));
    return false;
  }
  
  return true;
}

function checkSave(elem) {
  var $frm = jQuery(elem.form);
  var $saveBtn = $frm.find('span[name=save]');
  var $inputs = $frm.find(':input');
  var changed = false;
  $inputs.each(
    function(i) {
      if (this.type != "checkbox" && this.type != "text" && this.nodeName.toLowerCase() != "select") {
        return true;
      }
      var val = this.value;
      var originalValue;

      if(this.type == "checkbox") {
        originalValue = this.getAttribute('original') ? true : false;
        val = this.checked ? true : false;
      } else { 
        originalValue = this.getAttribute('original');
      }
      if (val != originalValue) {
        changed = true;
        return false;
      }
    }
  );
  if (changed) {
    $saveBtn.css('visibility', '');      
  } else {
    $saveBtn.css('visibility', 'hidden');
  }
}

function gotoDept() {
  var dept = window.location.hash.substring(1);
  if (/\S/.test(dept)) {
    showDept(dept);    
  }
}

function loadEdit(dept, ward) {
  location.href = "ibex42.ibx?d=" + dept + "&w=" + ward;
}

function saveRow(elem) {
  if (checkAdd(elem)) {
    var $frm = jQuery(elem).closest('form');    
    $frm.find('input[name=chg]').val('1');  
    $frm.submit(); 
  }
}

function showDept(code) {
  var deptId = (/\S/.test(code) ? 'dept_' + code : 'top_table');
  var newDisplay = (/\S/.test(code) ? 'none' : '');
  jQuery('table[name=dept_table]').css('display', newDisplay);
  var $curDept = jQuery('#' + deptId);
  if (!$curDept) {
    $curDept = jQuery('a[name=' + code + ']');
  } else {
    $curDept.css('display', '');
    
    var $allLinks = jQuery('a[name=dept_link]');
    $allLinks.css('font-weight', '');
    $allLinks.css('color', '');
    $allLinks.css('cursor', 'pointer');
      
    var $curLink = jQuery('#link_' + code);
    $curLink.css('font-weight', 'bold');
    $curLink.css('color', 'black');
    $curLink.css('cursor', 'none');
  }
  
  if ($curDept.position()) {
    jQuery('#fixed_content').scrollTop($curDept.position().top);
  }
}

function statusRow(elem, newStatus) {
  var $frm = jQuery(elem).closest('form');
  var inputVal = (newStatus == 'I') ? 1 : 0;
  var selectVal = (newStatus == 'I') ? 'I' : 'E';
  $frm.find('input[name=inactivate]').val(inputVal);
  $frm.find('select[name=status]').val(selectVal);
  $frm.submit(); 
}

function trashRow(elem) {
  var $frm = jQuery(elem).closest('form');
  var elemType = $frm.find('input[name=type]').val();
  var elemName = $frm.find('input[name=name]').val();
  var dispType = (elemType == 'D' ? 'Department' : elemType == 'H' ? 'Holding Area' : elemType == 'A' ? 'Area' : 'Bed');
  var resp = confirm("Delete " + dispType + " " + elemName + "?");
  var delVal = resp ? 1 : '';
  $frm.find('input[name=delete]').val(delVal);  
  if (delVal) {
    $frm.submit();
  }
}