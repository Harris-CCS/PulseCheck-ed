define(["jquery", "underscore"],
function($, _) {

    var SearchModule = {
        serializeForm: function(id, required_fields, strict) {
            var search = {};
            var skip = [];
            strict = _.isUndefined(strict) ? true : strict;

            _.each($("#" + id + " input, #" + id + " select"), function(input, index){
                if (input.type == 'submit') {
                    return;
                }

                if (input.name == "") {
                    return;
                }

                if (strict && input.value == "") {
                    skip.push(input.name);
                    return;
                }

                if (input.name.match(/^search-criteria-/)) {
                    var type = input.name.match(/search-criteria-([a-zA-Z0-9-]+)$/);
                    if(_.indexOf(skip, type[1]) != -1) {
                        return;
                    }
                }

                if (input.type == 'checkbox') {
                    if ($(input).is(":checked")) {
                        search[input.name] = true;
                    } else {
                        search[input.name] = false;
                    }
                    return;
                }

                if (input.type == "radio") {
                    if ($(input).is(":checked")) {
                        search[input.name] = input.value;
                    }
                    return;
                }

                if (input.type == "select") {
                    search[input.name] = $(input).val();
                    return;
                }

                search[input.name] = input.value.toString();
            });


            if (!_.isUndefined(required_fields)) {
                if (this.validateForm(required_fields, search) === false) {
                    return false;
                }
            }

            return search;

        },

        validateForm: function(required_fields, fields) {

            var counter = 0;
            _.each(required_fields, function(field, index) {
                if (_.isUndefined(fields[field])) {
                    counter++;
                }
            });

            if (counter == required_fields.length) {
                alert("At least one field must have a value to search");
                return false;
            }

            return true;
        },

        selectSearchCriteria: function(event) {

          var $button = $(event.target);


          _.each($button.parent().children(), function(button){
            $(button).removeClass("selected");
          });

          $button.addClass("selected");

          
          var type = $button.parent().parent().find(".search-label").text().toLowerCase();
          type = type.replace(/\s+/g, "-");

          $("input[name='search-criteria-" + type + "']").val($button.html().toLowerCase());

        }
    };


    return SearchModule;

});