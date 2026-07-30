// Variables
var Images = new Object();
var ValueAttrs = new Object();
var WidgetType = new Object();
var Layers = new Array();
var LayerElements = new Object();
var LayerOpener = new Object();
var Units = [];
var ClinicalIds = {};
var PartNames = new Array();
var RiskLights = new Object();
var RiskAlerts = new Object();
var Patient = new Array();
var Match = new Array();
var RepublishAlert = false;
var ShowLayers = true;

var libURL = '/tlibrary.ibx';
var pButtonClass = 'picis_button size_tiny';

var indication = ['Check','CheckTrue','CheckFalse'];
var selection = ['unselected','selected','negative'];

// Load these files for tbuilder to work.
if (typeof loadJS != 'undefined') {
  loadJS('res/assets/jquery-1.11.0.min.js');
  loadCSS('/tbuilder/htdocs/main/style.css');
  loadCSS('/tbuilder/htdocs/main/popup/popup.css');
  loadJS('javascript/utilities.js');
  loadJS('tbuilder/htdocs/main/prototype.js');
  loadJS('tbuilder/htdocs/main/popup/popup.js');
  queueOnload('loadtBuilder();');
}

require(['jquery'], function($){
  $(document).ready(function(){
    $('body').on('paste', 'textarea', function(evt){
      evt.preventDefault();
      var pasted;
      if ((evt.originalEvent || evt).clipboardData){
        pasted = (evt.originalEvent || evt).clipboardData.getData('text/plain');
        document.execCommand('insertText', false, replaceSomeUtf8(pasted));
      }
      else if (window.clipboardData) {
        pasted = window.clipboardData.getData('Text');
        if (window.getSelection) {
          var textarea = $(evt.target);
          var cursorPosStart = textarea.prop('selectionStart');
          var cursorPosEnd = textarea.prop('selectionEnd');
          var v = textarea.text();
          var textBefore = v.substring(0,  cursorPosStart );
          var textAfter  = v.substring(cursorPosEnd, v.length);
          textarea.html(textBefore + replaceSomeUtf8(pasted) + textAfter);
        }
      }
    });
  });
});

function loadtBuilder() {
  var parts = document.getElementsByName('part_node');
  var pl = parts.length;
  var chart = (top != self && parent.innerframeset);

  if (chart) {
    var widest = 0;
    for (var i=0; i<pl; i++) {
      var div = parts[i];
      while (div = div.nextSibling) {
        if (div.className == 'TBuilder') {
          var width = parseInt(/\d*/.exec(div.style.width))+25;
          if (width > widest) {
            widest = width;
          }
        }
      }
    }
    if (window.frameElement.width < widest) {
      parent.innerframeset.cols = '*,'+widest;
    }
  }
  else {
    for (var i=0; i<pl; i++) {
      var td = parts[i].parentNode;
      if (td.parentNode.firstChild == td) {
        td.colSpan = 2;
      }
      if (!td.parentNode.parentNode.parentNode.width) {
        td.align = 'center';
        var div = td.getElementsByTagName('div')[0];
        if (div.className == 'TBuilder') {
          div.className = 'TBuilder Group';
        }
      }
    }
  }
  var hnodes = new Array();
  if (!chart || pl == 1) {
    var hlist = document.getElementsByName('tbuilder_hidden_elements');
    for (var x=0; x<hlist.length; x++) {
      for (var y=0; y<hlist[x].childNodes.length; y++) {
        var hnode = hlist[x].childNodes[y];
        if ((hnode.nodeName == 'INPUT' || hnode.nodeName == 'TEXTAREA') && hnode.value.match(/\S/)) {
          hnodes.push(hnode);
        }
      }
    }
  }
  else if (typeof CarryOver != 'undefined') {
    for (var i=0; i<CarryOver.length; i++) {
      if (ClinicalIds[CarryOver[i]]) {
        for (var x in ClinicalIds[CarryOver[i]]) {
          if (typeof ClinicalIds[CarryOver[i]][x] != 'function') {
            var hnode = $(x+'.h');
            if (hnode) {
              if (!hnode.value) {
                hnodes.push(hnode);
              }
              hnode.value = ClinicalIds[CarryOver[i]][x];
              hnode.setAttribute('preselected','pre');
            }
          }
        }
      }
    }
    hnodes.sort(function(a,b){return a.id > b.id});
  }
  if (hnodes.length) {
    ShowLayers = false;
    populateSuperWidgets(hnodes);
    ShowLayers = true;
  }
}

function republishAlert() {
    if (!RepublishAlert) {
        RepublishAlert = confirm('PulseCheck may be in the process of an upgrade. Please contact an administrator if this problem persists.\n\nDo you still want to continue?');
        if (RepublishAlert) {
            alert('Please check the output after charting to ensure all data has been stored properly.');
        }
    }
    return RepublishAlert;
}

function addToList(list, key, value) {
    if (typeof list[key] == 'undefined') {
        list[key] = value;
    }
    else if (list[key] instanceof Array && value instanceof Array) {
        list[key] = list[key].concat(value);
    }
    else if (list[key] instanceof Object && value instanceof Object) {
        for (var x in value) {
            list[key][x] = value[x];
        }
    }
}


// Widget functions
//  setWidget
//  toggleAll
//  hoverAll
//  toggleCheckbox
//  setText
//  setDropDown
//  setRadioButton
//  toggleSelect
//  setupCalendar
function setWidget(e) {
    if (!e) {
        e = window.event;
    }
    var node = e.srcElement || e.target;
    while (!node.className.match(/TBuilder Widget/)) {
        node = node.parentNode;
    }
    var nodeClasses = node.className.split(/ /);
    if (nodeClasses[3] == 'pepid_field') {
        clearPepidResult(node.id);
    }
    switch (nodeClasses[2]) {
        case 'CheckAll':
            toggleAll(node,e);
            break;
        case 'Checkbox':
        case 'SuperCheckbox':
            toggleCheckbox(node,e);
            break;
        case 'TextBox':
        case 'TextField':
        case 'DateCalendar':
        case 'DateTimeCalendar':
        case 'PepidResult':
            setText(node,e);
            disableFieldOnBlur(node);
            break;
        case 'DropDown':
            toggleList(node,e);
            break;
        case 'RadioGroup':
            setRadioButton(node,e);
            break;
        case 'SelectBox':
            toggleSelect(node,e);
            break;
        default:
    }
    return false;
}

function toggleAll(node,e) {
    if (typeof e != 'object' && !republishAlert()) {
        return;
    }

    var arr;
    if (node instanceof Array) {
        arr = node;
    }
    else {
        arr = node.getAttribute('checkboxes').split(',');
        if (e.type.match(/mouse/)) {
            hoverAll(arr,e.type.match(/mouseover/));
            return;
        }
    }

    var items = new Array();
    var state;
    var allSuper = true;
  for (var x=0; x<arr.length; x++) {
    var obj = $(arr[x]);
        if (!WidgetType[arr[x]].match(/Super/)) {
            allSuper = false;
        }
        if (x == 0) {
            state = obj.value || 0;
        }
        else if (state != obj.value) {
            state = 0;
        }
        items.push(obj);
  }
    ShowLayers = false;
    for (var y=0; y<items.length; y++) {
        if ((!state && items[y].value == 2) ||
            (state == 1 && !allSuper && items[y].value == 1)) {
            toggleCheckbox(items[y],-1);
        }
        else if (state || !items[y].value) {
            toggleCheckbox(items[y],1);
        }
    }
    ShowLayers = true;
}

function hoverAll(arr,show) {
    for (var i=0; i<arr.length; i++) {
        var obj = $(arr[i]);
        if (show) {
            jQuery(obj.firstChild).addClass('IndicatorHover');
        }
        else {
            jQuery(obj.firstChild).removeClass('IndicatorHover');
        }
    }
    return;
}

function toggleCheckbox(node,e) {
  var dir = e;
  if (typeof dir == 'object') {
    if (e.type == 'contextmenu') {
      dir = -1;
    }
    else {
      dir = 1;
    }
  }
  var hnode = $(node.id+'.h');
  var val = node.value || 0;

  var pre = hnode.getAttribute('preselected') || '';
  if (pre) {
    hnode.removeAttribute('preselected');
  }
  var nodeLabel = jQuery(node).find('.CheckboxLabel');
  nodeLabel.removeClass(pre+selection[val]);
  clearLayer(node.id, val);

  var max = WidgetType[node.id].match(/Super/) ? 2 : 1;
  if ((val == 0 && dir < 0) || (val == max && dir > 0)) {
    dir = max * dir * -1;
  }
  val += dir;

  if (!Images[node.id]) {
    node.firstElementChild.firstElementChild.className = indication[val];
  }
  else if (!republishAlert()) {
    return false;
  }

  nodeLabel.addClass(selection[val]);
  node.value = val;
  $(node.id+'.h').value = ValueAttrs[node.id][val];

  openLayer(Layers[node.id][val],node,e);
  setElementRiskAlert(node);
  setElementRiskLight(node.id);

  return false;
}

function setText(node,e) {
  clearTxtLayer(node);
  saveHidden(node);
  if (node.value != '') {
    openLayer(Layers[node.id][0],node,e);
  }
  setElementRiskAlert(node);
  setElementRiskLight(node.id);
}

function setDropDown(node,e) {
    if (!republishAlert()) {
        return false;
    }
  clearLayer(node.id,node.selectedIndex);
  saveHidden(node);
  openLayer(Layers[node.id][node.selectedIndex],node,e);
  setElementRiskAlert(node);
  setElementRiskLight(node.id);
}

function setRadioButton(node,e) {
  var ids = getIds(node.id);

  var hnode = $(ids.widgetId+'.h');
  var oldIndex;
  if (hnode.value) {
    for (var i=0; i<ValueAttrs[ids.widgetId].length; i++) {
      if (hnode.value == ValueAttrs[ids.widgetId][i]) {
        oldIndex = i;
        clearLayer(ids.widgetId, i);
        hnode.value = '';
        var old = $(ids.widgetId+'.'+i);
        old.value = '';
        var pre = hnode.getAttribute('preselected') || '';
        if (pre) {
          hnode.removeAttribute('preselected');
        }
        jQuery(old).removeClass(pre+'selected');
        if (!Images[ids.widgetId]) {
          old.firstElementChild.firstElementChild.className = 'Check';
        }
        else if (!republishAlert()) {
          return false;
        }
        break;
      }
    }
  }
  if (oldIndex != ids.index) {
    hnode.value = ValueAttrs[ids.widgetId][ids.index];
    node.value = 1;
        jQuery(node).addClass('selected');
        if (!Images[ids.widgetId]) {
            node.firstElementChild.firstElementChild.className = 'CheckRadio';
        }
        else if (!republishAlert()) {
            return false;
        }
    openLayer(Layers[ids.widgetId][ids.index],node,e);
  }
  setElementRiskAlert(node);
  setElementRiskLight(node.id);
}

function toggleSelect(node,e) {
  var ids = getIds(node.id);
  clearLayer(ids.widgetId,ids.index);
  hnode = $(ids.nodeId+'.h');
  if (node.value) {
    hnode.value = '';
    node.value = 0;
    var pre = hnode.getAttribute('preselected') || '';
    if (pre) {
        hnode.removeAttribute('preselected');
    }
    jQuery(node).removeClass(pre+'selected');
  }
  else {
    hnode.value = ValueAttrs[ids.widgetId][ids.index];
    node.value = 1;
    jQuery(node).addClass('selected');
    openLayer(Layers[ids.widgetId][ids.index],node,e);
  }
  setElementRiskAlert(node);
  setElementRiskLight(node.id);
}

function setupCalendar(nodeId, format, time) {
    if (typeof Calendar != 'undefined') {
        Calendar.setup({
            'inputField'  : nodeId,
            'ifFormat'    : format,
            'showsTime'   : time,
            'timeFormat'  : 24,
            'button'      : nodeId+'_date_button',
            'singleClick' : false,
            'step'        : 1,
            'onUpdate'    : function(){setWidget({srcElement:$(nodeId)})}
        });
        document.getElementById(nodeId+'_date_button').onclick();
    }
}


// Super DropDown functions
//  toggleList
//  optionMouseOver
//  optionMouseOut
//  optionClick
//  optionLayer
function toggleList(node,e) {
    var list = $(node.id+'_dropdown');
    if (list) {
        var popup = jQuery(list).data('obj');
        if (popup.opened) {
            popup.Close();
        }
        else {
            popup.AddPopup(e);
        }
        return;
    }
    var list = [];
    var elements = node.nextSibling.children;
    for (var i=0; i<elements.length; i++) {
        var item = {
            'index' : elements[i].getAttribute('index'),
            'label' : elements[i].getAttribute('label'),
            'layer' : elements[i].getAttribute('layer')
        };
        list.push(item);
    }
    addSelectableList(list,node,e);
    return;
}

function optionMouseOver(e) {
    jQuery(this).addClass('selected');
    if (!this.onmouseout) {
        this.onmouseout = optionMouseOut;
    }
}

function optionMouseOut(e) {
    jQuery(this).removeClass('selected');
}

function optionClick(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    var nodeId = this.getAttribute('nodeId');
    var index = parseInt(this.parentNode.getAttribute('index'));
    var node = $(nodeId);
    var hnode = $(nodeId+'.h');

    if (hnode && node.selectedIndex !== index) {
        clearLayer(nodeId, node.selectedIndex);
        node.selectedIndex = index;
        hnode.value = ValueAttrs[nodeId][index];
    }

    var disp = node.firstChild;
    disp.innerHTML = this.innerHTML;

    var pre = hnode.getAttribute('preselected') || '';
    if (pre) {
        hnode.removeAttribute('preselected');
    }

    jQuery(disp).removeClass(pre+'selected dropdown_layer');
    if (index) {
        jQuery(disp).addClass('selected');
    }

    optionLayer(disp);
    openLayer(Layers[node.id][node.selectedIndex],node,e);
    setElementRiskAlert(node);
    setElementRiskLight(nodeId);
}

function optionLayer(label) {
    var layers = $(label).getElementsByClassName('layer_opener');
    if (layers.length) {
        var opener = layers[0];
        opener.id = opener.getAttribute('layer');
        opener.onclick = function(e) {
            toggleLayer(this.getAttribute('nodeId'),this.getAttribute('index'),e);
        };
        if (label.scrollHeight > 18) {
            jQuery(opener).addClass('option_layer');
            jQuery(label).addClass('dropdown_layer');
        }
    }
}


// Utility functions
//  saveHidden
//  getIds
//  containsData
//  onHoverText
function saveHidden(node) {
  var hnode = $(node.id+'.h');
  if (hnode && hnode.value != node.value) {
    hnode.value = node.value;
  }
}

function getIds(hid) {
  var id = /^((.+grp_\d+(\.\w+_\d+)*)\.wgt_\d+)(\.\d+)?(\.(pepid::\w+)::\w+(\.u)?)?(\.h)?(\.\w+)?$/.exec(hid);
  var list = {
    "nodeId"   : id[1],
    "layerId"  : id[2],
    "isLayer"  : (id[3])?true:false,
    "isSelect" : (id[4])?true:false,
    "index"    : (id[4])?parseInt(id[4].replace(/\./,'')):'',
    "isHidden" : (id[8])?true:false,
    "widgetId" : id[1],
    "pepidId"  : id[6]
  };
    list.nodeId += id[4] || '';
    list.nodeId += id[5] || '';
  return list;
}

function containsData(widget,index) {
  var data = false;
  if (WidgetType[widget] == 'TBuilder::Widget::SelectBox') {
    var i = (typeof index == 'number') ? index : 0;
    var l = (typeof index == 'number') ? index+1 : ValueAttrs[widget].length;
    for (i; i<l; i++) {
      if ($(widget+'.'+i+'.h').value) {
        data = true;
        break;
      }
    }
  }
  else if (WidgetType[widget] == 'TBuilder::Widget::RadioGroup' && typeof index == 'number') {
    if ($(widget+'.h').value == ValueAttrs[widget][index]) {
      data = true;
    }
  }
  else {
    var o = $(widget+'.h') || $(widget);
    if (o && o.value) {
      data = true;
    }
  }
  return data;
}

function onHoverText(elem,text) {
  var oldText = window.status;
  window.status = text;
  elem.onmouseout = new Function('window.status="'+oldText+'";');
}


// Layer functions
//  findPos
//  toggleLayer
//  createLayer
//  openLayer
//  closeLayer
//  clearTxtLayer
//  clearLayer
//  setIndicator
function findPos(obj, hardStop) {
    var place = {
        'left'        : 0,
        'top'         : 0,
        'paddingLeft' : 0,
        'paddingTop'  : 0,
        'absolute'    : false
    };
    while (obj != null && obj.id != hardStop) {
        place.left += obj.offsetLeft;
        place.top += obj.offsetTop;

        var style = obj.currentStyle || window.getComputedStyle(obj,null);
        if (style.position == 'absolute') {
            place.absolute = true;
        }
        else if (obj.nodeName == 'TD' || obj.nodeName == 'TABLE') {
            place.paddingLeft += obj.clientLeft;
            place.paddingTop += obj.clientTop;
        }

        obj = obj.offsetParent;
    }

    if (window.getComputedStyle) {
        place.paddingLeft--;
        place.paddingTop--;
    }
    else {
        place.paddingLeft++;
        place.paddingTop++;
    }
    if (!place.absolute) {
        place.left += place.paddingLeft;
        place.top += place.paddingTop;
    }

    return place;
}

function toggleLayer(id, state, e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;

    if (Layers[id][state] && (WidgetType[id].match(/(Checkbox|DropDown)$/) || containsData(id,state))) {
        // find the parent widget
        var node = e.srcElement || e.target;
        while (!node.className.match(/TBuilder/)) {
            if (node.className.match(/row/)) {
                var nodeList = $(node).getElementsByClassName('TBuilder');
                node = nodeList[0];
                break;
            }
            node = node.parentNode;
            if (node.nodeName == 'BODY') {
                return;
            }
        }
        var layer = openLayer(Layers[id][state],node,e);
        if (layer) {
            closeLayer(layer);
        }
    }
    return false;
}

function createLayer(layerId,node,e) {
    var layer = $(layerId);
    if (layer) {
        return layer;
    }
    var layer_var = window['layer_'+layerId.replace(/\./g,'_')];
    if (layer_var) {
        if (!layer_var.obj) {
            republishAlert();
            return;
        }
        if (node.className.match(/SelectBox/)) {
            node = node.parentNode;
        }

        var popup = new Popup(layerId,{
                'title'       : layer_var.title,
                'titleClass'  : layer_var.titleClass,
                'className'   : 'TBuilder',
                'width'       : '200px',
                'movable'     : true,
                'closable'    : true,
                'reusable'    : true,
                'closeOnBlur' : true,
                'parent'      : 'fixed_content',
                'position'    : {
                  my: "left top",
                  at: "right top",
                  of: node
                },
                'onClose'     : function(p){setIndicator(p.elementId);}
            }
        );
        popup.AddContent(ajaxJsonHandler(layer_var.obj));
        layer = popup.AddPopup(e);
        if (layer_var.js) {
            eval(layer_var.js);
        }
        populateLayer(layerId);
        return layer;
    }
    return;
}

function openLayer(layer,node,e) {
    if (!ShowLayers) {
        return;
    }
    if (typeof layer == 'string') {
        var layerId = layer;
        layer = $(layerId);
        if (!layer) {
            createLayer(layerId,node,e);
            return;
        }
    }
    var obj = jQuery(layer).data('obj');
    if (obj && !obj.opened) {
        obj.AddPopup(e);
        return;
    }
    return layer;
}

function closeLayer(layer) {
    if (typeof layerId == 'string') {
        var layerId = layer;
        layer = $(layerId);
    }
    var obj = jQuery(layer).data('obj');
    if (obj && obj.opened) {
        obj.Close();
        return;
    }
    return layer;
}

function clearTxtLayer(node) {
  if (node.value == '') {
    clearLayer(node.id, 0);
  }
}

function clearLayer(widgetId,opt) {
  if(typeof opt != 'undefined' && LayerElements[widgetId+'.mrk_'+opt] !=null) {
    populateLayer(widgetId+'.mrk_'+opt,true);
    setIndicator(widgetId+'.mrk_'+opt);
  }
}

function setIndicator(layerId) {
    var opener = $(LayerOpener[layerId]+'.o');
    jQuery(opener).removeClass('layer_data');

    var arr = LayerElements[layerId];
    for (var i=0; i<arr.length; i++) {
        if(containsData(arr[i])) {
            jQuery(opener).addClass('layer_data');
            return;
        }
    }
}


// Risk Light functions
//  setElementRiskLight
//  statusRiskLights
//  setAllRiskLights
function setElementRiskLight(nodeid) {
  var ids = getIds(nodeid);
  if (typeof RiskLights[ids.widgetId] == 'number') {
    setAllRiskLights(RiskLights[ids.widgetId]);
  }
}

function statusRiskLights(risk) {
  var found = 'risk_light_red';
  if (typeof RiskLights[risk] == 'object') {
    for (var i=0; i<RiskLights[risk].length; i++) {
      if (containsData(RiskLights[risk][i])) {
        found = 'risk_light_green';
      }
    }
  }
  return found;
}

function setAllRiskLights(risk, className) {
  if(typeof RiskLights[risk] == 'undefined') {
    return false;
  }
  var className = statusRiskLights(risk);
  for (var i=0; i<RiskLights[risk].length; i++) {
    var obj = $(RiskLights[risk][i]+'.rl');
    if(obj != null) {
      obj.className = className;
    }
  }
}


// Risk Alert functions
//  setElementRiskAlert
//  setRiskAlert
//  openRiskAlert
function setElementRiskAlert(e) {
  var ids = getIds(e.id);
  var risk = $(ids.widgetId+'.rf');
  if (RiskAlerts[ids.widgetId] == null || !risk) {
    return;
  }

  var mode;
  switch(WidgetType[ids.widgetId])
  {
    case 'TBuilder::Widget::TextField':
    case 'TBuilder::Widget::TextBox':
      mode = Boolean(e.value);
      break;
    case 'TBuilder::Widget::Checkbox':
    case 'TBuilder::Widget::SuperCheckbox':
    case 'TBuilder::Widget::DropDown':
      var index = (e.selectedIndex) ? e.selectedIndex : e.value;
      mode = Boolean(typeof RiskAlerts[ids.widgetId][index] == 'number');
      break;
    case 'TBuilder::Widget::SelectBox':
      if (typeof RiskAlerts[ids.widgetId][ids.index] != 'number') {
        return;
      }
    case 'TBuilder::Widget::RadioGroup':
      mode = Boolean((typeof RiskAlerts[ids.widgetId][ids.index] == 'number')&&(e.value == 1));
      break;
  }
  setRiskAlert(risk,mode);
}

function setRiskAlert(risk,turn) {
  var mode = (turn) ? 'on' : 'off';
  risk.className = pButtonClass+' risk_factor_'+mode;
}

function openRiskAlert(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    var riskElement = e.srcElement || e.target;
    while (!riskElement.getAttribute('url')) {
        riskElement = riskElement.parentNode;
    }
    window.open(riskElement.getAttribute('url'),'NewWin','resizable=yes,scrollbars=yes,width=700,height=500,status=yes,top=75,screenY=75,left=75,screenX=75');
}


// Repopulation functions
//  populateSuperWidgets
//  populateLayer
//  clearNode
//  setNode
//  getOtherText
//  otherTextarea
function populateSuperWidgets(hnodes) {
  var layers = new Object();
  for (var i=0; i<hnodes.length; i++) {
      var hnode = hnodes[i];
      var id = getIds(hnode.id);
      var value = hnode.value;
      if (getOtherText(hnode,layers)) {
          continue;
      }
      if (id.isLayer) {
          layers[LayerOpener[id.layerId]]++;
          setElementRiskLight(id.nodeId);
      }
      else {
          layers[setNode(hnode)] = 0;
      }
  }
  for (var layer in layers) {
      if (layers[layer] > 0) {
          jQuery(document.getElementById(layer+'.o')).addClass('layer_data');
      }
  }
}

function populateLayer(layer,clear) {
  var runNode = (clear)? clearNode : setNode;
  var widgets = LayerElements[layer];
  for (var i=0; i<widgets.length; i++) {
    if (WidgetType[widgets[i]] == 'TBuilder::Widget::SelectBox') {
      for (var x=0; x<ValueAttrs[widgets[i]].length; x++) {
        var hnode = $(widgets[i]+'.'+x+'.h');
        runNode(hnode);
      }
    }
    else if (WidgetType[widgets[i]]) {
      var hnode = $(widgets[i]+'.h');
      runNode(hnode);
    }
  }
}

function clearNode(hnode) {
  var id = getIds(hnode.id);

  var node = $(id.nodeId);
  if (WidgetType[id.nodeId] == 'TBuilder::Widget::RadioGroup') {
    for (var x=0; x<ValueAttrs[id.nodeId].length; x++) {
      if (hnode.value == ValueAttrs[id.nodeId][x]) {
        node = $(id.nodeId+'.'+x);
        break;
      }
    }
  }
  hnode.value = '';
  var pre = hnode.getAttribute('preselected') || '';
  if (pre) {
      hnode.removeAttribute('preselected');
  }
  if (node) {
    if (id.isSelect) {
      jQuery(node).removeClass(pre+'selected');
    }
    else if (WidgetType[id.nodeId] == 'TBuilder::Widget::DropDown') {
      node.selectedIndex = 0;
      if (node.tagName != 'SELECT') {
        var disp = node.firstChild;
        disp.innerHTML = '';
        jQuery(disp).removeClass('selected');
      }
    }
    else if (WidgetType[id.nodeId] == 'TBuilder::Widget::RadioGroup' ||
                 WidgetType[id.nodeId] == 'TBuilder::Widget::Checkbox' ||
                 WidgetType[id.nodeId] == 'TBuilder::Widget::SuperCheckbox') {
      if (Images[id.nodeId]) {
        node.style.backgroundImage = "url("+Images[id.nodeId][0]+")";
      }
      else {
        jQuery(node).removeClass(pre+'selected' + ' ' + pre+'negative');
        node.firstElementChild.firstElementChild.className = '';
      }
    }

    node.value = '';
    setElementRiskAlert(node);
  }
  setElementRiskLight(id.widgetId);
}

function setNode(hnode) {
  setElementRiskLight(hnode.id);
  if (hnode.value == '') {
    return;
  }
  var id = getIds(hnode.id);
  var node;

    var pre = hnode.getAttribute('preselected') || '';
  if (id.isSelect) {
    node = $(id.nodeId);
    node.value = 1;
        jQuery(node).addClass(pre+'selected');
  }
  else if (ValueAttrs[id.nodeId]) {
    var widgetType = WidgetType[id.nodeId];
    if (widgetType == 'TBuilder::Widget::Title' ||
      widgetType == 'TBuilder::Widget::SubTitle') {
      return;
    }
    var L = ValueAttrs[id.nodeId].length;
    for (var x=0; x<L; x++) {
      if (hnode.value == ValueAttrs[id.nodeId][x]) {
        if (widgetType == 'TBuilder::Widget::RadioGroup') {
          node = $(id.nodeId+'.'+x);
          node.value = 1;
          jQuery(node).addClass(pre+'selected');
          if (!Images[id.nodeId]) {
              node.firstElementChild.firstElementChild.className = 'CheckRadio';
          }
          id.nodeId += '.'+x;
        }
        else if (widgetType == 'TBuilder::Widget::DropDown') {
          node = $(id.nodeId);
          node.selectedIndex = x;
          if (node.tagName != 'SELECT') {
              var disp = node.firstChild;
              var option = $(id.nodeId+'.list').children[x];
              disp.innerHTML = option.getAttribute('label');
              jQuery(disp).addClass(pre+'selected');
              if (option.getAttribute('layer')) {
                  var opener = document.createElement('span');
                  opener.className = 'layer_opener';
                  opener.setAttribute('layer', option.getAttribute('layer'));
                  opener.setAttribute('index', option.getAttribute('index'));
                  opener.setAttribute('nodeId', id.nodeId);
                  disp.appendChild(opener);
              }
              optionLayer(disp);
          }
          id.nodeId += '.'+x;
        }
        else if (widgetType == 'TBuilder::Widget::Checkbox' || widgetType == 'TBuilder::Widget::SuperCheckbox') {
          node = $(id.nodeId);
          node.value = x;
          jQuery(node).find('.CheckboxLabel').addClass(pre+selection[x]);
          if (!Images[id.nodeId]) {
              node.firstElementChild.firstElementChild.className = indication[x];
          }
        }
        break;
      }
    }
  }
  else {
    node = $(id.nodeId);
    node.value = hnode.value;
  }
  if (node) {
    setElementRiskAlert(node);
  }
  return id.nodeId;
}

function getOtherText(hnode,layers) {
  if (!hnode.value.match(/\S/)) {
    return;
  }
  var id = getIds(hnode.id);
    if (!id.isLayer || typeof layers[LayerOpener[id.layerId]] != 'undefined') {
        if (!ValueAttrs[id.widgetId]) {
            return;
        }
        var vl;
        var i = 0;
        if (id.isSelect) {
            i = id.index;
            vl = i+1;
        }
        else {
            vl = ValueAttrs[id.widgetId].length;
        }
        for (i; i<vl; i++) {
            if (hnode.value == ValueAttrs[id.widgetId][i]) {
                return;
            }
        }
    }
    var value = hnode.value.replace(/\^.*$/,'');
    hnode.value = '';

    var textarea = otherTextarea(hnode);
    textarea.innerHTML = textarea.innerHTML.replace(/\.$/,', ') + value + '.';
  return value;
}

function otherTextarea(hnode) {
  var oldTable = hnode.parentNode;
  var row;
  var section = 'NOTES';
  while (oldTable.nodeName != 'TABLE') {
    if (oldTable.nodeName == 'TR') {
      row = oldTable;
      var list = row.getElementsByTagName('input');
      if (list.length > 0 && list[0].value) {
        section = list[0].value;
      }
    }
    oldTable = oldTable.parentNode;
  }
  var textarea;
  if (oldTable.nextSibling != null) {
    var textareas = oldTable.nextSibling.getElementsByTagName('textarea');
        if (textareas.length) {
            textarea = textareas[0];
        }
  }
  if (!textarea || textarea.id != section) {
    var newRow;
    if (oldTable.parentNode.nodeName == 'TD') {
      var newTable = document.createElement('table');
      newTable.className = 'client_template';
      newRow = newTable.insertRow(0);
      oldTable.parentNode.insertBefore(newTable, oldTable.nextSibling);
    }
    else {
      newRow = document.createElement('tr');
      row.parentNode.insertBefore(newRow, row.nextSibling);
    }
    newRow.className = 'template_row';
    var titleCell = newRow.insertCell(0);
    titleCell.className = 'rowlabel';
    titleCell.innerHTML = 'Other<BR>'+section;
    var textCell = newRow.insertCell(1);
    textCell.className = 'normal';
    textarea = document.createElement('textarea');
    textarea.name = '^U';
    textarea.id = section;
    textarea.rows = 4;
    textarea.cols = 60;
    textCell.appendChild(textarea);
  }
    return textarea;
}

// Library functions
//  openLibrary
//  addSelectableList
//  libraryClick
//  storeToLibrary
//  removeFromLibrary
//  getQueryVariable
//  onMouseDown
//  onMouseUp
//  removeLastClassName
//  errorHandler
function openLibrary(fieldId) {
  var div = jQuery('#' + fieldId+'_library');
  if (div.length) {
    if (!div.data('obj')) {
      jQuery(div).remove();
    }
    else {
      div.data('obj').Close();
      return;
    }
  }

  new Ajax.Request(libURL, {
    'method'    : 'post',
    'postBody'  : 'action=find&name='+fieldId+'&nct_num='+getQueryVariable('n'),
    'onSuccess' : addSelectableList
  });
}

function addSelectableList(list, node, e) {
  var type = 'dropdown';
  if (!node) {
    var data = eval('('+list.responseText+')');
    node = $(data.node);
    list = data.list;
    type = 'library';
  }

  var nodeXY = findPos(node,'fixed_content');
  var parentPopup = 'fixed_content';
  if (node.className.match(/TBuilder/)) {
    var ids = getIds(node.id);
    if (ids.isLayer) {
      parentPopup = jQuery(document.getElementById(ids.layerId)).data('obj');
    }
  }

  var listOptions = {
    'width'       : node.offsetWidth-2,
    'placeX'      : nodeXY.left,
    'placeY'      : nodeXY.top+node.offsetHeight,
    'parent'      : parentPopup,
    'closeOnBlur' : true,
    'position'    : {my: "left top", at: "left bottom", of: jQuery(node), collision: "none"}
  };
  if (type == 'library') {
    listOptions.height = '150px';
  }

  var listPopup = new Popup(node.id+'_'+type, listOptions);

  var table = document.createElement('table');
  table.className = 'list_popup';

  for (var i=0; i<list.length; i++) {
    var row = table.insertRow(-1);
    row.style.padding = '0px';
    row.style.border = '0px';
    row.style.margin = '0px';
    row.setAttribute('index', list[i].index);

    var label = row.insertCell(-1);
    label.innerHTML = list[i].label;
    label.setAttribute('nodeId',node.id);
    if (type == 'dropdown') {
      label.className = 'option';
      if (list[i].layer) {
        var layer = document.createElement('span');
        layer.className = 'layer_opener';
        layer.setAttribute('layer', list[i].layer);
        layer.setAttribute('index', list[i].index);
        layer.setAttribute('nodeId', node.id);
        label.appendChild(layer);
      }
      label.onmouseover = optionMouseOver;
      listPopup.MakeCloser(label, optionClick);
    }
    else if (type == 'library') {
      label.className = 'library_text';
      listPopup.MakeCloser(label, libraryClick);

      var remover = row.insertCell(-1);
      remover.className = 'picis_button size_small library_remove';
      remover.onclick = removeFromLibrary;
    }
  }
  listPopup.AddContent(table);
  listPopup.AddPopup(e);
  return;
}

function libraryClick(e) {
    if (!e) {
        e = window.event;
    }
    var brk = ' ';
    var nodeId = this.getAttribute('nodeId');
    var node = $(nodeId);
    if (node.nodeName == 'TEXTAREA') {
        brk = '\n';
    }
    var value = node.value;
    if (value) {
        value += brk;
    }
    //get the actual value of the innerHTML, not an escaped version of it
    //then replace <br> with ' ' or \n
    for (var i = 0; i < this.childNodes.length; i++) {
        var currentNode = this.childNodes[i];
        if (currentNode.nodeValue) {
            value += currentNode.nodeValue;
        }
        else if (currentNode.nodeName == "BR") {
            value += brk;
        }
    }
    node.value = value.replace(/\r?\n*$/,'');
    if (node.className.match(/TBuilder/)) {
        setText(node,e);
    }
}

function storeToLibrary(fieldId) {
  var field = $(fieldId);
  if(!field.value) {
    return null;
  }
  var icon = $(field.parentNode).getElementsByClassName('library_store')[0];
  if (icon) {
    jQuery(icon).addClass('library_storing');
  }
  var storeHandler = function(t) {
    if (icon) {
      jQuery(icon).removeClass('library_storing');
    }
  }

  new Ajax.Request( libURL, {
    'method'    : 'post',
    'postBody'  : 'action=store&sentence='+encodeURIComponent(field.value)+'&name='+fieldId+'&nct_num='+getQueryVariable('n'),
    'onSuccess' : storeHandler
  });
}

function removeFromLibrary(e) {
  var row = this.parentNode;
  var id = row.getAttribute('index');

  row.parentNode.deleteRow(row.rowIndex);
  new Ajax.Request( libURL, {
    'method'   : 'post',
    'postBody' : 'action=remove&id='+id
  });
}

function getQueryVariable(variable) {
  var query = window.location.search.substring(1);
  var vars = query.split('&');
  for (var i=0;i<vars.length;i++) {
    var pair = vars[i].split('=');
    if (pair[0] == variable) {
      return pair[1];
    }
  }
  return '';
}

function onMouseDown() {
    var last = removeLastClassName(this);
    jQuery(this).addClass(last+'_pressed');
}

function onMouseUp() {
    var last = removeLastClassName(this);
    jQuery(this).addClass(last.replace('_pressed',''));
}

function removeLastClassName(obj,cname) {
    var classes = obj.className.split(' ');
    var last;
    if (!cname || classes[classes.length-1] == cname) {
        last = classes.pop();
    }
    obj.className = classes.join(' ');
    return last;
}

var errorHandler = function(t) {
  alert('Error ' + t.status + ' -- ' + t.statusText);
}


// Pepid functions
//  getPepidResult
//  clearPepidResult
//  setPepidUnitField
//  setPepidFields
// Pepid variables
//  Normalize
//  Matcher
function getPepidResult(calc, result) {
  var arr = document.getElementsByClassName('pepid_field');
  var submit = [];
  var al = arr.length;
  for(var i=0; i<al; i++) {
    var value;

    var rg = new RegExp('::'+calc+'::');
    if(!arr[i].id.match(rg)) {
      continue;
    }
    if (arr[i].id.match(/\.u$/) && Units[arr[i].id]) {
      value = Units[arr[i].id][arr[i].selectedIndex];
    }
        else if(arr[i].className.match(/Checkbox/) || arr[i].className.match(/DropDown/)) {
      value = $(arr[i].id +'.h').value;
      if(!value) {
        value = ValueAttrs[arr[i].id][0];
      }
    }
    else {
      value = arr[i].value;
    }
    submit.push(arr[i].id + '=' + value);
  }
  var body = submit.join('&');

  new Ajax.Request('/tpepid.ibx', {
    method:'post',
    postBody:body,
    onSuccess: function(transport){
      var response = transport.responseText || "no response text";
      if (response.match(/Error/) || response.match(/^</)) {
        alert(response);
      } else {
        var field = $(result);
        field.value = response;
        setText(field);
      }
    },
    onFailure: function(){ alert('Connection Error: Problem occurred connecting to the server.') }
    });
}

function clearPepidResult(id) {
  var ids = getIds(id);
  var fieldId = ids.widgetId+'.'+ids.pepidId;
  var field = $(fieldId+'::result');
  field.value = '';
  setText(field);
  if (typeof ValueAttrs[fieldId+'::title'] != 'undefined') {
    $(fieldId+'::title.h').value = ValueAttrs[fieldId+'::title'][0];
  }
}

var Normalize = {
  gender: function() {
    var Gender = {};
    Gender['F'] = 'Female';
    Gender['M'] = 'Male';
    Gender['U'] = 'Unknown';

    var r = Gender[Patient['gender']];
    if(r) {
      Patient['gender'] = r;
    }
  },
  age: function() {
    var age = Patient['age'];
    var units = Patient['ageunits'];

    if(!(age&&units)) {
      Patient['age'] = null;
    }
    if (units == 'M') {
      Patient['age'] = Math.floor(age/12);
    } else if (units == 'W') {
      Patient['age'] = Math.floor(age/52);
    } else if (units == 'D') {
      Patient['age'] = Math.floor(age/365);
    }
  }
};

function setPepidUnitField(id, type) {
  var unit = {};
  unit['weight'] = 'kg';
  unit['height'] = 'cm';

  var sel = $(id+'.u');
  for(var i = 0; i < sel.options.length; i++) {
    var label = sel.options[i].text;
    if(label == unit[type]) {
      var opt = sel.options[i];
      opt.selected = true;
      jQuery(opt).addClass('imported');
      break;
    }
  }
}

function setPepidFields() {
  if(typeof TBUILDER != "undefined" && TBUILDER == true) {
    for (var norm in Normalize ) {
      eval('Normalize.' + norm + '()');
    }
    for(var field in Match) {
      if(Patient[Match[field][0]] == 0 && Match[field][0] != 'age') {
        continue;
      }
      if(Match[field][1] == 'TBuilder::Widget::TextField') {
        if(typeof Patient[Match[field][0]] != 'undefined') {
          var obj = $(field);
          obj.value = Patient[Match[field][0]];
          jQuery(obj).addClass('imported');
        }
      } else if (Match[field][1] == 'TBuilder::Widget::DropDown') {
        Matcher.create($(field), Patient[Match[field][0]]);
        Matcher.match();
      } else if (Match[field][1] == 'TBuilder::Widget::SuperCheckbox') {
      }

      if(Match[field][0] == 'weight' || Match[field][0] == 'height') {
        setPepidUnitField(field, Match[field][0]);
      }
    }
  }
}

var Matcher = {
  create: function (select, value) {
    this.select = select;
    this.value = value;
  },
  match: function () {
    var opts = this.select.options;
    if(isNaN(this.value)) {
      var reg = new RegExp('^' + this.value + '$', 'i');
      for(var i = 0; i < opts.length; i++) {
        if(opts[i].text.match(reg)) {
          opts[i].selected = true;
          jQuery(opts[i]).addClass('imported');
          return true;
        }
      }
    } else {
      var exp = /(\d+|\W+|\w+)/g;
      var oper={};
      oper['younger than'] = '<';
      oper['older than'] = '>';
      oper['<']='<';
      oper['>']='>';

      for(var i = 0; i < opts.length; i++) {
        var result;
        var selected;
        var nums = [];
        var words = [];
        while(result = exp.exec(opts[i].text)) {
          if(result[1].match(/ +/)) {
            continue;
          } else if(!isNaN(result[1])) {
            nums.push(result[1]);
          } else {
            words.push(result[1]);
          }
        }
        if (nums.length == 2) {
          selected = eval('if('+this.value+'>='+nums[0]+'&&'+this.value+'<='+nums[1]+'){true;}else{false;}');
        } else {
          if(typeof oper[words.join(" ")] != 'undefined') {
            selected = eval('if('+this.value+oper[words.join(" ")]+nums[0]+'){true;}else{false;}');
          }
        }
        if (selected) {
          opts.selected = selected;
          jQuery(opts[i]).addClass('imported');
          return true;
        }
      }
    }
    return false;
  }
}
