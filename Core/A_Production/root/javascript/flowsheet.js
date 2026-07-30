jQuery(document).ready(function(){
	window.setTimeout(renderVitalSigns, 1);
});

function renderVitalSigns() {
	require(["../../javascript/char_filter"]);

	require(["../../javascript/vital_signs", "handlebars", 'lib/templates'],
		function(VitalSigns, Handlebars, Templates) {
			Handlebars.registerHelper('chartUnescape', function(value) {
				if (_.isNull(value) || _.isUndefined(value)) {
					return value;
				}

				value = value.replace(/<LT>/g, '<')
							 .replace(/<AMP>/g, '&')
							 .replace(/<CARET>/g, '^')
							 .replace(/<LF>/g, "\n<br>")
							 .replace(/<PIPE>/g, '|');
				return new Handlebars.SafeString(value);
			});

			jQuery(".assessment_link").each(function(index, element){
				jQuery(element).click(VitalSigns.renderAssessment);
			});

			VitalSigns.render(jQuery("tr.template_header"), 
				{
					viewTemplate: 'flowsheet.flowsheet-template',
					data: {
							patientVitals: patientVitals,
							timeIndex: patientVitals.length - 1
						}
				}
			);


			VitalSigns.renderExistingAssessments();
		});
}
