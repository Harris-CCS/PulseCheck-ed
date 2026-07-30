/*
 * functions that provide pop-up browser windows to display drug interactions and warnings
 *
 */

var cmn = "toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,alwaysRaised=yes,";

function PopUpInt(ibex,intlist){
  newWindow=window.open("","ibex74",cmn+"resizable=yes,height=700,width=550");
  newWindow.document.writeln("<html><head></head><body onload=document.forms[0].submit();>");
  newWindow.document.writeln("<form method=post action=ibex74.ibx>");
  newWindow.document.writeln("<input type=hidden name=p value=" + ibex + ">");
  newWindow.document.writeln("<input type=hidden name=id value=\"" + intlist + "\">");
  newWindow.document.writeln("<input type=hidden name=pi value=y>");
  newWindow.document.writeln("</form></body></html>");
  newWindow.document.close();
  newWindow.focus();
}

function displayDoseIntWarn(link) {
  var $link = jQuery(link);

  var multum = $link.attr("multum");
  var doseProg = $link.attr("dosingProg")
  var doseUrl;
  if ( !/ibex7d/i.test(doseProg) ) {
    doseProg = "ibex5u.ibx";
    doseUrl = doseProg + "?p=" + currentPatient["IBEX"] + "&m=" + multum;
  } else {
    doseUrl = doseProg + "?method=GetDoseMonograph&TermTypeID=" + termTypeID + "&TermID=" + multum;
  }
  doseProg = doseProg.replace(/\..*$/,"");

  var monographWindow = window.open("", "", cmn + "resizable=yes,height=550,width=850,left=15,top=15");
  if (monographWindow) {    
    var htm = '<html><head><title></title><link href="stylesheet/master.css" rel="stylesheet" type="text/css">'
            + '<link href="display01.css" rel="stylesheet" type="text/css">'
            + '<link href="display02.css" rel="stylesheet" type="text/css"></head><body>';
    htm += '<div><span class="tab"><a href="#" class="tab tabbed_link2" rel="' + doseUrl + '">Dosing Information</a></span>';
    
    var intIds = [];
    $link.closest('tr').find('input[name="pid"]').each(function(){intIds.push(this.value)});
    if (intIds.length) {
      htm += '<span class="tab"><a class="tab tabbed_link2" href=#" rel="ibex74.ibx?pi=1&id=' + intIds.join('!') + '">Interactions</a></span>';
    }
    
    var ndc = jQuery('#hidden_ndc' + $link.attr('drugId')).val();
    if (ndc) {
      htm += '<span class="tab"><a class="tab tabbed_link2" href="#" rel="ibex75.ibx?n=' + ndc + '">Warnings/Side Effects</a></span>';
    }
    htm += '</div><iframe style="width:800;height:475;" name="diw" src="' + doseUrl + '"></iframe>';
    htm += "</body></html>";
    monographWindow.document.write(htm);

    jQuery('body', monographWindow.document)
      .on('click', 'a.tabbed_link2', function() {
        var $this = jQuery(this);
        jQuery('iframe[name="diw"]', monographWindow.document).attr('src', $this.attr('rel'));
        updateTabDisplay($this, monographWindow.document);
      });
    jQuery('span.tab:first', monographWindow.document).find('a').click();
  }
  if (!_attachedUnload) {
    eventAttach(window, 'unload', function() { monographWindow.close(); })
    _attachedUnload = true;
  }
  monographWindow.focus(); // Make sure window is raised to the front
  setTimeout(function(){ monographWindow.document.title = monographWindow.frames[0].document.title; }, 1000);
}

function updateTabDisplay($newTab, winDoc) {
  var selectedTabClasses = 'tab_select macro_Tabselect';
  var nonSelectedAClasses = 'tab tabbed_link2';
  jQuery('span.tab_select', winDoc)
    .removeClass(selectedTabClasses)
    .css('margin-bottom', '0px')
    .find('a')
      .addClass(nonSelectedAClasses)
      .css('color', 'black');

  $newTab
    .removeClass(nonSelectedAClasses)
      .css({
        color: 'white',
        'text-decoration' : 'none'
      })
    .parent()
      .addClass(selectedTabClasses)
      .css('margin-bottom', '1px');
}

function drugdet(cl,cat,drug,name){
  var ut = "ibex1u.ibx?l=" + cl + "&c=" + cat + "&d=" + drug + "&name=" + escape(name).replace('+', '%2B');
  newWindow = window.open(ut,"ibex1u",cmn+"resizable=no,height=400,width=550");
}

function drugwarn(drug) {
	var urltxt = "ibex75.ibx?n=" + drug;
	newWindow=window.open(urltxt, "ibex75", cmn+"resizable=no,height=400,width=550");
}

