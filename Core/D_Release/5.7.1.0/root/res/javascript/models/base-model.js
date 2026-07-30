define(["backbone"],
function(Backbone){

	var BaseModel = {};

	BaseModel.Model = Backbone.Model.extend({
		waitFetch: function(options) {
			options = _.isUndefined(options) ? {} : options;
			var url = _.isUndefined(options.url) ? this.url() : options.url;
			var self = this;


			var successHandler = function(response){
				self.set(response);
			};

			if (!_.isUndefined(options.success)) {
				successHandler = options.success;
			}

			var errorHandler = function(response) {
				self.error = true;
				if (!_.isUndefined(options.error)) {
					options.error(response);		
				}
			}

			this.error = false;

			$.ajax({
				url: url,
				type: "GET",
				async: false,
				success: successHandler,
				error: errorHandler
			});
			return !this.error;
		},

	});

	return BaseModel;
});