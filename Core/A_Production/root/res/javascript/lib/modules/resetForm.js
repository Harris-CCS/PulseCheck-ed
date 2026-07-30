define(["underscore"], 
function(_){

    var resetForm = {
        resetAdminSearchForm: function(fields) {
            _.each(fields, function(field){
                $("#" + field.field)
                    .val('')
                    .parent().parent()
                    .find(".option:contains('" + field.option + "')")
                    .click();
            });
        }
    }

    return resetForm;

});