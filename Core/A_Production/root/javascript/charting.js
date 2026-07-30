jQuery(document).ready(function(){
  adjustSignHeight('body');

  // This is to handle the indicator images, which use an image map to add highlighting
  jQuery('body').on('mouseover', 'map', function() {
    var imgName = this.name.substr(0, this.name.length - 3);
    changeimage=imgName;
    changefield='^S^' + imgName.substr(3);
  });
  var $map = jQuery('map[name=ind]');
  jQuery('img[usemap=#ind]').each(function(){
    var name = this.name;
    var clone = $map.clone().attr('name', name + 'map');
    clone.find('area').each(function(){
      this.title = this.alt;
    });
    clone.appendTo('body');
    jQuery(this).attr('usemap', '#' + name + 'map');
  });
});

function adjustSignHeight(area) {
  jQuery(area).find('.signed, .notsigned').each(function() {
    var $this = jQuery(this);
    var entryHeight = $this.next().outerHeight();
    if ($this.height() < entryHeight) {
      $this.height(entryHeight);
    }
  });
}

function refreshLeft(ibex) {
  var leftloc = top.frames['left'].location;
  var anchor = leftloc.hash;

  //we want the current time added in so we can make sure to not get a cached version
  var now = new Date();
  var ibex_current_time = '?p=' + ibex + '&current_time=' + now.getTime();

  if (anchor == '') {
    leftloc.href = leftloc.href + ibex_current_time;
  }
  else {
    //Split apart the string so we can add the p parameter, because once you made a chart entry, you
    //get an anchor with p not in the url.  Put p in the url, then add the anchor back in.
    var no_anchor = leftloc.href.split(anchor)[0];
    leftloc.href = no_anchor + ibex_current_time + anchor;
  }
}

function checkView(ele) {
	if(ele.name == "save_view") {
		var vname = document.forms[0].viewname;
		if (vname.value == "" || vname.value == "Name View") {
			alert("Type name of view");
			return false;
		}
	  var selObj = document.getElementById("vws");
		var txtObj = document.getElementsByName("viewname")[0];

		// This matches a replacement in ibex4c. The two should be updated at the same time.
		txtObj.value = txtObj.value.replace(/[^a-z0-9\.;\-\(\)'" ]/ig, '');

		var foundView = false;

		/* If the user enters a view name with a different case than an existing
		   view, make it all still work. */
		for(var i=0; i<selObj.options.length; i++) {
		  if (selObj.options[i].text.toLowerCase() == txtObj.value.toLowerCase()) {
		    selObj.options.selectedIndex = i;
		    txtObj.value = selObj.options[i].text;
		    foundView = true;
		    break;
		  }
		}

		// Add the new view to the drop down if it does not already exist
		if (!foundView) {
		  selObj.options[selObj.options.length] = new Option(txtObj.value,txtObj.value,'',false);
		  selObj.options.selectedIndex = selObj.options.length - 1;
		}

		document.forms[0].save.value = "Y";
		document.forms[0].submit();
	}
	if(ele.name == "chg_view") {
		document.forms[0].change.value = "Y";
		document.forms[0].submit();
	}
}

function delete_view() {
	var selObj = document.getElementById("vws");
	var vue_num = selObj.options[selObj.options.selectedIndex].value;
	var num = document.forms[0].p.value;
	parent.frames["right"].location = "ibex5b.mpex?p=" + num + "&w=S&d="+vue_num;
	parent.frames["left"].location = "ibex4c.mpex?p=" + num;
}

function change_view()	{
	var selObj = document.getElementById("vws");
	vue_num = selObj.options[selObj.options.selectedIndex].value;
	var num = document.forms[0].p.value;
	parent.frames["left"].location = "ibex4c.mpex?p=" + num + "&vws="+vue_num;
	parent.frames["right"].location = "ibex5b.mpex?p=" + num + "&w=S&v="+vue_num;
}

function clearText(ele)	{
	ele.value = '';
}

function print_to(url_val) {
	var printer_obj = document.getElementById('prn_sel');
	printer_num = printer_obj.options[printer_obj.options.selectedIndex].value;
	var data_obj = document.getElementById('w2');
	printer_cont = data_obj.options[data_obj.options.selectedIndex].value;
	window.location.href=url_val+"&w2="+printer_cont+"&print_to="+printer_num;
}

var link_fire = false;
function accordian(img,divid){
  if(link_fire == true){
    link_fire = false;
    return(false);
  }
  var obj = document.getElementById(divid);
  if (!obj) {
    divid = divid.replace('acc_','');
    obj = document.getElementById(divid);
  }
  if (!obj) { return }
  var imgflip='down.gif';
  var imgcheck=new RegExp('down.gif$');
  var shrink = imgcheck.test(img.src);

  if(shrink==false){
    obj.style.display = 'block';
    img.src = '/rmi/images/down.gif';
    adjustSignHeight(obj);
  } else {
    obj.style.display = 'none';
    img.src = '/rmi/images/up.gif';
  }
}

function accordian_all(force) {
  var img = document.getElementById('acc_all');
  var shrink;
  if (force == undefined) {
    var imgcheck=new RegExp('button_collapse_all.gif$');
    shrink = (imgcheck.test(img.src));
  } else {
    shrink = force;
  }
  img.src = "/rmi/images/button_" + (shrink ? 'expand' : 'collapse') + '_all.gif';

  if(shrink) {
    img.title = 'Collapse All';
    var chk = new RegExp('up.gif$');
  } else {
    img.title = 'Expand All';
    var chk = new RegExp('down.gif$');
  }
  list = document.getElementsByName('Img');
  for(i=0; i<list.length; i++) {
    imgId = list[i].id;
    divId = imgId.replace('Img','');
    if(chk.test(list[i].src)==true) {
      accordian(document.getElementById(imgId),divId);
    }
  }
}

function scrollto(anchor_name) {
  var anchor = document.getElementsByName(anchor_name).item(0);
  if (anchor) {
    jQuery(window).scrollTop(anchor.offsetTop);
  }
}

function sizeFrames(backToDefault) {
  if (!parent.frames[0].defaultSize) {
    parent.frames[0].defaultSize = window.parent.document.getElementById('innerframeset').cols;
  }
  if (backToDefault) {
    window.parent.document.getElementById('innerframeset').cols = parent.frames[0].defaultSize;
  } else {
    window.parent.document.getElementById('innerframeset').cols = '5%,*';
  }
}

function goto_url(row) {
  var rowValue = row.value ? row.value : row.getAttribute('value');
  var select_opt = "";
  var loadFrame = 'right';

  if(rowValue == "G" || rowValue == "GG" || rowValue == "sd" || rowValue == "V") {
    select_prog = "ibex5a.mpex";
  } else if (rowValue == "q" || rowValue == "d") {
    if(rowValue == "q") {
      select_opt = "&e=y";
    }
    select_prog = "ibex1m.ibx";
  } else if (rowValue == "B") {
    select_opt = "&n=1";
    select_prog = "ibex4h.mpex";
  } else if (rowValue == "sc") {
    select_prog = "ibex1m.ibx";
    select_opt = "&w=s";
  } else if (rowValue == "S" || rowValue == "x") {
    select_prog = "ibex5b.mpex";
    if (rowValue == "S" && /\S/.test(curView)) {
      select_opt = '&v=' + curView;
    }
  } else if (rowValue == "r" || rowValue == "f") {
    loadFrame = 'left';
    select_prog = "ibex4c.mpex";
    if (rowValue == "f") {
      select_opt = "&f=f";
    }
  } else if (rowValue == "dm") {
    select_prog = "pcng.ibx";
    select_opt = "&bootstrap=D&menu=chart#message-center";
  } else {
    return pp(currentPatient['IBEX']);
  }

  var loc = select_prog + '?p=' + currentPatient['IBEX'] + '&w=' + rowValue + select_opt;
  parent.frames[loadFrame].location = loc;
}
