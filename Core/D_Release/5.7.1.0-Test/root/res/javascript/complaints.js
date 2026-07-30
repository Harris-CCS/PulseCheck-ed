define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");

	var CSS = require("lib/stylesheets");
	var Templates = require("lib/templates");

	var ListView = require("views/complaints/list");
	var EditView = require("views/complaints/edit");
	var AddView = require("views/complaints/add");

	var ComplaintModel = require("models/complaints/complaint-model");

	CSS.load("admin/complaints");


	var Complaints = PCNG.App.extend({
		initialize: function() {
			var view = PCNG.getView();

			if (view.length < 1) {
				view = "List";
			}

			this.listenTo(PCNG.events, "actions.click", this.renderView);
			this.listenTo(PCNG.events, "toast", this.toast);

			this.renderView(view);
		},


		renderView: function(viewName, options) {
			viewName = viewName.toLowerCase().replace(/-/g, '_');

			if (_.isNull(this.actions[viewName])) {
				viewName = "list";
			}

			if(!_.isUndefined(this.view)) {
				this.view.remove();
			}

			this.actions[viewName].call(this, options);
		},

		toast: function(message) {
	      $("#toast").html(message)
	                 .fadeIn(400)
	                 .delay(2000)
	                 .fadeOut(500, function(){
	                      $(this).html('');
	                  });
		},

		actions: {
			list: function() {
				this.view = new ListView();

				this.$el.html(this.view.render().el);
			},

			edit: function() {
				var code = PCNG.parseGetParams();

				if (!_.isUndefined(code)) {
					code = parseInt(code);
				}

				var attributes = _.findWhere(bootstrappedData.complaints, {id: code});

				if (_.isUndefined(attributes)) {
					// No complaint exists with this id
					PCNG.events.trigger("actions.click", "list");
					window.location.hash = "List";
					alert("Complaint not found.");
					return;
				}


				var options = {
					model: new ComplaintModel(attributes)
				};

				this.view = new EditView(options);

				this.$el.html(this.view.render().el);
			},

			add: function() {
				this.view = new AddView();
				this.$el.html(this.view.render().el);
			}
		}


		
	});


	return Complaints;
});