define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");

  var UpdateTitleView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.update-title-template"),
    initialize: function(options) {
      this.title_value = options.title_value;
      this.max_length = options.max_length;
      this.processing = false;

      PCNG.setTitle(options.title_value);

    },
    events: {
      "click #update_title": "update_title"
    },
    render: function() {

      this.$el.html(this.template({
        title_value: this.title_value,
        max_length: this.max_length
      }));

      return this;
    },

    update_title: function(event){
      if (this.processing === true) {
        return;
      }

      this.processing = true;
      var title = $("#title").val();

      if (title.length > this.max_length) {
        alert("Title must be less than " + this.max_length + " characters.");
        return;
      }

      var that = this;

      $.ajax({
        url: 'custom_diagnosis.ibx',
        data: { action: 'update_title', title: title},
        type: 'POST',
        success: function(response){
          if (response.error == true) {
            if (response.error_message) {
              alert(response.error_message);
            }
            else {
              alert("Title could not be updated.")
            }
            return;
          }

          PCNG.setTitle(title);
          bootstrappedData.title = title;

        },
        error: function(){
          alert("Title could not be updated.");
        },
        complete: function(){
          that.processing = false;
        }

      });
    }
  });

  return UpdateTitleView;
});
