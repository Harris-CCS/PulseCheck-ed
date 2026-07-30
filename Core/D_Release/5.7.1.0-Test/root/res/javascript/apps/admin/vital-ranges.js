define(function(require) {

	var $ = require("jquery");
	require("jqueryui");
	var Backbone = require("backbone");

	var PCNG = require("lib/pcng");
	var BaseApp = require("apps/base-app");

	var CSS = require("lib/stylesheets");

	var VitalRangeAdminCollection = require("collections/vital-signs/vital-ranges-admin");
	var VitalRangeCollection = require("collections/vital-signs/vital-ranges");
	var VitalAdminModel = require("models/vital-signs/vital-range-admin-model");

	var ListView = require("views/vital-ranges/list");
	var HistoryView = require("views/vital-ranges/history");

	var DateTime = require("lib/date-time");



	CSS.load("admin/vital-ranges");

	var VitalRanges = BaseApp.App.extend({
		defaultView: 'list',
		initialize: function() {
			
			this.createCache('vitalRanges');
			this._initialize();

		},	

		actions: {
			list: function() {

				var cache = {
					collection: this.getFromCache('valuesCollection'),
					types: this.getFromCache('types'),
					lastRecord: this.getFromCache('lastRecord')
				};

				if (_.isUndefined(cache.collection)) {
					cache.collection = new VitalRangeCollection();
					this.addToCache('valuesCollection', cache.collection);
				}

				if (bootstrappedData.recordChangePermission == 1 && _.isUndefined(cache.lastRecord)) {
					cache.lastRecord = new VitalAdminModel();
					cache.lastRecord.waitFetch({
						url: 'pcng/api/vitalrange/history',
						success: function(response) {
							response.changeDate = DateTime.toFormatFromSQL(response.changeDate, '%b %d, %Y %R');
							cache.lastRecord.set(response);
						}
					});

					this.addToCache('lastRecord', cache.lastRecord);
				}

				if (_.isUndefined(cache.types)) {

					$.ajax({
						url: 'pcng/api/vitalrange/types',
						type: 'GET',
						async: false,
						success: function(response) {
							cache.types = response;
						},
						error: function(response) {

						}
					});

					this.addToCache('types', cache.types);
				}

				this.view = new ListView({
					collection: cache.collection,
					types: cache.types,
					changeRecord: cache.lastRecord

				});
			},

			history: function() {
				if (bootstrappedData.recordChangePermission != 1) {
					this.actions["list"].call(this);
					return;
				}

				var cachedHistory = this.getFromCache('recordHistory');

				if (_.isUndefined(cachedHistory)) {
					cachedHistory = new VitalRangeAdminCollection();
					this.addToCache('recordHistory', cachedHistory);
				}
				this.view = new HistoryView({collection: cachedHistory});
			}
		}
		
	});


	return VitalRanges;
});
