define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");
  var RowHelpers = require("lib/helpers/row-helpers");


  var UpdateTitleView = Backbone.View.extend({
    template: Templates.getTemplate("custom-diagnosis.search-template"),
    initialize: function(options) {

      PCNG.setTitle("Search " + bootstrappedData.title);
      this.processing = false;

    },
    events: {
      "click .search-criteria .option": "selectSearchCriteria",
      "click #search-custom-diagnosis": "search",
      "click #clear": "resetForm",
      "click .edit-code-link": "edit"
    },
    render: function() {

      this.$el.html(this.template());

      return this;
    },

    selectSearchCriteria: function(event) {
      var $button = $(event.target);


      _.each($button.parent().children(), function(button){
        $(button).removeClass("selected");
      });

      $button.addClass("selected");

      
      var type = $button.parent().parent().find(".search-label").text().toLowerCase();

      $("input[name='search-criteria-" + type + "']").val($button.html().toLowerCase());

    },

    resetForm: function() {

      var fields = [
        { field: 'code', option: 'Starting' },
        { field: 'description', option: 'Anywhere' }
      ];

      _.each(fields, function(field){

        $("#" + field.field)
             .val('')
            .parent().parent()
            .find(".option:contains('" + field.option + "')")
            .click();
        });

    },

    search: function(event) {
      if (this.processing === true) {
        return;
      }

      var search = {};
      var skip = [];
      _.each($("#custom-diagnosis-search input"), function(input, index){
          if (input.type == 'submit') {
            return;
          }

          if (input.value == "") {
            skip.push(input.name);
            return;
          }

          if (input.name.match(/^search-criteria-/)) {

            var type = input.name.match(/search-criteria-([a-zA-Z0-9]+)$/);
            if (_.indexOf(skip, type[1]) != -1) {
              return;
            }
          }

          if (input.type == "checkbox") {
            if ($(input).is(":checked")) {
              search[input.name] = true;
            } else {
              search[input.name] = false;
            }

            return;
          }

          search[input.name] = input.value;
      });

      if (search.code == undefined && search.description == undefined) {
        alert("At least one field must have a value to search.");
        return;
      }


      this.processing = true;

      var that = this;

      var $searchResults = $(".search-results");

      $.ajax({
        url: 'pcng/api/customdiagnosis/search',
        data: search,
        method: 'GET',
        success: function(response) {

          $searchResults.empty();

          if (response.length == 0) {
            alert("No results");
            return;
          }

          var searchResults = Templates.getTemplate("custom-diagnosis.search-results-template");

          $searchResults.show().append(searchResults({context: response, rows: response.length}));

        },
        error: function(response) {
          alert("Could not complete your request.");
        },
        complete: function(){
          that.processing = false;
        }
      });

    },

    edit: function(event) {
      PCNG.events.trigger("edit", event.target.innerHTML);
    }
  });

  return UpdateTitleView;
});
