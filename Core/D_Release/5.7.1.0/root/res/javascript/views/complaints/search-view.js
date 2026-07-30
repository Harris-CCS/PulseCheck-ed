define(function(require) {

	var $ = require("jquery");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");
	var Templates = require("lib/templates");

	var AdminSearchModule = require("lib/modules/adminSearch");

	require("lib/helpers/row-helpers");
	require("lib/helpers/form-helpers");


	var SearchView = Backbone.View.extend({
		template: Templates.getTemplate("complaints.search-code-template"),
		initialize: function(options) {
			this.codeSystem = options.codeSystem;
			this.processing = false;
		},

		events: {
			"click :submit": "searchCodes",
			"click #clear": "resetForm",
			"click .search-criteria .option": AdminSearchModule.selectSearchCriteria,
			"click .add-code-link": "addCodeToForm",
		},

		render: function() {

			this.$el.html(this.template({
				codeSystem: this.codeSystem
			}));

			return this;
		},

		searchCodes: function(event) {
			if (this.processing === true) {
				return;
			}

			var form = AdminSearchModule.serializeForm("code-search-form", ["code", "description"]);
			form.resultLimit = 1000;
			form.show_inactives = false;

			if (this.codeSystem.id == 1) {
				form.cs_icd9 = true;
			}
			else if (this.codeSystem.id == 2 || this.codeSystem.id == 7) {
				form.cs_icd10 = true;
			}
			else if (this.codeSystem.id == 21) {
				form.cs_custom = true;
			}
			else if (this.codeSystem.name == 'NACRS') {
				form.cs_nacrs = true;
			}

			this.processing = true;
			var self = this;

			var SearchResultsTemplate = Templates.getTemplate("complaints.search-code-results-template");


			if (this.codeSystem.name == 'NACRS') {
				// Fix to replace label name with expected service query param name
				form['search-criteria-code'] = form['search-criteria-nacrs-code'];
				form['search-criteria-description'] = form['search-criteria-cedis-complaint'];
				delete form['search-criteria-nacrs-code'];
				delete form['search-criteria-cedis-complaint'];
				$.ajax({
					url: 'pcng/api/nacrscodeset/search',
					data: form,
					type: 'GET',
					success: function(response) {
						self.processing = false;
						response = JSON.parse(JSON.stringify(response).split('"complaint":').join('"name":'));
						$(".search-results").html(SearchResultsTemplate({
							context: response,
							rows: response.length,
							code: 'NACRS Code',
							desc: 'CEDIS Complaint'
						}));
						
					},
					error: function(response) {
						self.processing = false;
						alert("Could not connect to server.");
					}

				});
			} else {
				$.ajax({
					url: 'pcng/api/icd/search',
					data: form,
					type: 'GET',
					success: function(response) {
						self.processing = false;
						$(".search-results").html(SearchResultsTemplate({
							context: response,
							rows: response.length,
							code: 'Code',
							desc: 'Description'
						}));
						
					},
					error: function(response) {
						self.processing = false;
						alert("Could not connect to server.");
					}

				});
			}

		},

		resetForm: function(event) {

		},

		addCodeToForm: function(event) {
			event.preventDefault();

			$("input[name='" + this.codeSystem.display + "']").val($(event.target).text());


			this.remove();

		}
		
	});


	return SearchView;
});