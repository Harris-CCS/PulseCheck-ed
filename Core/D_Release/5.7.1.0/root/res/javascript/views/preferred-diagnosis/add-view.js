define(function(require) {

    var $ = require("jquery");
    require("jqueryui");
    require("lib/helpers/row-helpers");
    require("lib/helpers/math-helpers");

    var Backbone = require("backbone");
    var Templates = require("lib/templates");

    var PCNG = require("lib/pcng");

    var PreferredDiagnosisModel = require("models/preferred-diagnosis/preferred-diagnosis-model");

    var ResetForm = require("lib/modules/resetForm");
    var AdminSearchModule = require("lib/modules/adminSearch");


    var Handlebars = require("handlebars");

    Handlebars.registerHelper("ICD-getAlternateName", function(icd){
        if (icd.name.toLowerCase() == icd.alternateName.toLowerCase()) {
            return "";
        }

        return new Handlebars.SafeString("<br />" + icd.alternateName);
    });

    Handlebars.registerHelper("getCodeSystemDisplay", function(id) {

        var codeSystem = _.findWhere(bootstrappedData.code_systems, {id: id});

        if (_.isUndefined(codeSystem)) {
            return "Unknown Code System";
        }

        return codeSystem.display;

    });


    var AddView = Backbone.View.extend({
        template: Templates.getTemplate("preferred-diagnosis.add-view-template"),
        initialize: function(options) {
            PCNG.setTitle("Add Preferred Diagnosis");
            this.cache = {};
        },

        events: {
            "click :submit": "search",
            "click #clear": "resetForm",
            "click .search-criteria .option": AdminSearchModule.selectSearchCriteria,
            "click .add-icd-link": "renderAddICDView",
            "click #go-back": "goBack",
            "click #add-preferred-diagnosis": "addDiagnosis"
        },

        render: function(cachedCodes) {
            var data = {
                code_systems: bootstrappedData.code_systems
            };

            this.$el.html(this.template(data));

            if (cachedCodes != null) {
                this.renderSearchResults(cachedCodes);
            }

            PCNG.resetFixedContentHeight();

            return this;
        },


        search: function(event) {
            if (this.processsing === true) {
                return;
            }

            var form = AdminSearchModule.serializeForm("preferred-diagnosis-add", ["code", "description"]);

            if (form === false) {
                return;
            }
            
            form.resultLimit = 1000;

            this.processing = true;
            var self = this;

            $.ajax({
                url: 'pcng/api/icd/search',
                data: form,
                method: 'GET',
                dataType: 'JSON',
                success: function(response) {
                    self.cache.codes = response;
                    self.renderSearchResults(response);

                },
                error: function(response) {
                    alert("Could not complete your request.");
                },
                complete: function() {
                    self.processing = false;
                }
            });
        },

        resetForm: function(event) {
            var fields = [
                { field: 'code', option: 'Starting' },
                { field: 'description', option: 'Anywhere' }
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
    

            var searchResults = Templates.getTemplate("preferred-diagnosis.add-search-results-template");

            $searchResults.show().append(searchResults({
                        context: codes, 
                        rows: codes.length
                  }));
        },

        renderAddICDView: function(event) {
            event.preventDefault();
            $target = $(event.target);

            var code = $target.text();
            var description = $target.parent().parent().find('.description').data('name');

            var searchCriteria = {
                code: code,
                name: description
            };

            var icd = _.findWhere(this.cache.codes, searchCriteria);


            // first pass compared number === string, cast code to number this time
            if (_.isUndefined(icd)) {
                searchCriteria.code = parseFloat(code);
                icd = _.findWhere(this.cache.codes, searchCriteria);
            }




            if (icd.codeSystem.id == 21) {
                var customDiagnosisTitle = _.findWhere(bootstrappedData.code_systems, {id: icd.codeSystem.id});
                icd.codeSystem.display = customDiagnosisTitle.display;
                
            }

            this.model = new PreferredDiagnosisModel({
                codeSystem: icd.codeSystem,
                code: icd.code,
                name: icd.name,
                alternateName: icd.alternateName
            });

            var editFormView = Templates.getTemplate("preferred-diagnosis.add-icd-form-template");


            this.$el.html(editFormView({icd: icd}));

        },

        addDiagnosis: function(event) {

            if (this.processing === true) {
                return;
            }

            this.processing = true;

            var code = this.$el.find("#code").val();
            var description = this.$el.find("#description").val();
            var snomed = this.$el.find("#snomed").val();
        
            this.model.set({
                code: code,
                name: description,
                snomed: snomed,
                codeSystem: {
                    id: this.model.get("codeSystem").id
                }
            });

            var self = this;

            var response = this.model.sync("create", this.model, {
                success: function(model) {
                    self.processing = false;
                    self.goBack();
                },
                error: function(model, response, options) {
                    self.processing = false;
                    alert("Could not create entry, code already exists");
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