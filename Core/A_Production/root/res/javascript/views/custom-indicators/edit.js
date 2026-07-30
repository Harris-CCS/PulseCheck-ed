define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");

  var BaseView = require("views/base-view");
  var Templates = require("lib/templates");
  var PCNG = require("lib/pcng");
  var DateTime = require("lib/date-time");

  var CustomIndicatorsModel = require("models/custom-indicators/custom-indicators");

  var AdminSearchModule = require("lib/modules/adminSearch");
  require("lib/helpers/form-helpers");

  var EditView = BaseView.View.extend({
    template: Templates.getTemplate("custom-indicators.edit"),
    initialize: function(options) {
      this.templateCounter = 0;
      if (this.model) {
        this.listenTo(this.model, "invalid", this.invalid);
        this.listenTo(this.model, "sync", this.saved);
        this.listenTo(this.model, "error", this.error);
      }
    },
    events: {
      "click #add-template": "addTemplate",
      "click .ui-icon-close": "removeTemplate",
      "click :submit": "update"
    },
    render: function() {
      if (this.model) {
        this.$el.html(this.template(this.model.getData()));
        this.$("ul#template-list").sortable({
          tolerence: "pointer",
          containment: "#custom-indicators-edit",
          revert: 300,
          axis: "y",
          zIndex: 1000
        });
		var data = AdminSearchModule.serializeForm("custom-indicators-edit", CustomIndicatorsModel.required, false);
		this.model.set(data);
		
        var templateList = [];
        try {
          var template = $.parseJSON(this.model.get('template'));
          templateList = template.list;
        } catch (error) {}
        _.each(templateList, function(item) {
          this.addTemplate(item,item.code);
        }, this);
      }
      return this;
    },
    update: function() {
      var data = AdminSearchModule.serializeForm("custom-indicators-edit", CustomIndicatorsModel.required, false);
	  
	  data.patientDisplay = data.patientDisplay ? "Y" : "N";
	  data.indicatorDisplay = data.indicatorDisplay ? "Y" : "N";

	  var $arr = _.chain(this.$("ul#template-list").sortable("toArray")).map(function(id) {var $li = $("#"+id); return ( $li.find("[name='c']").val());}).value();
	  var duplicates = $arr.reduce(function(acc, el, i, arr) {
	    if (arr.indexOf(el) !== i && acc.indexOf(el) < 0 && el != '') acc.push(el); 
	      return acc;
      }, []);
	  var msg = "";
      if (duplicates.length == 1) {
	    msg = "Code " + duplicates + " is already assigned.";
	  }
	  else if (duplicates.length > 1) {
	    msg = "Codes " + duplicates + " are already assigned.";
	  }
	  if (msg) {
	    alert(msg);
	    return;
	  }

      data.template = JSON.stringify({
        list: _.chain(this.$("ul#template-list").sortable("toArray"))
          .map(function(id) {var $li = $("#"+id); return ({code: $li.find("[name='c']").val(), description: $li.find("[name='desc']").val(), image: $li.find("[name='filenum']").val(), status: $li.find("[name='statu']").is(':checked') ? 'A' : 'I'});})
          .filter(function(value) {return (/\S/.test(value.code) && /\S/.test(value.description));})
          .value()
	  });

      var operation = "";
      if (data.status == 'I' && this.model.get("status") == 'A') {
        operation = 'delete';
      } else if (data.status == 'A' && this.model.get("status") == 'I') {
        operation = 'insert';
      }
      if ( operation ) {
        $.ajax({
          url: 'ibex7v.ibx',
          type: 'POST',
          dataType: 'text',
          data: {ajax: '1', code: this.model.get("code"), op: operation}
        });
      }

      this.model.set(data);
      if (this.model.hasChanged()) {
        this.model.save(data,{wait:true});
      }
      else {
        this.goBack();
      }
    },
    saved: function(model) {
      //$.get("/create_interface_trigger.ibx?action=custom_indicators&code=" + model.get("code"));
      this.goBack();
    },
    error: function(model) {
      alert("Could not update Custom Indicators.");
    },
    addTemplate: function(value,code) {
      var $newTemplate = $(this.$("span#new-template").html())
        .attr("id", "template-"+this.templateCounter++);
      if (_.isString(value.code))         { $newTemplate.find("[name='c']").val(value.code); $newTemplate.find("[name='subcode']").val(value.code); }
      if (_.isString(value.description))  { $newTemplate.find("[name='desc']").val(value.description); }
	  if (Number(value.image))            { $newTemplate.find("[name='filenum']").val(value.image);
                                            if (!Number(value.image)) {$newTemplate.find("span[id^=removeimage]").attr('class','ui-icon-remove ui-icon-hidden');}}
	  if (_.isString(value.status))       { $newTemplate.find("[name='stat']").val(value.status);
	                                        if ( value.status == 'A' ) { $newTemplate.find("[name='statu']").prop('checked', true); }
	                                        else {$newTemplate.find("[name='statu']").prop('checked', false); $newTemplate.addClass('ui-red-background'); } }
      if ( code )                         { $newTemplate.find("span[id^=closetemplate]").removeAttr('class'); }
      else                                { $newTemplate.find("[name='statu']").prop('checked', true); $newTemplate.find("[name='c']").removeAttr('readonly');
                                            $newTemplate.find("span[id^=removeimage]").attr('class','ui-icon-remove ui-icon-hidden');
                                            $newTemplate.find("span[id^=closetemplate]").attr('title','Delete row');
                                            $newTemplate.find("span[id^=closetemplate]").attr('style','margin-left: 20px;') }

      if ( code ) {
        var imageid;
        _.each(bootstrappedData.imageFiles, function(imageFiles) {
          if (imageFiles.id == value.image) {
            imageid = imageFiles.id;
            return false;
          }
        });
        if ( imageid ) {
          $newTemplate.find("img[id^=image]").attr('src','/ibex6z.ibx?mode=ci&id=' + imageid);
        }
      }

      this.$("ul#template-list")
        .append($newTemplate)
        .sortable("refresh");
      this.$(".input-c")
        .keyup(function() {
          $(this).change()
        })
        .change(function() {
          $(this).val($(this).val().toUpperCase().replace(/[^A-Z_0-9]/g,''));
        });
    },
    removeTemplate: function(e) {
      $(e.currentTarget).parent().detach();
      this.$("ul#template-list").sortable("refresh");
    },
    goBack: function() {
      location.hash = "";
      this.triggerRenderView("list");
    },
    invalid: function(model, error) {
      alert(error);
    }
  });

  return EditView;
});
