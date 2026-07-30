function configurePanes(parentId, showTabs) {
  Pane.parentDiv = document.getElementById(parentId);
  if (showTabs) {
    Pane.tabs = document.createElement('div');
    Pane.tabs.id = 'PaneTabs';
    Pane.tabs.className = 'PaneTabs';
    Pane.parentDiv.appendChild(Pane.tabs);

    Pane.tabsSpacer = document.createElement('div');
    Pane.tabsSpacer.id = 'PaneTabsSpacer';
    Pane.tabsSpacer.className = 'PaneTabsSpacer';
    Pane.tabsSpacer.innerHTML = '&nbsp;';
    Pane.parentDiv.appendChild(Pane.tabsSpacer);
  }
}

//------------------ Pane Windows -------------------

var Pane = function(name, options) {
  this.name = name;
  this.id = name.replace(/\s/,'');
  this.options = options ? options : {};
}

Pane.prototype.render = function(show, isLast) {
  var pane = document.createElement('div');
  pane.className = 'PaneWindow '+this.id;
  pane.id = 'PaneWindow'+this.id;
  pane.model = this;
  pane.style.zIndex = this.options.zIndex;

  var bar = document.createElement('div');
  bar.className = 'PaneTitle';

  var paneLoader = document.createElement('span');
  paneLoader.id = 'PaneLoader'+this.id;
  paneLoader.className = 'PaneLoaded';
  bar.appendChild(paneLoader);

  var title = document.createElement('span');
  title.id = 'PaneTitle'+this.id
  title.innerHTML = this.name;
  bar.appendChild(title);

  pane.appendChild(bar);

  var body = document.createElement('div');
  body.className = 'PaneBody';
  body.id = 'PaneBody'+this.id;

  var header = document.createElement('div');
  header.className = 'PaneHeader';
  header.id = 'PaneHeader'+this.id;
  body.appendChild(header);

  var tag = this.options.body ? this.options.body : 'div';
  var content = document.createElement(tag);
  content.className = 'PaneContent';
  content.id = this.id;

  if (tag == 'iframe') {
    content.frameBorder = 0;
    content.name = this.id;
  }
  body.appendChild(content);

  pane.appendChild(body);

  if (Pane.tabs && this.options.hidable) {
    var tab = document.createElement('div');
    tab.className = 'PaneTab';
    tab.id = 'PaneTab'+this.id;
    tab.onclick = this.toggle;
    tab.model = this;

    var tabLoader = document.createElement('span');
    tabLoader.className = 'PaneLoaded';
    tabLoader.id = 'PaneTabLoader'+this.id;
    tab.appendChild(tabLoader);

    var tabTitle = document.createElement('span');
    tabTitle.innerHTML = this.name;
    tab.appendChild(tabTitle);

    Pane.tabs.appendChild(tab);

    var hide = document.createElement('span');
    hide.className = 'PaneTabCloser';
    hide.innerHTML = 'X';
    hide.title = 'Hide '+this.name;
    hide.onclick = this.toggle;
    hide.model = this;
    bar.appendChild(hide);
  }

  Pane.parentDiv.appendChild(pane);

  if (show) {
    this.show(isLast);
  }
  else {
    this.hide();
  }
}

Pane.prototype.getPane = function() {
  return document.getElementById('PaneWindow'+this.id);
}
Pane.prototype.getTab = function() {
  return document.getElementById('PaneTab'+this.id);
}
Pane.prototype.getLoaders = function() {
  var loaders = [document.getElementById('PaneLoader'+this.id)];
  if (this.options.hidable) {
    loaders.push(document.getElementById('PaneTabLoader'+this.id));
  }
  return loaders;
}
Pane.prototype.getBody = function() {
  return document.getElementById('PaneBody'+this.id);
}
Pane.prototype.getContent = function() {
  return document.getElementById(this.id);
}

Pane.prototype.clearContent = function() {
  var content = this.getContent();
  while (content.firstChild) {
    content.removeChild(content.firstChild);
  }
}
Pane.prototype.addContent = function(element) {
  this.getContent().appendChild(element);
}
Pane.prototype.setTitle = function(text) {
  var title = document.getElementById('PaneTitle'+this.id);
  title.innerHTML = this.name+' - '+text;
}
Pane.prototype.getHeader = function() {
  return document.getElementById('PaneHeader'+this.id);
}
Pane.prototype.addHeader = function(element) {
  this.getHeader().appendChild(element);
  this.place();
}

Pane.prototype.hide = function() {
  this.getTab().style.backgroundColor = '#cccccc';
  var pane = this.getPane();
  pane.style.display = 'none';
  var next = pane.nextSibling;
  if (next) {
    next.model.place();
  }
}

Pane.prototype.show = function(isLast) {
  var tab = this.getTab();
  if (tab) {
    tab.style.backgroundColor = '';
  }
  this.getPane().style.display = 'block';
  this.place(isLast);
}

Pane.prototype.place = function(isLast) {
  var pane = this.getPane();
  var prev = pane.previousSibling;
  while (prev && prev.style.display == 'none') {
    prev = prev.previousSibling;
  }

  if (prev) {
    // Use the height for the rotated tabs
    var shift = prev.offsetLeft + (prev.classList.contains("PaneTabs") ? prev.offsetHeight : prev.offsetWidth);
    pane.style.left = shift + 'px';
    // if (isLast) {
    //   // Preview pane will always be last, so offset things
    //   pane.style.marginLeft = ((shift - 10) + "px");
    // }
  }
  var paneHeight = Pane.parentDiv.offsetHeight-10;
  pane.style.height = paneHeight + 'px';
  var body = this.getBody();
  var bodyHeight = paneHeight-body.offsetTop;
  body.style.height = bodyHeight + 'px';
  var content = this.getContent();
  var contentHeight = bodyHeight-content.offsetTop;
  content.style.height = contentHeight + 'px';

  var next = pane.nextSibling;
  if (next) {
    next.model.place();
  }
}

Pane.prototype.toggle = function() {
  var model = this.model ? this.model : this;
  if (model.getPane().style.display == 'none') {
    model.show();
  }
  else {
    model.hide();
  }
}

Pane.prototype.startLoading = function(display) {
  var loaders = this.getLoaders();
  for (var x=0; x<loaders.length; x++) {
    loaders[x].className = 'PaneLoading';
    loaders[x].setAttribute('title','Loading '+display);
  }
}
Pane.prototype.stopLoading = function() {
  var loaders = this.getLoaders();
  for (var x=0; x<loaders.length; x++) {
    loaders[x].className = 'PaneLoaded';
    loaders[x].removeAttribute('title');
  }
}
