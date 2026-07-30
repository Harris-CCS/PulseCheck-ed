// This file contains objects used for IBEX::Table
//
// Objects:
//          AjaxTable
//          AjaxTableGroup
//          AjaxTableRow
//          AjaxTableField
//          AjaxTableInput


// Object:  AjaxTable
// Purpose: Ajax table
// Methods:
//          AjaxTable
//          disableUpdate
//          getEditableRows
//          getEnterButton
//          getFilterQueryString
//          getFilterRow
//          getGroups
//          getRefreshButton
//          getRows
//          getSortQueryString
//          getTableElement
//          getTitleRow
//          getToggleButton
//          saveAll
//          selectAll
//          setRefresh
//          sort
//          submitRefresh
//          toggleGroups

loadJS('javascript/utilities.js');

// Method:  AjaxTable
// Purpose: constructor
// Params:  tableElement: HTML table DOM element
// Returns: AjaxTable object
function AjaxTable(tableElement) {
  this.elementId = tableElement.id;
  tableElement.onmouseover = null;

  this.interact = [];
  this.sortColumns = [];
  this.filterColumns = {};

  this.url = tableElement.getAttribute('url');

  this.urlRefresh = tableElement.getAttribute('urlRefresh');
  this.queryRefresh = tableElement.getAttribute('queryRefresh');

  if (tableElement.getAttribute('editable')) {
    this.queryAdd = tableElement.getAttribute('queryAdd');
    this.queryRemove = tableElement.getAttribute('queryRemove');
    this.querySave = tableElement.getAttribute('querySave');

    this.urlAdd = tableElement.getAttribute('urlAdd');
    this.urlRemove = tableElement.getAttribute('urlRemove');
    this.urlSave = tableElement.getAttribute('urlSave');

    var enterButton = this.getEnterButton();
    if (enterButton) {
      enterButton.onclick = this.saveAll;
      enterButton.tableObject = this;
    }
  }

  var toggleButton = this.getToggleButton();
  if (toggleButton) {
    toggleButton.onclick = this.toggleGroups;
    toggleButton.tableObject = this;
  }

  var refreshButton = this.getRefreshButton();
  if (refreshButton) {
    refreshButton.onclick = this.refresh;
    refreshButton.tableObject = this;
  }

  var titleRow = this.getTitleRow();
  var filterRow = this.getFilterRow();
  if (titleRow) {
    for (var i=0; i<titleRow.cells.length; i++) {
      var headerCell = titleRow.cells[i].firstChild;
      if (headerCell) {
        var fieldName = headerCell.getAttribute('fieldName');
        if (headerCell.getAttribute('sortable')) {
          headerCell.onclick = this.sort;
          headerCell.tableObject = this;
          var sortOrder = parseInt(headerCell.getAttribute('sortOrder'));
          if (sortOrder) {
            var sortRank = parseInt(headerCell.getAttribute('sortRank'));
            this.sortColumns[sortRank] = {
              'fieldName' : fieldName,
              'sortOrder' : sortOrder
            };
          }
        }
        var selectCell = headerCell.nextSibling;
        if (selectCell) {
          selectCell.onclick = this.selectAll;
          selectCell.title = 'Select All';
          selectCell.tableObject = this;
          if (parseInt(selectCell.getAttribute('interact'))) {
            this.interact.push(fieldName);
          }
        }

        if (filterRow) {
          var $filterCell = jQuery(filterRow.cells[i]);
          if ($filterCell.attr('filterable')) {
            var that = this;
            var filterSelect = new MultiSelect($filterCell.children(), true);
            this.filterColumns[fieldName] = filterSelect;
            filterSelect.setOnFocus(function(){
              that.nextRefresh = this.id;
            });
            filterSelect.setOnBlur(function(){
              var filterObject = jQuery(this).parent().data('that');
              if (that.nextRefresh == this.id) {
                if (filterObject.changed || that.filterChanged) {
                  that.refresh();
                }
              }
              else {
                that.filterChanged = filterObject.changed || that.filterChanged;
              }
            });
          }
        }
      }
    }
  }
  tableElement.tableObject = this;

  return this;
}

// Method:  disableUpdate
// Purpose: disable all editable rows buttons
// Params:  none
// Returns: none
AjaxTable.prototype.disableUpdate = function () {
  var rows = this.getEditableRows();
  for (var i=0; i<rows.length; i++) {
    rows[i].rowObject.disableUpdate();
  }
}

// Method:  getEditableRows
// Purpose: get the row DOM elements that are being edited
// Params:  none
// Returns: array of rows
AjaxTable.prototype.getEditableRows = function() {
  var rows = this.getRows();
  var editableRows = [];
  for (var i=0; i<rows.length; i++) {
    if (rows[i].rowObject && rows[i].rowObject.editing) {
      editableRows.push(rows[i]);
    }
  }
  return editableRows;
}

// Method:  getEnterButton
// Purpose: get the enter button
// Params:  none
// Returns: enter button DOM element
AjaxTable.prototype.getEnterButton = function() {
  return document.getElementById(this.elementId+'_save_all');
}

// Method:  getFilterQueryString
// Purpose: get the filter query string
// Params:  none
// Returns: filter queryString
AjaxTable.prototype.getFilterQueryString = function() {
  var queryString = '';
  for (var fieldName in this.filterColumns) {
    var $selected = this.filterColumns[fieldName].getSelectOptions(true);
    if ($selected.length) {
      queryString += '&filter_column='+fieldName;
      $selected.each(function() {
        queryString += '&filter_value='+jQuery(this).val();
      });
    }
  }
  return queryString;
}

// Method:  getFilterRow
// Purpose: get the header filter row
// Params:  none
// Returns: filter row DOM element
AjaxTable.prototype.getFilterRow = function() {
  return document.getElementById(this.elementId+'_header_filter');
}

// Method:  getGroups
// Purpose: get the tBody DOM elements
// Params:  none
// Returns: tBody DOM elements
AjaxTable.prototype.getGroups = function() {
  return this.getTableElement().tBodies;
}

// Method:  getRefreshButton
// Purpose: get the refresh button
// Params:  none
// Returns: refresh button DOM element
AjaxTable.prototype.getRefreshButton = function() {
  return document.getElementById(this.elementId+'_refresh');
}

// Method:  getRows
// Purpose: get the row DOM elements
// Params:  none
// Returns: array of rows
AjaxTable.prototype.getRows = function() {
  var groups = this.getGroups();
  var rows = [];
  for (var i=0; i<groups.length; i++) {
    var groupObject = groups[i].groupObject ? groups[i].groupObject : new AjaxTableGroup(groups[i]);
    rows = rows.concat(groupObject.getRows());
  }
  return rows;
}

// Method:  getSortQueryString
// Purpose: get the sort query string
// Params:  skip: field to skip when building the query string
// Returns: sort queryString
AjaxTable.prototype.getSortQueryString = function(skip) {
  var queryString = '';
  for (var i=0; i<this.sortColumns.length; i++) {
    if (!this.sortColumns[i])
      continue;
    var fieldName = this.sortColumns[i].fieldName;
    var sortOrder = this.sortColumns[i].sortOrder;
    if (fieldName != skip) {
      queryString += '&sort_column='+fieldName+'&sort_order='+sortOrder;
    }
  }
  return queryString;
}

// Method:  getTableElement
// Purpose: get the table DOM element
// Params:  none
// Returns: table DOM element
AjaxTable.prototype.getTableElement = function () {
  return document.getElementById(this.elementId);
}

// Method:  getTitleRow
// Purpose: get the header title row
// Params:  none
// Returns: title row DOM element
AjaxTable.prototype.getTitleRow = function() {
  return document.getElementById(this.elementId+'_header_title');
}

// Method:  getToggleButton
// Purpose: get the toggle button
// Params:  none
// Returns: toggle button DOM element
AjaxTable.prototype.getToggleButton = function() {
  return document.getElementById(this.elementId+'_group_expand');
}

// Method:  refresh
// Purpose: refresh the table
// Params:  none
// Returns: none
AjaxTable.prototype.refresh = function() {
  var tableObject = this;
  if (this.tableObject) {
    tableObject = this.tableObject;
  }
  tableObject.setRefresh(true);

  var queryString = tableObject.queryRefresh+tableObject.getFilterQueryString()+tableObject.getSortQueryString();
  tableObject.submitRequest(queryString, tableObject.urlRefresh);
}

// Method:  saveAll
// Purpose: save all rows that are being edited
// Params:  none
// Returns: none
AjaxTable.prototype.saveAll = function() {
  var tableObject = this;
  if (this.tableObject) {
    tableObject = this.tableObject;
  }

  var rows = tableObject.getRows();
  var revertRowObjects = [];
  var queryString = '';

  for (var i=0; i<rows.length; i++) {
    var rowObject = rows[i].rowObject ? rows[i].rowObject : new AjaxTableRow(rows[i]);
    if (rowObject.hasMissingFields()) {
      alert('Please fill in all required fields.');
      return;
    }
    var rowQueryString = rowObject.getQueryString();
    if (rowQueryString) {
      queryString += rowQueryString;
    }
    else if (rowObject.editing) {
      revertRowObjects.push(rowObject);
    }
  }
  for (var i=0; i<revertRowObjects.length; i++) {
    revertRowObjects[i].disableEdit();
  }
  if (!queryString) {
    return;
  }

  tableObject.disableUpdate();
  tableObject.submitRequest(tableObject.querySave+queryString, tableObject.urlSave);
}

// Method:  selectAll
// Purpose: set the checkboxes for field
// Params:  fieldName: name of column being selected
//          select: value to set checkboxes
// Returns: none
AjaxTable.prototype.selectAll = function(fieldName,select) {
  var tableObject = this;
  if (this.tableObject) {
    tableObject = this.tableObject;
    fieldName = this.getAttribute('fieldName');
    select = this.checked;
  }

  var selectAllCheckBox = document.getElementById(fieldName + '_select_all');
  selectAllCheckBox.title = select ? 'Clear All' : 'Select All';

  tableObject.toggleGroups(true);
  var groups = tableObject.getGroups();
  for (var i=0; i<groups.length; i++) {
    var groupObject = groups[i].groupObject ? groups[i].groupObject : new AjaxTableGroup(groups[i]);

    var rows = groupObject.getRows();
    for (var j=0; j<rows.length; j++) {
      var rowObject = rows[j].rowObject ? rows[j].rowObject : new AjaxTableRow(rows[j]);
      rowObject.fields[fieldName].inputObject.setValue(select);
    }
  }
}

// Method:  setRefresh
// Purpose: set the image for refresh icon
// Params:  start: boolean (true sets indicator)
// Returns: none
AjaxTable.prototype.setRefresh = function(start) {
  var refreshButton = this.getRefreshButton();
  if (refreshButton) {
    refreshButton.src = start ? '/rmi/images/progress_indicator.gif' : '/rmi/images/refresh.gif';
  }
  var enterButton = this.getEnterButton();
  if (enterButton) {
    enterButton.disabled = start;
  }
}

// Method:  sort
// Purpose: sort the table based on a column's data
// Params:  fieldName: name of column being sorted on
//          sortOrder: order used for sorting the column
// Returns: none
AjaxTable.prototype.sort = function(fieldName, sortOrder) {
  var tableObject = this;
  if (this.tableObject) {
    tableObject = this.tableObject;
    fieldName = this.getAttribute('fieldName');
    sortOrder = this.getAttribute('nextSort');
  }

  var queryString = tableObject.queryRefresh+'&sort_column='+fieldName+'&sort_order='+sortOrder;
  queryString += tableObject.getSortQueryString(fieldName) + tableObject.getFilterQueryString();
  tableObject.submitRequest(queryString, tableObject.urlRefresh);
}

// Method:  submitRequest
// Purpose: send the AJAX request and set the refresh icon
// Params:  queryString: querystring for post
//          requestUrl: url used for the request
// Returns: none
AjaxTable.prototype.submitRequest = function(queryString, requestUrl) {
  requestUrl = requestUrl || this.url;

  this.setRefresh(true);
  sendRequest(requestUrl, {'method':'POST','content':queryString});
}

// Method:  toggleGroups
// Purpose: Expand/Collapse groups or enable Grouping
// Params:  toggle: boolean to expand/collapse, nothing to enable grouping
// Returns: none
AjaxTable.prototype.toggleGroups = function(toggle) {
  var tableObject = this;
  if (this.tableObject) {
    tableObject = this.tableObject;
    toggle = parseInt(this.getAttribute('toggle'));// == 'true';
  }

  if (!toggle && tableObject.getSortQueryString()) {
    var queryString = tableObject.queryRefresh+tableObject.getFilterQueryString();
    tableObject.submitRequest(queryString, tableObject.urlRefresh);
  }
  else {
    var toggleButton = tableObject.getToggleButton();
    if (toggleButton) {
      toggleButton.setAttribute('toggle',toggle ? 0 : 1);
      toggleButton.src = toggle ? '/rmi/images/button_expand_all.gif' : '/rmi/images/button_collapse_all.gif';
      toggleButton.title = toggle ? 'Collapse All' : 'Expand All';
    }

    var groups = tableObject.getGroups();
    for (var i=0; i<groups.length; i++) {
      var groupObject = groups[i].groupObject ? groups[i].groupObject : new AjaxTableGroup(groups[i]);
      groupObject.toggle(toggle);
    }
  }
}


// Object:  AjaxTableGroup
// Purpose: Ajax table group
// Methods:
//          AjaxTableGroup
//          addMore
//          getAddMore
//          getGroupElement
//          getRows
//          getTableObject
//          getTitleRow
//          nextAddId
//          nextRowClass
//          setExpandImage
//          setTitleRow
//          toggle


// Method:  AjaxTableGroup
// Purpose: Constructor
// Params:  groupElement: HTML tbody DOM element
// Returns: AjaxTableGroup object
function AjaxTableGroup(groupElement) {
  groupElement.onmouseover = null;
  this.elementId = groupElement.id;

  this.expanded = true;
  this.grouped = false;

  if (groupElement.getAttribute('rowClasses')) {
    this.rowClasses = eval(groupElement.getAttribute('rowClasses'));
    this.newRowCount = 0;
  }

  var titleRow = groupElement.firstChild;
  if (titleRow && titleRow.id.match(/_title$/)) {
    this.expanded = false;
    this.grouped = true;
    titleRow.onclick = this.toggle;
    titleRow.groupObject = this;
  }

  var addMore = document.getElementById(this.elementId+'_add_more');
  if (addMore) {
    addMore.onclick = this.addRow;
    addMore.groupObject = this;
  }

  groupElement.groupObject = this;
}

// Method:  addRow
// Purpose: add a new empty row
// Params:  none
// Returns: none
AjaxTableGroup.prototype.addRow = function() {
  var groupObject = this;
  if (this.groupObject) {
    groupObject = this.groupObject;
  }

  var rowClass = groupObject.nextRowClass();
  var addId = groupObject.nextAddId();
  var groupId = groupObject.elementId;

  var tableObject = groupObject.getTableObject();
  var queryString = tableObject.queryAdd + '&id=' + addId + '&row_class=' + rowClass + '&group_id=' + groupId;

  tableObject.submitRequest(queryString, tableObject.urlAdd);
}

// Method:  getAddMore
// Purpose: get the add more link row
// Params:  none
// Returns: add more row DOM element
AjaxTableGroup.prototype.getAddMore = function() {
  return document.getElementById(this.elementId+'_add_more');
}

// Method:  getGroupElement
// Purpose: get the group DOM element
// Params:  none
// Returns: tBody DOM element
AjaxTableGroup.prototype.getGroupElement = function() {
  return document.getElementById(this.elementId);
}

// Method:  getRows
// Purpose: get all row dom elements excluding the title bar and add more link
// Params:  none
// Returns: array of rows
AjaxTableGroup.prototype.getRows = function() {
  var groupElement = this.getGroupElement();
  var row = groupElement.firstChild;
  if (this.grouped) {
    row = row.nextSibling;
  }
  var rows = [];
  while (row && !row.id.match(/_add_more$/)) {
    rows.push(row);
    row = row.nextSibling;
  }
  return rows;
}

// Method:  getTableObject
// Purpose: get AjaxTable object
// Params:  none
// Returns: AjaxTable object
AjaxTableGroup.prototype.getTableObject = function() {
  var tableElement = this.getGroupElement().parentNode;
  var tableObject = tableElement.tableObject ? tableElement.tableObject : new AjaxTable(tableElement);
  return tableObject;
}

// Method:  getTitleRow
// Purpose: get title row DOM element
// Params:  none
// Returns: title bar DOM element
AjaxTableGroup.prototype.getTitleRow = function() {
  return document.getElementById(this.elementId+'_title');
}

// Method:  nextAddId
// Purpose: get the next add id for empty row
// Params:  none
// Returns: id for next add empty row
AjaxTableGroup.prototype.nextAddId = function() {
  var addId = this.newRowCount++;
  return 'add_'+addId;
}

// Method:  nextRowClass
// Purpose: get the next row class for empty row
// Params:  none
// Returns: row class
AjaxTableGroup.prototype.nextRowClass = function() {
  var rowClass = this.rowClasses.shift();
  this.rowClasses.push(rowClass);
  return rowClass;
}

// Method:  setExpandImage
// Purpose: set the arrow image
// Params:  expand: true for expanded
// Returns: none
AjaxTableGroup.prototype.setExpandImage = function(expand) {
  var image = document.getElementById(this.elementId+'_image');
  if (image) {
    image.src = expand ? 'rmi/images/down.gif' : 'rmi/images/up.gif';
  }
}

// Method:  setTitleRow
// Purpose: Update the row count and display the title bar if grouped
// Params:  add: number to add
// Returns: none
AjaxTableGroup.prototype.setTitleRow = function(add) {
  var count = document.getElementById(this.elementId+'_count');
  if (count) {
    var counts = count.innerHTML.split(/[()\/]/);
    var filtered = parseInt(counts[0]) + add;
    if (counts.length > 1) {
      var total = parseInt(counts[1]) + add;
      filtered += '/'+total;
    }
    count.innerHTML = '('+filtered+')';
  }
  else if (this.grouped) {
    var show = this.getRows().length;
    this.getTitleRow().style.display = show ? '' : 'none';
    if (show) {
      this.toggle(true);
    }
  }
}

// Method:  toggle
// Purpose: expand or colapse the rows in the group
// Params:  expand: true to expand
// Returns: none
AjaxTableGroup.prototype.toggle = function(expand) {
  var groupObject = this;
  if (this.groupObject) {
    groupObject = this.groupObject;
    expand = !groupObject.expanded;
  }
  if (!groupObject.grouped) {
    return;
  }

  groupObject.expanded = expand;
  groupObject.setExpandImage(expand);

  var rows = groupObject.getRows();
  for (var i=0; i<rows.length; i++) {
    var rowObject = rows[i].rowObject ? rows[i].rowObject : new AjaxTableRow(rows[i]);
    rowObject.toggle(expand);
  }
}


// Object:  AjaxTableRow
// Purpose: Ajax table row
// Methods:
//          AjaxTableRow
//          cancel
//          disableEdit
//          disableUpdate
//          enableEdit
//          enableUpdate
//          erase
//          getGroupObject
//          getQueryString
//          getRowElement
//          getTableObject
//          hasMissingFields
//          highlightRow
//          inactivate
//          remove
//          save
//          setButtons
//          setInteraction
//          setRowClass
//          toggle
//          unhighlightRow

// Method:  AjaxTableRow
// Purpose: Constructor
// Params:  rowElement: HTML row DOM element
// Returns: AjaxTableRow object
function AjaxTableRow(rowElement) {
  rowElement.onmouseover = this.highlightRow;
  rowElement.rowObject = this;

  this.elementId = rowElement.id;
  this.editing = false;
  this.updating = false;

  this.fields = {};
  this.buttons = {};

  this.rowClass = rowElement.className;
  this.rowId = rowElement.getAttribute('rowId');
  this.tableId = rowElement.getAttribute('tableId');
  this.editable = parseInt(rowElement.getAttribute('editable'));

  for (var i=0; i<rowElement.cells.length; i++) {
    var data = rowElement.cells[i].firstChild;
    if (!data) {
      continue;
    };
    if (data.id.match(/_buttons$/)) {
      for (var j=0; j<data.childNodes.length; j++) {
        var button = data.childNodes[j];
        var type = button.getAttribute('name');
        if (type) {
          if (typeof this[type] == 'function') {
            button.onclick = this[type];
            button.rowObject = this;
          }
          this.buttons[type] = button;
        }
      }
    }
    else {
      var fieldObject = new AjaxTableField(data);
      this.fields[fieldObject.fieldName] = fieldObject;
    }
  }

  // for new empty rows
  if (rowElement.getAttribute('showInputs')) {
    this.showInputs = true;
    var setFocus = rowElement.getAttribute('setFocus');
    this.enableEdit(setFocus);
  }

  return this;
}

// Method:  cancel
// Purpose: cancel updates for the row
// Params:  none
// Returns: none
AjaxTableRow.prototype.cancel = function() {
  var rowObject = this;
  if (this.rowObject) {
    rowObject = this.rowObject;
  }
  if (rowObject.updating) {
    return;
  }

  rowObject.disableEdit();
}

// Method:  disableEdit
// Purpose: make the row uneditable
// Params:  none
// Returns: none
AjaxTableRow.prototype.disableEdit = function() {
  this.editing = false;

  for (var field in this.fields) {
    this.fields[field].disableEdit();
  }
  this.setInteraction();
  this.setButtons();
}

// Method:  disableUpdate
// Purpose: disable row's buttons
// Params:  none
// Returns: none
AjaxTableRow.prototype.disableUpdate = function() {
  this.updating = true;
}

// Method:  enableEdit
// Purpose: make the row editable
// Params:  fieldName: field to set focus on
// Returns: none
AjaxTableRow.prototype.enableEdit = function(fieldName) {
  if (!this.editable) {
    return;
  }
  this.editing = true;

  var focusObject;
  for (var field in this.fields) {
    var fieldObject = this.fields[field];
    fieldObject.enableEdit();
    if (fieldObject.fieldName == fieldName) {
      focusObject = fieldObject;
    }
  }
  if (focusObject) {
    focusObject.inputObject.setFocus();
  }
  this.setInteraction();
  this.setButtons();
}

// Method:  enableUpdate
// Purpose: enable row's buttons
// Params:  none
// Returns: none
AjaxTableRow.prototype.enableUpdate = function() {
  this.updating = false;
}

// Method:  erase
// Purpose: remove the row from the HTML table
// Params:  none
// Returns: none
AjaxTableRow.prototype.erase = function() {
  var rowElement = this.getRowElement();
  var nextRow = rowElement.nextSibling;
  var groupObject = this.getGroupObject();
  rowElement.parentNode.removeChild(rowElement);

  if (groupObject.rowClasses.length > 1) {
    if (this.rowClass != groupObject.rowClasses[0]) {
      groupObject.nextRowClass();
    }
    while (nextRow && !nextRow.id.match(/_add_more$/)) {
      var rowObject = nextRow.rowObject ? nextRow.rowObject : new AjaxTableRow(nextRow);
      rowObject.setRowClass(groupObject.nextRowClass());
      nextRow = nextRow.nextSibling;
    }
  }
  groupObject.setTitleRow(-1);
}

// Method:  getGroupObject
// Purpose: get the parent AjaxTableGroup object
// Params:  none
// Returns: AjaxTableGroup object
AjaxTableRow.prototype.getGroupObject = function () {
  var groupElement = this.getRowElement().parentNode;
  var groupObject = groupElement.groupObject ? groupElement.groupObject : new AjaxTableGroup(groupElement);
  return groupObject;
}

// Method:  getQueryString
// Purpose: get the query string for save
// Params:  none
// Returns: save queryString
AjaxTableRow.prototype.getQueryString = function() {
  var queryString = '';
  for (var field in this.fields) {
    queryString += this.fields[field].getQueryString();
  }
  if (queryString) {
    queryString = '&id='+this.rowId+'&row_class='+this.rowClass+queryString;
  }
  return queryString;
}

// Method:  getRowElement
// Purpose: get the row DOM element
// Params:  none
// Returns: row DOM element
AjaxTableRow.prototype.getRowElement = function() {
  return document.getElementById(this.elementId);
}

// Method:  getTableObject
// Purpose: get the AjaxTableObject
// Params:  none
// Returns: AjaxTable object
AjaxTableRow.prototype.getTableObject = function() {
  return this.getGroupObject().getTableObject();
}

// Method:  hasMissingFields
// Purpose: check for missing required fields
// Params:  none
// Returns: true if missing
AjaxTableRow.prototype.hasMissingFields = function() {
  if (this.editing) {
    for (var field in this.fields) {
      if (this.fields[field].missingValue()) {
        return true;
      }
    }
  }
}

// Method:  highlightRow
// Purpose: set background color for row
// Params:  none
// Returns: none
AjaxTableRow.prototype.highlightRow = function() {
  var rowObject = this;
  var rowElement = this;
  if (this.rowObject) {
    rowObject = this.rowObject;
  }
  else {
    rowElement = this.getRowElement();
  }

  if (!rowElement.onmouseout) {
    rowElement.onmouseout = rowObject.unhighlightRow;
    rowElement.setAttribute('originalColor',rowElement.style.backgroundColor);
  }
  rowElement.style.backgroundColor = '#f5e099';
}

// Method:  inactivate
// Purpose: change display to inactive
// Params:  none
// Returns: none
AjaxTableRow.prototype.inactivate = function() {
  var rowObject = this;
  var rowElement = this;
  if (this.rowObject) {
    rowObject = this.rowObject;
  }
  else {
    rowElement = this.getRowElement();
  }
  this.editable = false;
  for (var field in rowObject.fields) {
    var fieldObject = rowObject.fields[field];
    if (fieldObject.inputObject) {
      jQuery(fieldObject.inputObject.getInputElement('display')).removeClass('link');
    }
  }
  rowObject.setRowClass('data_row_inactive');

  for (var type in rowObject.buttons) {
    rowObject.buttons[type].className = 'cloaked';
  }
}

// Method:  remove
// Purpose: delete the row from the backend
// Params:  none
// Returns: none
AjaxTableRow.prototype.remove = function() {
  var rowObject = this;
  if (this.rowObject) {
    rowObject = this.rowObject;
  }
  if (rowObject.updating) {
    return;
  }

  if (rowObject.showInputs) {
    // just remove the display for unsaved rows
    rowObject.erase();
  }
  else {
    // ajax response will remove the display
    rowObject.disableUpdate();
    var tableObject = rowObject.getTableObject();
    var queryString = tableObject.queryRemove+'&id='+rowObject.rowId;
    tableObject.submitRequest(queryString, tableObject.urlRemove);
  }
}

// Method:  save
// Purpose: save the updates to the row
// Params:  none
// Returns: none
AjaxTableRow.prototype.save = function() {
  var rowObject = this;
  if (this.rowObject) {
    rowObject = this.rowObject;
  }
  if (rowObject.updating) {
    return;
  }
  if (rowObject.hasMissingFields()) {
    alert('Please fill in all required fields.');
    return;
  }

  var queryString = rowObject.getQueryString();
  if (!queryString) {
    rowObject.disableEdit();
    return;
  }

  var tableObject = rowObject.getTableObject();
  rowObject.disableUpdate();

  tableObject.submitRequest(tableObject.querySave+queryString, tableObject.urlSave);
}

// Method:  setButtons
// Purpose: update the button to show or hide
// Params:  enable: true to show buttons
// Returns: none
AjaxTableRow.prototype.setButtons = function(enable) {
  if (!enable) {
    enable = this.editing;
  }
  for (var type in this.buttons) {
    this.buttons[type].className = enable ? 'image_button' : this.buttons[type].getAttribute('display');
  }
}

// Method:  setInteraction
// Purpose: update set the row interations
// Params:  none
// Returns: none
AjaxTableRow.prototype.setInteraction = function() {
  var tableObject = this.getTableObject();
  for (var i=0; i<tableObject.interact.length; i++) {
    var fieldName = tableObject.interact[i];
    var inputObject = this.fields[fieldName].inputObject;
    if (this.editing) {
      inputObject.storeCurrent();
      inputObject.setValue(true);
    }
    else {
      inputObject.revertLast();
    }
  }
}

// Method:  setRowClass
// Purpose: set the css class name of the row
// Params:  rowClass: css class name
// Returns: none
AjaxTableRow.prototype.setRowClass = function(rowClass) {
  if (this.rowClass != rowClass) {
    this.rowClass = rowClass;
    this.getRowElement().className = rowClass;
  }
}

// Method:  toggle
// Purpose: expand or colapse the row
// Params:  expand: true to expand
// Returns: none
AjaxTableRow.prototype.toggle = function(expand) {
  this.getRowElement().style.display = expand ? '' : 'none';
}

// Method:  unhighlightRow
// Purpose: remove background color set by highlightRow
// Params:  none
// Returns: none
AjaxTableRow.prototype.unhighlightRow = function() {
  var rowElement = this;
  if (typeof rowElement.getRowElement == 'function') {
    rowElement = rowElement.getRowElement();
  }

  rowElement.style.backgroundColor = rowElement.getAttribute('originalColor');
}


// Object:  AjaxTableField
// Purpose: Ajax table field
// Methods:
//          AjaxTableField
//          disableEdit
//          edit
//          enableEdit
//          getDisplayElement
//          getQueryString
//          getRowObject
//          missingValue

// Method:  AjaxTableField
// Purpose: constructor
// Params:  fieldElement: field DOM element
// Returns: AjaxTableField object
function AjaxTableField(fieldElement) {
  this.elementId = fieldElement.id;
  this.rowId = fieldElement.getAttribute('rowId');
  this.fieldName = fieldElement.getAttribute('fieldName');
  this.fieldType = fieldElement.getAttribute('fieldType');
  this.editable = parseInt(fieldElement.getAttribute('editable'));
  this.displayId = '';

  for (var i=0; i<fieldElement.childNodes.length; i++) {
    if (fieldElement.childNodes[i].id.match(/_display$/)) {
      var display = fieldElement.childNodes[i];
      this.displayId = display.id;
      if (display.title) {
        display.title = htmlDecode(display.title);
      }
      if (this.editable) {
        display.onclick = this.edit;
        display.fieldObject = this;
      }
    }
    else if (fieldElement.childNodes[i].id.match(/_input_wrapper$/)) {
      var wrapper = fieldElement.childNodes[i];
      for (var j=0; j<wrapper.childNodes.length; j++) {
        if (wrapper.childNodes[j].id.match(/_input$/)) {
          this.inputObject = new AjaxTableInput(wrapper.childNodes[j]);
          this.inputObject.init();
        }
      }
    }
    else if (fieldElement.childNodes[i].id.match(/_input$/)) {
      this.inputObject = new AjaxTableInput(fieldElement.childNodes[i]);
      this.inputObject.init();
    }
  }
}

// Method:  disableEdit
// Purpose: make the field uneditable
// Params:  none
// Returns: none
AjaxTableField.prototype.disableEdit = function() {
  if (this.editable) {
    var displayElement = this.getDisplayElement();
    if (displayElement) {
      displayElement.style.display = '';
      this.inputObject.toggle(false);
    }
  }
}

// Method:  edit
// Purpose: make the row editable and set focus to the field's input
// Params:  none
// Returns: none
AjaxTableField.prototype.edit = function() {
  var fieldObject = this;
  if (this.fieldObject) {
    fieldObject = this.fieldObject;
  }

  var rowObject = fieldObject.getRowObject();
  rowObject.enableEdit(fieldObject.fieldName);
}

// Method:  enableEdit
// Purpose: make the field editable
// Params:  none
// Returns: none
AjaxTableField.prototype.enableEdit = function() {
  if (this.editable) {
    this.inputObject.toggle(true);
    var displayElement = this.getDisplayElement();
    if (displayElement) {
      displayElement.style.display = 'none';
      this.inputObject.setDefaultValue();
    }
  }
}

// Method:  getDisplayElement
// Purpose: get the display DOM element
// Params:  none
// Returns: display DOM element
AjaxTableField.prototype.getDisplayElement = function() {
  if (this.displayId) {
    return document.getElementById(this.displayId);
  }
}

// Method:  getQueryString
// Purpose: get the query string for save
// Params:  none
// Returns: save queryString
AjaxTableField.prototype.getQueryString = function() {
  if (this.inputObject) {
    return this.inputObject.getQueryString();
  }
  return '';
}

// Method:  getRowObject
// Purpose: get the AjaxTableRow object
// Params:  none
// Returns: AjaxTableRow object
AjaxTableField.prototype.getRowObject = function() {
  var rowElement = document.getElementById(this.rowId);
  var rowObject = rowElement.rowObject ? rowElement.rowObject : new AjaxTableRow(rowElement);
  return rowObject;
}

// Method:  missingValue
// Purpose: checks if the field does not meet the required setting
// Params:  none
// Returns: true if missing value
AjaxTableField.prototype.missingValue = function() {
  return (this.inputObject && this.inputObject.missingValue());
}


// Object:  AjaxTableInput
// Purpose: Ajax table input
// Methods:
//          AjaxTableInput
//          changed
//          displayed
//          getAllValues
//          getInputElement
//          getQueryString
//          getValue
//          init
//          missingValue
//          revertLast
//          setDefaultValue
//          setFocus
//          setRequired
//          setValue
//          storeCurrent
//          toggle
//          updateDefault
//

// Method:  AjaxTableInput
// Purpose: constructor
// Params:  input: DOM element for input
// Returns: AjaxTableInput object
function AjaxTableInput(input) {
  this.elementId = input.id;
  this.fieldType = input.getAttribute('fieldType');
  this.required = parseInt(input.getAttribute('required'));

  this.fieldNames = eval(input.getAttribute('fieldNames'));
  if (input.getAttribute('defaults')) {
    this.updateDefault(eval(input.getAttribute('defaults').replace(/&quot;/g,'"')));
  }

  if (this.fieldType == 'SuperSearch') {
    this.fieldValues = {};
  }
  input.inputObject = this;
  return this;
}

// Method:  changed
// Purpose: check if the input value has changed
// Params:  none
// Returns: true if changed
AjaxTableInput.prototype.changed = function() {
  if (this.fieldType == 'Radio') {
    return this.getInputElement().checked;
  }
  if (!this.defaults) {
    return true;
  }
  var defValue = this.defaults[0];
  var currValue = this.getValue();

  /*dates can have zeroes appended to make the result match an expected time format,
      but it's possible the default value didn't match that format, so append zeroes to check
  */
  if (this.fieldType == 'Date') {
    while (defValue.length < currValue.length) {
      defValue += "00";
    }
  }

  return defValue != currValue;
}

// Method:  displayed
// Purpose: checks if the input is displayed
// Params:  none
// Returns: true if displayed
AjaxTableInput.prototype.displayed = function() {
  var inputDisplay = this.getInputElement('wrapper') || this.getInputElement();
  return inputDisplay.style.display != 'none';
}

// Method:  getAllValues
// Purpose: get all values for input
// Params:  none
// Returns: array of values
AjaxTableInput.prototype.getAllValues = function() {
  var values = {};
  for (var i=0; i<this.fieldNames.length; i++) {
    if (typeof this.fieldNames[i] == 'object') {
      for (var e in this.fieldNames[i]) {
        var fieldName = this.fieldNames[i][e];
        values[fieldName] = this.getValue(fieldName);
      }
    }
    else {
      var fieldName = this.fieldNames[i];
      values[fieldName] = this.getValue(fieldName);
    }
  }

  return values;
}

// Method:  getInputElement
// Purpose: get the input DOM element
// Params:  postfix: value appended to the default elementId
// Returns: input DOM element
AjaxTableInput.prototype.getInputElement = function(postfix) {
  var id = this.elementId;
  if (postfix) {
    id += '_'+postfix;
  }
  return document.getElementById(id);
}

// Method:  getQueryString
// Purpose: get the query string for save
// Params:  none
// Returns: save queryString
AjaxTableInput.prototype.getQueryString = function() {
  var queryString = '';
  if (this.displayed() && this.changed()) {
    var values = this.getAllValues();
    for (var fieldName in values) {
      if (typeof values[fieldName] != 'undefined') {
        var value = values[fieldName] == null ? '' : values[fieldName];
        queryString += '&'+fieldName+'='+encodeURIComponent(value);
      }
    }
  }
  return queryString;
}

// Method:  getValue
// Purpose: get the value for the requested fieldName
// Params:  optional: fieldName
// Returns: value
AjaxTableInput.prototype.getValue = function () {
  var value;
  switch (this.fieldType) {
    case 'Date':
      value = this.getInputElement('val').value;
      //handle the date being set to only zeroes
      if (value.match(/^\d+$/) && !parseInt(value)) {
        value = '';
      }
      break;
    case 'DropDown':
      var select = this.getInputElement('select');
      if (arguments.length && arguments[0] == this.fieldNames[1]) {
        value = select.options[select.selectedIndex].text;
      }
      else {
        value = select.value;
      }
      break;
    case 'SuperSearch':
      var fieldName = arguments.length ? arguments[0] : this.fieldNames[0];
      value = this.fieldValues[fieldName];
      if (fieldName == this.fieldNames[0] && !value) {
        value = this.getInputElement('search').value;
      }
      break;
    case 'Checkbox':
    case 'Confirm':
      value = this.getInputElement().checked;
      break;
    default:
      value = this.getInputElement().value;
  }
  return value;
}

// Method:  init
// Purpose: setup for input's javascript
// Params:  none
// Returns: none
AjaxTableInput.prototype.init = function() {
  var postfix;
  if (this.fieldType == 'Date') {
    var func = 'setup'+this.elementId+'Calendar';
    if (typeof window[func] == 'function') {
      window[func]();
      window[func] = null;
    }
    postfix = 'val';
  }
  else if (this.fieldType == 'SuperSearch') {
    if (typeof InitQueryCode == 'undefined') {
      loadJS('client06.js');
    }
    postfix = 'search';
  }
  else if (this.fieldType == 'DropDown') {
    postfix = 'select';
  }
  if (this.required) {
    var inputElement = this.getInputElement(postfix);
    inputElement.onchange = this.setRequired;
    inputElement.inputObject = this;
    this.setRequired();
  }
}

// Method:  missingValue
// Purpose: check for missing required field
// Params:  none
// Returns: true if missing
AjaxTableInput.prototype.missingValue = function() {
  return (this.required && !this.getValue());
}

// Method:  revertLast
// Purpose: reverts value to the last stored value
// Params:  none
// Returns: none
AjaxTableInput.prototype.revertLast = function() {
  this.setValue(this.last[this.fieldNames[0]]);
}

// Method:  setDefaultValue
// Purpose: reset the original values
// Params:  none
// Returns: none
AjaxTableInput.prototype.setDefaultValue = function() {
  this.setValue(this.defaults);
  if (this.required) {
    this.setRequired();
  }
}

// Method:  setFocus
// Purpose: set focus on input element
// Params:  none
// Returns: none
AjaxTableInput.prototype.setFocus = function () {
  switch (this.fieldType) {
    case 'Date':
      var calpic = this.getInputElement('calpic');
      if (calpic) {
        calpic.click();
        break;
      }
      var month = document.getElementById(this.elementId+'mm');
      if (month) {
        month.focus();
      }
      break;
    case 'SuperSearch':
      this.getInputElement('search').focus();
      break;
    case 'DropDown':
      this.getInputElement('select').focus();
      break;
    default:
      this.getInputElement().focus();
  }
}

// Method:  setRequired
// Purpose: sets the input style for required field
// Params:  none
// Returns: none
AjaxTableInput.prototype.setRequired = function() {
  var inputObject = this;
  if (this.inputObject) {
    inputObject = this.inputObject;
  }

  var inputElement = inputObject.getInputElement();
  if (inputObject.missingValue()) {
    inputElement.className = 'required_border';
  }
  else {
    inputElement.className = 'required_border_hidden';
  }
}

// Method:  setValue
// Purpose: set the values for the input
// Params:  values: array of values
// Returns: none
AjaxTableInput.prototype.setValue = function(values) {
  var inputObject;
  var inputElement;

  // object method call
  if (this instanceof AjaxTableInput) {
    inputObject = this;
    inputElement = inputObject.getInputElement();
  }
  // called from SuperSearch
  else if (arguments.length > 1) {
    inputElement = Array.prototype.slice.call(arguments).pop();
    while (inputElement = inputElement.parentNode) {
      if (inputElement.inputObject) {
        inputObject = inputElement.inputObject;
        break;
      }
    }
  }

  // arguments are sent as parameters
  if (typeof values != 'object') {
    values = Array.prototype.slice.call(arguments);
  }

  switch (inputObject.fieldType) {
    case 'Date':
      setDateTimeFields(inputObject.elementId,values[0],1);
      inputObject.getInputElement('def_time').value = values[0];
      break;
    case 'DropDown':
      var selectElement = inputObject.getInputElement('select');
      if (selectElement.value != values[0]) {
        var value = values[0]
        selectElement.value = value;
        if (selectElement.value != value) {
          var option = new Option(values[1],value);
          option.style.color = 'gray';
          selectElement.add(option,0);
          selectElement.options[0].selected = true;
        }
      }
      break;
    case 'SuperSearch':
      var valueElement = inputObject.getInputElement('search');
      if (valueElement.value != values[0]) {
        valueElement.value = value;
      }
      for (var i=0; i<inputObject.fieldNames.length; i++) {
        if (typeof inputObject.fieldNames[i] == 'object') {
          for (var e in inputObject.fieldNames[i]) {
            inputObject.fieldValues[inputObject.fieldNames[i][e]] = values[i][e];
          }
        }
        else {
          inputObject.fieldValues[inputObject.fieldNames[i]] = values[i];
        }
      }
      break;
    case 'Checkbox':
    case 'Confirm':
      inputObject.getInputElement().checked = values[0];
      break;
    default:
      inputElement.value = values[0];
  }
}

// Method:  storeCurrent
// Purpose: cache the current values
// Params:  none
// Returns: none
AjaxTableInput.prototype.storeCurrent = function() {
  this.last = this.getAllValues();
}

// Method:  toggle
// Purpose: show or hide the input element
// Params:  show: true to show element
// Returns: none
AjaxTableInput.prototype.toggle = function(show) {
  var wrapper = this.getInputElement('wrapper');
  if (wrapper) {
    wrapper.style.display = show ? '' : 'none';
    if (show && wrapper.childNodes[0].text) {
      wrapper.childNodes[0].innerHTML = wrapper.childNodes[0].text;
    }
  }
}

// Method:  updateDefault
// Purpose: Update the default value for the input element
// Params:  newDefault: the new default value
// Returns: None
AjaxTableInput.prototype.updateDefault = function(newDefault) {
  if (typeof newDefault == 'object') {
    this.defaults = newDefault;
  }
  else {
    this.defaults = [newDefault];
  }
}
