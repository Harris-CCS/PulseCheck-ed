define(function(require) {
  var $ = require("jquery");
  require("jqueryui");
  var Backbone = require("backbone");

  var PCNG = require("lib/pcng");

  var CSS = require("lib/stylesheets");
  var Templates = require("lib/templates");

  var UpdateTitleView = require("views/custom-diagnosis/update-title-view");
  var ActionsView = require("views/elements/actions-view");
  var AddCustomDiagnosisView = require("views/custom-diagnosis/add-custom-diagnosis-view");
  var SearchCustomDiagnosisView = require("views/custom-diagnosis/search-view");
  var EditCustomDiagnosisView = require("views/custom-diagnosis/edit-view");
  var UploadCustomDiagnosisView = require("views/custom-diagnosis/upload-view");

  CSS.load("custom-diagnosis/custom-diagnosis");

  if (PCNG.isBrowserIE()) {
    // IE can't parse json even when the header is sent, must do this manually
    $.ajaxSetup({
      dataType:'json'
    });
  }

  var CustomDiagnosis = PCNG.App.extend({
    initialize: function() {

      this.links = ["Add", "Search", "Update Title", "Upload", "Extract"].sort();

      var view = PCNG.getView();

      if (view == "Extract") {
        // User refreshed the page or directly went here instead of clicking link
        view = "search";
        location.hash = "Search";
      }

      if (view.length < 1) {
        view = "search";
      }

      this.render_view(view);
      this.processing = false;
      
      this.listenTo(PCNG.events, "actions.click", this.render_view);
      this.listenTo(PCNG.events, "edit", this.edit);
      this.listenTo(PCNG.events, "toast", this.toast);
      this.listenTo(PCNG.events, "render_view", this.render_view);
    },
  
    

    render_actions_section: function(current_view) {

      if (typeof this.actionsView != "undefined") {
        this.actionsView.remove();
      }

      this.actionsView = new ActionsView({
        href: 'custom_diagnosis.ibx',
        links: this.links,
        currentView: current_view
      });

      $("#custom-diagnosis-links").empty().append(this.actionsView.render().el);

    },

    render_view: function(action, options) {
      action = action.toLowerCase().replace(/-/g, "_" );

      if (action == "extract") {
        // No need to render anything, just do an ajax to get the extract excel sheet
        this.actions[action].call(this);
        return;
      }

      // default view
      if (this.actions[action] == null) {
        action = 'search';
      }

      if (typeof this.view != "undefined") {
        this.view.remove();
      }
      this.actions[action].call(this, options);

    },

    toast: function(message) {
      $("#toast").html(message)
                 .fadeIn(400)
                 .delay(2000)
                 .fadeOut(500, function(){
                      $(this).html('');
                  });
    },

    edit: function(code) {
      this.render_view('edit', {code: code});
    },

    actions: {
      add: function() {
        this.view = new AddCustomDiagnosisView({
          code_maxlength: 25,
          description_maxlength: 50
        });

        this.$el.append(this.view.render().el);
        this.render_actions_section("add");
      },
      update_title: function() {

        this.view = new UpdateTitleView({
          title_value: bootstrappedData.title,
          max_length: bootstrappedData.max_length
        });

        this.$el.append(this.view.render().el);
        this.render_actions_section("update_title");
      },

      search: function(){
        this.view = new SearchCustomDiagnosisView();

        this.$el.append(this.view.render().el);
        this.render_actions_section("search");
      },

      edit: function(options) {

        if (typeof options == "undefined") {
          options = {};
          options.code = PCNG.parseGetParams();
        }

        this.view = new EditCustomDiagnosisView({
          code: options.code,
          code_maxlength: 25,
          description_maxlength: 50
        });

        this.$el.append(this.view.render().el);
        this.render_actions_section("edit");
      },

      extract: function() {        
        $("#Extract").attr("href", "pcng/api/customdiagnosis/extract");
        var self = this;

        // Let the event propogate but revert the link back to #Extract to provide some obscurity
        setTimeout(function(){
          $("#Extract").attr("href", "#Extract");
          self.render_view("Search");
        }, 1);


      },

      upload: function(){
        this.view = new UploadCustomDiagnosisView();
        this.$el.append(this.view.render().el);
        this.render_actions_section("upload");

      }
    }
  });
  return CustomDiagnosis;
});


