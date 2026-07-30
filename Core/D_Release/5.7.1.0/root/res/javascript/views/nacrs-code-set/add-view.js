define(function(require) {

    var $ = require("jquery");
    require("jqueryui");
    require("lib/helpers/row-helpers");
    require("lib/helpers/math-helpers");

    var Backbone = require("backbone");
    var Templates = require("lib/templates");

    var PCNG = require("lib/pcng");

    var NACRSCodeSetModel = require("models/nacrs-code-set/nacrs-code-set-model");

    var ResetForm = require("lib/modules/resetForm");
    var AdminSearchModule = require("lib/modules/adminSearch");


    var Handlebars = require("handlebars");

    var AddView = Backbone.View.extend({
        template: Templates.getTemplate("nacrs-code-set.add-view-template"),
        initialize: function(options) {
            PCNG.setTitle("Add NACRS Code");
            this.cache = {};
        },

        events: {
            "click #clear": "resetForm",
            "click #go-back": "goBack",
            "click #add-nacrs-code-set": "addComplaint"
        },

        render: function(cachedCodes) {
            this.model = new NACRSCodeSetModel({
                complaint: '',
                code: '',
            });
            var data = {
            };

            this.$el.html(this.template(data));

            if (cachedCodes != null) {
                this.renderSearchResults(cachedCodes);
            }

            PCNG.resetFixedContentHeight();

            this.$("#code")
              .keyup(function() {
                $(this).change()
              })
              .change(function() {
                $(this).val($(this).val().replace(/[&~']/g,''));
              });

            return this;
        },

        resetForm: function(event) {
            var fields = [
                { field: 'code', option: 'NACRS Code' },
                { field: 'complaint', option: 'CEDIS Complaint' }
            ];

            ResetForm.resetAdminSearchForm(fields);
        },

        renderSearchResults: function(codes) {
            var $searchResults = this.$el.find(".search-results");

            $searchResults.empty();

            if (codes.length == 0) {
                alert("No results");
                return;
            }

            var searchResults = Templates.getTemplate("nacrs-code-set.add-search-results-template");

            $searchResults.show().append(searchResults({
                        context: codes, 
                        rows: codes.length
                  }));
        },

        addComplaint: function(event) {

            if (this.processing === true) {
                return;
            }

            this.processing = true;

            var code = this.$el.find("#code").val();
            var complaint = this.$el.find("#complaint").val();

            var self = this;
            var errmsg;
            if ( code.length == 0 ) {
                errmsg = "NACRS Code not provided";
            }
            if ( complaint.length == 0 ) {
                if ( errmsg ) {
                    errmsg = "NACRS Code and CEDIS Complaint not provided";
                }
                else {
                    errmsg = "CEDIS Complaint not provided";
                }
            }
            if ( errmsg ) {
                alert( errmsg );
                self.processing = false;
                self.goBack();
                return;
            }
        
            this.model.set({
                id: code,
                code: code,
                complaint: complaint,
            });

            var response = this.model.sync("create", this.model, {
                success: function(model) {
                    self.processing = false;
                    self.goBack();
                },
                error: function(model, response, options) {
                    self.processing = false;
                    alert("Could not create entry, code and/or complaint already exists");
                }
            });

            self.processing = false;

        },

        goBack: function(event) {
            if (event != null) {
                event.preventDefault();
            }

            this.render(this.cache.codes);
        }

    });


    return AddView;

});