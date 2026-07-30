define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");

	var CSS = require("lib/stylesheets");
	var Templates = require("lib/templates");

	var ActionsView = require("views/elements/actions-view");
	var SearchView = require("views/nacrs-code-set/search-view");
	var AddView = require("views/nacrs-code-set/add-view");
	var EditView = require("views/nacrs-code-set/edit-view");
	var UploadView = require("views/nacrs-code-set/upload-view");

	var NACRSCodeSetModel = require("models/nacrs-code-set/nacrs-code-set-model");

	CSS.load("nacrs-code-set/nacrs-code-set");

	var NACRSCodeSet = PCNG.App.extend({
		initialize: function() {
			var view = PCNG.getView();

			this.links = ["Add", "Search", "Upload", "Extract"].sort();

			this.listenTo(PCNG.events, "actions.click", this.renderView);
			this.listenTo(PCNG.events, "toast", this.toast);
			
			if (view.length < 1) {
				view = "search";
			}

			this.renderView(view);
		},

		renderView: function(action, options) {
	      action = action.toLowerCase().replace(/-/g, "_" );

	      // default view
	      if (this.actions[action] == null) {
	        action = 'search';
	      }

	      if (!_.isUndefined(this.view)) {
	        this.view.remove();
	      }


	      this.actions[action].call(this, options);
	      this.renderActionsSection(action);
	      
	      PCNG.resetFixedContentHeight();

		},

		renderActionsSection: function(viewName) {

			if (typeof this.actionsView != "undefined") {
				this.actionsView.remove();
			}

			this.actionsView = new ActionsView({
				href: 'nacrs_code_set.ibx',
				links: this.links,
				currentView: viewName
			});

			$("#app-links").append(this.actionsView.render().el);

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
			search: function() {

				this.view = new SearchView();

				this.$el.append(this.view.render().el);

			},

			add: function() {
				this.view = new AddView();

				this.$el.append(this.view.render().el);
			},

			edit: function(options) {
				if (_.isUndefined(options)){
					options = {};
					options.id = PCNG.parseGetParams();
				}

				if (_.isUndefined(options.id) || _.isNull(options.id)) {
					// No id, no clue what to edit -> no render
					return;
				}

				var model = new NACRSCodeSetModel({
					id: options.id
				});

				// Cache check
				var cachedModel = undefined;
				if (!_.isUndefined(window.cache) && !_.isUndefined(window.cache.codes)) {
					cachedModel = _.findWhere(window.cache.codes, {id: parseFloat(model.get("id"))});
					model.set(cachedModel);
				}

				if (_.isUndefined(cachedModel)) {
					var error = false;

					$.ajax({
						url: 'pcng/api/nacrscodeset/' + model.get("id"),
						type: "GET",
						dataType: 'JSON',
						async: false,
						success: function(response) {
							model.set(response);
						},
						error: function(response) {
							alert("Could not find code.");
							error = true;
						}
					});

					if (error) {
						return;
					}

				}

				this.view = new EditView({
					model: model
				});

				this.$el.append(this.view.render().el);
			},

			extract: function() {
				window.location = "?action=extract";
			},

			upload: function() {
				this.view = new UploadView();

				this.$el.append(this.view.render().el);
			}

		}

	});


	return NACRSCodeSet;
});