//-------------------------- Model (TBuilder API Classes) --------------------------

Position.includeScrollOffsets = true;

var TBuilder = function(options) {
    this._pk;
    this.name;
    this.element;
    this.parent;
    this.data = {};
    this.children = [];
    this.options = {};
    if (typeof options == 'object') {
        if (options instanceof TBuilder) {
            if (options.options.clazz) {
                this.options.clazz = options.options.clazz;
            }
            while (!options.isEmpty()) {
                var child = options.children[0].detach();
                this.append(child);
            }
        }
        else {
            this.options = options;
        }
    }
}

TBuilder.prototype.getPerlClass = function() {
  return this.clazz;
}

TBuilder.prototype.isEmpty = function() {
    return !this.children.length;
}

TBuilder.prototype.isLayer = function() {
    if (this.parent && this.parent.isLayer()) {
        return true;
    }
    return false;
}

TBuilder.prototype.type = function() {
    var match = this.clazz.split(/::/);
    match.shift();
    var type = match.shift();
    if (type == 'Element' || type == 'Meta') {
        type = match.shift();
    }
    return type;
}

TBuilder.prototype.dropAccept = function() {
    return [this.type()];
}

TBuilder.prototype._lastClassName = function() {
	var match = /.*::(.+?)$/.exec(this.clazz);
	return match[1];
}
TBuilder.prototype.getClassName = function() {
    var className = this.type();
    var specific = this._lastClassName();
    if (className != specific) {
        className += ' '+specific;
    }
    return className;
}

TBuilder.prototype.viewSpec = function() {
    return;
}

TBuilder.prototype.drawChildren = function() {
    if (typeof this.options.showChildren != 'undefined') {
        return this.options.showChildren;
    }
    return this.showChildren;
}

TBuilder.prototype.attach = function(drag, drop) {
    if (!drop) {
        drop = this;
    }
    else {
        drag = drag.model;
        drop = drop.model ? drop.model : drop.lastChild.model;
    }
    if ((drag.parent == drop && drop.children[drop.children.length-1] == drag) ||
        drop.parent == drag ||
        drop == drag) {
        return false;
    }

    if (drag.options.copy) {
        drag = new window[drag.type()](drag);
        if (drag.isEmpty()) {
            drag.destroy();
            return false;
        }
    }
    else {
        var render = drop.topObject() != drag.topObject();
        drag.detach(render);
    }

    if (drag.type() == drop.type()) {
        drop.prepend(drag);
    }
    else {
        drop.append(drag);
    }
    drop.renderAll(true);
}
TBuilder.prototype.topObject = function() {
    var topObject = this;
    while (topObject.parent) {
        topObject = topObject.parent;
    }
    return topObject;
}
TBuilder.prototype.renderAll = function(preview) {
    var topObject = this.topObject();
    topObject.render();
    if (topObject.type() == 'Part' && preview) {
        getPreview();
    }
}
TBuilder.prototype.append = function(drag) {
    drag.parent = this;
    this.children.push(drag);
}
TBuilder.prototype.prepend = function(drag) {
    drag.parent = this.parent;
    var list = this.parent.children;
    for (var i=0; i<list.length; i++) {
        if (list[i] == this) {
            list.splice(i,0,drag);
            break;
        }
    }
}

TBuilder.prototype.render = function(pNode) {
    var origPNode = this.remove();
    if (!pNode) {
        pNode = origPNode;
    }

    if (pNode) {
        this.draw(pNode);
        this.enableDraggable();
        this.enableDroppable();
    }
}

TBuilder.prototype.draw = function(pNode) {
    var element = document.createElement('div');
    element.className = this.getClassName();
    element.model = this;
    this.element = element;
    element.id = this.name;

    pNode.appendChild(element);

    var specs = document.createElement('div');
    element.appendChild(specs);
    var viewSpec = this.viewSpec();
    if (viewSpec) {
        viewSpec.render(specs);
    }

    var children = document.createElement('div');
    children.onmousedown = function(e) {
      if (!e) {
        e = window.event;
      }
      e.cancelBubble = true;
    };
    element.appendChild(children);
    if (this.drawChildren()) {
        children.className = this.childType;
        var start = 0;
        if (typeof this.markupDefinition == 'function') {
            start = this.markupDefinition().start;
        }
        for (var x=start; x<this.children.length; x++) {
            this.children[x].render(children);
        }
    }
}
TBuilder.prototype.remove = function(reset) {
    if (!this.element) {
        return;
    }
    if (document.body.onclick) {
        document.body.click();
    }
    if (reset) {
        delete this.options.showChildren;
    }
    this.disableDroppable();
    this.disableDraggable();
    for (var x=0; x<this.children.length; x++) {
        this.children[x].remove(reset);
    }
    var pNode = this.element.parentNode;
    pNode.removeChild(this.element);
    this.element = '';
    return pNode;
}
TBuilder.prototype.detach = function(render) {
    this.remove(1);
    var list = this.parent ? this.parent.children : [];
    for (var x=0; x<list.length; x++) {
        if (list[x] == this) {
            list.splice(x,1);
            break;
        }
    }
    if (render) {
        this.renderAll(true);
    }
    this.parent = '';
    return this;
}
TBuilder.prototype.destroy = function(render) {
    this.detach(render);
    for (var x=0; x<this.children.length; x++) {
        this.children[x].destroy();
    }
}

TBuilder.prototype.toObject = function() {
    var obj = {
        clazz:this.getPerlClass(),
        name:this.name,
        _pk:this._pk
    };
    obj[this.childType] = [];
    for (var i=0; i<this.children.length; i++) {
        obj[this.childType].push(this.children[i].toObject());
    }
    for (var x in this.data) {
        if (this.data[x] instanceof Field) {
            obj[x] = this.data[x].getValue();
        }
    }
    return obj;
}

TBuilder.prototype.enableDroppable = function() {
    if (this.options.drop) {
        this.disableDroppable();
        Droppables.add(this.element, {accept:this.dropAccept(), onDrop:this.attach});
        if (!this.parent) {
            Droppables.add(this.element.parentNode, {accept:this.dropAccept(), onDrop:this.attach});
        }
    }
}
TBuilder.prototype.disableDroppable = function() {
    if (this.element) {
        Droppables.remove(this.element);
        if (!this.parent) {
            Droppables.remove(this.element.parentNode);
        }
    }
}

TBuilder.prototype.enableDraggable = function() {
    if (this.options.drag) {
        this.disableDraggable();
        this._draggable = new Draggable(this.element, {revert:true});
    }
}
TBuilder.prototype.disableDraggable = function() {
    if (this._draggable) {
        this._draggable.destroy();
    }
}

var Part = function(options) {
    TBuilder.call(this, options);
    this.clazz = 'TBuilder::Element::Part';
    this.childType = 'groups';
    this.showChildren = true;
    this.options.drag = false;
    this.options.drop = true;
}

Part.prototype = new TBuilder();
Part.prototype.constructor = Part;

Part.prototype.dropAccept = function() {
    var accept = TBuilder.prototype.dropAccept.call(this);
    accept.push('Group','Widget','DropAreaFilled');
    return accept;
}

Part.prototype.setNames = function() {
    for (var i=0; i<this.children.length; i++) {
        this.children[i].setNames(i);
    }
}

Part.prototype.append = function(drag) {
    if (drag.type() == 'Widget') {
        var group = new Group();
        group.append(drag);
        drag = group;
    }
    TBuilder.prototype.append.call(this, drag);
}

Part.prototype.draw = function(pNode) {
    this.setNames();
    TBuilder.prototype.draw.call(this, pNode);
}

Group.prototype = new TBuilder();
Group.prototype.constructor = Group;
function Group(options) {
    TBuilder.call(this, options);
    this.clazz = 'TBuilder::Element::Group';
    this.childType = 'widgets';
    this.showChildren = true;
    this.options.drag = true;
    this.options.drop = true;
}

Group.prototype.isLayer = function() {
    if (this.parent && this.parent.type() == 'Markup') {
        return true;
    }
    return false;
}

Group.prototype.getClassName = function() {
    var className = TBuilder.prototype.getClassName.call(this);
    if (this.isLayer()) {
        className += ' Tree';
    }
    return className;
}

Group.prototype.dropAccept = function() {
    var accept = TBuilder.prototype.dropAccept.call(this);
    accept.push('Widget', 'DropAreaFilled');
    return accept;
}

Group.prototype.setNames = function(seq) {
    if (typeof seq == 'undefined') {
        this.name = 'group_'+new Date().getTime();
    }
    if (this.parent) {
        if (this.parent.type() == 'Part') {
            this.name = this.parent.name+'grp_'+seq;
        }
        else if (this.parent.type() == 'Markup') {
            this.name = this.parent.parent.name+'.mrk_'+seq;
        }
    }
    for (var i=0; i<this.children.length; i++) {
        this.children[i].setNames(i);
    }
}

Group.prototype.prepend = function(drag) {
    if (!this.parent || this.isLayer()) {
        while (!drag.isEmpty()) {
            var child = drag.children[0].detach();
            this.append(child);
        }
        return;
    }
    TBuilder.prototype.prepend.call(this,drag);
}

Group.prototype.draw = function(pNode) {
    if (!this.parent) {
        this.setNames();
    }
    TBuilder.prototype.draw.call(this, pNode);
}

Widget.prototype = new TBuilder();
Widget.prototype.constructor = Widget;
function Widget(options) {
    TBuilder.call(this, options);
    this.clazz = this.options.clazz;
    this.childType = 'markups';
    this.showChildren = false;
    this.options.drag = true;
    if (this.clazz.match('Calendar')) {
      this.setCalendarType();
    }
    if (!this.options.copy) {
        this.options.drop = true;
        this.addMarkups();
        this.setData();
    }
}

Widget.prototype.setCalendarType = function() {
  var includeTime = /Time/.test(this.clazz);
  this.clazz = 'TBuilder::Widget::Calendar';
  this.time = new Check({className:'DataInputCheck',label:'Include Time',value:includeTime,inline:true});
  this.getPerlClass = function() {
    var type = this.time.getValue() ? 'DateTime' : 'Date';
    return 'TBuilder::Widget::' + type + 'Calendar';
  }
}

Widget.prototype.setData = function(input) {
    if (this.clazz == 'TBuilder::Widget::PepidCalculator') {
        this.data.label = new Select({className:'Pepid',opts:PepidList});
        return;
    }
    this.data.label = new TextValue({className:'WidgetLabel',maxLength:255});
}

Widget.prototype.detach = function(render) {
    var group = this.parent;
    TBuilder.prototype.detach.call(this,render);
    if (group.isEmpty() && group.parent) {
        group.destroy(render);
    }
    return this;
}

Widget.prototype.addMarkups = function() {
    var count = this.markupDefinition().count;
    for (var i=0; i<count; i++) {
        var markup = new Markup();
        this.append(markup);
    }
}

Widget.prototype.setNames = function(seq) {
    this.name = this.parent.name+'.wgt_'+seq;
    for (var i=0; i<this.children.length; i++) {
        this.children[i].setNames(i);
    }
}

Widget.prototype.markupDefinition = function() {
	var markups = {
        'TBuilder::Widget::Title'             : {count:1, type:'none',layer:false,detail:false},
	    'TBuilder::Widget::SubTitle'          : {count:1, type:'none',layer:false,detail:false},
	    'TBuilder::Widget::Spacer'            : {count:1, type:'none',layer:false,detail:false},
	    'TBuilder::Widget::TextField'         : {count:1, type:'lim', layer:true, detail:true, start:0},
	    'TBuilder::Widget::TextBox'           : {count:1, type:'lim', layer:true, detail:true, start:0},
	    'TBuilder::Widget::Checkbox'          : {count:2, type:'lim', layer:true, detail:true, start:1},
	    'TBuilder::Widget::SuperCheckbox'     : {count:3, type:'lim', layer:true, detail:true, start:1},
	    'TBuilder::Widget::Calendar'          : {count:1, type:'lim', layer:false,detail:true, start:0},
	    'TBuilder::Widget::RadioGroup'        : {count:1, type:'ext', layer:true, detail:true, start:0},
	    'TBuilder::Widget::DropDown'          : {count:2, type:'ext', layer:true, detail:true, start:1},
	    'TBuilder::Widget::SelectBox'         : {count:1, type:'ext', layer:true, detail:true, start:0},
	    'TBuilder::Widget::CheckAll'          : {count:1, type:'none',layer:false,detail:false},
	    'TBuilder::Widget::RiskInfo'          : {count:1, type:'lim', layer:false,detail:false,start:0},
	    'TBuilder::Widget::RiskTutorial'      : {count:1, type:'lim', layer:false,detail:false,start:0},
	    'TBuilder::Widget::PepidCalculator'   : {count:1, type:'none',layer:false,detail:false}
    };
    return markups[this.clazz];
}

Widget.prototype.viewSpec = function() {
    var specs = new FieldGroup();
    if (this.parent.parent && this.parent.parent.type() == 'Markup') {
        specs.add(new Tree({last:(this.parent.children[this.parent.children.length-1] == this)}));
    }
    specs.add(new Empty({width:'25px', display: 'inline-block'}));
    switch (this.clazz) {
        case 'TBuilder::Widget::PepidCalculator':
            specs.add(this.data.label);
            specs.add(new Remover({TBObject:this}));
            return specs;
        case 'TBuilder::Widget::CheckAll':
        case 'TBuilder::Widget::Spacer':
            specs.add(new Empty({width:'130px'}));
            break;
        default:
            specs.add(this.data.label);
            break;

    }
    if (this.markupDefinition().type == 'none') {
        specs.add(new Empty({width:'14px'}));
    }
    else {
        specs.add(new Opener({TBObject:this}));
    }
    specs.add(new Remover({TBObject:this}));
    return specs;
}

Widget.prototype.draw = function(pNode) {
    if (this.options.copy) {
        this.remove();
        var element = document.createElement('div');
        element.className = this.getClassName();
        element.id = this.clazz;
        element.title = this.options.title;
        element.model = this;
        this.element = element;
        pNode.appendChild(element);
        this.options.drop = false;
        return;
    }
    TBuilder.prototype.draw.call(this, pNode);
    if (this.drawChildren() && this.markupDefinition().type == 'ext') {
        var append = document.createElement('div');
        append.className = 'DataMultipleAppend';
        append.innerHTML = 'Add more';
        append.model = this;
        append.onmousedown = null;
        append.onclick = onClickMarkupAppend;
        this.element.lastChild.appendChild(append);
    }
}

Markup.prototype = new TBuilder;
Markup.prototype.constructor = Markup;
function Markup(options) {
  TBuilder.call(this, options);
  this.clazz = 'TBuilder::Meta::Markup';
  this.childType = 'layer';
  this.showChildren = false;
  this.options.drag = true;
  this.options.drop = true;
  this.setData();
}

Markup.prototype.setData = function(input) {
  this.data.label                = new TextValue({className:'MarkupLabel',maxLength:255});
  this.data.wording              = new TextArea({label:'Wording',maxLength:750});
  this.data.score                = new Select({label:'Score',opts:{'':'',D:'Add to score',N:'Force high ROS',E:'Force high score'}});
  this.data.is_abnormal          = new Check({label:'Abnormal'});
  this.data.identifier           = new TextValue({label:'Clinical identifier',maxLength:255});
  this.data.charge_code_prefix   = new TextValue({value:'Q'});
  this.data.charge_code_set      = new Select({label:'Code set',opts:{'':'',X:'Group(QX)',S:'Service(QS)',I:'ICD(QI)',C:'CPT(QC)'}});
  this.data.charge_code_number   = new TextValue({label:'Code number',maxLength:20});
  this.data.risk_factor          = new TextNumber({label:'Risk light',search:risk_factor});
  this.data.risk_alert           = new DataMultiple({label:'Risk content',viewSpec:{type:'TextNumber',search:risk_alert}});
  this.data.mdm                  = new TextValue({label:'MDM',maxLength:3});
}

Markup.prototype.drawChildren = function() {
  if (this.isEmpty()) {
    return false;
  }
  return TBuilder.prototype.drawChildren.call(this);
}

Markup.prototype.index = function() {
    var widget = this.parent;
    var index = widget.children.length;
    while (index--) {
        if (this == widget.children[index]) {
            break;
        }
    }
    return index;
}

Markup.prototype.dropAccept = function() {
    return ['Group','Widget','DropAreaFilled'];
}
Markup.prototype.append = function(drag) {
    if (this.isEmpty()) {
        TBuilder.prototype.append.call(this,new Group());
    }
    switch (drag.type()) {
        case 'DropAreaFilled':
            if (drag.parent == this) {
                return false;
            }
        case 'Group':
            while (!drag.isEmpty()) {
                var widget = drag.children[0].detach();
                this.children[0].append(widget);
            }
            break;
        case 'Widget':
            this.children[0].append(drag);
            break;
        default:
    }
    this.options.showChildren = true;
}
Markup.prototype.enableDroppable = function() {
    this.disableDroppable();
    //Droppables.add(this.element, {accept:'Markup', onDrop:this.attach});
    var drop_zone = $(this.element).getElementsByClassName('DropArea');
    if (drop_zone.length && !drop_zone[0].className.match('Disabled')) {
        Droppables.add(drop_zone[0], {accept:this.dropAccept(), onDrop:this.attach});
    }
}
Markup.prototype.disableDroppable = function() {
    if (this.element) {
        //Droppables.remove(this.element);
        var drop_zone = $(this.element).getElementsByClassName('DropArea');
        if (drop_zone.length && !drop_zone[0].className.match('Disabled')) {
            Droppables.remove(drop_zone[0]);
        }
    }
}

Markup.prototype.enableDraggable = function() {
    this.disableDraggable();
    //this._draggable = new Draggable(this.element, {revert:true});
    var layer_filled = $(this.element).getElementsByClassName('DropAreaFilled');
    if (layer_filled.length) {
        this._layer = new Draggable(layer_filled[0], {revert:true});
    }
}
Markup.prototype.disableDraggable = function() {
    /*
    if (this._draggable) {
        this._draggable.destroy();
    }
    */
    if (this._layer) {
        this._layer.destroy();
    }
}

Markup.prototype.setNames = function(seq) {
    this.name = this.parent.name+'.markup_'+seq;
    if (!this.isEmpty()) {
        this.children[0].setNames(seq);
    }
}

Markup.prototype.definition = function() {
    return this.parent.markupDefinition();
}

Markup.prototype.viewSpec = function() {
    var specs = new FieldGroup();

    if (this.parent.clazz.match('Risk')) {
        specs.add(new Label({label:'Risk content',className:'DataLabel'}));
        specs.add(this.data.risk_alert.firstValue());
        return specs;
    }

    var def = this.definition();
    if (!def.layer) {
        specs.add(new Empty({width:'18px'}));
    }
    else if (this.isLayer()) {
        specs.add(new DropArea({disabled:true}));
    }
    else {
        specs.add(new DropArea({TBObject:this}));
    }

    if (def.type == 'ext') {
        specs.add(this.data.label);
    }
    else if (this.parent.clazz.match('Checkbox')) {
        if (this == this.parent.children[1]) {
            specs.add(new Label({className:'MarkupLabel',label:"(True)"}));
        }
        else if (this == this.parent.children[2]) {
            specs.add(new Label({className:'MarkupLabel',label:"(False)"}));
        }
        specs.add(new Empty({width:'30px'}));
    }
    else if (this.parent.clazz.match('Calendar')) {
      specs.add(this.parent.time);
    }
    else {
        specs.add(new Empty({width:'165px'}));
    }

    if (def.detail) {
        specs.add(new Opener({TBObject:this,viewSpec:[
            this.data.wording,
            this.data.is_abnormal,
            this.data.charge_code_set,
            this.data.charge_code_number,
            this.data.identifier,
            new Divider(),
            new Expander({label:'Scoring',viewSpec:[
              this.data.score,
              new Divider(),
              this.data.mdm
            ]}),
            new Divider(),
            new Expander({label:'Risk',viewSpec:[
                this.data.risk_factor,
                new Divider(),
                this.data.risk_alert
            ]})
        ]}));
    }
    if (def.type == 'ext') {
        specs.add(new Mover({TBObject:this}));
        specs.add(new Remover({TBObject:this}));
    }
    return specs;
}

Markup.prototype.draw = function(pNode) {
    TBuilder.prototype.draw.call(this,pNode);
    if (!this.isEmpty()) {
        var layer = document.createElement('span');
        layer.className = 'DropAreaFilled';
        layer.model = this.children[0];
        layer.onclick = function() {
            var markup = this.model.parent;
            markup.options.showChildren = !markup.options.showChildren;
            markup.renderAll();
        }
        var drop_zone = $(this.element).getElementsByClassName('DropArea');
        if (drop_zone.length && !drop_zone[0].className.match('Disabled')) {
            drop_zone[0].appendChild(layer);
        }
    }
}

function toTBuilder(obj) {
    var match = obj.clazz.split(/::/);
    match.shift();
    var type = match.shift();
    if (type == 'Element' || type == 'Meta') {
        type = match.shift();
    }
    var TBObject = new window[type]({clazz:obj.clazz});
    TBObject.name = obj.name;
    TBObject._pk = obj._pk;
    if (obj[TBObject.childType]) {
        var children = [];
        if (obj[TBObject.childType] instanceof Array) {
            children = obj[TBObject.childType];
        }
        else {
            children.push(obj[TBObject.childType]);
        }
        for (var i=0; i<children.length; i++) {
            var child = toTBuilder(children[i]);
            child.parent = TBObject;
            TBObject.children[i] = child;
        }
    }
    for (var x in TBObject.data) {
        if (TBObject.data[x] instanceof Field) {
            if (!obj[x] || obj[x] == 0) {
                continue;
            }
            TBObject.data[x].setValue(obj[x]);
        }
    }
    return TBObject;
}

// Field objects for displaying
// Data objects for attributes

var Field = function(options) {
    this.options = options || {};
    this.type = ['Field'];
}

Field.prototype.getClassName = function() {
    var className = this.type.join(' ');
    if (this.options.className) {
        className += ' '+this.options.className;
    }
    return className;
}

Field.prototype.makeElement = function(pNode) {
    var element = document.createElement('span');

    element.className = this.getClassName();
    pNode.appendChild(element);
    return element;
}

FieldGroup.prototype = new Field();
FieldGroup.prototype.constructor = FieldGroup;
function FieldGroup(options) {
    Field.call(this, options);
    this.type.push('FieldGroup');
    this.children = [];
    if (this.options.viewSpec) {
        for (var i=0; i<this.options.viewSpec.length; i++) {
            this.add(this.options.viewSpec[i]);
        }
    }
}

FieldGroup.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    for (var i=0; i<this.children.length; i++) {
        this.children[i].render(element);
    }
    pNode.appendChild(element);
}

FieldGroup.prototype.add = function(field) {
    if (!(field instanceof Field)) {
        field = toField(field);
    }
    if (field) {
        this.children.push(field);
    }
}

var DataMultiple = function(options) {
    Field.call(this, options);
    this.type.push('DataMultiple');
    this.values = [];
}

DataMultiple.prototype = new Field();
DataMultiple.prototype.constructor = DataMultiple;

DataMultiple.prototype.setValue = function(value) {
    var values = value.split(',');
    for (var i=0; i<values.length; i++) {
        if (values[i]) {
            this.add(values[i]);
        }
    }
}

DataMultiple.prototype.getValue = function() {
    var values = [];
    for (var i=0; i<this.values.length; i++) {
        var value = this.values[i].getValue();
        if (value) {
            values.push(value);
        }
    }
    return values.join(',');
}

DataMultiple.prototype.firstValue = function() {
    if (!this.values.length) {
        this.add();
    }
    return this.values[0];
}

DataMultiple.prototype.render = function(pNode) {
    var element = document.createElement('div');
    element.className = this.getClassName();
    var title = document.createElement('div');
    title.className = 'DataMultipleTitle';
    title.innerHTML = this.options.label;
    element.appendChild(title);
    this.firstValue();
    for (var i=0; i<this.values.length; i++) {
        element.appendChild(this.drawRow(i));
    }
    var more = document.createElement('div');
    more.className = 'DataMultipleAppend';
    more.innerHTML = 'Add more';
    more.model = this;
    more.onclick = this.add;
    element.appendChild(more);
    pNode.appendChild(element);
}

DataMultiple.prototype.drawRow = function(value) {
    if (typeof value == 'number') {
        value = this.values[value];
    }
    var element = document.createElement('div');
    element.className = 'DataMultipleRow';
    var row = new FieldGroup({viewSpec:[
        value,
        new Remover({model:this,row:value,element:element})
    ]});
    row.render(element);
    return element;
}

DataMultiple.prototype.add = function(value) {
    var model = this;
    var render;
    if (typeof this.model != 'undefined') {
        model = this.model;
        render = this;
    }
    var field = toField(model.options.viewSpec);
    model.values.push(field);
    if (render) {
        var pNode = render.parentNode;
        pNode.appendChild(model.drawRow(field));
        pNode.appendChild(render);

    }
    else if (field instanceof Data && value) {
        field.value = value
    }
}

DataMultiple.prototype.remove = function(row) {
    for (var i=0; i<this.values.length; i++) {
        if (row == this.values[i]) {
            if (row.element && row.elment.parentNode) {
                row.element.parentNode.removeChild(row.element);
            }
            this.values.splice(i,1);
        }
    }
}

Data.prototype = new Field();
Data.prototype.constructor = Data;
function Data(options) {
    Field.call(this, options);
    this.type.push('Data');
    this.value = (typeof this.options.value != 'undefined') ? this.options.value : '';
    this.input;
    this.text = false;
}

Data.prototype.setValue = function(value) {
    var data = this;
    if (typeof this.model != 'undefined') {
        data = this.model;
        value = this.value;
        if (typeof data.filterValue == 'function') {
            value = data.filterValue(value);
        }
    }
    data.value = value;
    if (data.input) {
        if (data instanceof Check) {
            data.input.defaultChecked = (data.value);
        }
        else {
            data.input.value = value;
        }
    }
}

Data.prototype.getValue = function() {
    return this.value;
}

Data.prototype.makeInput = function(className) {
    if (!this.input) {
        var input = document.createElement(this.tag);
        input.model = this;
        input.className = this.getClassName();
        if (this.options.search) {
            input.className += ' DataInputShort';
        }
        else if (this.options.label) {
            input.className += ' DataInput';
        }
        if (this.text) {
            input.onmouseover = this.highlight;
            input.onmouseout = this.highlight;
        }
        this.input = input;
        this.fillInput(this.input);
    }
    return this.input;
}

Data.prototype.render = function(pNode) {
    var element = this.makeInput();
    if (this.options.label || this.options.search) {
        var input = element;
        element = document.createElement('span');
        element.className = 'Field';
        if (this.options.label) {
          if (!this.options.inline) {
            element.style.display = 'block';
          }
          var label = new Label({label:this.options.label,className:'DataLabel'});
          label.render(element);
        }
        element.appendChild(input);
        if (this.options.search) {
            var search = new Searcher({data:this,search:this.options.search});
            search.render(element);
        }
    }
    pNode.appendChild(element);
}

Data.prototype.highlight = function(e) {
    if (!e) {
        e = window.event;
    }
    allowHighlight = e.type == 'mouseover';
}

Select.prototype = new Data();
Select.prototype.constructor = Select;
function Select(options) {
    Data.call(this, options);
    this.type.push('Select');
    this.tag = 'select';
}

Select.prototype.fillInput = function(input) {
    var selected = 0;
    for (var opt in this.options.opts) {
        if (typeof this.options.opts[opt] == 'string') {
            var option = new Option(this.options.opts[opt], opt);
            if (this.value == opt) {
                selected = input.length;
            }
            input.add(option);
        }
    }
    input.selectedIndex = selected;
    input.onchange = this.setValue;
}

Check.prototype = new Data();
Check.prototype.constructor = Check;
function Check(options) {
    Data.call(this, options);
    this.type.push('Check');
    this.tag = 'input';
}

Check.prototype.fillInput = function(input) {
    input.type = 'checkbox';
    if (this.value) {
        input.defaultChecked = true;
    }
    input.onclick = this.setValue;
}

Check.prototype.filterValue = function(value) {
    if (this.input.checked) {
        return 1;
    }
}

Check.prototype.render = function(pNode) {
    Data.prototype.render.call(this, pNode);
    this.fillInput(this.input);
}

TextValue.prototype = new Data();
TextValue.prototype.constructor = TextValue;
function TextValue(options) {
    Data.call(this, options);
    this.type.push('TextValue');
    this.tag = 'input';
    this.text = true;
}

TextValue.prototype.fillInput = function(input) {
    input.type = 'text';
    input.value = this.value;
    input.maxLength = this.options.maxLength;
    input.onchange = this.setValue;
}

TextArea.prototype = new Data();
TextArea.prototype.constructor = TextArea;
function TextArea(options) {
    Data.call(this, options);
    this.type.push('TextArea');
    this.tag = 'textarea';
    this.text = true;
}

TextArea.prototype.fillInput = function(input) {
    input.value = this.value;
    input.onchange = this.setValue;
}

TextArea.prototype.filterValue = function(value) {
    value = value.replace(/\r?\n/g,' ');
    if (value.length > this.options.maxLength) {
        value = value.substring(0, this.options.maxLength);
    }
    this.input.value = value;
    return value;
}

TextNumber.prototype = new Data();
TextNumber.prototype.constructor = TextNumber;
function TextNumber(options) {
    Data.call(this, options);
    this.type.push('TextNumber');
    this.tag = 'input';
    this.text = true;
}

TextNumber.prototype.fillInput = function(input) {
    input.type = 'text';
    input.value = this.value;
    input.onchange = this.setValue;
}

TextNumber.prototype.filterValue = function(value) {
    value = value.replace(/\D/g,'');
    this.input.value = value;
    return value;
}

Empty.prototype = new Field();
Empty.prototype.constructor = Empty;
function Empty(options) {
    Field.call(this, options);
    this.type.push('Empty');
}

Empty.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    element.style.width = this.options.width;
    pNode.appendChild(element);
}

Divider.prototype = new Field();
Divider.prototype.constructor = Divider;
function Divider(options) {
    Field.call(this, options);
    this.type.push('Divider');
}

Divider.prototype.render = function(pNode) {
    var element = document.createElement('div');
    element.className = this.getClassName();
    pNode.appendChild(element);
}

Label.prototype = new Field();
Label.prototype.constructor = Label;
function Label(options) {
    Field.call(this, options);
    this.type.push('Label');
}

Label.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    element.innerHTML = this.options.label;
    pNode.appendChild(element);
}

Expander.prototype = new Field();
Expander.prototype.constructor = Expander;
function Expander(options) {
    Field.call(this, options);
    this.type.push('Expander');
}

Expander.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    element.innerHTML = this.options.label;
    element.model = this;
    element.onclick = this.expand;
    pNode.appendChild(element);
}

Expander.prototype.expand = function(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    var expander = this.model;
    var parentPopup = jQuery(this.parentNode.parentNode.parentNode).data('obj');
    var popup = new Popup(parentPopup.elementId+'.'+expander.options.label+'.popup', {
        'title'       : expander.options.label,
        'width'       : '200px',
        'parent'      : parentPopup,
        'movable'     : true,
        'closeOnBlur' : true
    });
    var element = document.createElement('span');
    element.className = 'Markups_detail';
    for (var x=0; x<expander.options.viewSpec.length; x++) {
        expander.options.viewSpec[x].render(element);
    }
    popup.AddContent(element);
    popup.AddPopup(e);
    popup.PositionDiv({my: "left top", at: "right top", of: jQuery(this)});
    return false;
}

Tree.prototype = new Field();
Tree.prototype.constructor = Tree;
function Tree(options) {
    Field.call(this, options);
    this.type.push('Tree');
}

Tree.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = 'Trunk';

    var branch = document.createElement('span');
    branch.className = this.options.last ? 'BranchLast' : 'BranchMiddle';
    element.appendChild(branch);

    var leaf = document.createElement('span');
    leaf.className = 'Leaf';
    element.appendChild(leaf);

    pNode.appendChild(element);
}

DropArea.prototype = new Field();
DropArea.prototype.constructor = DropArea;
function DropArea(options) {
    Field.call(this, options);
    this.type.push('DropArea');
}

DropArea.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    if (this.options.disabled) {
        element.className += ' DropAreaDisabled';
    }
    else {
        element.model = this.options.TBObject;
    }
    pNode.appendChild(element);
}


Button.prototype = new Field();
Button.prototype.constructor = Button;
function Button(options) {
    Field.call(this, options);
    this.type.push('Button');
}

Button.prototype.render = function(pNode) {
    var element = document.createElement('span');
    element.className = this.getClassName();
    if (this.options.label) {
        element.innerHTML = this.options.label;
    }
    element.model = this;
    element.onclick = this.click;
    element.onmousedown = this.cancelBubble;
    pNode.appendChild(element);
}

Button.prototype.cancelBubble = function(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    return e;
}

Button.prototype.click = function(e) {
    var button = this.model;
    e = button.cancelBubble(e);
    button.run(e);
}


Opener.prototype = new Button();
Opener.prototype.constructor = Opener;
function Opener(options) {
    Button.call(this, options);
    this.type.push('Opener');
}

Opener.prototype.run = function(e) {
    var TBObject = this.options.TBObject;
    if (TBObject.type() == 'Widget') {
        TBObject.options.showChildren = !TBObject.options.showChildren;
        TBObject.renderAll();
        return;
    }
    else if (TBObject.type() == 'Markup') {
        var popup = new Popup(TBObject.name+'.popup', {
            'title'       : 'Properties',
            'width'       : '200px',
            'movable'     : true,
            'closeOnBlur' : true
        });
        var element = document.createElement('div');
	    element.className = 'Markups_detail';
        for (var x=0; x<this.options.viewSpec.length; x++) {
            this.options.viewSpec[x].render(element);
        }
        popup.AddContent(element);
        popup.AddPopup(e);
        return;
    }
}

Remover.prototype = new Button();
Remover.prototype.constructor = Remover;
function Remover(options) {
    Button.call(this, options);
    this.type.push('Remover');
}

Remover.prototype.run = function(e) {
    if (typeof this.options.TBObject == 'object') {
        var TBObject = this.options.TBObject;
        if (!confirm('Would you really like to delete this '+TBObject.type()+'?')) {
            return false;
        }
        TBObject.destroy(true);
    }
    else {
        var model = this.options.model;
        var row = this.options.row;
        var element = this.options.element;
        var holder = element.parentNode;
        holder.removeChild(element);
        model.remove(row);
        while (holder = holder.parentNode) {
            if (holder.className == 'PopupDefault') {
                holder.obj.PlaceIframe();
                return;
            }
        }
    }
}

Mover.prototype = new Button();
Mover.prototype.constructor = Mover;
function Mover(options) {
    Button.call(this, options);
    this.type.push('Mover');
}

Mover.prototype.run = function(e) {
    var markup = this.options.TBObject;
    var widget = markup.parent;
    var index = markup.index();
    if (e.offsetY < 8) {
        if (index == markup.definition().start) {
            return;
        }
        index--;
    }
    else {
        if (index == widget.children.length-1) {
            return;
        }
        index += 2;
        if (index == widget.children.length) {
            widget.attach(markup);
            return;
        }
    }
    widget.children[index].attach(markup);
}

Searcher.prototype = new Button();
Searcher.prototype.constructor = Searcher;
function Searcher(options) {
    Button.call(this, options);
    this.type.push('Searcher');
}

Searcher.prototype.run = function(e) {
    var searchWindow = this.options.search;
    searchWindow.data.input = this.options.data;
    var popup;
    var element = this.options.data.input;
    while (element = element.parentNode) {
        if (element.className == 'Markup') {
            break;
        }
        if (element.className == 'PopupDefault') {
            popup = element.obj;
            break;
        }
    }
    buildWindow(searchWindow, popup);
}

function toField(options, TBObject) {
    if (options.type && window[options.type]) {
        var field = new window[options.type](options);
        if (field instanceof Field) {
            return field;
        }
    }
    return;
}

// Append markup and render model
function onClickMarkupAppend(e) {
    if (!e) {
        e = window.event;
    }
    e.cancelBubble = true;
    this.model.append(new Markup());
    this.model.renderAll();
    //return false;
}

//-------------------------- Drag and Drop Initialization --------------------------

function getPart() {
	return $('PartEditor').firstChild;
}

function getGroup() {
	return $('GroupEditor').firstChild;
}

function initDraggables() {
  configurePanes('TBuilderBody',true);

  var WidgetLibrary = new Pane('Widget Library', {hidable:true});
  WidgetLibrary.render(true);
  WidgetLibrary.startLoading();
  var widgets = [
    {clazz:'TBuilder::Widget::Title', title:'Title'},
    {clazz:'TBuilder::Widget::SubTitle', title:'Sub-title'},
    {clazz:'TBuilder::Widget::TextField', title:'Text Field'},
    {clazz:'TBuilder::Widget::TextBox', title:'Text Box'},
    {clazz:'TBuilder::Widget::DropDown', title:'Drop Down'},
    {clazz:'TBuilder::Widget::Checkbox', title:'Checkbox'},
    {clazz:'TBuilder::Widget::SuperCheckbox', title:'Super Checkbox'},
    {clazz:'TBuilder::Widget::RadioGroup', title:'Radio Group'},
    {clazz:'TBuilder::Widget::SelectBox', title:'Multi-select Box'},
    {clazz:'TBuilder::Widget::Calendar', title:'Calendar'},
    {clazz:'TBuilder::Widget::Spacer', title:'Spacer'},
    {clazz:'TBuilder::Widget::CheckAll', title:'All of the Above'},
    {clazz:'TBuilder::Widget::RiskInfo', title:'Risk Information'},
    {clazz:'TBuilder::Widget::RiskTutorial', title:'Risk Tutorial'},
    {clazz:'TBuilder::Widget::PepidCalculator', title:'Pepid Calculator'}
  ];
  for (var i=0; i<widgets.length; i++) {
    var padding = document.createElement('div');
    padding.style.padding = '3px';
    WidgetLibrary.addContent(padding);

    var options = widgets[i];
    options.copy = true;
    var widget = new Widget(widgets[i]);
    widget.render(WidgetLibrary.getContent());
  }
  WidgetLibrary.stopLoading();

  var GroupEditor = new Pane('Group Editor', {hidable:true, zIndex:2});
  GroupEditor.render(false);
  var group = new Group({copy:true});
  group.render(GroupEditor.getContent());

  var PartEditor = new Pane('Part Editor', {hidable:false, zIndex:2});
  PartEditor.render(true);
  var part = new Part();
  part.render(PartEditor.getContent());

  var Preview = new Pane('Preview', {body:'iframe', hidable:false});
  Preview.render(true, true);

  Draggables.addObserver({onStart:dragOn,onEnd:dragOff});
}

function dragOn(eventName,draggable) {
  var element = draggable.element;
  var model = element.model;
  var placeHolder = document.createElement(element.tagName);
  if (model.options.copy) {
    placeHolder.style.height = element.offsetHeight;
  }
  element.parentNode.insertBefore(placeHolder,element);
  model.placeHolder = placeHolder;
  element.style.width = element.offsetWidth;
  $('TBuilderBody').appendChild(element);
}

function dragOff(eventName,draggable) {
  var element = draggable.element;
  var model = element.model;
  var placeHolder = model.placeHolder;
  delete(model.placeHolder);
  element.style.width = '';
  placeHolder.parentNode.insertBefore(element,placeHolder);
  placeHolder.parentNode.removeChild(placeHolder);
}

