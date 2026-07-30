/*
  Convert an input field to use the Autocomplete feature of JQuery UI
*/
define(["lib/templates", "lib/stylesheets", "jquery", "jqueryui"],
function(Templates, CSS, $) {
  CSS.load('superselect');

  // Method:  Select
  // Purpose: constructor
  // Params:  wrapper: HTML table DOM element
  //          hideHover: hides the hover text on creation
  // Returns: Select object
  function Select(wrapper, hideHover, options) {
    var $wrapper = $(wrapper).addClass('super-select');
    if ($wrapper.attr('id')) {
      options.id = this.elementId = $wrapper.attr('id').replace(/_wrapper$/, '');
    }

    var settings = {
      data: {},
      free_text: false,
      free_text_val: '',
      id: this.elementId,
      label_text: "",
      multiple: false,
      none: '',
      options: {},
      selected: undefined,
      classes: '',
      label_classes: '',
    };

    this.selectAll = $wrapper.attr('select_all');

    $.extend(settings, options);

    this.settings = settings;

    var template = Templates.getTemplate('superselect');

    var that = this;
    $wrapper
      .addClass(settings.classes)
      .data('that', this)
      .html(template(this.settings))
      .on('click', 'li', this.toggleOption)
      .on('mouseenter', 'li', this.highlightOption)
      .on('mouseleave', 'li', this.unhighlightOption)
      .on('keypress', 'input[type=text]', this.enterFreeText)
      .find('li').each(function(){
        $(this).data('that', that);
      });

    $('#'+this.elementId+'_label')
      .addClass(settings.label_classes)
      .data('that',this)
      .one('click',this.showList)
      .mouseenter(this.showSelected)
      .mouseleave(this.hideSelected);

    $('#'+this.elementId).data(settings.data);

    this.setOnChange($wrapper.attr('change_on'));
    if (!hideHover) {
      this.showSelected();
    }
    return this;
  }

  // Method:  setOnBlur
  // Purpose: set the on blur function
  // Params:  callback: function object, function name, or commands
  // Returns: none
  Select.prototype = {
    constructor: Select,

    // Method:  setOnChange
    // Purpose: set the on change function
    // Params:  callback: function object, function name, or commands
    // Returns: none
    setOnChange: function(callback) {
      this.setCallback('change',callback);
    },

    // Method:  setCallback
    // Purpose: set the callback function
    // Params:  action: blur or focus or change
    //          callback: function object, function name, or commands
    // Returns: none
    setCallback: function(action, callback) {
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
            callback = Function(callback);
          }
        }
        if (typeof callback == 'function') {
          $('#'+this.elementId).on('callback_'+action, callback);
        }
      }
    },

    // Method:  showList
    // Purpose: show selection list
    // Params:  none
    // Returns: none
    showList: function() {
      // this allows the function to be run as a method or by an event trigger
      var that = this;
      if (this.nodeName) {
        that = $(this).data('that');
      }

      var pos = {
        my        : 'left top',
        at        : 'left bottom',
        of        : '#'+that.elementId+'_label',
        collision : 'none',
        within    : '#fixed_content'
      };

      $('#'+that.elementId+'_label').data('selected',that.getSelectOptions(true));
      var $list = that.getList()
        .show()
        .position(pos);
      setTimeout(function() {
        $list.position(pos);
      },0);

      that.hideSelected();
      $('body').one('click', function() { that.setHider(); });

      this.changed = false;
      $('#'+that.elementId).trigger('callback_focus');
    },

    setHider: function() {
      var that = this;
      // This will add hideList after the initial click propagates up to body.
      $('body').one('click', function(evt) {
        if (!evt.target.id.match(/_free_opt$/) && evt.target.type != "text") {
          that.hideList();
        }
        else {
          that.setHider();
        }
      });
    },

    enterFreeText: function(evt) {
      if(evt.keyCode == 13) {
        evt.preventDefault();
        var targetId = evt.target.id;
        targetId = targetId.replace(/_free_inp$/, '_wrapper');
        $('#' + targetId).click();
      }
    },

    // Method:  hideList
    // Purpose: hide the selection list
    // Params:  none
    // Returns: none
    hideList: function() {
      this.getList().hide();
      var $selected = this.getSelectOptions(true);
      var $label = $('#'+this.elementId+'_label').one('click', this.showList);
      var $oldSelected = $label.data('selected');

      this.changed = ($selected.length != $oldSelected.length || $selected.length != $selected.filter($oldSelected).length || $('#' + this.elementId + "_free_inp").val());

      if (this.changed) {
        var text;
        if ($('#'+this.elementId+'_select_all').prop('selected')) {
          text = 'All';
        }
        else if (!$selected.length) {
          text = this.settings.none;
        }
        else if ($selected.length == 1) {
          var freeTextVal = $('#' + this.elementId + "_free_inp").val();
          var parentVal = $selected.parent().text();
          text = parentVal || freeTextVal;
          if (parentVal && freeTextVal) {
            $('#' + this.elementId + "_free_inp").val('');
          }
          if (!parentVal && freeTextVal) {
            this.toggleOneOption(freeTextVal);
          }
        }
        else if ($('#' + this.elementId + '_data_entry').val() == 1) {
          text = 'Multiple';
        }
        else {
          text = 'Filtered';
        }
        if ($selected.length && $('#' + this.elementId + '_data_entry').val() != 1) {
          $('#'+this.elementId).trigger('callback_change');
        }
        $label.text(text);

      }
      // Clear out parent value and free text label when default '0' - hack until figure out why its zero
      if ($selected.length == 1 && !$selected.parent().text() && $('#' + this.elementId + "_free_inp").val() === 0) {
        $('#' + this.elementId + "_label").html('');
        $('#' + this.elementId).val('');
      }
    },

    // Method:  getList
    // Purpose: get or create the DOM element for the selectable list
    // Params:  none
    // Returns: $ object of the DOM element
    getList: function() {
      var that = this;
      var $list = $('#'+that.elementId+'_list');
      if (!$list.length) {
        var template = Templates.getTemplate('superselect');
        $('#'+that.elementId).html(template(that.settings));
      }
      return $list;
    },

    // Method:  isListShown
    // Purpose: check if the selectable list is visible
    // Params:  none
    // Returns: 1 if visible
    isListShown: function() {
      return $('#'+this.elementId+'_list:visible').length;
    },

    // Method:  allSelected
    // Purpose: check if all options are selected
    // Params:  none
    // Returns: boolean
    allSelected: function() {
      var state;
      if (this.selectAll == 'All') {
        state = false;
      }
      else if (this.selectAll == 'None') {
        state = true;
      }
      return !this.getSelectOptions(state).length;
    },

    // Method:  getSelectOption
    // Purpose: get the option requested
    // Params:  value: value of the option requested
    // Returns: $ object of the option
    getSelectOption: function(value) {
      return $('#'+this.elementId).children('[value="'+value+'"]');
    },

    // Method:  createSelectAll
    // Purpose: create the select all option
    // Params:  none
    // Returns: $ object
    createSelectAll: function() {
      var allSelected = this.allSelected();
      var $checkbox = $('<input type="checkbox"/>');
      $checkbox.prop('checked',allSelected);
      return $('<div/>')
        .addClass('multiSelectOption')
        .attr('id', this.elementId+'_select_all')
        .prop('selected', allSelected)
        .data('that', this)
        .click(this.toggleAll)
        .mouseenter(this.highlightOption)
        .mouseleave(this.unhighlightOption)
        .append($checkbox)
        .append('All');
    },

    // Method:  toggleAll
    // Purpose: set all options
    // Params:  selected: true or false
    // Returns: none
    toggleAll: function(selected) {
      var that = this;
      var $selectAll;
      if (this.nodeName) {
        $selectAll = $(this);
        that = $selectAll.data('that');
        selected = !$selectAll.prop('selected');
      }
      else {
        $selectAll = $('#'+that.elementId+'_select_all');
        selected = selected ? true : false;
      }
      if (that.selectAll == 'None') {
        selected = false;
      }

      $('#'+that.elementId)
        .children()
        .each(function() {
          that.toggleOption($(this).val(),selected);
        });
    },

    toggleOption: function(event) {
      var that = this;
      if (this.nodeName) {
        var $option = $(this);
        that = $option.data('that');
        value = $option.data('val') || $option.has('input[type=text]').val();
        selected = !$option.prop('selected');
      }
      else {
        selected = selected ? true : false;
      }

      $option.find('input[type=radio], input[type=checkbox]').prop('checked', selected);
      if (that.settings.multiple) {
        that.toggleMultiOption(value, selected);
      }
      else {
        that.toggleOneOption(value);
      }
    },

    toggleOneOption: function(value) {
      $("#" + this.elementId).val(value).trigger('change');
    },

    // Method:  toggleOption
    // Purpose: set option
    // Params:  value: value of option to set
    //          selected: true or false
    // Returns: none
    toggleMultiOption: function(value,selected, option) {
      var that = this;

      var $selectOption = that.getSelectOption(value);

      option.prop('selected',selected)
        .children('input')
        .prop('checked',selected);
      $selectOption.prop('selected',selected);

      var allSelected = that.allSelected();
      $('#'+that.elementId+'_select_all')
        .prop('selected',allSelected)
        .children('input')
        .prop('checked',allSelected);
    },

    // Method:  highlightOption
    // Purpose: highlight option
    // Params:  value: value of option to highlight
    // Returns: none
    highlightOption: function(value) {
      var that = this;
      var $option;
      if (this.nodeName) {
        $option = $(this);
        that = $option.data('that');
      }
      else {
        $option = $('#'+that.elementId+'_option_'+value);
      }
      $option.find('a').addClass('super-select-highlight');
    },

    // Method:  unhighlightOption
    // Purpose: unhighlight option
    // Params:  value: value of option to unhighlight
    // Returns: none
    unhighlightOption: function(value) {
      var that = this;
      var $option;
      if (this.nodeName) {
        $option = $(this);
        that = $option.data('that');
      }
      else {
        $option = $('#'+that.elementId+'_option_'+value);
      }
      $option.find('a').removeClass('super-select-highlight');
    },

    // Method:  getSelectOptions
    // Purpose: get options
    // Params:  selected: string match of selected value (true or false, optional)
    // Returns: $ object of options
    getSelectOptions: function(selected) {
      var selector = 'input[type=radio], input[type=checkbox]';
      if (typeof selected != 'undefined') {
        selector = selected ? ':checked' : ':not(:checked)';
      }
      return $('#'+this.elementId +"_list").find(selector);
    },

    // Method:  showSelected
    // Purpose: show mouseover text for selected options
    // Params:  none
    // Returns: none
    showSelected: function() {
      var that = this;
      if (this.nodeName) {
        that = $(this).data('that');
      }
      if (!that.isListShown()) {
        var $selected = that.getSelectOptions(true);
        var text = [];
        if (!$selected.length) {
          return;
        }
        // $selected.each(function() {
        //   text.push($(this).text());
        // });
        // var $hover = $('<div class="super-select-hover" id="' + that.elementId+'_hover">'+text.join('<br>')+'</div>')
        //   .appendTo('#'+that.elementId+'_wrapper')
        //   .position({
        //     'my': 'left top',
        //     'at': 'left bottom',
        //     'of': '#'+that.elementId+'_label',
        //     'within': '#fixed_content'
        //   });
        // setTimeout(function() {
        //   $hover.position({
        //     'my': 'left top',
        //     'at': 'left bottom',
        //     'of': '#'+that.elementId+'_label',
        //     'within': '#fixed_content'
        //   });
        // }, 0);
      }
    },

    // Method:  hideSelected
    // Purpose: hide mouseover text for selected options
    // Params:  none
    // Returns: none
    hideSelected: function() {
      var that = this;
      if (this.nodeName) {
        that = $(this).data('that');
      }
      $('#'+that.elementId+'_hover').remove();
    }
  };

  return Select;
});