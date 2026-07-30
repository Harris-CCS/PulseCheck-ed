define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");
	var BaseApp = require("apps/base-app");

	var CSS = require("lib/stylesheets");
	var Templates = require("lib/templates");

	var ListView = require("views/vital-signs/list");
	var AttributesView = require("views/vital-signs/attributes");
	var EditView = require("views/vital-signs/edit");
	var AddView = require("views/vital-signs/add");
	var SortView = require("views/vital-signs/sort");

	CSS.load("admin/vital-signs");


	var VitalSigns = BaseApp.App.extend({
		defaultView: 'list',
		initialize: function() {
			var view = PCNG.getView();

			this.listenTo(PCNG.events, "actions.click", this.renderView);
			this.listenTo(PCNG.events, "toast", this.toast);

			if (_.isUndefined(window.cache)) {
				window.cache = {};
			}
			window.cache.vitalSigns = [];

			this.renderView(view);
		},	

		actions: {
			list: function() {
				this.view = new ListView();
			},

			attributes: function(type) {
				this.view = new AttributesView({type: type});
			},

			edit: function(params) {
				var vitalSignType = _.findWhere(bootstrappedData.vitalSignTypes, {name: params[0]});

				var cachedModel = _.findWhere(window.cache.vitalSigns, {name: vitalSignType.name});


				this.view = new EditView({
					model: cachedModel, 
					vitalSignType: vitalSignType,
					id: params[1]
				});
			},

			add: function(params) {
				var vitalSignType = _.findWhere(bootstrappedData.vitalSignTypes, {name: params});

				var cachedModel = _.findWhere(window.cache.vitalSigns, {id: vitalSignType.id});

				this.view = new AddView({
					type: params[1],
					vitalSignModel: _.isUndefined(cachedModel) ? vitalSignType : cachedModel
				});

			},

			sort: function(type) {
				this.view = new SortView({type: type});
			}
		}
		
	});


	return VitalSigns;
});
