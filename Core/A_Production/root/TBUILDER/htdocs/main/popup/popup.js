/* Object:  Popup
 *
 * Parameters:
 *              elementId: id to be placed on Popup Layer
 *              options:   options listed below
 *
 * options:
 *           title:         string (default: none),
 *           titleClass:    className around title (default: none),
 *           parent:        parent popup object, dom element, or element id (default: default_popup_container)
 *           width:         string for content (default: shrink-to-fit),
 *           height:        string for content (default: shrink-to-fit),
 *           placeX:        x position (default: at the mouse cursor),
 *           placeY:        y position (default: at the mouse cursor),
 *           onClose:       function (function receives the popup object as the only parameter) (default: none),
 *           movable:       boolean (default: false),
 *           closable:      boolean (default: false),
 *           reusable:      boolean (default: false),
 *           closeOnBlur:   boolean (default: false),
 *
 *           - NEEDS WORK:
 *           resizable:     boolean (default: false),
 *           className:     base className (default: PopupDefault),
 *
 *           - TO DO:
 *           inline:        boolean (default: false),
 *           statusBar:     boolean (default: false),
 *           fullScreen:    boolean (default: false),
 *           disablePage:   boolean (default: false),
 *
 * Methods:
 *          Popup(elementId, options)       : constructor
 *          AddContent(element)             : append element to content area
 *          AddPopup(event)                 : append Popup page (defaults to end of html->body)
 *          MakeCloser(element, runClose)   : turns element into a closer for the Popup
 *                                            (runClose is an optional function that is executed before closing)
 *                                            (runClose receives the event object as the only parameter)
 *                                            (if runClose returns true, the popup is not closed)
 *          MakeMover(element)              : turns element into a mover for the Popup
 *          MakeResizer(element)            : turns element into a resizer for the Popup
 *          Close(event)                    : closes the Popup (event is not needed for method calls)
 *
 *          - Advanced
 *          SizeDiv(x,y)    : sets the size of the content element
 *          PlaceDiv(x,y)   : sets the position of the Popup
 *          PlaceIframe()   : places the iframe exactly under the Popup
 *          Move(e)         : the onmousedown event handler for the Mover element
 *          Resize(e)       : the onmousedown event handler for the Resizer element
 *
 *          - Internal
 *          _Moving(e)      : the onmousemove event hander for move
 *          _Moved(e)       : the onmouseup event hander for move
 *          _Resizing(e)    : the onmousemove event hander for resize
 *          _Resized(e)     : the onmouseup event handler for resize
 *          _GetContainer() : get the parent element to append the popup to
 *          _GetTitleBar()  : build and return the title bar
 *          _GetPlace(XorY) : get saved or default x or y position
 *          _CloseLast(e)   : close the previous popup
 *          _Style(element) : get the current style object of element or the popup's div
 *
 * Properties:
 *             elementId    : Popup div's id
 *             options      : options parameters
 *             content      : Popup's content element
 *             div          : Popup's div element
 *             iframe       : Popup's iframe element
 *
 * Example:
 *          var myPopup = new Popup('myPopupId', {
 *              'title'    : 'My Popup',
 *              'movable'  : true,
 *              'closable' : true,
 *              'width'    : '400px'
 *          });
 *          myPopup.AddContent(myElement);
 *          myPopup.AddPopup();
 *
 */
function Popup(elementId, options) {
    this.elementId = elementId;
    this.options = options;
    this.content = document.createElement('div');
    this.content.className = 'PopupDefaultContent';
    this.opened = false;
    this.div = '';
    this.iframe = '';
    this.children = document.createElement('div');
    if ((typeof jQuery == 'undefined' || typeof require == 'undefined') && parent) {
        var theParent = parent;
        while (theParent.parent) {
            theParent = theParent.parent;
            if (typeof theParent.jQuery != 'undefined' && typeof theParent.require != 'undefined') {
                break;
            }
        }
        jQuery = theParent.jQuery;
        require = theParent.require;
    }
}

Popup.prototype.AddContent = function(element) {
    if (typeof element == 'string') {
        element = document.createTextNode(element);
    }
    this.content.appendChild(element);
}

Popup.prototype.AddPopup = function(e) {
    var container = this._GetContainer();
    if (this.options.closeOnBlur) {
        if (e) {
            e.cancelBubble = true;
        }
        var outerClicker = container.parentNode;
        if (outerClicker.lastPopupId) {
            outerClicker.onclick(e);
        }
        outerClicker.onclick = this._CloseLast;
        outerClicker.oncontextmenu = this._CloseLast;
        outerClicker.lastPopupId = this.elementId;
    }
    this.opened = true;

    var self = this;
    jQuery('#fixed_content').on('scroll.popup', function() {
        self.PlaceDiv(e);
    });

    if (this.options.reusable) {
        var popupDiv = document.getElementById(this.elementId);
        if (popupDiv) {
            var popupObj = jQuery(popupDiv).data('obj');
            this.div = popupDiv;
            this.iframe = popupObj.iframe;
            this.options = popupObj.options;
            this.content = popupObj.content;
            jQuery(popupDiv).data('obj', this).show();
            this.PlaceDiv(e);
            return this.div;
        }
    }
    var popupDiv = document.createElement('div');
    popupDiv.id = this.elementId;
    popupDiv.className = 'PopupDefault';
    if (this.options.className) {
        popupDiv.className += ' '+this.options.className;
    }
    jQuery(popupDiv).data('obj', this);

    if (this.options.closeOnBlur) {
        popupDiv.onclick = this._CloseLast;
        popupDiv.oncontextmenu = this._CloseLast;
    }

    var title = this._GetTitleBar();
    if (title) {
        popupDiv.appendChild(title);
    }

    popupDiv.appendChild(this.content);

    if (this.options.resizable) {
        var resizer = document.createElement('span');
        resizer.className = 'PopupDefaultResizer';
        resizer.innerHTML = '#';
        popupDiv.appendChild(this.MakeResizer(resizer));
    }
    popupDiv.appendChild(this.children);
    this.div = popupDiv;

    var iframe = document.createElement('iframe');
    iframe.className = 'PopupDefaultIframe';
    this.iframe = iframe;

    container.appendChild(popupDiv);
    container.appendChild(iframe);

    this.SizeDiv();
    jQuery(popupDiv).show();
    this.PlaceDiv(e);

    return this.div;
}

Popup.prototype.SizeDiv = function(x,y) {
    if (typeof x != 'number') {
        x = this.options.width ? parseInt(this.options.width) + "px" : 'auto';
        y = this.options.height ? parseInt(this.options.height) + "px" : 'auto';
    }
    this.content.style.width = x;
    this.content.style.height = y;
    if (this.div) {
        if (this.div.firstChild != this.content) {
            var titleBar = this.div.firstChild;
            titleBar.style.width = this.content.offsetWidth;
            if (titleBar.children.length == 2) {
                titleBar.firstChild.style.width = this.content.offsetWidth-20;
            }
        }
        this.PlaceIframe();
    }
    return;
}

Popup.prototype.PlaceDiv = function(x,y) {
    var popupDiv = this.div;
    if (popupDiv) {
        if (this.options.position) {
            var self = this;
            require(['jqueryui'], function(jQuery) {
                jQuery(popupDiv).position(self.options.position);
            });
        }
        else {
            if (typeof y != 'number') {
                var e = x;
                x = this._GetPlace(e,'X');
                y = this._GetPlace(e,'Y');
            }
            popupDiv.style.left = x + "px";
            popupDiv.style.top = y + "px";
            this.children.style.position = 'absolute';
            this.children.style.left = "-" + x + "px";
            this.children.style.top = "-" + y + "px";
            if (this.options.reusable && !this.moving) {
                this.options.placeX = x;
                this.options.placeY = y;
            }
        }
        this.PlaceIframe();
    }
    return;
}

Popup.prototype.PositionDiv = function(pos) {
    require(['jqueryui'], function() {
        jQuery(this.div).position(pos);
    });
}

Popup.prototype.PlaceIframe = function(popupObj) {
    if (!popupObj) {
        popupObj = this;
    }
    var popupDiv = popupObj.div;
    if (popupDiv && popupDiv.parentNode) {
        var iframe = popupObj.iframe;
        iframe.style.display = 'block';
        iframe.style.width = popupDiv.offsetWidth;
        iframe.style.height = popupDiv.offsetHeight;

        var style = popupObj._Style();
        iframe.style.top = style.top;
        iframe.style.left = style.left;
    }
    return;
}

Popup.prototype.MakeCloser = function(element, runClose) {
    jQuery(element).data({popupId: this.elementId, runClose: runClose}).on('click', this.Close);
    return element;
}

Popup.prototype.MakeMover = function(element) {
    jQuery(element).data('popupId', this.elementId).on('mousedown', this.Move).on('select', false);
    return element;
}

Popup.prototype.MakeResizer = function(element) {
    jQuery(element).data('popupId', this.elementId).on('mousedown', this.Resize);
    return element;
}

Popup.prototype.Close = function(e) {
    var popupObj = this;
    var elemData = jQuery(this).data();
    if (elemData.popupId) {
        var popupDiv = document.getElementById(elemData.popupId);
        popupObj = jQuery(popupDiv).data('obj');
        if (elemData.runClose) {
            if (!e) {
                e = window.event;
            }
            if (elemData.runClose.call(this, e)) {
                return;
            }
        }
    }

    for (var i=popupObj.children.childNodes.length; i>0; i-=2) {
        jQuery(popupObj.children.childNodes[i-2]).data('obj').Close();
    }

    if (popupObj.opened && popupObj.div) {
        popupObj.opened = false;
        if (popupObj.options.reusable) {
            popupObj.div.style.display = 'none';
            popupObj.iframe.style.display = 'none';
        }
        else {
            popupObj.div.parentNode.removeChild(popupObj.div);
            popupObj.div = '';
            popupObj.iframe.parentNode.removeChild(popupObj.iframe);
            popupObj.iframe = '';
        }
    }

    if (typeof popupObj.options.onClose == 'function') {
        popupObj.options.onClose(popupObj);
    }
    return;
}

Popup.prototype.Move = function(e) {
    if (!e) {
        e = window.event;
    }
    var popupDiv = document.getElementById(jQuery(this).data('popupId'));
    var popupData = jQuery(popupDiv).data();
    var popupObj = popupData.obj;
    Popup.movingId = popupObj.elementId;
    popupObj.moving = {
        'startX' : parseInt(popupDiv.offsetLeft)-e.clientX,
        'startY' : parseInt(popupDiv.offsetTop)-e.clientY
    };
    document.onmousemove = popupObj._Moving;
    document.onmouseup = popupObj._Moved;
    return false;
}

Popup.prototype.Resize = function(e) {
    if (!e) {
        e = window.event;
    }
    var popupDiv = document.getElementById(jQuery(this).data('popupId'));
    var popupData = jQuery(popupDiv).data();
    var popupObj = popupData.obj;
    Popup.resizingId = popupObj.elementId;
    popupObj.resizing = {
        'startX' : parseInt(popupObj.content.offsetWidth)-e.clientX,
        'startY' : parseInt(popupObj.content.offsetHeight)-e.clientY
    };
    document.onmousemove = popupObj._Resizing;
    document.onmouseup = popupObj._Resized;
    return;
}

Popup.prototype._Moving = function(e) {
    if (!e) {
        e = window.event;
    }
    // calling getElementById because the id has a . in it, which jQuery doesn't know isn't a css class
    var popupObj = jQuery(document.getElementById(Popup.movingId)).data('obj');
    var moveX = e.clientX+popupObj.moving.startX;
    var moveY = e.clientY+popupObj.moving.startY;
    popupObj.PlaceDiv(moveX,moveY);
    return;
}

Popup.prototype._Resizing = function(e) {
    if (!e) {
        e = window.event;
    }
    // calling getElementById because the id has a . in it, which jQuery doesn't know isn't a css class
    var popupObj = jQuery(document.getElementById(Popup.resizingId)).data('obj');
    var sizeX = e.clientX+popupObj.resizing.startX;
    var sizeY = e.clientY+popupObj.resizing.startY;
    popupObj.SizeDiv(sizeX,sizeY);
    return;
}

Popup.prototype._Moved = function(e) {
    if (!e) {
        e = window.event;
    }
    var popupDiv = document.getElementById(Popup.movingId);
    var popupObj = jQuery(popupDiv).data('obj');

    // cleanup
    delete Popup.movingId;
    delete popupObj.moving;
    document.onmousemove = null;
    document.onmouseup = null;

    var moveX = parseInt(popupDiv.offsetLeft);
    var moveY = parseInt(popupDiv.offsetTop);
    if (moveX < 0) {
        moveX = 0;
    }
    if (moveY < 0) {
        moveY = 0;
    }
    popupObj.PlaceDiv(moveX,moveY);

    return;
}

Popup.prototype._Resized = function(e) {
    if (!e) {
        e = window.event;
    }
    var popupDiv = document.getElementById(Popup.resizingId);
    var popupObj = jQuery(popupDiv).data('obj');

    // cleanup
    delete Popup.resizingId;
    delete popupObj.resizing;
    document.onmousemove = null;
    document.onmouseup = null;

    return;
}

Popup.prototype._GetContainer = function() {
    var container;
    if (this.options.parent) {
        if (this.options.parent instanceof Popup) {
            container = this.options.parent.children;
        }
        else if (typeof this.options.parent == 'string') {
            container = document.getElementById(this.options.parent);
        }
        else {
            container = this.options.parent;
        }
    }
    if (!container) {
        container = document.getElementById('default_popup_container');
        if (!container) {
            container = document.createElement('div');
            container.id = 'default_popup_container';
            document.body.appendChild(container);
        }
    }
    return container;
}

Popup.prototype._GetTitleBar = function() {
    if (!this.options.title && !this.options.movable && !this.options.closable) {
        return;
    }
    var titleDiv = document.createElement('div');
    titleDiv.className = 'PopupDefaultTitleBar';
    if (this.options.title) {
        var title = document.createElement('div');
        title.className = 'PopupDefaultTitleOuter';
        if (this.options.titleClass) {
            title.className += ' '+this.options.titleClass;
        }
        var text = document.createElement('div');
        text.className = 'PopupDefaultTitleText';
        text.innerHTML = this.options.title;
        title.appendChild(text);
        titleDiv.appendChild(title);
    }
    if (this.options.closable) {
        var close = document.createElement('img');
        close.className = 'PopupDefaultCloser';
        close.src = 'tbuilder/htdocs/main/popup/close.gif';
        titleDiv.appendChild(this.MakeCloser(close));
    }
    if (this.options.movable) {
        this.MakeMover(titleDiv);
        titleDiv.className += ' PopupDefaultMover';
    }
    return titleDiv;
}

Popup.prototype._GetPlace = function(e,XorY) {
    var place;
    if (typeof this.options['place'+XorY] == 'number') {
        place = this.options['place'+XorY];
    }
    else {
        place = (XorY == 'X') ? document.body.scrollLeft : document.body.scrollTop;
        place += e['client'+XorY];
    }
    return place;
}

Popup.prototype._CloseLast = function(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    var startObj = e.srcElement || e.target;

    if (typeof this.lastPopupId != 'undefined') {
        var popupDiv = document.getElementById(this.lastPopupId);
        if (popupDiv) {
            while (startObj = startObj.parentNode) {
                if (startObj.className == 'calendar') {
                    return;
                }
                if (startObj.nodeName == 'BODY') {
                    break;
                }
            }
            jQuery(popupDiv).data('obj').Close();
            this.lastPopupId = null;
        }
    }
    return;
}

Popup.prototype._Style = function(element) {
    if (!element) {
        element = this.div;
    }
    var style;
    if (window.getComputedStyle) {
        style = window.getComputedStyle(element,null);
    }
    else {
        style = element.currentStyle;
    }
    return style;
}

