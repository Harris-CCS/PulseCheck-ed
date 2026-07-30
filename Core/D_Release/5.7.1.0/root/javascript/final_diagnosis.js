var FinalDiagnosis = {
	selectDiagnosis: function(event, ui, options) {
	
		var $field = jQuery(event.target);
    jQuery("#" + $field.attr('id')+"_code_system").val(ui.item.codeSystem.oid);
    jQuery("#" + $field.attr('id')+"_code").val(ui.item.code);
    jQuery("#" + $field.attr('id')+"_name").val(ui.item.name);

		return ui.item.name;
	}
};
