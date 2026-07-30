var expcol;
var link_fire = false;

function accordian(img,divid) {
  if (link_fire == true) {
    link_fire = false;
    return(false);
  }
  if (!img && this.id && this.id.match("_head")) {
    divid = this.id.replace("_head","");
    img = document.getElementById("lst"+divid+"_img");
  }
  if (img) {
    var shrink = /down\.gif$/.test(img.src);
    img.src = "/rmi/images/" + (shrink ? "up" : "down") + ".gif";
    document.getElementById(divid).style.display = (shrink ? "none" : "block");
  }
}

function accordian_all(force) {
  var img = document.getElementById('acc_all');
  var shrink;
  if (force == undefined) {
    var imgcheck=new RegExp("button_expand_all.gif$");
    shrink = (imgcheck.test(img.src));
  } else {
    shrink = force;
  }
  img.src = "/rmi/images/button_" + (shrink ? 'collapse' : 'expand') + "_all.gif";
  if(shrink) {
    img.title = "Expand All";
    var chk = new RegExp("down.gif$");
    var etg = 0;
  } else {
    img.title = "Collapse All";
    var chk = new RegExp("up.gif$");
    var etg = 1;
  }

  list = document.getElementsByName('lst');
  for(i=0; i<list.length; i++) {
    imgId = list[i].id;
    divId = imgId.replace('_img','');
    if(chk.test(list[i].src)==true) {
      accordian(document.getElementById(imgId), divId);
    }
  }

  var res_img = document.getElementById('results_acc_all');
  if (res_img) {
    results_accordian_all();
  }
  if (expcol && (force == undefined)) {
    sendRequest('ibex1o.mpex?mode=etg&etg='+etg);
  }
}

//charting
function checkAll(ele,list) {
  var id_num = "";
  if (ele.name == "ap") {
    id_num = 2;
  } else {
    if (ele.name == "ac") {
      id_num = 3;
    }
  }
  var divid = document.getElementById('acc_' + id_num);
  var imgid = document.getElementById('acc_' + id_num + '_img');
  if(imgid) {imgid.src = "/rmi/images/up.gif";}
  if(divid) {divid.className = "SHOW Chart_show";}
  if(ele.checked == "true") {
    event.cancelBubble = true;
  }
  if(ele.name == "ap") {
    setCheckBoxes(ele);
  }
  if(list.length > 0) {
    for (var i=0; i<list.length; i++) {
      list[i].checked = ele.checked;
    }
  } else {
    list.checked = ele.checked;
  }
}

function updateGroupDisplay() {
  var $groupsImgs = jQuery('img[name=lst]');
  $groupsImgs.each(function(i) {
    var imgId = this.id;
    imgId = imgId.replace(/_img$/, '');
    var $group = jQuery('#' + imgId);
    var $groupContent = $group.children();
    var groupHasContent = false;
    $groupContent.each(function(i){
      if(!jQuery(this).hasClass('cloaked')) {
        groupHasContent = true;
        return false;
      }
    });
    if (groupHasContent) {
      jQuery(this).parent().removeClass('cloaked');
      $group.removeClass('cloaked');
    } else {
      jQuery(this).parent().addClass('cloaked');
      $group.addClass('cloaked');
    }
  });
}

//charting, macro
function frmSubmit(frmnum) {
  var frm = frmnum || 0;
  document.forms[frm].submit();
}

function initPageSearch() {
  this.value='';
  if (!this.onblur) {
    this.onblur = searchBlur;
  }
}

function resizeContent() {
  var bodyElem = document.getElementsByTagName('body').item(0);
  var contentSpan = document.getElementById('contentSpan');

  if (contentSpan) {
    var fixedContent = document.getElementById('fixed_content');
    if (fixedContent) {

    }
    // Macro grouping
    var macroDiv1 = document.getElementById('div1');
    var macroDiv2 = document.getElementById('div2');
    if (macroDiv1 && macroDiv2) {
      h = (h - 38 > 40) ? h - 38 : 40;
      macroDiv1.style.height = macroDiv2.style.height = h;
    }

    if (!bodyElem.onresize) {
      bodyElem.onresize = resizeContent;
    }
  }
}

function searchBlur() {
  if (!/\S/.test(this.value)) {
    this.value = '                         ';
  }
}

//charting
function setCheckBoxes(ele,sect,e) {
  if (!e) {
    e = window.event;
  }
  var cbxList = new Array();
  if (sect == "persons") {
    if(ele.name != "ap") {
      e.cancelBubble = true;
    }
    cbxList = new Array('ud','un','ua');
    if (ele.length > 0) {
      for(var j=0; j<ele.length; j++) {
        if (ele[j].checked) {
          ele = ele[j];
          break;
        }
      }
    }
    if (ele.name != 'u')  { cbxList.push('ap'); }
    if (ele.name != 'ap') { cbxList.push('u');  }
  }
  if (sect == "options") {
    cbxList = new Array('ms','as');
    if(ele.name != "ms" && ele.name != "as") {
      cbxList = new Array();
      var items = document.getElementsByName(ele.name);
      for(i=0; i<items.length; i++) {
        if (items[i].checked && items[i] != ele) {
          items[i].checked = false;
        }
      }
    }
  }
  for (var i=0; i<cbxList.length; i++) {
    if (ele.name != cbxList[i]) {
      var formElem = document.forms[0].elements[cbxList[i]];
      if (formElem.length > 0) {
        for(var j=0; j<formElem.length; j++) {
          formElem[j].checked = false;
        }
      } else {
        formElem.checked = false;
      }
    }
  }
}

function sizeFrames(backToDefault) {
  if (!parent.frames[0].defaultSize) {
    parent.frames[0].defaultSize = window.parent.document.getElementById('innerframeset').cols;
  }
  if (backToDefault) {
    window.parent.document.getElementById('innerframeset').cols = parent.frames[0].defaultSize;
  } else {
    window.parent.document.getElementById('innerframeset').cols = '*,5%';
  }
}

function visitCalc(calculator,value) {
  var urltxt = calculator + ".ibx?p=" + value;
  newWindow = window.open(urltxt,"lmr",'toolbar=0,location=0,status=0,menubar=no,scrollbars=no,resizable=yes,height=610,width=850,alwaysRaised=yes');
  if (newWindow) {
    newWindow.focus();
  }
}

function _lastChild(elem) {
  var pos = elem.childNodes.length - 1;
  var lastElem = elem.childNodes[pos];
  while(lastElem.innerHTML == undefined) {
    pos--;
    lastElem = elem.childNodes[pos];
  }
  return lastElem;
}

function _verticalPosition(elem) {
  var pos = parseInt(elem.offsetHeight);
  if (isMSie) {
    pos += parseInt(elem.offsetTop);
  }
  return pos;
}
