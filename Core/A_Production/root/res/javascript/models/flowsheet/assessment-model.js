define(["backbone", "models/base-model"],
function(Backbone, BaseModel){

    var AssessmentModel = BaseModel.Model.extend({
        urlRoot: "pcng/api/flowsheet/admin/assessments",
        id: "id",
        defaults: {
            name: "",
            measurements: []
        }
    });

    return AssessmentModel;

});