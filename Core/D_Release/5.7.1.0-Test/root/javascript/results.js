// Checkout #6

var cbx_ary = new Array();

function do_btn_clicked(btn) {
  document.forms[0].elements[btn].value = 1;
  document.forms[0].submit();
}

function set_overwrite(val) {
  document.forms[0].elements['o'].value = ((val) ? 'Y' : 'N');
  document.forms[0].submit();
}

function goto_visit(val) {
  document.forms[0].elements['av'].value = '';
  if ('pov' in document.forms[0].elements) {
    document.forms[0].elements['pov'].value = '';
  }
  parts = val.split('=');
  fld_name = parts[0];
  document.forms[0].elements[fld_name].value = parts[1];
  document.forms[0].submit();
}

function ob(which){
  var txtval = "pc-" + which;
  var obrval = "obr-" + which;
  var elements = document.forms[0].getElementsByTagName("input");
  for(i=0; i<elements.length; i++) {
    cur_elem = elements[i];
    if ((cur_elem.type == "checkbox") && (cur_elem.name == txtval) && !cur_elem.disabled) {
      cur_elem.checked = (document.getElementById(obrval).checked == true);
    }
  }
}

function sa(bool){
  if (cbx_ary.length == 0) {
    all_elems = document.forms[0].getElementsByTagName('input');
    for(i=0; i<=all_elems.length; i++) {
      cur_elem = document.forms[0].elements[i];
      if(cur_elem.type == "checkbox") {
        if (((cur_elem.name.indexOf('pc-') == 0) || (cur_elem.name == 'obr')) && !cur_elem.disabled) {
          cur_elem.checked = bool;
          cbx_ary[cbx_ary.length] = cur_elem;
        }
      }
    }
  } else {
    for(i=0; i<cbx_ary.length; i++) {
      if (!cbx_ary[i].disabled) {
        cbx_ary[i].checked = bool;
      }
    }
  }
}

function goto_result(row) {
  var testnum = (typeof(row) == "string") ? row : row.getAttribute('value');
  if (testnum != 'rlt') {
    results_accordian(testnum,false);
  }
  if (baseurl == '') {
    location.replace("#" + testnum);
  } else {
    location.href = baseurl + "#" + testnum;
  }
}

function results_accordian(testnum,shrink){
  if ((testnum == undefined) || (testnum.length == 0)) { return; }
  divid = 'acc_' + testnum;
  img = document.getElementById('img' + divid);

  if (!document.getElementById(divid)) { return; }
  eval('var style_vis = document.getElementById(\'' + divid + '\').style.display;');
  var imgflip="down.gif";
  if (shrink == undefined) {
    shrink = false;
    var imgcheck=new RegExp("down.gif$");
    if(imgcheck.test(img.src)){
      shrink = true;
    }
  }

  if(shrink==false){
    eval( 'document.getElementById(\'' + divid + '\').style.display = "block";');
    img.src = "/rmi/images/down.gif";
  }else{
    eval( 'document.getElementById(\'' + divid + '\').style.display = "none";');
    img.src = "/rmi/images/up.gif";
  }
}

function results_accordian_all() {
  var opts = document.getElementById('menu1');

  var first_opt;
  var shrink = false;
  for(var i = 0; i < opts.childNodes.length; i++) {
    cur_elem = opts.childNodes[i];
    if (cur_elem.nodeName == "#text" || cur_elem.nodeName == "#comment")
      continue;

    val = cur_elem.getAttribute('value');
    if (val.length > 0) {
      if (first_opt == undefined  && val != 'rlt') {
        first_opt = val;
        img = document.getElementById('imgacc_' + first_opt);
        imgcheck = new RegExp("down.gif$");
        if (imgcheck.test(img.src)) {
          shrink = true;
        }
      }
      results_accordian(val,shrink);
    }
  }
  img = document.getElementById('results_acc_all');
  if (shrink) {
    img.src = "/rmi/images/button_collapse_all.gif";
    img.title = "Expand All";
  } else {
    img.src = "/rmi/images/button_expand_all.gif";
    img.title = "Collapse All";
  }
}

function size_table() {
  var mainTable = document.getElementById('tbl');
  var fixedContentHeight = document.getElementById('fixed_content').offsetHeight;
  var headerTab = document.getElementById('hTab');
  var headerTab2 = document.getElementById('hTab2');
  var resSpan = document.getElementById('resultsSpan');
  var toolbarElem = document.getElementById('toolbar');
  if (mainTable != null) {
    var newHeight = subtractElem(fixedContentHeight, [headerTab, headerTab2, toolbarElem]);
    mainTable.style.height = newHeight;
    if (resSpan) {
      var resHeight = subtractElem(newHeight, [headerTab, headerTab2]);
      if (!headerTab) {
        resHeight = subtractElem((resHeight - 16), [document.getElementById('fixed_header'), toolbarElem]);
      }
      resSpan.style.height = (resHeight > 50) ? resHeight : 50;
    }
    window.onresize = size_table;
  }
}

function subtractElem(startHeight, elems) {
  for(var i=0; i<elems.length; i++) {
    if (elems[i] != null) {
      startHeight -= elems[i].offsetHeight;
    }
  }
  return startHeight;
}
