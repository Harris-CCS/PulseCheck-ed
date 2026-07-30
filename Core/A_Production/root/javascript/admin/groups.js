require(["jquery", "lib/stylesheets", "lib/templates", "lib/modules/adminSearch", "lib/helpers/row-helpers"],
function($, CSS, Templates, AdminSearch, RowHelpers){



CSS.load("admin/groups");

window.Groups = {

	init: function() {

		var $customDiagnosisSearch = $("#custom-diagnosis-search");

		if ($customDiagnosisSearch.length) {
			$customDiagnosisSearch.submit(this.searchCustomDiagnosis);

		}

	},

	searchCustomDiagnosis: function(event) {
		event.preventDefault();

		var data = AdminSearch.serializeForm("custom-diagnosis-search", ["code", "description"]);
		
		if (data === false) {
			return;
		}

		data.cs_icd9 = false;
		data.cs_icd10 = false;
		data.cs_custom = true;
		data.resultLimit = 1000;
		data.show_inactives = false;

		_.each(["code", "description"], function(element){
			data["search-criteria-" + element] = ($("input[name='search-criteria-" + element + "']:checked").val());
		});

		var searchResultsTemplate = Templates.getTemplate("custom-diagnosis.groups-search-results-template");
		

		$.ajax({
			url: 'pcng/api/icd/search',
			type: 'GET',
			data: data,
			success: function(response) {
				$("#search-results").html(searchResultsTemplate({
					context: response,
					groupNumber: data.n,
					type: 'I'
				}));
			},
			error: function(response) {
				alert("Could not reach server");
			}
		});

	}

};


window.Groups.init();

});
