define(function(require){

	var $ = require("jquery");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");

	var Templates = require("lib/templates");

	require("lib/helpers/row-helpers");
	var ResetForm = require("lib/modules/resetForm");
	var AdminSearchModule = require("lib/modules/adminSearch");

	var SearchView = Backbone.View.extend({
		template: Templates.getTemplate("preferred-diagnosis.search-view-template"),
		initialize: function(options) {
			PCNG.setTitle("Search Preferred Diagnoses");
			if (typeof window.cache == "undefined") {
				window.cache = {};
			}
			this.processing = false;

		},

		events: {
			"click :submit": "search",
			"click #clear": "resetForm",
			"click .search-criteria .option": AdminSearchModule.selectSearchCriteria,
			"click .edit-code-link": "editCode"
		},

		render: function(){
			var data = {
				code_systems: bootstrappedData.code_systems
			};

			this.$el.html(this.template(data));

			if (window.cache.codes != null) {
				this.renderSearchResults(window.cache.codes, {cache: true});
			}

			PCNG.resetFixedContentHeight();

			return this;
		},

		search: function(event) {
			if (this.processing === true) {
				return;
			}

			var form = AdminSearchModule.serializeForm("preferred-diagnosis-search", ["code", "description"]);

			if (form === false) {
				return;
			}

			form.resultLimit = 1000;

			this.processing = true;

			var self = this;

			$.ajax({
				url: 'pcng/api/preferreddiagnosis/search',
				data: form,
				method: 'GET',
				dataType: 'JSON',
				success: function(response) {

					window.cache.codes = response;
					self.renderSearchResults(response);

				},
				error: function(response) {
				  alert("Could not complete your request.");
				},
				complete: function(){
				  self.processing = false;
				}
			});
		},

		renderSearchResults: function(codes, options) {
           var $searchResults = this.$el.find(".search-results");

            $searchResults.empty();

            if (codes.length == 0) {
            	if (_.isUndefined(options) || options.cache === false) {
	                alert("No results");
            	}
                return;
            }
    
            var searchResults = Templates.getTemplate("preferred-diagnosis.search-results-template");

            $searchResults.show().append(searchResults({
                        context: codes, 
                        rows: codes.length,
                        didSearch: true
                    }));
		},

		resetForm: function(event) {
			var fields = [
				{ field: 'code', option: 'Starting' },
				{ field: 'description', option: 'Anywhere' }
			];

			ResetForm.resetAdminSearchForm(fields);
		},

		editCode: function(event) {
			setTimeout(function(){
          		PCNG.events.trigger("actions.click", "edit");
			}, 10);
			
		}



	});

	return SearchView;

});