var templatesPane;
var partsPane;
var templates = [{id:0,type:'root',name:'Chart Types',expandable:true,clickable:false}];
var partColumns = [
  {'title':'Name','className':'selection_name','field':'name'},
  {'title':'Date Modified','className':'selection_date','field':'modification_date'},
  {'title':'Type','className':'selection_trv','field':'trv'}
];
var trackChanges = {};

if (typeof jQuery == 'undefined' && parent) {
  jQuery = parent.jQuery;
}

// Function: loadPanes
// Purpose:  initialize the panes for part admin tab
function loadPanes() {
  configurePanes('TBuilderBody', false);

  templatesPane = new Pane('Templates');
  templatesPane.render(true);
  var rootElement = drawTemplate(templates);
  templatesPane.addContent(rootElement);
  toggleExpand.call(document.getElementById('expander_root_0'));

  partsPane = new Pane('Parts');
  partsPane.render(true, true);
  partsPane.addHeader(drawPartsColumns());
}

// Function: drawTemplate
// Purpose:  draw template folder tree for left pane
// Params:   template: array of object containing id,type,name,expandable
// Returns:  DOM element
function drawTemplate(template) {
  var rows = renderObject({tag:'div',attribs:{className:'rows'}});
  for (var i=0; i<template.length; i++) {
    var row = renderObject({tag:'div',attribs:{id:'row_'+template[i].type+'_'+template[i].id,className:'row','data-element':template[i]}});
    var title = renderObject({tag:'div',attribs:{className:'title'}});
    row.appendChild(title);

    var expander = {id:'expander_'+template[i].type+'_'+template[i].id,className:'Expander '};
    if (!template[i].expandable) {
      expander.className += 'none';
    }
    else if (!template[i].showElements || typeof template[i].elements == 'undefined') {
      expander.onclick = toggleExpand;
      expander.className += 'collapsed';
    }
    else {
      expander.onclick = toggleExpand;
      expander.className += 'expanded';
      row.appendChild(drawTemplate(template[i].elements));
    }
    title.appendChild(renderObject({tag:'span',attribs:expander}));

    var label = {
      id:'label_'+template[i].type+'_'+template[i].id,
      className:'Label '+template[i].type+'_title',
      title:template[i].name,
      innerHTML:template[i].name
    };
    if (template[i].clickable) {
      label.className += ' link';
      label.onclick = loadParts;
    }
    title.appendChild(renderObject({tag:'div',attribs:label}));
    rows.appendChild(row);
  }
  return rows;
}

// Function: toggleExpand
// Purpose:  hide or show the child rows
// Context:  this: expander DOM element
function toggleExpand() {
  var expander = this;
  var row = expander.parentNode.parentNode;
  var element = jQuery(row).data('element');
  if (typeof element.elements != 'undefined') {
    element.showElements = !element.showElements;
    expander.className = 'Expander ';
    expander.className += element.showElements ? 'expanded' : 'collapsed';
    for (var i=0; i<row.children.length; i++) {
      if (row.children[i].className.match('rows')) {
        row.children[i].style.display = element.showElements ? 'block' : 'none';
      }
    }
  }
  else if (!expander.className.match('loading')) {
    expander.className = 'Expander loading';
    var queryString = 'action=expand&type='+element.type+'&id='+element.id;
    if (location.search.match('x=x')) {
      queryString += '&x=x';
    }
    sendRequest('tbuilder.ibx', {
      'content' : queryString,
      'method'  : 'POST',
      'type'    :'json',
      'handler' :addElements
    });
  }
  return;
}

// Function: addElements
// Purpose:  append new elements from AJAX call
// Params:   element: json object of element to append
function addElements(element) {
  var row = document.getElementById('row_'+element.type+'_'+element.id);
  if (row) {
    var rowElement = jQuery(row).data('element');
    rowElement.showElements = true;
    rowElement.elements = element.elements;
    row.appendChild(drawTemplate(element.elements));
    var expander = document.getElementById('expander_'+element.type+'_'+element.id);
    expander.className = 'Expander expanded';
  }
}

// Function: loadParts
// Purpose:  send AJAX request to load part selection in the parts pane
// Context:  this: label DOM element
function loadParts() {
  var label = this;
  var row = label.parentNode.parentNode;
  var element = jQuery(row).data('element');

  var queryString = 'action=selection';
  if (location.search.match('x=x')) {
    queryString += '&x=x';
  }
  var elementRow = row;
  while (elementRow.className.match('row')) {
    var rowElement = jQuery(elementRow).data('element');
    queryString += '&'+rowElement.type+'_id='+rowElement.id+'&'+rowElement.type+'_name='+rowElement.name;
    elementRow = elementRow.parentNode.parentNode;
  }

  notifyChanges(function(){
    partsPane.startLoading();
    sendRequest('tbuilder.ibx', {
      'content' : queryString,
      'method'  : 'POST',
      'type'    : 'json',
      'handler' : addParts
    });
  });
  return;
}

// Function: addParts
// Purpose:  display part selection in parts pane
// Params:   data: json object of data to append
function addParts(data) {
  partsPane.setTitle(data.path);
  partsPane.clearContent();

  for (var i=0; i<data.sections.length; i++) {
    drawSelector(data.sections[i]);
  }
  partsPane.stopLoading();
}

// Function: drawSelector
// Purpose:  draw a section in the parts pane
// Params:   section: object of data to draw
// Returns:  selector DOM element
function drawSelector(section) {
  var template = document.getElementById('selector_template_'+section.template_id);
  if (!template) {
    var doctype = document.getElementById('selector_doctype_'+section.doctype_id);
    if (!doctype) {
      doctype = renderObject({tag:'div',
        attribs:{id:'selector_doctype_'+section.doctype_id,className:'selector_doctype'},
        children:[
          {tag:'div',attribs:{className:'doctype_title',innerHTML:section.doctype_name}}
        ]
      });
      partsPane.addContent(doctype);
    }
    template = renderObject({tag:'div',
      attribs:{id:'selector_template_'+section.template_id,className:'selector_template'},
      children:[
        {tag:'div',attribs:{className:'template_title',innerHTML:section.template_name}}
      ]
    });
    doctype.appendChild(template);
  }

  var selector = renderObject({tag:'div',
    attribs:{id:'selector_section_'+section.section_id,className:'selector_section',sectionData:section},
    children:[
      {tag:'span',attribs:{
        id:'selector_title_'+section.section_id,
        className:'selector_title',
        title:section.section_name,
        innerHTML:section.section_name}
      },
      {tag:'span',attribs:{
        id:'selector_level2_'+section.section_id,
        className:'selector_level2 link',
        innerHTML:'Level II : '+(section.lvl ? section.lvl : '(none)'),
        title:'Click to edit',
        sectionId:section.section_id,
        onclick:editLevel2}
      }
    ]
  });
  template.appendChild(selector);

  selector.appendChild(drawPartSelector(section));

  return selector;
}

// Function: drawPartSelector
// Purpose:  draw part selector
// Params:   section: object of section (will draw element named in part_field)
// Returns:  parts DOM element
function drawPartSelector(section) {
  var partTitle = section.part_title;
  var sectionId = section.part_field+'_'+section.section_id;

  var parts = renderObject({tag:'div',
    attribs:{id:'selector_parts_'+sectionId,className:'selector_parts'},
    children:[
      {tag:'div',
        attribs:{className:'selector_parts_title'},
        children:[
          {tag:'span',attribs:{className:'selector_parts_type',innerHTML:'Select '+partTitle}},
          {tag:'span',attribs:{className:'selector_parts_clear link',innerHTML:'Clear',onclick:markChanged,sectionId:sectionId}},
          {tag:'span',attribs:{className:'selector_parts_revert link',innerHTML:'Revert',onclick:revertChange,sectionId:sectionId}}
        ]
      }
    ]
  });

  for (var i=0; i<section.parts.length; i++) {
    var partId = section.parts[i].id ? section.parts[i].id.toString() : '0';
    if (section.parts[i].selected) {
      parts.setAttribute('partId',partId);
    }
    var elementId = section.part_field+'_'+partId;
    var part = renderObject({tag:'div',
      attribs:{
        id:'selection_part_'+elementId,
        className:'selection_part'
      },
      children:[
        {tag:'input',attribs:{
          type:'radio',
          id:'selection_radio_'+elementId,
          name:'selection_radio_'+sectionId,
          className:'selection_radio',
          value:partId,
          onclick:markChanged,
          sectionId:sectionId,
          checked:section.parts[i].selected}
        }
      ]
    });

    for (var j=0; j<partColumns.length; j++) {
      var column = renderObject({tag:'span',attribs:{
        id:partColumns[j].className+'_'+elementId,
        className:partColumns[j].className,
        title:section.parts[i][partColumns[j].field],
        innerHTML:section.parts[i][partColumns[j].field]}
      });
      part.appendChild(column);
    }
    parts.appendChild(part);
  }
  var entry = renderObject({tag:'div',
    attribs:{
      id:'selection_part_entry_'+sectionId,
      className:'selection_part'
    },
    children:[
      {tag:'input',attribs:{
        type:'radio',
        id:'selection_radio_entry_'+sectionId,
        name:'selection_radio_'+sectionId,
        className:'selection_radio',
        value:'',
        onclick:markChanged,
        sectionId:sectionId}
      },
      {tag:'input',attribs:{
        id:'selection_name_entry_'+sectionId,
        className:'selection_name',
        sectionId:sectionId,
        onfocus:selectPartEntry}
      }
    ]
  });
  parts.appendChild(entry);

  return parts;
}

// Function: selectPartEntry
// Purpose:  open part selection popup
function selectPartEntry() {
  var sectionId = this.getAttribute('sectionId');
  var radio = document.getElementById('selection_radio_entry_'+sectionId);
  var nameEntry = document.getElementById('selection_name_entry_'+sectionId);
  open_window.data.input = function(name,id){
    nameEntry.value = name;
    radio.value = id;
    radio.checked = true;
    markChanged.call(radio);
  }
  buildWindow(open_window);
  allowHighlight = true;
  document.getElementById('search_text').select();
  allowHighlight = false;
}

// Function: editLevel2
// Purpose:  add part selection for level 2
function editLevel2() {
  this.style.display = 'none';
  var sectionId = this.getAttribute('sectionId');
  var selector = document.getElementById('selector_section_'+sectionId);
  var sectionData = selector.getAttribute('sectionData');
  if (!sectionData.lvl) {
    selector.appendChild(drawPartSelector({
      section_id:sectionData.section_id,
      part_field:'lvl',
      part_title:'Level II',
      parts:[]
    }));
    return;
  }
  var queryString = 'action=selection';
  if (location.search.match('x=x')) {
    queryString += '&x=x';
  }

  for (var x in sectionData) {
    var value = sectionData[x];
    if (typeof value != 'string' && typeof value != 'number') {
      continue;
    }
    queryString += '&'+x+'='+value;
  }

  partsPane.startLoading();
  sendRequest('tbuilder.ibx', {
    'content' : queryString,
    'method'  : 'POST',
    'type'    : 'json',
    'handler' : addLevel2
  });
  return;
}

// Function: addLevel2
// Purpose:  add level 2 selection
// Params:   data: json object of data to add
function addLevel2(data) {
  for (var i=0; i<data.sections.length; i++) {
    var selector = document.getElementById('selector_section_'+data.sections[i].section_id);
    selector.appendChild(drawPartSelector(data.sections[i]));
  }
  partsPane.stopLoading();
}

// Function: drawPartsColumns
// Purpose:  draw column headers for parts pane
// Returns:  header row DOM element
function drawPartsColumns() {
  var columns = renderObject({tag:'div',attribs:{id:'parts_columns',className:'parts_columns'},
    children:[
      {tag:'span',attribs:{className:'selection_spacer'}}
    ]
  });

  for (var i=0; i<partColumns.length; i++) {
    var column = renderObject({tag:'span',attribs:{className:'parts_column_title '+partColumns[i].className,innerHTML:partColumns[i].title}});
    columns.appendChild(column);
  }
  return columns;
}

// Function: markChanged
// Purpose:  store changes to part selection
function markChanged() {
  var partId = typeof this.value != 'undefined' ? this.value : '';
  var sectionId = this.getAttribute('sectionId');
  var parts = document.getElementById('selector_parts_'+sectionId);
  if (!partId.match(/\d/) && this.nodeName.match('INPUT')) {
    var oldPartId = typeof trackChanges[sectionId] != 'undefined' ? trackChanges[sectionId] : parts.getAttribute('partId');
    revertChange(sectionId,oldPartId);
    selectPartEntry.call(this);
    return false;
  }
  if (!partId.match(/\d/)) {
    var radios = parts.getElementsByTagName('input');
    for (var i=0; i<radios.length; i++) {
      if (radios[i].type == 'radio') {
        radios[i].checked = false;
      }
    }
  }
  if (partId == parts.getAttribute('partId')) {
    if (typeof trackChanges[sectionId] != 'undefined') {
      delete trackChanges[sectionId];
    }
    return;
  }
  trackChanges[sectionId] = partId || '';
}

// Function: revertChange
// Purpose:  revert change to part selection
// Params:   sectionId: part_field and section id
//           partId: part id to use (optional)
function revertChange(sectionId,partId) {
  var parts;
  if (typeof sectionId != 'string') {
    parts = this.parentNode.parentNode;
    sectionId = this.getAttribute('sectionId');
  }
  else {
    parts = document.getElementById('selector_parts_'+sectionId);
  }
  if (typeof partId == 'undefined') {
    partId = parts.getAttribute('partId');
    delete trackChanges[sectionId];
  }
  var radios = parts.getElementsByTagName('input');
  for (var i=0; i<radios.length; i++) {
    if (radios[i].type == 'radio') {
      if (!partId.match(/\d/)) {
        radios[i].checked = false;
      }
      else if (radios[i].value == partId) {
        radios[i].checked = true;
      }
    }
  }
}

// Function: hasChanges
// Purpose:  check for unsaved part selection changes
// Returns:  boolean
function hasChanges() {
  var changed;
  for (var sectionId in trackChanges) {
    var partId = trackChanges[sectionId];
    if (typeof partId == 'function') {
      continue;
    }
    return true;
  }
  return false;
}

// Function: saveChanges
// Purpose:  save part selection changes
function saveChanges() {
  if (!hasChanges()) {
    return;
  }
  var riskLights = document.getElementById('risk_lights');
  var riskVendor = document.getElementById('risk_vendor');
  var queryString = 'action=publish_parts';
  if (riskLights) {
    queryString += '&risk_lights='+riskLights.value+'&risk_vendor='+riskVendor.value;
  }
  if (location.search.match('x=x')) {
    queryString += '&x=x';
  }
  for (var sectionId in trackChanges) {
    var partId = trackChanges[sectionId];
    if (typeof partId == 'function') {
      continue;
    }
    var parts = document.getElementById('selector_parts_'+sectionId);
    parts.setAttribute('partId',partId);
    var sectionData = sectionId.split('_');
    queryString += '&section_id='+sectionData[1]+'&part_field='+sectionData[0]+'&id='+partId;
  }
  trackChanges = {};
  partsPane.startLoading();
  sendRequest('tbuilder.ibx', {
    'content' : queryString,
    'method'  : 'POST',
    'type'    : 'json',
    'handler' : finishChanges
  });
}

// Function: finishChanges
// Purpose:  handle return from saveChanges
function finishChanges(errors) {
  partsPane.stopLoading();
  if (errors.length) {
    alert('Could not save the following changes:\n'+errors.join('\n'));
  }
}

// Function: revertChanges
// Purpose:  revert all part selection changes
function revertChanges() {
  if (!hasChanges()) {
    return;
  }
  for (var sectionId in trackChanges) {
    if (typeof trackChanges[sectionId] == 'function') {
      continue;
    }
    revertChange(sectionId);
  }
  trackChanges = {};
}

// Function: notifyChanges
// Purpose:  notify user of unsaved changes
// Params:   nextFunction: function to run if no changes exist
// Returns:  message
function notifyChanges(nextFunction) {
  var message;
  if (hasChanges()) {
    message = 'You have unsaved changes on the Template Admin tab.\nPlease save or revert changes before continuing.';
  }
  if (nextFunction) {
    if (message) {
      alert(message);
    }
    else {
      nextFunction();
    }
  }
  return message;
}
