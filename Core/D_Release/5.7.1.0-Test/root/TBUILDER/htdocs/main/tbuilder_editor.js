//remove if possible
var PART = $('part');
var GROUP = $('group');
var ACTION = '/tbuilder.ibx';
var WAITMIN = 3000;
var WAITMAX = 120000;
var part_id;
var part_name;
var part_published;
var ppid;
var tpid;
var wait = WAITMIN;
var isMSie = /*@cc_on!@*/false;

//-------------------------- Toolbar functions ----------------------

var item_actions = {
  onclick: function() {
    var obj = JSON.parse(this.getAttribute('value'));
    for (var id in obj.fill) {
      var name = obj.fill[id];
      if (typeof name == 'string') {
        $(name).value = obj[id];
      }
    }
  },
  ondblclick: function() {
    var obj = JSON.parse(this.getAttribute('value'));
    jQuery('#' + obj.load).trigger('click');
  },
  onmouseover: function() {
    this.style.backgroundColor='#D1D9E6';
  },
  onmouseout: function () {
    this.style.backgroundColor='';
  }
};

var open_window = {
  title: 'Open Part',
  actions: {
    load: function() {
      var open_id = $('open_id');
      var open_name = $('open_name');
      if (!open_id.value) {
        var match = [];
        var rows = document.getElementById('open_window_list_body').children;
        var name = new RegExp('^'+open_name.value+'$','i');
        for (var i=0; i<rows.length; i++) {
          if (rows[i].id.match(name)) {
            match.push(rows[i]);
          }
        }
        if (match.length != 1) {
          var msg = 'Part name "'+open_name.value+'" ';
          msg += (match.length) ? 'not unique.' : 'not found.';
          alert(msg);
          return true;
        }
        match[0].onclick();
      }
      if (typeof open_window.data.input == 'function') {
        open_window.data.input(open_name.value,open_id.value);
      }
      else {
        part_name = open_name.value;
        submitRequest('load',open_id.value);
      }
    },
    find: function(text) {
      $('searching').style.visibility = 'visible';
      submitRequest('find_part',text);
    },
    handler: function(t) {
      storeList('open_window',t);
      $('searching').style.visibility = 'hidden';
    }
  },
  data: {
    fill: {
      id: 'open_id',
      name: 'open_name'
    },
    load: 'open_part',
    body: 'open_window_list_body',
    format_out: { name:'400px',modification_date:'120px',trv:'50px' },
    list: []
  },
  windows: [
    {  div: {className:'search_bar',children:[
      {  input: {className:'input_box',id:'search_text',type:'text',value:'Search',
                 onmouseover:function(){allowHighlight=true;},
                 onmouseout:function(){allowHighlight=false;},
                 onclick:function(){if(this.value=='Search')this.value=''},
                 onkeypress:function(evt){if(evt.keyCode==13)jQuery('#search').click()}}
            },
      {  span: {className:'text_button',id:'search',innerHTML:'Search',onclick:function(){open_window.actions.find($('search_text').value);}} },
      {  span: {className:'text_button',id:'show_all',innerHTML:'Show All',onclick:function(){open_window.actions.find('');}} },
            {  img: {id:'searching',src:'/rmi/images/hourglass_ani.gif',style:'vertical-align:middle;visibility:hidden;'} }
      ]}
    },
    {  div: {className:'list_window',children:[
      {  div: {className:'list_title',children:[
        {  span: {className:'list_item item_name item_title',innerHTML:'Name',style:'width:400px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Date Modified',style:'width:120px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Type',style:'width:70px'} }
        ]}  },
      {  div: {className:'list_body',id:'open_window_list_body'} }
      ]}  },
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  input: {id:'open_id',type:'hidden'} },
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'open_name',type:'text',obj:'open_window',
                            onmouseover:function(){allowHighlight=true;},
                            onmouseout:function(){allowHighlight=false;},
                            onkeyup:filter}
                }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'open_part',className:'submit_button',innerHTML:'Open',onclick:function(){open_window.actions.load()}} },
        {  button: {id:'open_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var save_window = {
  title: 'Save Part',
  actions: {
    start: function() {
      $('save_name').focus();
      if (part_name) {
        submitRequest('store');
        closeWindow();
      }
    },
    save: function() {
      if (checkName($('save_name'))) {
        submitRequest('store');
                return;
      }
            return true;
    }
  },
  windows: [
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'save_name',type:'text'} }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'save_part',className:'submit_button',innerHTML:'Save',onclick:function(){return save_window.actions.save()}} },
        {  button: {id:'save_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var copy_window = {
  title: 'Save Copy As',
  actions: {
    start: function() {
      $('save_name').focus();
    },
    save: function() {
      if (checkName($('save_name'))) {
        submitRequest('store',true);
                return;
      }
            return true;
    }
  },
  windows: [
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'save_name',type:'text'} }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'save_part',className:'submit_button',innerHTML:'Save',onclick:function(){return copy_window.actions.save()}} },
        {  button: {id:'save_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var search_window = {
  title: 'Find Widget',
  actions: {
    load: function() {
      var request = 'load_';
      if ($('load_type').value) {
        request += $('load_type').value.toLowerCase();
        submitRequest(request,$('load_id').value,$('load_name').value);
      }
    },
    find: function(text,type) {
      $('searching').style.visibility = 'visible';
      submitRequest('find_panel',text,type);
    },
    handler: function(t) {
      storeList('search_window',t);
      $('searching').style.visibility = 'hidden';
    },
    start: function() {
      fillWindow('search_window');
    }
  },
  data: {
    fill: {
      id: 'load_id',
      name: 'load_name',
      type: 'load_type'
    },
    load: 'search_load',
    body: 'search_window_list_body',
    limit: 200,
    format_out: { name:'280px',part:'120px',modification_date:'120px',type:'50px' },
    list: []
  },
  windows: [
    {  div: {className:'search_bar',children:[
      {  input: {className:'input_box',id:'search_text',type:'text',value:'Search',
                 onmouseover:function(){allowHighlight=true;},
                 onmouseout:function(){allowHighlight=false;},
                 onclick:function(){if(this.value=='Search')this.value=''},
                 onkeypress:function(){if(event.keyCode==13)jQuery('#search_find').click()}}
            },
      {  select: {className:'input_box',id:'search_type',style:'width:75px',children:[
        {  option: {} },
        {  option: {value:'Group',innerHTML:'Group'} },
        {  option: {value:'Widget',innerHTML:'Widget'} }
      ]}  },
      {  span: {className:'text_button',id:'search_find',innerHTML:'Search',onclick:function(){search_window.actions.find($('search_text').value,$('search_type').value);}} },
            {  img: {id:'searching',src:'/rmi/images/hourglass_ani.gif',style:'vertical-align:middle;visibility:hidden;'} }
    ]}  },
    {  div: {className:'list_window',children:[
      {  div: {className:'list_title',children:[
        {  span: {className:'list_item item_name item_title',innerHTML:'Name',style:'width:280px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Part',style:'width:120px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Date Modified',style:'width:120px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Type',style:'width:70px'} }
        ]}  },
      {  div: {className:'list_body',id:'search_window_list_body',children:[]} }
      ]}  },
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  input: {id:'load_id',type:'hidden'} },
        {  input: {id:'load_type',type:'hidden'} },
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'load_name',type:'text',obj:'search_window',
                            onmouseover:function(){allowHighlight=true;},
                            onmouseout:function(){allowHighlight=false;},
                            onkeyup:filter}
                }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'search_load',className:'submit_button',innerHTML:'Load',onclick:function(){search_window.actions.load()}} },
        {  button: {id:'search_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var import_window = {
  title: 'Import Part',
  windows: [
        {   div: {className:'input_button',id:'input_button',children:[
            {   span: {className:'inputs',children:[
                {   span: {className:'input_tag',innerHTML:'File Name'} },
                {   input: {type:'file',name:'object',className:'input_box',id:'import_name'} }
            ]} },
        {  span: {className:'buttons',children:[
                {   button: {id:'import_submit',className:'submit_button',innerHTML:'Import',onclick:function(){return uploadFile('import','import_name')}} },
          {  button: {id:'import_cancel',className:'submit_button',innerHTML:'Cancel'} }
        ]}  }
        ]}  }
  ]
};

var import_package_window = {
  title: 'Import Package',
  actions: {
    import_zip: function() {
      var queries = {};
      var publish = document.getElementsByName('import_publish');
      for (var i=0; i<publish.length; i++) {
        if (publish[i].checked) {
          queries.import_publish = publish[i].value;
          break;
        }
      }
      var modes = document.getElementsByName('import_mode');
      for (var i=0; i<modes.length; i++) {
        if (modes[i].checked) {
          queries.import_mode = modes[i].value;
          if (jQuery(modes[i].parentNode).data('mode').selector) {
            queries.import_parts = [];
            var partList = $('part_list');
            var parts = partList.getElementsByTagName('input');
            for (var j=0; j<parts.length; j++) {
              if (parts[j].checked) {
                queries.import_parts.push(parts[j].value);
              }
            }
          }
          break;
        }
      }
      var required = [];
      if (!queries.import_publish) {
        required.push(' - Publish Parts');
      }
      if (!queries.import_mode) {
        required.push(' - Import Mode');
      }
      if (required.length) {
        alert('The following selections are required:\n'+required.join('\n'));
        return true;
      }
      queries.import_name = $('import_name').innerHTML;
      queries.import_backup = $('import_backup').checked ? 1 : 0;

      submitRequest('import_zip',queries);
    },
    clear_meta_data: function() {
      $('meta_data_section').style.display = 'none';
      $('parts_selectors').style.display = 'none';
      $('choice_section').style.display = 'none';
      $('import_name').innerHTML = '';
      $('import_type').innerHTML = '';
      $('import_version').innerHTML = '';
      $('import_date').innerHTML = '';
      $('import_count').innerHTML = '';
      $('import_zip').disabled = true;

      // do this to clear the input file
      var importFile = $('import_file');
      importFile.parentNode.insertBefore(renderElement('input', {className:'input_box',id:'import_file',type:'file',name:'object'}),importFile);
      importFile.parentNode.removeChild(importFile);

      // clear out the publish modes
      var publishSelectors = $('publish_selectors');
      while (publishSelectors.children.length > 1) {
        publishSelectors.removeChild(publishSelectors.lastChild);
      }

      // clear out the import modes
      var modeSelectors = $('mode_selectors');
      while (modeSelectors.children.length > 1) {
        modeSelectors.removeChild(modeSelectors.lastChild);
      }

      // clear out the part list
      var partList = $('part_list');
      while (partList.firstChild) {
        partList.removeChild(partList.firstChild);
      }
    },
    load_meta_data: function(frame, metaData) {
      $('meta_data_section').style.display = 'block';
      $('import_name').innerHTML = metaData.file_name;
      $('import_type').innerHTML = metaData.type;
      $('import_version').innerHTML = metaData.version;
      $('import_date').innerHTML = metaData.date;
      $('import_count').innerHTML = metaData.parts.length;

      if (metaData.invalid) {
        return;
      }
      $('choice_section').style.display = 'block';
      jQuery('#import_zip').attr('disabled', false);

      var publishSelectors = $('publish_selectors');
      if (publishSelectors.children.length == 1) {
        for (var i=0; i<metaData.publish.length; i++) {
          var publish = metaData.publish[i];
          renderElement('span', {className:'input_option',parent:publishSelectors,
            onclick:function(){
              var radio = this.firstChild;
              if (!radio.disabled) {
                radio.checked = true;
              }
            },
            children:[
              {input: {type:'radio',name:'import_publish',value:publish.value}},
              {span: {innerHTML:publish.display}}
            ]});
        }
      }

      var modeSelectors = $('mode_selectors');
      if (modeSelectors.children.length == 1) {
        for (var i=0; i<metaData.modes.length; i++) {
          var mode = metaData.modes[i];
          renderElement('span', {className:'input_option',parent:modeSelectors,'data-mode':mode,
            onclick:function(){
              var input = this.firstChild;
              input.checked = true;
              var mode = jQuery(this).data('mode');
              var publishMode = mode.publish.length == 1 ? mode.publish[0] : '';
              var publish = document.getElementsByName('import_publish');
              for (var j=0; j<publish.length; j++) {
                if (publish[j].value == publishMode) {
                  publish[j].checked = true;
                }
                publish[j].disabled = !!publishMode;
              }
              $('parts_selectors').style.display = mode.selector ? 'block' : 'none';
            },
            children:[
              {input: {type:'radio',name:'import_mode',value:mode.value}},
              {span: {innerHTML:mode.display}}
            ]});
        }
      }

      var partList = $('part_list');
      while (partList.firstChild) {
        partList.removeChild(partList.firstChild);
      }
      for (var i=0; i<metaData.parts.length; i++) {
        var partData = metaData.parts[i];
        renderElement('div', {className:'list_item import_parts_item',parent:partList,
          children: [
            {span: {className:'item_name import_parts_item',style:'width:25px',
              children: [{input: {type:'checkbox',id:'import_part_'+i,value:partData.id}}]
            }},
            {span: {className:'item_name import_parts_item',innerHTML:partData.name,style:'width:375px'}},
            {span: {className:'item_name import_parts_item',innerHTML:partData.modification_date,style:'width:120px'}},
            {span: {className:'item_name import_parts_item',innerHTML:partData.trv,style:'width:50px'}}
          ]});
      }
    },
    toggle_all: function(checkAll) {
      var partList = $('part_list');
      var inputs = partList.getElementsByTagName('input');
      for (var i=0; i<inputs.length; i++) {
        inputs[i].checked = checkAll.checked;
      }
    }
  },
  windows: [
    {div: {className:'search_bar',children:[
      {input: {className:'input_box',id:'import_file',type:'file',name:'object'}},
      {span: {className:'text_button',id:'load_file',innerHTML:'Load',onclick:function(){uploadFile('extract_meta_data','import_file',import_package_window.actions.load_meta_data);this.nextSibling.click();}}},
      {span: {className:'text_button',id:'clear_file',innerHTML:'Clear',onclick:function(){import_package_window.actions.clear_meta_data()}}}
    ]}},
    {div: {className:'export_selectors',id:'meta_data_section',style:{display:'none'},children:[
      {div: {className:'selectors',id:'name_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Name'}},
        {span: {className:'input_selected',children:[
          {span: {id:'import_name'}}
        ]}}
      ]}},
      {div: {className:'selectors',id:'type_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Type'}},
        {span: {className:'input_selected',children:[
          {span: {id:'import_type'}}
        ]}}
      ]}},
      {div: {className:'selectors',id:'version_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Version'}},
        {span: {className:'input_selected',children:[
          {span: {id:'import_version'}}
        ]}}
      ]}},
      {div: {className:'selectors',id:'date_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Date'}},
        {span: {className:'input_selected',children:[
          {span: {id:'import_date'}}
        ]}}
      ]}},
      {div: {className:'selectors',id:'count_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Parts'}},
        {span: {className:'input_selected',children:[
          {span: {id:'import_count'}}
        ]}}
      ]}}
    ]}},
    {div: {className:'export_selectors',id:'choice_section',style:{display:'none'},children:[
      {div: {className:'selectors',id:'backup_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Create Backup'}},
        {input: {type:'checkbox',id:'import_backup',defaultChecked:true}}
      ]}},
      {div: {className:'selectors',id:'publish_selectors',children:[
        {span: {className:'input_tag required_field',innerHTML:'Publish Parts'}}
      ]}},
      {div: {className:'selectors',id:'mode_selectors',children:[
        {span: {className:'input_tag required_field',innerHTML:'Import Mode'}}
      ]}}
    ]}},
      {div: {className:'list_window',id:'parts_selectors',style:{display:'none'},children:[
        {div: {className:'list_title',children:[
          {span: {className:'item_title import_parts_title',style:'width:25px',
            children: [{input: {type:'checkbox',onclick:function(){import_package_window.actions.toggle_all(this)}}}]
          }},
          {span: {className:'item_title import_parts_title',innerHTML:'Name',style:'width:375px'}},
          {span: {className:'item_title import_parts_title',innerHTML:'Date Modified',style:'width:120px'}},
          {span: {className:'item_title import_parts_title',innerHTML:'Type',style:'width:70px'}}
        ]}},
        {div: {className:'list_body',id:'part_list'}}
      ]}},
    {div: {className:'input_button',id:'input_button',children:[
      {span: {className:'inputs'}},
      {span: {className:'buttons',children:[
        {button: {id:'import_zip',className:'submit_button',innerHTML:'Import',disabled:true,onclick:function(){return import_package_window.actions.import_zip();}}},
        {button: {id:'import_cancel',className:'submit_button',innerHTML:'Cancel'}}
      ]}}
    ]}}
  ]
};

var export_window = {
  title: 'Export',
  actions: {
    start: function() {
      submitRequest('export_selectors');
    },
    export_part: function() {
      if (!part_id) {
        alert(LABELS['TBUILDER_GUI_MSG_PART_CREATE_FAIL']);
        return;
      }
      var version;
      var versions = document.getElementsByName('export_version');
      for (var i=0; i<versions.length; i++) {
        if (versions[i].checked) {
          version = versions[i].value;
          break;
        }
      }

      submitRequest('export',version);
    }
  },
  windows: [
    {div: {className:'input_button',id:'input_button',children:[
      {span: {className:'inputs',children:[
        {div: {className:'selectors',id:'version_selectors',children:[
          {span: {className:'input_tag',innerHTML:'For Version'} }
        ]}}
      ]}},
      {span: {className:'buttons',children:[
        {button: {id:'export_zip',className:'submit_button',innerHTML:'Export',onclick:function(){export_window.actions.export_part()}} },
        {button: {id:'export_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}}
    ]}}
  ]
}

var export_package_window = {
  title: 'Export Package',
  actions: {
    start: function() {
      submitRequest('export_selectors');
    },
    export_zip: function() {
      var queries = {};
      var types = document.getElementsByName('export_type');
      for (var i=0; i<types.length; i++) {
        if (types[i].checked) {
          queries.type = types[i].value;
          break;
        }
      }
      if (!queries.type) {
        alert('Please select an Export Type.');
        return true;
      }
      var versions = document.getElementsByName('export_version');
      for (var i=0; i<versions.length; i++) {
        if (versions[i].checked) {
          queries.version = versions[i].value;
          break;
        }
      }
      if (queries.type == 'T') {
        queries.trv_base = $('trv_base').value;
        if ( !queries.trv_base ) {
          alert('Please enter a TRV Base.');
          return true;
        }
      }
      submitRequest('export_zip',queries);
    }
  },
  windows: [
    {div: {className:'export_selectors',children:[
      {div: {className:'selectors',id:'type_selectors',children:[
        {span: {className:'input_tag',innerHTML:'Type'} }
      ]}},
      {div: {className:'selectors',id:'version_selectors',style:{display:'none'},children:[
        {span: {className:'input_tag',innerHTML:'For Version'} }
      ]}},
      {div: {className:'selectors',id:'trv_input',style:{display:'none'},children:[
        {span: {className:'input_tag',innerHTML:'TRV Base'} },
        {input: {className:'input_box',id:'trv_base',type:'text'} }
      ]}}
    ]}},
    {div: {className:'input_button',id:'input_button',children:[
      {span: {className:'inputs'} },
      {span: {className:'buttons',children:[
        {button: {id:'export_zip',className:'submit_button',innerHTML:'Export',onclick:function(){return export_package_window.actions.export_zip()}} },
        {button: {id:'export_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}}
    ]}}
  ]
};

var publish_all_window = {
  title: 'Publish All',
  actions: {
    publish_all: function() {
      submitRequest('publish_all',$('force_all').checked);
    }
  },
  windows: [
    {  div: {className:'input_button',id:'input_button',children:[
        {  span: {className:'inputs',children:[
                {   span: {className:'input_check',children:[
                    {   input: {type:'radio',id:'changed',name:'force',defaultChecked:true} },
                    {   span: {innerHTML:'Publish only changed parts'} }
                ]}  },
                {   span: {className:'input_check',children:[
                    {   input: {type:'radio',id:'force_all',name:'force'} },
                    {   span: {innerHTML:'Publish all parts'} }
                ]}  }
            ]}  },
        {  span: {className:'buttons',children:[
                {   button: {id:'publish_all_submit',className:'submit_button',innerHTML:'Publish',onclick:function(){return publish_all_window.actions.publish_all();}} },
          {  button: {id:'publish_all_cancel',className:'submit_button',innerHTML:'Cancel'} }
        ]}  }
    ]}  }
  ]
};

var status_window = {
  title: 'Progress Status',
  actions: {
    send_cancel: function() {
      var resp = confirm("Changes will not be reverted.\nAre you sure you want quit the actions in progress?");
      if (resp) {
        clearTimeout(tpid);
        submitRequest('status','-2');
        ppid = null;
        return;
      }
      return true;
    }
  },
  windows: [
    {  div: {className:'status',id:'status'} },
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs'}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'status_cancel',className:'submit_button',innerHTML:'Cancel',onclick:function(){return status_window.actions.send_cancel();}} }
      ]}  }
    ]}  }
  ]
};

var risk_factor = {
  title: 'Risk Light',
  actions: {
    load: function() {
      risk_factor.data.input.setValue($('open_id').value);
    },
    start: function() {
      submitRequest('risk_factor');
    },
    handler: function(t) {
      storeList('risk_factor',t);
    }
  },
  data: {
    fill: {
      id: 'open_id',
      name: 'open_name'
    },
    load: 'open_part',
    body: 'risk_light_list_body',
    format_out: { name:'570px' },
    list: []
  },
  windows: [
    {  div: {className:'list_window',children:[
      {  div: {className:'list_title',children:[
        {  span: {className:'list_item item_name item_title',innerHTML:'Name',style:'width:590px'} }
        ]}  },
      {  div: {className:'list_body',id:'risk_light_list_body',children:[
        {  img: {src:'/tbuilder/htdocs/images/loading.gif'} }
        ]} }
      ]}  },
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  input: {id:'open_id',type:'hidden'} },
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'open_name',type:'text',obj:'risk_factor',onkeyup:filter} }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'open_part',className:'submit_button',innerHTML:'Open',onclick:function(){risk_factor.actions.load()}} },
        {  button: {id:'open_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var risk_alert = {
  title: 'Risk Content',
  actions: {
    load: function() {
      risk_alert.data.input.setValue($('open_id').value);
    },
    start: function() {
      submitRequest('risk_alert');
    },
    handler: function(t) {
      storeList('risk_alert',t);
    }
  },
  data: {
    fill: {
      id: 'open_id',
      name: 'open_name'
    },
    load: 'open_part',
    body: 'risk_alert_list_body',
    format_out: { name:'480px',type:'50px',vendor:'40px' },
    list: []
  },
  windows: [
    {  div: {className:'list_window',children:[
      {  div: {className:'list_title',children:[
        {  span: {className:'list_item item_name item_title',innerHTML:'Name',style:'width:480px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Type',style:'width:50px'} },
        {  span: {className:'list_item item_name item_title',innerHTML:'Vendor',style:'width:60px'} }
        ]}  },
      {  div: {className:'list_body',id:'risk_alert_list_body',children:[
        {  img: {src:'/tbuilder/htdocs/images/loading.gif'} }
        ]} }
      ]}  },
    {  div: {className:'input_button',id:'input_button',children:[
      {  span: {className:'inputs',children:[
        {  input: {id:'open_id',type:'hidden'} },
        {  span: {className:'input_tag',innerHTML:'Name'} },
        {  input: {className:'input_box',id:'open_name',type:'text',obj:'risk_alert',onkeyup:filter} }
      ]}  },
      {  span: {className:'buttons',children:[
        {  button: {id:'open_part',className:'submit_button',innerHTML:'Open',onclick:function(){risk_alert.actions.load()}} },
        {  button: {id:'open_cancel',className:'submit_button',innerHTML:'Cancel'} }
      ]}  }
    ]}  }
  ]
};

var currentLayer;
function buildWindow(obj, place) {
  if (currentLayer) {
    currentLayer.Close();
  }

  var windowId = obj.title.replace(/ /g,"_") + "_layer";
  currentLayer = new Popup(windowId, {
    'title'    : obj.title,
    'movable'  : true,
    'closable' : true,
    'width'    : '600px',
    'placeX'   : 20,
    'placeY'   : 50,
    'parent'   : place
  });
  obj.popup = currentLayer;

  obj.windows.each(function(window) {
    for (var tag in window) {
      if (typeof window[tag] == 'object') {
        obj.popup.AddContent(renderElement(tag,window[tag]));
      }
    }
  });
  obj.popup.AddPopup();

  if (obj.actions && obj.actions.start) {
    setTimeout(obj.actions.start,0);
  }
}

function renderElement(tag) {
  var elem = document.createElement(tag);
  if (isMSie && typeof arguments[1].name != 'undefined') {
    elem = document.createElement('<'+tag+' name="'+arguments[1].name+'">');
  }
  var obj = {};
  var onclick = function(){};
  for ( var i=1; i<arguments.length; i++ ) {
    for ( var name in arguments[i] ) {
      var value = arguments[i][name];
      if ( name == 'style' ) {
        if (typeof value == 'object') {
          for (var attrib in value) {
            if (typeof value[attrib] != 'function') {
              elem.style[attrib] = value[attrib];
            }
          }
        }
        else {
          elem.style.cssText = value;
        }
      }
      else if (name == "innerHTML") {
        elem.innerHTML = value;
      }
      else if (name == "className") {
        elem.className = value;
      }
      else if ( name == 'parent' ) {
        value.appendChild(elem);
      }
      else if (name.substr(0,2) == "on") {
        var eventName = name.substr(2);
        if (eventName == "click" && elem.nodeName == 'BUTTON') {
          onclick = value;
        }
        else {
          jQuery(elem).on(eventName, value);
        }
      }
      else if ( name == 'children' ) {
        value.each( function(child) {
          if ( child.tagName ) {
            elem.appendChild(child);
          }
          else {
            for ( var tag in child ) {
              if (typeof child[tag] == 'object') {
                renderElement(tag,child[tag],{parent:elem});
              }
            }
          }
        } );
      }
      else if (name.substr(0,5) == "data-") {
        jQuery(elem).data(name.substr(5), value);
      }
      else if ( !obj[name] ) {
        elem.setAttribute(name,value);
      }
    }
  }
  if (elem.nodeName == 'BUTTON') {
    currentLayer.MakeCloser(elem, onclick);
  }

  return elem;
}

function storeList(name,resp) {
    var obj = window[name];
    var list = [];
    if (failed(resp)) {
        alert(LABELS['TBUILDER_GUI_MSG_PART_LIST_FAIL']);
    }
    else {
        list = eval(resp);
    }
    obj.data.list = list;
    fillWindow(name,{clear:true});
}

function fillWindow(name,args) {
  if (!name) {
    this.style.display = 'none';
    args = eval('('+this.value+')');
    name = args.name;
  }
  var obj = window[name];
  var body = $(obj.data.body);
  var opts = {
    clear: false,
    start: 0,
    list:  obj.data.list
  };
  if (typeof args == 'object') {
    for (var i in args) {
      if (typeof args[i] != 'function') {
        opts[i] = args[i];
      }
    }
  }
  if (typeof obj.data.limit != 'number' || opts.start+obj.data.limit > opts.list.length) {
    opts.end = opts.list.length;
  }
  else if (opts.start > 0) {
    opts.end = opts.start+obj.data.limit;
  }
  else if (obj.data.last > 0 && !opts.clear) {
    opts.end = obj.data.last;
  }
  else {
    opts.end = obj.data.limit;
  }
  obj.data.last = opts.end;
  if (opts.clear) {
    while (body.hasChildNodes()) {
      body.removeChild(body.firstChild);
    }
  }
  for (var i=opts.start; i<opts.end; i++) {
    var value = opts.list[i];
    value['fill'] = obj.data.fill;
    value['load'] = obj.data.load;
    var line = renderElement('div',{className:'list_item',id:value['name'],value:JSON.stringify(value),parent:body},item_actions);
    for (var id in obj.data.format_out) {
      if (typeof obj.data.format_out[id] != 'function') {
        renderElement('span',{className:'item_name',title:value[id],innerHTML:value[id],parent:line,style:{width:obj.data.format_out[id]}});
      }
    }
  }
  if (opts.list.length > opts.end) {
    var value = {
      name: name,
      start: opts.end
    };
    renderElement('div',{className:'list_item underlined',value:JSON.stringify(value),onclick:fillWindow,innerHTML:'Displaying '+opts.end+' of '+opts.list.length+', click to show more.',parent:body});
  }
  if (opts.clear) {
    body.scrollTop = 0;
  }
}

function filter() {
  clearTimeout(tpid);
  $(this.id.replace(/name/,'id')).value = '';
  var name = this.obj;
  var text = this.value;
  tpid = setTimeout(function(){refill(name,text)},500);
}

function refill(name,text) {
  var obj = window[name];
  var search = new RegExp(text,"i");
  var keys = [];
  for (var key in obj.data.format_out) {
    if (typeof obj.data.format_out[key] != 'function') {
      keys.push(key);
    }
  }
  var list = [];
  var length = obj.data.list.length;
  for (var i=0; i<length; i++) {
    var item = obj.data.list[i];
    for (var j=0; j<keys.length; j++) {
      var itemName = item[keys[j]].toString();
      if (itemName.match(search)) {
        list.push(item);
        break;
      }
    }
  }
  fillWindow(name,{clear:true,list:list});
}

function uploadFile(action,inputId,handler) {
  var file = $(inputId);
  if (action == 'extract_meta_data' && !file.value.match(/\.zip$/)) {
    alert('Select a zip file.');
    return true;
  }

  var loading = renderElement('img', {className:file.className,id:inputId+'Loading',src:'/rmi/images/progress.gif'});
  file.parentNode.insertBefore(loading,file);

  var ppid = getPpid();
  var name = 'f' + ppid;

  var form = document.createElement('form');
  form.setAttribute('method','post');
  form.setAttribute('action',ACTION);
  form.setAttribute('target',name);
  form.setAttribute('enctype','multipart/form-data');
  form.setAttribute('encoding','multipart/form-data');

  var inputP = document.createElement('input');
  inputP.setAttribute('name','ppid');
  inputP.setAttribute('value',ppid);
  form.appendChild(inputP);

  var inputF = document.createElement('input');
  inputF.setAttribute('name','fname');
  inputF.setAttribute('value',name);
  form.appendChild(inputF);

  var inputA = document.createElement('input');
  inputA.setAttribute('name','action');
  inputA.setAttribute('value',action);
  form.appendChild(inputA);

  form.appendChild(file);

  var container = document.createElement('div');
  container.style.display = 'none';
  var iframe = renderElement('iframe',{'name':name,'id':name,inputId:inputId});
  if (handler) {
    jQuery(iframe).on('upload', handler);
  }

  container.appendChild(iframe);
  container.appendChild(form);

  document.body.appendChild(container);
  form.submit();
}

function checkName(text_field) {
    if (/['"\\\/:\*\?<>|]/.test(text_field.value)) {
        alert("Part name cannot contain the following characters: ' \\ \/ : * ? \" < > |");
        text_field.focus();
        return false;
    }
    return true;
}

function delayStatus() {
  getPpid();
  wait = WAITMIN;
  tpid = setTimeout('submitRequest("status")',wait);
}

function closeWindow() {
  var container = $('default_popup_container');
  if (container) {
    while (container.children.length) {
      container.children[0].obj.Close();
    }
  }
}

function toolbarNew() {
  part_id = null;
  part_name = null;
  part_published = null;
  parent.document.getElementById('current_part').innerHTML='new';
  location.reload();
}

function getPpid() {
  var date = new Date();
  var year = zeroPad(date.getYear());
  var mon = zeroPad(date.getMonth()+1);
  var day = zeroPad(date.getDate());
  var hour = zeroPad(date.getHours());
  var min = zeroPad(date.getMinutes());
  var sec = zeroPad(date.getSeconds());
  ppid = year+mon+day+hour+min+sec;
  return ppid;
}

function zeroPad(num) {
  var sNum = num.toString();
  while ( sNum.length < 2 ) {
    sNum = '0' + sNum;
  }
  return sNum;
}

//-------------------------- AJAX requests --------------------------

function submitRequest(action) {
  var body, sHandler;

  if(action == 'load') {
    var id = arguments[1];
    var name = part_name;
    body = {id: id};
    if (arguments[2]) {
      name = arguments[2];
      body.name = name;
    }
    $('PaneWindowPartEditor').model.startLoading(name);
    sHandler = loadHandler;
  }
  else if (action == 'store') {
    var copy = arguments[1] ? 1 : 0;
    if(getPart().model.isEmpty() || (!part_name && !$('save_name').value)) {
      alert(LABELS['TBUILDER_GUI_MSG_PART_CREATE_FAIL']);
      return false;
    }
    if ( $('save_name') && $('save_name').value ) {
      getPart().model.name = $('save_name').value;
    }
    body = {object: JSON.stringify(getPart().model.toObject()), copy: copy};
    $('PaneWindowPartEditor').model.startLoading(name);
    sHandler = storeHandler;
  }
  else if(action == 'load_widget') {
    body = {id: arguments[1]};
    $('PaneWindowGroupEditor').model.startLoading(arguments[2]);
    sHandler = loadWidgetHandler;
  }
  else if(action == 'load_group') {
    body = {id: arguments[1]};
    $('PaneWindowGroupEditor').model.startLoading(arguments[2]);
    sHandler = loadGroupHandler;
  }
  else if (action == 'publish') {
    if(getPart().model.isEmpty() || !part_name) {
      alert(LABELS['TBUILDER_GUI_MSG_PART_CREATE_FAIL']);
      return false;
    }
    getPart().model.name = part_name;
    body = {object: JSON.stringify(getPart().model.toObject())};
    $('PaneWindowPartEditor').model.startLoading(name);
    sHandler = publishHandler;
  }
  else if (action == 'publish_all') {
    body = {ppid: getPpid()};
    if (arguments[1]) {
      body.force = 1;
    }
    sHandler = actionHandler;
  }
  else if (action == 'preview' || action == 'cbd') {
    body = {object: JSON.stringify(getPart().model.toObject())};
    if (action == 'cbd') {
      body.cbd = 1;
      action = 'preview';
    }
    $('PaneWindowPreview').model.startLoading(part_name);
    sHandler = previewHandler;
  }
  else if (action == 'find_part') {
    var text = arguments[1];
    action='find';
    body = {text: text};
    sHandler = open_window.actions.handler;
  }
  else if (action == 'find_panel') {
    var text = arguments[1];
    var type = arguments[2];
    body = {name: text, type: type};
    sHandler = search_window.actions.handler;
  }
  else if (action == 'export') {
    body = {id: part_id, version: arguments[1]};
    sHandler = exportHandler;
  }
  else if (action == 'export_zip' || action == 'import_zip') {
    body = {ppid: getPpid()};
    var queries = arguments[1];
    for (var name in queries) {
      var value = queries[name];
      if (typeof value != 'function') {
        body[name] = value;
      }
    }
    sHandler = actionHandler;
  }
  else if (action == 'remove') {
    if (getPart().model.isEmpty() || !part_id) {
      alert('No part selected. Open a part before selecting remove.');
      return false;
    }

    getPart().model.name = part_name;

    body = {id: part_id};
    sHandler = removeHandler;
    var label = LABELS['TBUILDER_GUI_MSG_PART_DELETE_CONFIRM'] + " (" + part_name + ")\n";
    label += LABELS['TBUILDER_GUI_MSG_PART_DELETE_CONFIRM2'];
    var check = confirm(label);
    if(!check) {
      return false;
    }
  }
  else if (action == 'spell') {
    body = {object: JSON.stringify(getPart().model.toObject())};
    sHandler = exportHandler;
  }
  else if (action == 'status') {
    tpid = null;
    body = {ppid: ppid};
    sHandler = statusHandler;
    var response = arguments[1];
    if (response) {
      body.response=response;
    }
  }
  else if (action == 'risk_alert') {
    body = {};
    sHandler = risk_alert.actions.handler;
  }
  else if (action == 'risk_factor') {
    body = {};
    sHandler = risk_factor.actions.handler;
  }
  else if (action == 'export_selectors') {
    body = {};
    sHandler = addSelectorHandler;
  }

  if ( $('risk_lights') ) {
    body.risk_lights = $('risk_lights').value;
    body.risk_vendor = $('risk_vendor').value;
  }
  body.action=action;
  var columns = $('columns');
  if (columns) {
    body.columns=columns.value;
  }
  if (location.search.match('x=x')) {
    body.x = 'x';
  }

  jQuery.post(ACTION, body)
    .always(sHandler)
    .fail(errorHandler);
}

function getPreview() {
    submitRequest('preview');
}


//-------------------------- AJAX response handlers --------------------------
function addSelectorHandler(selectors) {
  var typeSelectors = $('type_selectors');
  var versionSelectors = $('version_selectors');

  if (typeSelectors) {
    for (var i=0; i<selectors.types.length; i++) {
      if (typeof selectors.types[i] != 'function') {
        renderElement('span', {
          className:'input_option',parent:typeSelectors,
          onclick: function() {
            var input = this.firstChild;
            input.checked = true;
            var title = input.nextSibling.innerHTML;
            var trvInput = $('trv_input');
            if (title == 'Backup') {
              versionSelectors.style.display = 'none';
              trvInput.style.display = 'none';
              var versions = versionSelectors.getElementsByTagName('input');
              versions[0].checked = true;
            }
            else {
              versionSelectors.style.display = 'block';
              if (title == 'TRV') {
                trvInput.style.display = 'block';
              }
              else {
                trvInput.style.display = 'none';
              }
            }
          },
          children:[
            {input: {type:'radio',name:'export_type',value:selectors.types[i].value} },
            {span: {innerHTML:selectors.types[i].display} }
          ]
        });
      }
    }
  }

  if (versionSelectors) {
    for (var i=0; i<selectors.versions.length; i++) {
      if (typeof selectors.versions[i] != 'function') {
        renderElement('span', {
          className:'input_option',parent:versionSelectors,
          onclick:function(){this.firstChild.checked=true;},
          children:[
            {input: {type:'radio',name:'export_version',defaultChecked:!i,value:selectors.versions[i].value} },
            {span: {innerHTML:selectors.versions[i].display} }
          ]
        });
      }
    }
  }
  return;
}

function actionHandler(rsp, status) {
    if (failed(rsp)) {
        errorHandler(rsp, status);
        return;
    }
    submitRequest('status');
}

function returnHandler() {
    if (tpid) {
        clearTimeout(tpid);
        tpid = null;
        if (ppid) {
            submitRequest('status');
        }
    }
    ppid = null;
}

function statusHandler(rsp, status) {
  if (failed(rsp)) {
    errorHandler(rsp, status);
    return;
  }
  if (!rsp) {
    tpid = setTimeout('submitRequest("status")',WAITMIN);
    return;
  }
  tpid = null;
  if (rsp.cancel) {
    closeWindow();
    return;
  }
  var statusWindow = $('status');
  if (!statusWindow) {
    buildWindow(status_window);
    statusWindow = $('status');
  }

  var prev = 0;
  var curr = 0;
  var actions = rsp.actions || [];
  for (var i=0; i<actions.length; i++) {
    var action = actions[i].action;
    var prog_id = action+"_prog";
    var text_id = action+"_text";
    var percent = actions[i].percent;
    curr += parseInt(percent);

    if ( $(action) ) {
      var text = $(text_id);
      prev += parseInt(text.innerHTML);
      text.innerHTML = percent;
      $(prog_id).style.width = percent+'%';
    }
    else {
      renderElement('div',{className:'status_action',id:action,parent:statusWindow,children:[
        {div:{className:'status_text',innerHTML:actions[i].text+': ',children:[
          {span:{id:text_id,innerHTML:percent}},
          {span:{innerHTML:'%'}}
        ]}},
        {div:{className:'status_bar',children:[
          {div:{className:'status_progress',id:prog_id,style:'width:'+percent+'%'}}
        ]}}
      ]});
      jQuery('#Progress_Status_layer').data('obj').PlaceIframe();
    }
  }
  if (rsp.finished || !ppid) {
    wait = WAITMIN;
    var msg = [];
    if (rsp.finished) {
      msg.push('Complete.');
    }
    else {
      msg.push('Error occurred!','Please contact Picis Support if this problem persists.');
    }
    if (rsp.errors.length) {
      msg.push('The following errors occurred:');
      for (var i=0; i<rsp.errors.length; i++) {
        msg.push(' - '+rsp.errors[i]);
      }
    }
    if (rsp.return_file) {
      exportHandler(rsp);
    }
    setTimeout(function(){alert(msg.join("\n"));closeWindow();},0);
  }
  else if (jQuery('#Progress_Status_layer').length) {
    if (rsp.notify && !rsp.response) {
      notifyConflict(rsp.notify);
      return;
    }
    var diff = curr - prev;
    if (curr <= 1 || curr == 100) {
      wait = WAITMIN;
    }
    else if (diff <= 2) {
      wait *= 2;
    }
    else {
      wait = 5 * (wait/diff);
      if (wait < WAITMIN) {
        wait = WAITMIN;
      }
    }
    if (wait > WAITMAX) {
      wait = WAITMAX;
    }
    tpid = setTimeout('submitRequest("status")',wait);
  }
}

function notifyConflict(notify) {
  var cancelButton = document.getElementById('status_cancel');
  cancelButton.disabled = true;
  var notification = new Popup('Notification', {
    'title'   : 'Import Conflict',
    'movable' : true,
    'width'   : '400px',
    'placeX'  : 40,
    'placeY'  : 70,
    'onClose' : function() {cancelButton.disabled = false;}
  });

  var body = renderObject({tag:'div',attribs:{innerHTML:notify.message}});
  var buttons = renderObject({tag:'div'});

  if (notify.options.length) {
    var columns = notify.columns;
    var table = renderObject({tag:'table',attribs:{className:'conflict_options'}});

    var header = table.appendChild(renderObject({tag:'thead',attribs:{className:'conflict_options_header'}}))
      .appendChild(renderObject({tag:'th',attribs:{className:'conflict_options_header_row'}}));
    header.appendChild(renderObject({tag:'td'}));
    for (var i=0; i<columns.length; i++) {
      var title = typeof notify.titles[columns[i]] != 'undefined' ? notify.titles[columns[i]] : columns[i].charAt(0).toUpperCase()+columns[i].slice(1);
      header.appendChild(renderObject({tag:'td',attribs:{className:'conflict_options_header_title',innerHTML:title}}));
    }

    var options = notify.options;
    for (var i=0; i<options.length; i++) {
      var option = options[i];
      var row = table.appendChild(renderObject({tag:'tr',attribs:{className:'conflict_option_row'}}));
      row.appendChild(renderObject({tag:'td',children:[{tag:'input',attribs:{type:'radio',name:'conflict_option',value:i}}]}));
      for (var j=0; j<columns.length; j++) {
        var column = columns[j];
        var text = typeof option.data[column] != 'undefinded' ? option.data[column] : option.meta[column];
        row.appendChild(renderObject({tag:'td',attribs:{innerHTML:text}}));
      }
    }

    notification.MakeCloser(
        buttons.appendChild(renderObject({tag:'button',attribs:{className:'submit_button',innerHTML:'Select'}})),
        function() {
          var selection;
          var inputs = document.getElementsByName('conflict_option');
          for (var x=0; x<inputs.length; x++) {
            if (inputs[x].checked) {
              selection = inputs[x];
              break;
            }
          }
          if (!selection) {
            alert('Please select an option.');
            return true;
          }
          submitRequest('status',selection.value);
        }
    );
  }

  notification.MakeCloser(
      buttons.appendChild(renderObject({tag:'button',attribs:{className:'submit_button',innerHTML:'Skip'}})),
      function() {
        submitRequest('status','-3');
      }
  );
  notification.MakeCloser(
      buttons.appendChild(renderObject({tag:'button',attribs:{className:'submit_button',innerHTML:'Skip All'}})),
      function() {
        submitRequest('status','-4');
      }
  );
  notification.MakeCloser(
      buttons.appendChild(renderObject({tag:'button',attribs:{className:'submit_button',innerHTML:'Abort'}})),
      function() {
        currentLayer.Close();
        submitRequest('status','-2');
      }
  );

  notification.AddContent(body);
  notification.AddContent(buttons);

  notification.AddPopup();
}

function importHandler(frameId,data) {
  var frame = $(frameId);
  if (frame) {
    var inputId = frame.getAttribute('inputId');
    var file = $(inputId);
    var loading = $(inputId+'Loading');
    if (file && loading) {
      loading.parentNode.insertBefore(file,loading);
      loading.parentNode.removeChild(loading);
    }
    if (data) {
      jQuery(frame).trigger('upload', data);
    }
    frame.parentNode.parentNode.removeChild(frame.parentNode);
  }
}

var loadHandler = function(rsp) {
  $('PaneWindowPartEditor').model.stopLoading();
  if (failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_PART_LOAD_FAIL']);
  }
  else {
    var part = getPart();
    var part_drop = part.parentNode;
    part.model.destroy();

    $('columns').value = rsp.layout_cols || 3;
    var model = toTBuilder(rsp);

    part_name = model.name;
    part_id = model._pk;
    part_published = null;
    parent.document.getElementById('current_part').innerHTML=part_name;
    model.render(part_drop);

    getPreview();

    var group = getGroup();
    var group_drop = group.parentNode;
    group.model.destroy();
    group.model.render(group_drop);
  }
}

var loadWidgetHandler = function(rsp) {
  var groupPane = $('PaneWindowGroupEditor').model;
  groupPane.stopLoading();

  if (failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_WIDGET_LOAD_FAIL']);
  }
  else {
    groupPane.show();
    var group = getGroup();
    var widget = toTBuilder(rsp);
    group.model.append(widget);
    group.model.render();
  }
}

var loadGroupHandler = function(rsp) {
  var groupPane = $('PaneWindowGroupEditor').model;
  groupPane.stopLoading();

  if (failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_GROUP_LOAD_FAIL']);
  }
  else {
    groupPane.show();
    var group = getGroup();
    var group_drop = group.parentNode;
    group.model.destroy();

    var model = toTBuilder(rsp);
    model.options.copy = true;

    model.render(group_drop);
  }
}

var storeHandler = function(rsp) {
  if (failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_PART_STORE_FAIL']);
  }
  else {
    alert(rsp.name + ' ' + LABELS['TBUILDER_GUI_MSG_STORE_OK']);
    loadHandler(rsp);
  }
}

var publishHandler = function(rsp) {
  if (failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_PART_PUBLISH_FAIL']);
  }
  else {
    alert(rsp.name + ' ' + LABELS['TBUILDER_GUI_MSG_PUBLISH_OK']);
    loadHandler(rsp);
    part_published = true;
  }
}

var removeHandler = function(rsp) {
  if(failed(rsp)) {
    alert(LABELS['TBUILDER_GUI_MSG_PART_REMOVE_FAIL']);
  }
  else {
    clearAll();
    alert(rsp.name + ' ' + LABELS['TBUILDER_GUI_MSG_REMOVE_OK']);
  }
}

var previewHandler = function(rsp) {
  $('PaneWindowPreview').model.stopLoading();
  window.frames.Preview.document.close();
  window.frames.Preview.document.write(rsp);
  window.frames.Preview.location.reload( false );
}

var exportHandler = function(rsp) {
  if (typeof(rsp) == "string" && rsp.match(/Cancel called/)) {
    clearTimeout(tpid);
  }
  else {
    parent.addDownload(rsp);
  }
}

var errorHandler = function(rsp, status) {
  if (status != "parsererror") {
    var msg = ['Error occurred!','Please contact Picis Support if this problem persists.','The following errors occurred:'];
    if (rsp.status >= 500) {
        msg.push(' - Unable to connect to server.');
    }
    else if (rsp.status >= 300) {
        var html = document.createElement('div');
        html.style.display = 'none';
        html.innerHTML = rsp;
        document.body.appendChild(html);
        var content = html.getElementsByTagName('P')[0].innerHTML;
        msg.push(' - '+content);
        html.outerHTML = '';
    }
    else if (rsp.responseText.match('edit_check_message')) {
        var html = document.createElement('div');
        html.style.display = 'none';
        html.innerHTML = rsp;
        document.body.appendChild(html);
        var content = document.getElementsByClassName('edit_check_message')[0].childNodes;
        for (var i=0; i<content.length; i++) {
            var text = content[i].innerHTML.replace(/<.*>/,'');
            if (text && text.match(/\S/)) {
                msg.push(' - '+text);
            }
        }
        html.outerHTML = '';
    }
    else {
        msg.push(' - '+rsp);
    }
    alert(msg.join("\n"));
  }
}

function confirmImportLoad(id,name) {
    if (confirm(name + ' imported successfully!\nClick OK to load!')) {
        submitRequest('load',id);
    }
}

function clearAll() {
    part_id = null;
    part_name = null;
    part_published = null;
    parent.document.getElementById('current_part').innerHTML='new';
    window.frames.Preview.document.write('');
    window.frames.Preview.location.reload( false );

    var part = getPart();
    var part_drop = part.parentNode;
    part.model.destroy();
    part = new Part();
    part.render(part_drop);

    var group = getGroup();
    var group_drop = group.parentNode;
    group.model.destroy();
    group = new Group();
    group.render(group_drop);
}


function failed(rsp) {
  var exp = /^Status: (\d*)/;
  var hasStatus = exp.test(rsp);

  var exp2 = /^\s*<!--/;
  var hasComment = exp2.test(rsp);

  if(hasStatus || hasComment) {
    return true;
  } else {
    return false;
  }
}

function decode_utf8(utftext) {
  var plaintext = ""; var i=0; var c=c1=c2=0;
  while(i<utftext.length) {
    c = utftext.charCodeAt(i);
    if (c<128) {
      plaintext += String.fromCharCode(c);
      i++;
    } else if((c>191) && (c<224)) {
      c2 = utftext.charCodeAt(i+1);
      plaintext += String.fromCharCode(((c&31)<<6) | (c2&63));
      i+=2;
    } else {
      c2 = utftext.charCodeAt(i+1); c3 = utftext.charCodeAt(i+2);
      plaintext += String.fromCharCode(((c&15)<<12) | ((c2&63)<<6) | (c3&63));
      i+=3;
    }
  }
  return plaintext;
}

function encode_utf8(rohtext) {
  rohtext = rohtext.replace(/\r\n/g,"\n");
  var utftext = "";

  for(var n=0; n<rohtext.length; n++) {
    var c=rohtext.charCodeAt(n);
    if (c<128) {
      utftext += String.fromCharCode(c);
    } else if((c>127) && (c<2048)) {
      utftext += String.fromCharCode((c>>6)|192);
      utftext += String.fromCharCode((c&63)|128);
    } else {
      utftext += String.fromCharCode((c>>12)|224);
      utftext += String.fromCharCode(((c>>6)&63)|128);
      utftext += String.fromCharCode((c&63)|128);
    }
  }
  return utftext;
}
