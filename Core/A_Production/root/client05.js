/* Ibex_Select object... Used to create a CSS dropdown menu from the
    contents of an <IBEX_SELECT> tag.

   Parameters:
      ID:         The ID specified in the <IBEX:SELECT> tag
*/
function Ibex_Select(ID) {
  var ID;
  var rows = new Array();
  var class_name;
  var button_class;
  var dd_div;
  var border_width = -1;
  var selected_row = -1;
  var onchange_func;
  var object_par;
  var using_class;
  var mouse_over_operation = false;
  var tID;
  var defaultClass = null;
  var mouseOverClass = null;
  var system_scrollbar_width = get_scrollbar_width();
  var new_width = 0;
  var specd_width = 0;
  var renderContext = false;
  var using_percent = false;
  var specd_percent = 0;

  this.ID = ID;
  this.renderDrop_Down = renderDrop_Down;
  this.renderContext_Menu = renderContext_Menu;
  this.setButtonClass = setButtonClass;
  this.setMouseOverClass = setMouseOverClass;
  this.setDefaultClass = setDefaultClass;
  this.onChange = onChange;
  this.setMouseOverOperation = setMouseOverOperation;
  this.renderAsContext = renderAsContext;
  this.setID = setID;
  this.setSelectedRow = setSelectedRow;
  this.getRows = getRows;
  this.getWidth = getWidth;
  this.setWidth = setWidth;
  this.rows = rows;
  this.setClass = setClass;

  // Get the specified IBEX_SELECT object
  var ibex_sel_obj = document.getElementById(ID);

  // Store its classname, if available
  if (ibex_sel_obj.className) {
    class_name = ibex_sel_obj.className;
    using_class = true;
    ibex_sel_obj.style.display="none";
  }

  // Store width attribute.  Ignores units and assumes that width is in pixels.
  if (ibex_sel_obj.getAttribute('width')) {
    var width_text = ibex_sel_obj.getAttribute('width');

    if (width_text.charAt(width_text.length-1) == '%') {
      using_percent = true;
      specd_percent = width_text;
    }
    width_text = width_text.replace(/\D/g,'');
    specd_width = parseInt(width_text);
  }


  // Store the parent in case the select is within other divs/spans
  if (document.getElementById('fixed_header')) {
    object_par = document.getElementById('fixed_header');
  } else if (document.getElementById('client05_div')) {
    object_par = document.getElementById('client05_div');
  } else {
    object_par = ibex_sel_obj.offsetParent;
  }

  // Get the rows from the select object and turn them into Row objects
  var ibex_sel_obj_rows = ibex_sel_obj.childNodes;
  var i=-1;
  while (++i < ibex_sel_obj_rows.length) {
    var row = ibex_sel_obj_rows[i];
    if (row.nodeName == "#text" || row.nodeName == "#comment")
      continue;
    if (row.getAttribute('selected') != null) { selected_row = i; }
    var rowObj = new Row(row);
    rowObj.setPID(ibex_sel_obj.id);
    rows.push(rowObj);
  }

  // Sets the class that rows will change to when the mouse moves over them
  function setMouseOverClass(mocname) { mouseOverClass = mocname; }

  // Sets the default class that rows will use
  function setDefaultClass(dcname) { defaultClass = dcname; }

  // Sets the class for the dropdown button (down arrow on the right)
  function setButtonClass(bcname) { button_class = bcname; }

  function renderAsContext() { return renderContext; }

  function setID(newId) { ID = newId; }

  function setSelectedRow(newRow) { selected_row = newRow; }

  function getWidth() { return new_width; }

  function setWidth(newW) { new_width = newW; }

  function getRows() { return rows; }

  function setClass(newClass) { class_name = newClass; }

  /* Sets the function to call when an onChange occurs in the dropdown.

     Parameters:
        func:     Function pointer, or function name string
  */
  function onChange(func) {
    if (typeof(func) == "function") {
      func = ("" + func).replace(/function/,'');
      func = func.replace(/\s*\{.*/,'');
      func = func.substring(0,func.indexOf('\n'));
    }
    onchange_func = func.replace(/\(.*\)/,'');
  }

  /* Turns mouseover operation on/off.  Default is off.  When turned on,
     mouseover operation replaces the usual click to open the menu with
     the ability to open the menu simply by mousing over it.

     Parameters:
        bool:     Boolean true/false to turn mouseover operation on/off
  */
  function setMouseOverOperation(bool) { mouse_over_operation = bool; }

  /* Shows, positions, and sizes the dropdown, or hides it.

     Parameters:
        calling_obj_id: The ID of the row0 object (collapsed select)
        show:           boolean - whether or not the menu should be displayed
        context:        boolean - render as context menu or normal dropdown
  */
  function manipulateDropDown(calling_obj_id,show,context) {
    var calling_obj = document.getElementById(calling_obj_id);
    var menu_parent = fixed_content ? fixed_content : calling_obj.parentNode;

    // Hide the dropdown if that's what we want to do
    if (!show) {
      calling_obj.removeChild(calling_obj.lastChild);
      calling_obj.removeChild(calling_obj.lastChild);
      dd_ifrm = null;
      dd_div = null;
      menu_parent.onmousedown = null;
      return;

    // Otherwise display it
    } else {
      if (document.getElementById(calling_obj_id + "_div") != null) { return; }

      dd_div = document.createElement("div");
      dd_div.setAttribute('id',calling_obj_id + "_div");
      dd_ifrm = document.createElement("iframe");
      dd_ifrm.setAttribute('id',calling_obj_id + "_ifrm");

      if (using_class) {
        dd_div.className = class_name;
      } else {
        dd_div.style.border = "1px solid black";
        dd_div.style.fontFamily="Arial";
        dd_div.style.fontSize="12px";
        dd_div.style.background="white";
      }

      //Firefox doesn't like to focus/blur on divs, so this will handle hiding the menu
      if (dd_div.addEventListener) {
        //When clicking outside of the menu, close the menu
        menu_parent.onmousedown = function(evt) {if (evt.target.id != calling_obj.childNodes[1].id)
                                                    manipulateDropDown(calling_obj_id,false);
                                                };
      }
      else {
        dd_div.onblur = function(evt) {
          manipulateDropDown(calling_obj_id,false);
          if (mouse_over_operation) {
            calling_obj.onmouseover = function() {
              manipulateDropDown(calling_obj_id,true,context);
              calling_obj.onmouseover = emptyFunction;
            }
          }
        };
      }

      // Go through each row, render it, and set its functions
      var parId = calling_obj_id.replace(/_menu$/,"");
      var i=-1;
      while (++i < rows.length) {
        var new_row = rows[i].render();
        new_row.setAttribute("parentID", parId);

        // Render the menu with the provided class if possible
        if (new_row.className != "undefined") {
          new_row.onmouseover = defClassMouseOverRow;
          if (i==rows.length-1) {
            new_row.style.borderBottom = "none";
          }

        // Make the menu look like a standard <SELECT> menu if not stylized
        } else {
          new_row.style.fontFamily = "Arial";
          new_row.style.fontSize = "12px";
          new_row.style.color = "black";
          new_row.style.background = "#FFFFFF";
          new_row.style.display = "inline-block";
          new_row.style.cursor = "pointer";
          new_row.style.paddingRight = "2";
          new_row.style.marginRight = "-2";
          new_row.onmouseover = undefClassMouseOverRow;
        }

        new_row.onmouseout = mouseOutRow;

        // Dropdowns use a more complicated onmousedown than context menus
        if (!context) {
          new_row.calling_obj = calling_obj;
          new_row.onmousedown = ddRowMouseDown;
        } else {
          var parId = calling_obj_id.replace(/_menu$/,"");
          new_row.calling_obj = document.getElementById(parId);
          new_row.onmousedown = contextRowMouseDown;
        }
        dd_div.appendChild(new_row);
      }

      // Size and position the menu appropriately.
      position_menu(calling_obj, dd_div, dd_ifrm, context);
    }
  }


  function undefClassMouseOverRow() {
    clearTimeout(tID);
    if (this.style.color == "black") {
      this.style.color = "white";
      this.style.background = "#0A246A";
    } else {
      this.style.color = "black";
      this.style.background = "#FFFFFF";
    }
  }


  function defClassMouseOverRow() {
    clearTimeout(tID);
    cur_class = this.className;
    this.className = this.getAttribute('hclassName');
    this.setAttribute('hclassName', cur_class);
  }


  function mouseOutRow() {
    this.onmouseover();
    if (mouse_over_operation) {
      tID = setTimeout(dd_div.onblur,500);
    }
  }


  function ddRowMouseDown() {
    changed = false;
    this.onmouseout;
    var i = 0;
    while (i < this.calling_obj.childNodes.length) {
      var firstNode =  this.calling_obj.childNodes[i];
      if (firstNode.nodeName != "#text" && firstNode.nodeName != "#comment") {
        this_row = firstNode;
        break;
      }
      i++;
    }

    new_owidth = parseInt(this.getAttribute('orig_width')) + system_scrollbar_width;
    this_row.style.width = new_owidth;

    if (this_row.innerHTML != this.innerHTML) {
      this_row.innerHTML = this.innerHTML;
      changed = true;
    }

    if (onchange_func && changed) {
      eval(onchange_func + "(this)");
    }

    this.calling_obj.style.width = new_owidth;
    this.calling_obj.setAttribute('value', this_row.getAttribute('value'));
  }


  function contextRowMouseDown(evt) {
    this.onmouseout();
    if (onchange_func) {
      this.calling_obj.setAttribute('value', this.getAttribute('value'));
      eval(onchange_func + "(this.calling_obj)");
    }
    evt = evt || event;
    evt.cancelBubble = true;
    manipulateDropDown(this.calling_obj.id + '_menu',false);
  }


  function firstContextRowMouseOver() {
    manipulateDropDown(this.id,true);
    this.onmouseover = emptyFunction;
  }


  function firstContextRowMouseDown() {
    manipulateDropDown(this.id,true,true);
    this.onclick = cancelBubbleClick;
  }


  function firstDDRowMouseOver() {
    manipulateDropDown(this.id,true);
    document.getElementById(this.id+"_menu").onmouseover = emptyFunction;
  }


  function firstDDRowMouseDown() {
    manipulateDropDown(this.id,true);
    this.onclick = cancelBubbleClick;
  }

  function emptyFunction() {
    return;
  }


  function cancelBubbleClick(evt) {
    evt = evt || event;
    evt.cancelBubble = true;
    return false;
  }


  /* Menu rendering.  Rendered menus have a value attribute added to them
     that stores the value in the currently selected row, similar to a
     <SELECT> element.  Each time a row is selected, an onchange event
     can be fired, which sends the currently selected row object to the
     desired function.
  */

  /* Render the context menu in its default state (a single row with an
     optional down arrow, and optional text shown.)

     Takes an optional string to specify the text that appears as the
     text next to the down arrow of the context menu.  If this is not
     specified and there is an IBEX_OPTION tag that has a SELECTED attribute,
     the text from that IBEX_OPTION tag will be used.  If neither is specifed,
     you'll get a context menu that only has a down arrow.
  */
  function renderContext_Menu(opt_string) {
    renderContext = true;
    if (getWidth() == 0) {
      setWidth(setupTemp());
      if ((getWidth()> specd_width) && (specd_width > 0)) {
        setWidth(specd_width + system_scrollbar_width);
      } else if (specd_width > 0) {
        setWidth(specd_width + system_scrollbar_width);
      }
    }

    document.write("<div ID='"+ID+"_menu' ");
    if (using_class) { document.write("CLASS='"+class_name+"' "); }
    document.write(" STYLE='white-space:nowrap;width:"+(new_width-system_scrollbar_width)+"px;'>\n<div ID='"+ID+"_row0' CLASS='");
    if (button_class != undefined) { document.write(button_class); }
    document.write("' STYLE='white-space:nowrap;width:"+(new_width-system_scrollbar_width)+"px;'>");
    if (opt_string != null) {
      document.write(opt_string);
    } else if (selected_row > -1) {
      document.write(rows[selected_row].text());
    }
    document.writeln("</div></div>");
    row0_obj = document.getElementById(ID+"_row0");
    menu_obj = document.getElementById(ID+"_menu");
    if (mouse_over_operation) {
      menu_obj.onmouseover = firstContextRowMouseOver;
    } else {
      menu_obj.onmousedown = firstContextRowMouseDown;
    }
    if (button_class == undefined) {
      row0_obj.style.backgroundImage = "url(rmi/images/context_dd.gif)";
      row0_obj.style.backgroundPosition = "center center";
      row0_obj.style.backgroundRepeat = "no-repeat";
      row0_obj.style.height = "8px";
    }

    if (!using_class) {
      if (opt_string != null) {
        row0_obj.style.fontSize = "12px";
        row0_obj.style.display = "inline";
      } else {
        menu_obj.style.width = system_scrollbar_width;
        row0_obj.style.paddingRight = "11px";
      }
    } else {
      if (opt_string == null) {
        menu_obj.style.width = "11px";
        menu_obj.style.height = "8px";
      }
    }
  }

  /* Render the dropdown menu in its default state (a single row with
     an optional drop down arrow, selected text shown if specified,
     maximum necessary space allocated for text.)
  */
  function renderDrop_Down() {
    if (getWidth() == 0) {
      setWidth(setupTemp());
      if ((getWidth() > specd_width) && (specd_width > 0)) {
        setWidth(specd_width + system_scrollbar_width);
      } else if (specd_width > 0) {
        setWidth(specd_width + system_scrollbar_width);
      }
    }

    document.write("<div ID='"+ID+"_menu' ");
    if (using_class) { document.write("CLASS='"+class_name+"' "); }

    if (using_percent) {
      document.writeln("STYLE='width:" + specd_percent + ";'>");
    } else {
      document.writeln("STYLE='width:"+(new_width)+"px;'>");
    }
    document.write("<div ID='"+ID+"_row0' CLASS='");
    if (button_class != undefined) { document.write(button_class); }
    if (selected_row < 0) { selected_row = 0; }
    document.write("' STYLE='text-align:left;'>");
    if (rows.length > 0) {
      document.write(rows[selected_row].text());
    }
    document.writeln("</div></div>");
    var row0_obj = document.getElementById(ID+"_row0");
    row0_obj.style.width = (!using_percent) ? new_width+"px" : "100%";

    if (button_class == undefined) {
      row0_obj.style.backgroundImage = "url(rmi/images/standard_dd.gif)";
      row0_obj.style.backgroundPosition = "center right";
      row0_obj.style.backgroundRepeat = "no-repeat";
      row0_obj.style.height = "16px";
      row0_obj.style.display = "inline";
    }

    if (!using_class) {
      row0_obj.style.border = "2px inset white";
      row0_obj.style.paddingTop = 1;
      row0_obj.style.paddingBottom = 1;
      row0_obj.style.paddingLeft = 0;
      row0_obj.style.fontFamily = "Arial";
      row0_obj.style.fontSize = "12px";
      row0_obj.style.display = "inline";
    }

    row0_obj.style.whiteSpace="nowrap";
    var div_menu_obj = document.getElementById(ID + "_menu");
    if (mouse_over_operation) {
      div_menu_obj.onmouseover = firstDDRowMouseOver;
    } else {
      div_menu_obj.onmousedown = firstDDRowMouseDown;
    }
  }

  // Setup the temporary div used for width calculations
  function setupTemp() {
    var tdiv = document.createElement("div");
    tdiv.style.overflowY = "hidden";
    tdiv.style.height = "1px";
    tdiv.style.overflowX = "visible";
    tdiv.style.paddingRight = "2px";
    tdiv.style.paddingLeft = "2px";
    if (!using_class) {
      tdiv.style.fontFamily = "Arial";
      tdiv.style.fontSize = "12px";
    } else {
      tdiv.className = class_name;
    }
    var i=-1;
    while (++i < rows.length) {
      if (defaultClass != null) { rows[i].setDefaultClass(defaultClass); }
      if (mouseOverClass != null) { rows[i].setMouseOverClass(mouseOverClass); }
      new_row = rows[i].render();
      new_row.style.display = "inline-block";
      tdiv.appendChild(new_row);
    }

    if (selected_row > -1) {
      document.getElementById(ID).value = rows[selected_row].val;
    }

    if (specd_width == 0) { tdiv.style.width = "1"; }
    object_par.appendChild(tdiv);
    var wdth = (!specd_percent) ? parseInt(tdiv.offsetWidth) + system_scrollbar_width : specd_percent;
    object_par.removeChild(object_par.childNodes[object_par.childNodes.length-1]);
    return wdth;
  }
}


/* Row object... Represents a single <IBEX_OPTION> tag within an
   <IBEX_SELECT>..</IBEX_SELECT> block.

   Parameters:
      row:          The <IBEX_OPTION> tag used to create a row
*/
function Row(row) {
  // The display value for this row
  var txt = row.getAttribute('display');

  // Text/HTML/whatever to prepend to the display value
  var preText = row.getAttribute('pretext');

  // Text/HTML/whatever to append to the display value
  var postText = row.getAttribute('posttext');

  // The value for this row
  var val = row.getAttribute('value');

  /* Default class name.  If not specified through "class" attribute
     on row, uses value set through setDefaultClass function call.
     If not specified there, client05 will set up the row to resemble
     a row from a standard <OPTION> tag in a <SELECT> object, without
     highlighting.
  */
  var default_cn = (row.className) ? row.className : null;

  /* Mouseover class name  If not specified through "class" attribute
     on row, uses value set through setMouseOverClass function call.
     If not specified there, client05 will set up the row to resemble
     a row from a standard <OPTION> tag in a <SELECT> object, with
     highlighting.
  */
  var mouseover_cn = (row.getAttribute('mouseOverClass') != null) ? row.getAttribute('mouseOverClass') : null;

  var pID;
  this.txt = '&nbsp;' + txt;
  if (preText != null) { this.txt = '&nbsp;' + preText + this.txt; }
  if (postText != null) { this.txt += '&nbsp;' + postText; }
  this.txt += '&nbsp;';

  this.val = val;
  this.preText = preText;
  this.postText = postText;
  this.default_cn = default_cn;
  this.mouseover_cn = mouseover_cn;
  this.text = text;
  this.value = value;
  this.setPID = setPID;
  this.setDefaultClass = setDefaultClass;
  this.setMouseOverClass = setMouseOverClass;
  this.render = render;
  this.getPID = getPID;

  function value()     { return this.val; }
  function text()      { return this.txt; }
  function setPID(pId) { this.pID = pId;  }
  function getPID()    { return this.pID; }
  function setMouseOverClass(moc) {
    if (this.mouseover_cn == null) {
      this.mouseover_cn = moc;
    }
  }
  function setDefaultClass(dcn) {
    if (this.default_cn == null) {
      this.default_cn = dcn;
    }
  }

  // Render the object as a div with important attributes and return it
  function render() {
    var ret_div = document.createElement("div");
    if (this.default_cn != "undefined") {
      ret_div.className = this.default_cn;
      ret_div.setAttribute("hclassName", this.mouseover_cn);
    }
    ret_div.innerHTML = this.txt;
    ret_div.style.whiteSpace='nowrap';
    ret_div.style.textAlign="left";
    ret_div.style.display = "block";
    ret_div.style.width = "0%";
    ret_div.setAttribute("value", this.val);
    ret_div.setAttribute("display", txt);
    ret_div.setAttribute("parentID", this.pID);
    return ret_div;
  }
}


/* The code below is used by the manipulateDD function, which is used to create
   a drop down without making client05 do the appropriate document.write code.
   The programmer is expected to create the spans that would have been created
   by the document.write code in the renderDrop_Down function.
*/
function defClassMouseOverRow() {
  cur_class = this.className;
  this.className = this.getAttribute('hclassName');
  this.setAttribute('hclassName', cur_class);
}

function mouseOutRow() {
  this.onmouseover();
}

function contextRowMouseDown() {
  this.onchange(this);
}

var dd_div = null;
var dd_ifrm = null;


/* manipulateDD...  Creates a drop down menu from existing objects on the page.

   Parameters:
      selObjID:          The id of the <IBEX_SELECT> tag that contains the <IBEX_OPTION> content for the drop down
      show:              Boolean for whether or not the drop down should be shown
      context:           Boolean for whether or not this drop down should render as a context menu
      rowObj:            The <SPAN> object that the drop down should attach itself to
      defClass:          Name of the class that is used as the default for rows within the drop down
      highlightClass:    Name of the class that is used when a row within the drop down is moused over
      onChangeFunc:      Pointer to the function, or name of the function, that should be called when the value of the drop down changes
*/
function manipulateDD(selObjID, show, context, rowObj, defClass, highlightClass, onChangeFunc) {
  var calling_obj = rowObj;

  var fixed_content = document.getElementById('fixed_content');
  if (show) {
    if (document.getElementById(calling_obj.id + "_div") != null) {
      return;
    }

    dd_div = document.createElement("div");

    dd_div.setAttribute('id', calling_obj.id + "_div");
    dd_ifrm = document.createElement("iframe");
    dd_ifrm.setAttribute('id', calling_obj.id + "_ifrm");

    dd_div.className = defClass;
    dd_div.style.border = "1px solid black";
    dd_ifrm.style.border = "none";

    var system_scrollbar_width = get_scrollbar_width();
    onchange_func = onChangeFunc;

    // Get the specified IBEX_SELECT object
    var ibex_sel_obj = document.getElementById(selObjID);

    // Dropdowns use a more complicated onmousedown than context menus
    var co, md;
    var parId = '';
    if (!context) {
      co = calling_obj;
      md = ddRowMouseDown;
    }
    else {
      parId = calling_obj.id.replace(/_menu$/,"");
      co = document.getElementById(parId);
      md = contextRowMouseDown;
    }

    // Get the rows from the select object and turn them into Row objects
    var ibex_sel_obj_rows = ibex_sel_obj.childNodes;
    var i = -1;

    while (++i < ibex_sel_obj_rows.length) {
      //skip text nodes
      if (ibex_sel_obj_rows[i].nodeName == "#text" || ibex_sel_obj_rows[i].nodeName == "#comment") {
        continue;
      }
      var rowObj = new Row(ibex_sel_obj_rows[i]);
      rowObj.setPID(ibex_sel_obj.id);
      rowObj.setDefaultClass(defClass);
      rowObj.setMouseOverClass(highlightClass);

      var new_row = rowObj.render();
      new_row.setAttribute("parentID", parId);
      new_row.onmouseover = defClassMouseOverRow;
      new_row.onmouseout = mouseOutRow;
      new_row.onchange = onChangeFunc;
      new_row.setAttribute("calling_obj", co);
      new_row.onmousedown = md;

      dd_div.appendChild(new_row);
    }

    dd_div.lastChild.style.borderBottom = "none";

    // Size and position the menu appropriately.
    position_menu(calling_obj, dd_div, dd_ifrm, context);

    // When clicking outside of the menu, close the menu.
    dd_div.eventFunction = function(evt) {
      var itemClicked = (evt && evt.target) ? evt.target : window.event.srcElement;
      if ((!itemClicked) || (itemClicked.id != calling_obj.id + '_div')) {
        manipulateDD(selObjID, false, false, calling_obj);
      }
    };
    eventAttach(document.body, 'onmousedown', dd_div.eventFunction);
  }
  else {
    // Hide the dropdown if that's what we want to do
    calling_obj.removeChild(calling_obj.lastChild);
    calling_obj.removeChild(calling_obj.lastChild);
    eventDetach(document.body, 'onmousedown', dd_div.eventFunction);
    dd_ifrm = null;
    dd_div = null;
    return false;
  }
}


/* Size and position the menu contents.
*/
function position_menu(calling_obj, dd_div, dd_ifrm, context) {
  if (!dd_div.childNodes[0]) {
    return;
  }
  dd_div.style.zIndex = "41";
  dd_ifrm.style.zIndex = "40";
  dd_ifrm.style.overflow = "hidden";
  dd_ifrm.style.position = "absolute";
  dd_div.style.visibility = "visible";
  dd_div.style.position = "absolute";
  dd_div.style.overflowY = "auto";

  var par = calling_obj;
  var down = par.offsetHeight;
  var over = 0;
  while(par.offsetParent) {
    // In IE, there's an issue where the first child being a floated right element confuses offsetLeft
    // We'll check for the specific class, for now
    if (isMSie && par.firstChild.offsetLeft == par.offsetLeft && par.firstChild.className && par.firstChild.className.match(/menubtn/)) {
      //If we did have the floated menu button, check for the offset for the second element, which is
      // what the offset will really be
      if (par.children[1]) {
        over += par.children[1].offsetLeft;
      }
    }
    else {
      over += par.offsetLeft;
    }

    if (par.id != "fixed_content") {
      down += par.offsetTop;
    }
    par = par.offsetParent;
  }

  border_width = 1;

  dd_div.style.top = down + 'px';
  dd_div.style.left = over + border_width + 'px';

  calling_obj.appendChild(dd_ifrm);
  calling_obj.appendChild(dd_div);

  fixed_con = document.getElementById('fixed_content');
  var par_obj = (fixed_con) ? fixed_con : document.body;
  var avail_top = (par_obj.scrollTop * -1) - calling_obj.offsetHeight;
  var avail_bottom = par_obj.clientHeight + par_obj.scrollTop;
  var avail_left = 0;
  var system_scrollbar_width = get_scrollbar_width();
  new_par = calling_obj;
  while (new_par && new_par != par_obj) {
    avail_top += (new_par.offsetTop - new_par.scrollTop);
    avail_bottom -= (new_par.offsetTop);
    avail_left += new_par.offsetLeft;
    new_par = new_par.offsetParent;
  }
  avail_bottom -= calling_obj.offsetHeight;
  if (avail_bottom < 0) { avail_bottom = 0; }
  var avail_right = (par_obj.clientWidth - avail_left);

  row_height = dd_div.childNodes[0].offsetHeight;
  var h = 0;
  for (i = 0; i < dd_div.childNodes.length; i++) {
    h += dd_div.childNodes[i].offsetHeight;
  }

  var height_val = dd_div.offsetHeight;

  // If the div is too large to go down...
  if (height_val > avail_bottom) {
    max_height = 0;

    // If there's more room below than above, fit it below
    if (avail_top < avail_bottom) {
      desired_max = (avail_bottom - (border_width * 2) - row_height);
      while (max_height < desired_max) {
        max_height += row_height;
      }
      dd_div.style.height = max_height;
      // IE and other browsers deal with adding the
      if (isMSie) {
        dd_div.style.width = (dd_div.offsetWidth - system_scrollbar_width) + "px";
      }
      else {
        dd_div.style.width = (dd_div.offsetWidth + system_scrollbar_width) + "px";
      }

    // Otherwise, fit it above
    } else {
      if (height_val <= avail_top) {
        down -= (height_val + calling_obj.offsetHeight);
      } else {
        desired_max = (avail_top - (border_width * 2) + (row_height * .5))
        while (max_height < desired_max) {
          max_height += row_height;
        }
        if (max_height < avail_bottom) {
          desired_max = (avail_bottom - (border_width * 2));
          max_height = 0;
          while (max_height < desired_max) {
            max_height += row_height;
          }
        }
        dd_div.style.height = max_height + 2;
        down -= (max_height + calling_obj.offsetHeight);
      }
    }
    dd_div.style.top = down + 'px';
  }

  // Handle left/right positioning if it's a context menu
  if (context && (avail_right < (dd_div.offsetWidth + 5))) {
    dd_div.style.left = avail_left - dd_div.offsetWidth + calling_obj.offsetWidth;
  }

  cNodes = dd_div.childNodes;

  var co_width = calling_obj.offsetWidth;
  var dd_width = dd_div.offsetWidth;

  owidth = co_width > dd_width ? co_width : dd_width;
  owidth -= (border_width * 2);

  for (i = 0; i < cNodes.length; i++) {
    var orig_width = (cNodes[i].offsetWidth < dd_width) ? cNodes[i].offsetWidth : dd_width;
    cNodes[i].setAttribute('orig_width', orig_width);
    cNodes[i].style.width = owidth + 'px';
  }

/* We want to do this so that the dropdowns on MTB can display correctly right below the dropdown element.
   But having issues with horizontal scroll. Eventually need to figure this out and implement it.

   require(['jqueryui'], function($){
	$(dd_div).position({
	  my : "left top",
	  at : "left bottom",
	  of : $(calling_obj)
	}).css("display",'inline-block');
	dd_ifrm.style.height = dd_div.offsetHeight;
	dd_ifrm.style.width = owidth + 'px';
	dd_ifrm.style.left = dd_div.style.left;
	dd_ifrm.style.top = dd_div.style.top;
  }); */

  dd_ifrm.style.height = dd_div.offsetHeight;
  dd_ifrm.style.width = owidth + 'px';
  dd_ifrm.style.left = dd_div.style.left;
  dd_ifrm.style.top = dd_div.style.top;
  dd_div.focus();
}


function get_scrollbar_width() {
  var system_scrollbar_width = (document.body.offsetWidth - document.body.clientWidth - 4);
  return (system_scrollbar_width <= 0) ? 20 : system_scrollbar_width;
}
