// Object:  MultiSelect
// Purpose: Build a multiselect dropdown based on IBEX::MultiSelect
// Methods:
//          MultiSelect
//          setOnBlur
//          setOnFocus
//          setOnChange
//          setCallback
//          showList
//          hideList
//          getList
//          isListShown
//          allSelected
//          getSelectOption
//          createSelectAll
//          createOption
//          toggleAll
//          toggleOption
//          highlightOption
//          unhighlightOption
//          getSelectOptions
//          showSelected
//          hideSelected
//

loadCSS('stylesheet/multi_select.css');
loadJS('javascript/jquery-ui.1.9.2/jquery.ui.position.min.js');

// Method:  MultiSelect
// Purpose: constructor
// Params:  wrapper: HTML table DOM element
//          hideHover: hides the hover text on creation
// Returns: MultiSelect object
function MultiSelect(wrapper, hideHover) {
  var $wrapper = jQuery(wrapper);
  $wrapper.get(0).onmouseover = null;
  this.elementId = $wrapper.attr('id').replace(/_wrapper$/, '');
  this.setOnBlur($wrapper.attr('on_blur'));
  this.setOnFocus($wrapper.attr('on_focus'));
  this.setOnChange($wrapper.attr('on_change'));
  this.selectAll = $wrapper.attr('select_all');

  jQuery('#'+this.elementId+'_label')
    .addClass('multiSelectLabel')
    .data('that',this)
    .one('click',this.showList)
    .mouseenter(this.showSelected)
    .mouseleave(this.hideSelected);

  $wrapper.data('that', this);

  if (!hideHover) {
    this.showSelected();
  }
  return this;
}

// Method:  setOnBlur
// Purpose: set the on blur function
// Params:  callback: function object, function name, or commands
// Returns: none
MultiSelect.prototype.setOnBlur = function(callback) {
  this.setCallback('blur',callback);
};

// Method:  setOnFocus
// Purpose: set the on focus function
// Params:  callback: function object, function name, or commands
// Returns: none
MultiSelect.prototype.setOnFocus = function(callback) {
  this.setCallback('focus',callback);
};

// Method:  setOnChange
// Purpose: set the on change function
// Params:  callback: function object, function name, or commands
// Returns: none
MultiSelect.prototype.setOnChange = function(callback) {
  this.setCallback('change',callback);
};


// Method:  setCallback
// Purpose: set the callback function
// Params:  action: blur or focus or change
//          callback: function object, function name, or commands
// Returns: none
MultiSelect.prototype.setCallback = function(action, callback) {
  if (callback) {
    if (typeof callback == 'string') {
      var funcName = callback;
      if (funcName.match(/^\w+\(event\);?$/)) {
        funcName = funcName.replace(/\(event\);?$/, '');
      }
      if (window[funcName]) {
        callback = window[funcName];
      }
      else {
        callback = new Function(callback);
      }
    }
    if (typeof callback == 'function') {
      jQuery('#'+this.elementId).bind('callback_'+action, callback);
    }
  }
};

// Method:  showList
// Purpose: show selection list
// Params:  none
// Returns: none
MultiSelect.prototype.showList = function() {
  // this allows the function to be run as a method or by an event trigger
  var that = this;
  if (this.nodeName) {
    that = jQuery(this).data('that');
  }

  jQuery('#'+that.elementId+'_label').data('selected',that.getSelectOptions(true));
  var $list = that.getList()
    .show()
    .position({
      'my'        : 'left top',
      'at'        : 'left bottom',
      'of'        : '#'+that.elementId+'_label',
      'collision' : 'none',
      'within'    : '#fixed_content'
    });
  setTimeout(function() {
    $list
    .position({
      'my'        : 'left top',
      'at'        : 'left bottom',
      'of'        : '#'+that.elementId+'_label',
      'collision' : 'none',
      'within'    : '#fixed_content'
    });
  },0);

  that.hideSelected();

  // This will add hideList after the initial click propagates up to body.
  jQuery('body').one('click', function() {
    jQuery(this).one('click', function() {
      // since this is run on body, keep the object in context
      that.hideList();
    });
  });
  this.changed = false;
  jQuery('#'+that.elementId).trigger('callback_focus');
  jQuery('#'+that.elementId+'_free_inp').focus(function(){ jQuery('#'+that.elementId+'_free_opt').prop('checked', true);});
};

// Method:  hideList
// Purpose: hide the selection list
// Params:  none
// Returns: none
MultiSelect.prototype.hideList = function() {
  this.getList().hide();
  var $selected = this.getSelectOptions(true);
  var $label = jQuery('#'+this.elementId+'_label').one('click', this.showList);
  var $oldSelected = $label.data('selected');

  this.changed = ($selected.length != $oldSelected.length
               || $selected.length != $selected.filter($oldSelected).length
               || $selected.val() != $oldSelected.prop('defaultValue')); // works but not optimal

  if (this.changed) {
    $label.removeClass('multiSelectLabelSelected');
    var text;
    if (jQuery('#'+this.elementId+'_select_all').prop('selected')) {
      text = 'All';
    }
    else if (!$selected.length) {
      text = 'None';
    }
    else if ($selected.length == 1) {
      text = $selected.text() || $selected.val();
      $oldSelected.prop('defaultValue',text); // see comment above
    }
    else if (jQuery('#data_entry').val() == 1) {
      text = 'Multiple';
    }
    else {
      text = 'Filtered';
    }
    if ($selected.length && jQuery('#data_entry').val() != 1) {
      $label.addClass('multiSelectLabelSelected');
      jQuery('#'+this.elementId).trigger('callback_change');
    }
    $label.text(text);
  }
  jQuery('#'+this.elementId).trigger('callback_blur');
};

// Method:  getList
// Purpose: get or create the DOM element for the selectable list
// Params:  none
// Returns: jQuery object of the DOM element
MultiSelect.prototype.getList = function() {
  var that = this;
  var $list = jQuery('#'+that.elementId+'_list');
  if (!$list.length) {
    $list = jQuery('<div/>')
      .attr('id',that.elementId+'_list')
      .addClass('multiSelectList')
      .appendTo('#'+that.elementId+'_wrapper');
    if (that.selectAll) {
      $list.append(that.createSelectAll());
    }
    jQuery('#'+that.elementId)
      .children()
      .each(function(i) {
        var $option = jQuery(this);
        that.createOption($option.val(),$option.text()).appendTo($list);
      });
  }

  $list.on('click.multiselect', function(e){e.stopPropagation();}).on('mouseenter mouseleave', 'li', function() { jQuery(this).toggleClass('multiSelectOptionHighlight'); });

  return $list;
};

// Method:  isListShown
// Purpose: check if the selectable list is visible
// Params:  none
// Returns: 1 if visible
MultiSelect.prototype.isListShown = function() {
  return jQuery('#'+this.elementId+'_list:visible').length;
};

// Method:  allSelected
// Purpose: check if all options are selected
// Params:  none
// Returns: boolean
MultiSelect.prototype.allSelected = function() {
  var state;
  if (this.selectAll == 'All') {
    state = false;
  }
  else if (this.selectAll == 'None') {
    state = true;
  }
  return !this.getSelectOptions(state).length;
};

// Method:  getSelectOption
// Purpose: get the option requested
// Params:  value: value of the option requested
// Returns: jQuery object of the option
MultiSelect.prototype.getSelectOption = function(value) {
  return jQuery('#'+this.elementId).children('[value="'+value+'"]');
};

// Method:  createSelectAll
// Purpose: create the select all option
// Params:  none
// Returns: jQuery object
MultiSelect.prototype.createSelectAll = function() {
  var allSelected = this.allSelected();
  var $checkbox = jQuery('<input type="checkbox"/>');
  $checkbox.prop('checked',allSelected);
  return jQuery('<div/>')
    .addClass('multiSelectOption')
    .attr('id', this.elementId+'_select_all')
    .prop('selected', allSelected)
    .data('that', this)
    .click(this.toggleAll)
    .mouseenter(this.highlightOption)
    .mouseleave(this.unhighlightOption)
    .append($checkbox)
    .append('All');
};

// Method:  createOption
// Purpose: create the option
// Params:  value: value of the option
//          text: text of the option
// Returns: jQuery object
MultiSelect.prototype.createOption = function(value, text) {
  var selected = this.getSelectOption(value).prop('selected');
  var $checkbox = jQuery('<input type="checkbox" value="'+value+'"/>');
  $checkbox.prop('checked',selected);
  var $option = jQuery('<div/>')
    .addClass('multiSelectOption')
    .attr('id', this.elementId+'_option_'+value)
    .data('that', this)
    .val(value)
    .click(this.toggleOption)
    .mouseenter(this.highlightOption)
    .mouseleave(this.unhighlightOption)
    .append($checkbox)
    .append(text);
  $option.prop('selected', selected);
  return $option;
};

// Method:  toggleAll
// Purpose: set all options
// Params:  selected: true or false
// Returns: none
MultiSelect.prototype.toggleAll = function(selected) {
  var that = this;
  var $selectAll;
  if (this.nodeName) {
    $selectAll = jQuery(this);
    that = $selectAll.data('that');
    selected = !$selectAll.prop('selected');
  }
  else {
    $selectAll = jQuery('#'+that.elementId+'_select_all');
    selected = selected ? true : false;
  }
  if (that.selectAll == 'None') {
    selected = false;
  }

  jQuery('#'+that.elementId)
    .children()
    .each(function() {
      that.toggleOption(jQuery(this).val(),selected);
    });
}

// Method:  toggleOption
// Purpose: set option
// Params:  value: value of option to set
//          selected: true or false
// Returns: none
MultiSelect.prototype.toggleOption = function(value,selected) {
  var that = this;
  var $option;
  if (this.nodeName) {
    $option = jQuery(this);
    that = $option.data('that');
    value = $option.val();
    selected = !$option.prop('selected');
  }
  else {
    $option = jQuery('#'+that.elementId+'_option_'+value);
    selected = selected ? true : false;
  }

  var $selectOption = that.getSelectOption(value);

  $option.prop('selected',selected)
    .children('input')
    .prop('checked',selected);
  $selectOption.prop('selected',selected);

  var allSelected = that.allSelected();
  jQuery('#'+that.elementId+'_select_all')
    .prop('selected',allSelected)
    .children('input')
    .prop('checked',allSelected);
}

// Method:  highlightOption
// Purpose: highlight option
// Params:  value: value of option to highlight
// Returns: none
MultiSelect.prototype.highlightOption = function(value) {
  var that = this;
  var $option;
  if (this.nodeName) {
    $option = jQuery(this);
    that = $option.data('that');
  }
  else {
    $option = jQuery('#'+that.elementId+'_option_'+value);
  }
  $option
    .addClass('multiSelectOptionHighlight');
}

// Method:  unhighlightOption
// Purpose: unhighlight option
// Params:  value: value of option to unhighlight
// Returns: none
MultiSelect.prototype.unhighlightOption = function(value) {
  var that = this;
  var $option;
  if (this.nodeName) {
    $option = jQuery(this);
    that = $option.data('that');
  }
  else {
    $option = jQuery('#'+that.elementId+'_option_'+value);
  }
  $option
    .removeClass('multiSelectOptionHighlight');
}

// Method:  getSelectOptions
// Purpose: get options
// Params:  selected: string match of selected value (true or false, optional)
// Returns: jQuery object of options
MultiSelect.prototype.getSelectOptions = function(selected) {
  var selector = '*';
  if (typeof selected != 'undefined') {
    selector = selected ? ':checked' : ':not(:checked)';
  }
  // clear the checkbox or textbox if the other is not clear
  if (selected == true) {
    var checked = jQuery('#'+this.elementId+'_free_opt').prop('checked');
    var free_text = jQuery('#'+this.elementId+'_free_inp').val();
    if (checked && free_text == '') {
      jQuery('#'+this.elementId+'_free_opt').prop('checked',false);
	} else if (!checked && free_text != '') {
      jQuery('#'+this.elementId+'_free_inp').val('');
    }
  }
  return jQuery('#'+this.elementId+'_wrapper')
    .find(selector)
	.siblings()
	.filter(function(){return this.innerHTML != '' || this.value != '';});
}

// Method:  showSelected
// Purpose: show mouseover text for selected options
// Params:  none
// Returns: none
MultiSelect.prototype.showSelected = function() {
  var that = this;
  if (this.nodeName) {
    that = jQuery(this).data('that');
  }
  if (!that.isListShown()) {
    var $selected = that.getSelectOptions(true);
    var text = [];
    if (!$selected.length) {
      return;
    }
    $selected.each(function() {
      text.push(jQuery(this).text() || jQuery(this).val());
    });
    var $hover = jQuery('<div>'+text.join('<br>')+'</div>')
      .attr('id', that.elementId+'_hover')
      .addClass('multiSelectHover')
      .appendTo('#'+that.elementId+'_wrapper')
      .position({
        'my': 'left top',
        'at': 'left bottom',
        'of': '#'+that.elementId+'_label',
        'within': '#fixed_content'
      });
    setTimeout(function() {
      $hover.position({
        'my': 'left top',
        'at': 'left bottom',
        'of': '#'+that.elementId+'_label',
        'within': '#fixed_content'
      });
    }, 0);
  }
}

// Method:  hideSelected
// Purpose: hide mouseover text for selected options
// Params:  none
// Returns: none
MultiSelect.prototype.hideSelected = function() {
  var that = this;
  if (this.nodeName) {
    that = jQuery(this).data('that');
  }
  jQuery('#'+that.elementId+'_hover').remove();
}
