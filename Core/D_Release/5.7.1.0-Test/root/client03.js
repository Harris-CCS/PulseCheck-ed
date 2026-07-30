/**********************************************************
 There are good examples of how to do drag-and-drop in Javascript at:
 http://tool-man.org/examples/sorting.html

 **********************************************************/
var to_top = null;
var url = null;
var list_values = new Array();
var parsed_url = false;

var DragDrop = {
  par : null,
  iAt : null,
  aS  : null,
  firstContainer : null,
  lastContainer : null,
  update_box : null,

  /*
  makeListContainer - Turns a regular list into a drag and drop-enabled list
  Parameters:
    list:       The list object to make drag and drop-enabled
                  Ex: list_obj = document.getElementById('list1');
                  list=list_obj
    u_box:      Update box, the ID of a text field that stores the contents of a list,
                in the order that they appear in the list
                  Ex: "list1_value"
    to_top_val: Boolean true/false.  If true, items dropped into a list will automatically
                go to the top of the list.  If false, items dropped into the list will
                go into the list in the position where they were dropped.  The latter mode
                is slightly slower because the lists are constantly manipulated.
    url_val:    The URL where AJAX data is submitted.
                  Ex: "ibex5a?ajax=1&m=m&w=m&p=20050630120056"
    list_vals:  The ID of a hidden/text field that contains a comma-delimited list of
                all drag and drop-enabled list IDs.  This is used to retrieve the values
                of the lists when making AJAX calls.
                  Ex: <INPUT TYPE=HIDDEN NAME=list_value_fields VALUE="list1_value,list2_value">
                  list_vals = "list_value_fields"
  */
  makeListContainer : function(list,u_box,to_top_val,url_val,list_vals) {
    // each container becomes a linked list node
    if (this.firstContainer == null) {
      this.firstContainer = this.lastContainer = list;
      list.previousContainer = null;
      list.nextContainer = null;
    } else {
      list.previousContainer = this.lastContainer;
      list.nextContainer = null;
      this.lastContainer.nextContainer = list;
      this.lastContainer = list;
    }

    if (u_box) {
       this.update_box = document.getElementById(u_box);
       this.update_box.value = check_con(list);
    }

    if (to_top_val) { to_top = to_top_val; }

    // Tell the nodes where they are allowed to go
    if(document.getElementById("fixed_content")) {
      aS = document.getElementById("fixed_content");
    } else {
      aS = document.body;
    }

    if (url_val) {
      url = url_val;
    }

    if (list_vals) {
      list_values_obj = document.getElementById(list_vals);
      if (list_values_obj) {
        list_values = list_values_obj.value.split(",");
      }
    }

    // these functions are called when an item is dragged over
    // a container or out of a container bounds.  onDragOut
    // is also called when the drag ends with an item having
    // been added to the container
    list.onDragOver = new Function();
    list.onDragOut = new Function();

    var items = list.getElementsByTagName("li");
    for (var i = 0; i < items.length; i++) {
      DragDrop.makeItemDragable(items[i],u_box);
    }
  },

  makeItemDragable : function(item) {
    Drag.makeDraggable(item);
    item.setDragThreshold(5);

    // tracks if the item is currently outside all containers
    item.isOutside = false;

    item.onDragStart = DragDrop.onDragStart;
    item.onDrag = DragDrop.onDrag;
    item.onDragEnd = DragDrop.onDragEnd;
  },

  onDragStart : function(nwPosition, sePosition, nwOffset, seOffset) {
    // update all container bounds, since they may have changed
    // on a previous drag
    //
    // could be more smart about when to do this
    var container = DragDrop.firstContainer;
    par = this.parentNode;
    iAt = DragUtils.nextItem(this) || null;

    while (container != null) {
      container.northwest = Coordinates.northwestOffset(container, true);
      container.southeast = Coordinates.southeastOffset(container, true);
      container = container.nextContainer;
    }

    // item starts out over current parent
    this.parentNode.onDragOver();
  },

  onDrag : function(nwPosition, sePosition, nwOffset, seOffset) {
    // check if we were nowhere
    if (this.isOutside) {
      // check each container to see if in its bounds
      var container = DragDrop.firstContainer;

      while (container != null) {
        if ((nwOffset.inside(container.northwest, container.southeast)) ||
           (seOffset.inside(container.northwest, container.southeast))) {
          // we're inside this one
          container.onDragOver();
          this.isOutside = false;

          // since isOutside was true, the current parent is a
          // temporary clone of some previous container node and
          // it needs to be removed from the document
          var tempParent = this.parentNode;
          tempParent.removeChild(this);
          if (!to_top) {
             container.appendChild(this);
          } else {
             container.insertBefore(this,DragDrop.firstItem(container));
          }
          tempParent.parentNode.removeChild(tempParent);
          break;
        }
        container = container.nextContainer;
      }
      // we're still not inside the bounds of any container
      if (this.isOutside) { return; }

    // check if we're outside our parent's bounds
    } else if (!(nwOffset.inside(this.parentNode.northwest, this.parentNode.southeast)) ||
                (seOffset.inside(this.parentNode.northwest, this.parentNode.southeast))) {

      this.parentNode.onDragOut();
      this.isOutside = true;

      // check if we're inside a new container's bounds
      var container = DragDrop.firstContainer;
      while (container != null) {
        if (nwOffset.inside(container.northwest, container.southeast)) {
          // we're inside this one
          container.onDragOver();
          this.isOutside = false;
          this.parentNode.removeChild(this);
          if (!to_top) {
            container.appendChild(this);
          } else {
            container.insertBefore(this,DragDrop.firstItem(container));
          }
          break;
        }
        container = container.nextContainer;
      }

      // if we're not in any container now, make a temporary clone of
      // the previous container node and add it to the document
      if (this.isOutside) {
        var tempParent = this.parentNode.cloneNode(false);
        this.parentNode.removeChild(this);
        tempParent.appendChild(this);
        aS.appendChild(tempParent);
        return;
      }
    }

    // if we get here, we're inside some container bounds, so we do
    // everything the original dragsort script did to swap us into the
    // correct position
    var parent = this.parentNode;

    var item = this;
    var next = DragUtils.nextItem(item);
    while (next != null && this.offsetTop >= next.offsetTop - 2) {
      var item = next;
      var next = DragUtils.nextItem(item);
    }

    if (this != item) {
      if (!to_top) { DragUtils.swap(this, next); }
      return;
    }

    if (!to_top) {
      var item = this;
      var previous = DragUtils.previousItem(item);
      while (previous != null && this.offsetTop <= previous.offsetTop + 2) {
        var item = previous;
        var previous = DragUtils.previousItem(item);
      }
    }

    if (this != item) {
      if (!to_top) { DragUtils.swap(this, item); }
      return;
    }
  },

  onDragEnd : function(nwPosition, sePosition, nwOffset, seOffset) {
     prev_list_val_obj = document.getElementById(par.id + "_value");
     cur_list_val_obj = document.getElementById(this.parentNode.id + "_value");

    if (this.isOutside) {
      this.parentNode.removeChild(this);
      newI = document.createElement("LI");
      newI.setAttribute("innerHTML",this.innerHTML);
      DragDrop.makeItemDragable(newI);
      if (iAt) { par.insertBefore(newI,iAt); } else {
        if (to_top) {
          par.insertBefore(newI,DragDrop.firstItem(par));
        } else {
          par.appendChild(newI);
        }
      }

      // Update the list of nodes contained in the list that this node came from
      if (prev_list_val_obj) {
        prev_list_val_obj.value = check_con(par);
        if (url) {
          ajax(url,list_values);
        }
      }
      return;
    }

    // Update the list of nodes contained in the list that this node came from
    if (prev_list_val_obj) {
      prev_list_val_obj.value = check_con(par);
      if (url) { ajax(url,list_values); }
    } else if (par.children.length<=1) {
      par.style.background="#eeeeee";
    }

    // Update the list of nodes contained in the list that this node now belongs to
    if (cur_list_val_obj) {
      cur_list_val_obj.value = check_con(this.parentNode);
      if (url) { ajax(url,list_values); }
      if (this.parentNode.children.length <= 1) {
        this.parentNode.style.background="#eeeeee";
      }
    } else if (this.parentNode.children.length>1) {
      this.parentNode.style.background="#F0F7FE";
    }
    this.parentNode.onDragOut();
    this.style.top = "0px";
    this.style.left = "0px";
  },

  firstItem : function(list) {
    return list.getElementsByTagName("li").item(0);
  }
};

var DragUtils = {
  swap : function(item1, item2) {
    var parent = item1.parentNode;
    parent.removeChild(item1);
    parent.insertBefore(item1, item2);
    item1.style["top"] = "0px";
    item1.style["left"] = "0px";
  },

  nextItem : function(item) {
    var sibling = item.nextSibling;
    while (sibling != null) {
      if (sibling.nodeName == item.nodeName) return sibling;
      sibling = sibling.nextSibling;
    }
    return null;
  },

  previousItem : function(item) {
    var sibling = item.previousSibling;
    while (sibling != null) {
      if (sibling.nodeName == item.nodeName) return sibling;
      sibling = sibling.previousSibling;
    }
    return null;
  }
};

/*
 * drag.js - click & drag DOM elements
 *
 * originally based on Youngpup's dom-drag.js, www.youngpup.net
 */

/**********************************************************
 Further modified from the example by Tim Taylor
 http://tool-man.org/examples/sorting.html

 Changed onMouseMove where it calls group.onDrag and then
 adjusts the offset for changes to the DOM.  If the item
 being moved changed parents it would be off so changed to
 get the absolute offset (recursive northwestOffset).

 **********************************************************/

var Drag = {
  BIG_Z_INDEX : 10000,
  group : null,
  isDragging : false,

  makeDraggable : function(group) {
    group.handle = group;
    group.handle.group = group;

    group.minX = null;
    group.minY = null;
    group.maxX = null;
    group.maxY = null;
    group.threshold = 0;
    group.thresholdY = 0;
    group.thresholdX = 0;

    group.onDragStart = new Function();
    group.onDragEnd = new Function();
    group.onDrag = new Function();

    // TODO: use element.prototype.myFunc
    group.setDragHandle = Drag.setDragHandle;
    group.setDragThreshold = Drag.setDragThreshold;
    group.setDragThresholdX = Drag.setDragThresholdX;
    group.setDragThresholdY = Drag.setDragThresholdY;
    group.constrain = Drag.constrain;
    group.constrainVertical = Drag.constrainVertical;
    group.constrainHorizontal = Drag.constrainHorizontal;

    group.onmousedown = Drag.onMouseDown;
  },

  constrainVertical : function() {
    var nwOffset = Coordinates.northwestOffset(this, true);
    this.minX = nwOffset.x;
    this.maxX = nwOffset.x;
  },

  constrainHorizontal : function() {
    var nwOffset = Coordinates.northwestOffset(this, true);
    this.minY = nwOffset.y;
    this.maxY = nwOffset.y;
  },

  constrain : function(nwPosition, sePosition) {
    this.minX = nwPosition.x;
    this.minY = nwPosition.y;
    this.maxX = sePosition.x;
    this.maxY = sePosition.y;
  },

  setDragHandle : function(handle) {
    this.handle = (handle && handle != null) ? handle : this;
    this.handle.group = this;
    this.onmousedown = null;
    this.handle.onmousedown = Drag.onMouseDown;
  },

  setDragThreshold : function(threshold) {
    if (isNaN(parseInt(threshold))) return;

    this.threshold = threshold;
  },

  setDragThresholdX : function(threshold) {
    if (isNaN(parseInt(threshold))) return;

    this.thresholdX = threshold;
  },

  setDragThresholdY : function(threshold) {
    if (isNaN(parseInt(threshold))) return;

    this.thresholdY = threshold;
  },

  onMouseDown : function(event) {
    event = Drag.fixEvent(event);
    Drag.group = this.group;

    var group = this.group;
    var mouse = event.windowCoordinate;
    var nwOffset = Coordinates.northwestOffset(group, true);
    var nwPosition = Coordinates.northwestPosition(group);
    var sePosition = Coordinates.southeastPosition(group);
    var seOffset = Coordinates.southeastOffset(group, true);

    group.originalOpacity = group.style.opacity;
    group.originalZIndex = group.style.zIndex;
    group.initialWindowCoordinate = mouse;
    // TODO: need a better name, but don't yet understand how it
    // participates in the magic while dragging
    group.dragCoordinate = mouse;

    //Drag.showStatus(mouse, nwPosition, sePosition, nwOffset, seOffset);

    group.onDragStart(nwPosition, sePosition, nwOffset, seOffset);

    // TODO: need better constraint API
    if (group.minX != null)
      group.minMouseX = mouse.x - nwPosition.x +
          group.minX - nwOffset.x;
    if (group.maxX != null)
      group.maxMouseX = group.minMouseX + group.maxX - group.minX;

    if (group.minY != null)
      group.minMouseY = mouse.y - nwPosition.y +
          group.minY - nwOffset.y;
    if (group.maxY != null)
      group.maxMouseY = group.minMouseY + group.maxY - group.minY;

    group.mouseMin = new Coordinate(group.minMouseX, group.minMouseY);
    group.mouseMax = new Coordinate(group.maxMouseX, group.maxMouseY);

    document.onmousemove = Drag.onMouseMove;
    document.onmouseup = Drag.onMouseUp;

    return false;
  },

  showStatus : function(mouse, nwPosition, sePosition, nwOffset, seOffset) {
    window.status =
      "mouse: " + mouse.toString() + "    " +
      "NW pos: " + nwPosition.toString() + "    " +
      "SE pos: " + sePosition.toString() + "    " +
      "NW offset: " + nwOffset.toString() + "    " +
      "SE offset: " + seOffset.toString();
  },

  onMouseMove : function(event) {
    event = Drag.fixEvent(event);
    var group = Drag.group;
    var mouse = event.windowCoordinate;
    var nwOffset = Coordinates.northwestOffset(group, true);
    var nwPosition = Coordinates.northwestPosition(group);
    var sePosition = Coordinates.southeastPosition(group);
    var seOffset = Coordinates.southeastOffset(group, true);

    //Drag.showStatus(mouse, nwPosition, sePosition, nwOffset, seOffset, group.scrollTop);

    if (!Drag.isDragging) {
      if (group.threshold > 0) {
        var distance = group.initialWindowCoordinate.distance(mouse);
        if (distance < group.threshold) return true;
      } else if (group.thresholdY > 0) {
        var deltaY = Math.abs(group.initialWindowCoordinate.y - mouse.y);
        if (deltaY < group.thresholdY) return true;
      } else if (group.thresholdX > 0) {
        var deltaX = Math.abs(group.initialWindowCoordinate.x - mouse.x);
        if (deltaX < group.thresholdX) return true;
      }

      Drag.isDragging = true;
      group.style["zIndex"] = Drag.BIG_Z_INDEX;
      group.style["opacity"] = 0.75;
    }

    // TODO: need better constraint API
    var adjusted = mouse.constrain(group.mouseMin, group.mouseMax);
    nwPosition = nwPosition.plus(adjusted.minus(group.dragCoordinate));
    nwPosition.reposition(group);
    group.dragCoordinate = adjusted;

    // once dragging has started, the position of the group
    // relative to the mouse should stay fixed.  They can get out
    // of sync if the DOM is manipulated while dragging, so we
    // correct the error here
    //
    // TODO: what we really want to do is find the offset from
    // our corner to the mouse coordinate and adjust to keep it
    // the same

    // changed to be recursive/use absolute offset for corrections
    var offsetBefore = Coordinates.northwestOffset(group, true);
    group.onDrag(nwPosition, sePosition, nwOffset, seOffset);
    var offsetAfter = Coordinates.northwestOffset(group, true);

    if (!offsetBefore.equals(offsetAfter)) {
      var errorDelta = offsetBefore.minus(offsetAfter);
      nwPosition = Coordinates.northwestPosition(group).plus(errorDelta);
      nwPosition.reposition(group);
    }

    return false;
  },

  onMouseUp : function(event) {
    event = Drag.fixEvent(event);
    var group = Drag.group;
    var mouse = event.windowCoordinate;
    var nwOffset = Coordinates.northwestOffset(group, true);
    var nwPosition = Coordinates.northwestPosition(group);
    var sePosition = Coordinates.southeastPosition(group);
    var seOffset = Coordinates.southeastOffset(group, true);

    document.onmousemove = null;
    document.onmouseup   = null;
    group.onDragEnd(nwPosition, sePosition, nwOffset, seOffset);

    if (Drag.isDragging) {
      // restoring zIndex before opacity avoids visual flicker in Firefox
      group.style["zIndex"] = group.originalZIndex;
      group.style["opacity"] = group.originalOpacity;
    }

    Drag.group = null;
    Drag.isDragging = false;

    return false;
  },

  fixEvent : function(event) {
    if (typeof event == 'undefined') event = window.event;
    Coordinates.fixEvent(event);

    return event;
  }
};

function check_con(elem) {
  var items = elem.getElementsByTagName("li")
  var array = new Array()
  for (var i = 0, n = items.length; i < n; i++) {
    var item = items[i];
    var cont = item.getAttribute('meta');
    if (!cont) {
      cont = item.innerHTML;
    }
    cont = cont.replace(/\s+$/,"");
    cont = cont.replace(/<\/?[^>]*>/gi,"");
    cont = cont.replace(/&amp;/gi,"&");
    array.push(cont);
  }
  ret = array.join('^')
  return ret;
};

function ajax(url,lists) {
  if (!parsed_url) {
    url_parts = url.split("&");
    q_index = url.indexOf("?");
    query_string = url.substring(q_index+1,url.length);
    action_url = url.substring(0,q_index);
    query_string_parts = query_string.split("&");
    parsed_url = true;
  }

  var macroxmlhttp = null;

  if (window.XMLHttpRequest) {
    // If IE7, Mozilla, Safari, and so on: Use native object.
    macroxmlhttp = new XMLHttpRequest();
  } else {
    try {
      macroxmlhttp = new ActiveXObject("Msxml2.XMLHTTP.6.0");
    }
    catch(e) {
      try {
        macroxmlhttp = new ActiveXObject("Msxml2.XMLHTTP");
      } catch(e) { }
    }
  }
  if (macroxmlhttp != null) {
    try {
      var group_string = ""
      var group_obj = null;
      group_obj = document.getElementById('group_names');
      if (group_obj) {
        group_string = '&group_names=' + encodeURIComponent(group_obj.value);
      }
      var list_string = "";
      for (i=0; i<lists.length; i++) {
        c_list_obj = document.getElementById(lists[i]);
        if (c_list_obj) {
          list_string += '&' + lists[i] + '=' + encodeURIComponent(c_list_obj.value);
        }
      }
      macroxmlhttp.open("POST", action_url, true);
      macroxmlhttp.send("new_group=1&" + query_string_parts.join('&') + group_string + list_string);
    } catch(e) { }
  }
}

/**********************************************************
 Very minorly modified from the example by Tim Taylor
 http://tool-man.org/examples/sorting.html

 Added Coordinate.prototype.inside(northwest, southeast);

 **********************************************************/

var Coordinates = {
  ORIGIN : new Coordinate(0, 0),

  northwestPosition : function(element) {
    var x = parseInt(element.style.left);
    var y = parseInt(element.style.top);

    return new Coordinate(isNaN(x) ? 0 : x, isNaN(y) ? 0 : y);
  },

  southeastPosition : function(element) {
     return Coordinates.northwestPosition(element).plus(
        new Coordinate(element.offsetWidth, element.offsetHeight));
  },

  northwestOffset : function(element, isRecursive) {
    var offset = new Coordinate(element.offsetLeft, element.offsetTop);

    if (!isRecursive) return offset;

    var parent = element.offsetParent;
    while (parent) {
      offset = offset.plus(new Coordinate(parent.offsetLeft, parent.offsetTop));

      // Added to handle offsets within scrollable elements on the page...
      // Keeps offset relative to top left of page instead of top left of scrollable element.
      if (parent.scrollTop) {
         offset = offset.minus(new Coordinate(0, parent.scrollTop));
      }
      if (parent.style.paddingTop) {
          newOff = parent.style.paddingTop;
          newOff = newOff.replace(/[^-0-9\.]/g,"");
          offset = offset.minus(new Coordinate(0, newOff));
      }
      if (parent.style.marginTop) {
          newOff = parent.style.marginTop;
          newOff = newOff.replace(/[^-0-9\.]/g,"");
          offset = offset.minus(new Coordinate(0, newOff));
      }
      if (parent.style.paddingLeft) {
          newOff = parent.style.paddingLeft;
          newOff = newOff.replace(/[^-0-9\.]/g,"");
          offset = offset.minus(new Coordinate(newOff, 0));
      }
      if (parent.style.marginLeft) {
         newOff = parent.style.marginLeft;
         newOff = newOff.replace(/[^-0-9\.]/g,"");
         offset = offset.minus(new Coordinate(newOff, 0));
      }
      parent = parent.offsetParent;
    }
    return offset;
  },

  southeastOffset : function(element, isRecursive) {
    return Coordinates.northwestOffset(element, isRecursive).plus(
        new Coordinate(element.offsetWidth, element.offsetHeight));
  },

  fixEvent : function(event) {
    event.windowCoordinate = new Coordinate(event.clientX, event.clientY);
  }
};

function Coordinate(x, y) {
  this.x = x;
  this.y = y;
}

Coordinate.prototype.toString = function() {
  return "(" + this.x + "," + this.y + ")";
}

Coordinate.prototype.plus = function(that) {
  return new Coordinate(this.x + that.x, this.y + that.y);
}

Coordinate.prototype.minus = function(that) {
  return new Coordinate(this.x - that.x, this.y - that.y);
}

Coordinate.prototype.distance = function(that) {
  var deltaX = this.x - that.x;
  var deltaY = this.y - that.y;

  return Math.sqrt(Math.pow(deltaX, 2) + Math.pow(deltaY, 2));
}

Coordinate.prototype.max = function(that) {
  var x = Math.max(this.x, that.x);
  var y = Math.max(this.y, that.y);
  return new Coordinate(x, y);
}

Coordinate.prototype.constrain = function(min, max) {
  if (min.x > max.x || min.y > max.y) return this;

  var x = this.x;
  var y = this.y;

  if (min.x != null) x = Math.max(x, min.x);
  if (max.x != null) x = Math.min(x, max.x);
  if (min.y != null) y = Math.max(y, min.y);
  if (max.y != null) y = Math.min(y, max.y);

  return new Coordinate(x, y);
}

Coordinate.prototype.reposition = function(element) {
  element.style["top"] = this.y + "px";
  element.style["left"] = this.x + "px";
}

Coordinate.prototype.equals = function(that) {
  if (this == that) return true;
  if (!that || that == null) return false;

  return this.x == that.x && this.y == that.y;
}

// returns true of this point is inside specified box
Coordinate.prototype.inside = function(northwest, southeast) {
  if ((this.x >= northwest.x) && (this.x <= southeast.x) &&
    (this.y >= northwest.y) && (this.y <= southeast.y)) {
    return true;
  }
  return false;
}