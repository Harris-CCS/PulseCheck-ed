define(["jquery", "backbone", "lib/pcng"],
function($, Backbone, PCNG) {

	var BaseView = {};
	
	BaseView.View = Backbone.View.extend({
		processing: false,
		
		goBack: function(event) {
			if (!_.isUndefined(event)) {
				event.preventDefault();
			}
			PCNG.goBack();
		},

		filterStickySetting: function(data, activeOnlyOverride) {
			activeOnlyOverride = _.isUndefined(activeOnlyOverride) ? false: activeOnlyOverride;

			// Sticky setting == A -> show active entries only
			if (!activeOnlyOverride && bootstrappedData.stickySetting != "A") {
				return data;
			}

			var activeOnlyData = _.reject(data, function(item){
						return item.status == "I";
					});
			return activeOnlyData;
		},

		toggleActiveEntries: function(event) {
			event.preventDefault();

			var $link = $(event.target);

			if ($link.text() == "Show Active") {
				// Show all now - A
				bootstrappedData.stickySetting = 'A';
				$link.text("Show All");
			}
			else {
				// Show active only - I
				bootstrappedData.stickySetting = 'I';
				$link.text("Show Active");
			}
			
			$.ajax({
				url: 'vital_signs.ibx',
				type: 'POST',
				data: {action: 'update_sticky_setting', sticky_setting: bootstrappedData.stickySetting}
			});

			this.render();
		},

		getToggleLinkText: function() {
			return bootstrappedData.stickySetting == "A" ? "Show All" : "Show Active";
		},

		triggerAction: function(event) {
			var action = $(event.target).data("action");

			if (_.isUndefined(action)) {
				event.preventDefault();
				return;
			}

			this.triggerRenderView(action);
		},

		triggerRenderView: function(viewName) {
			viewName = viewName.toLowerCase();
			setTimeout(function(){
				PCNG.events.trigger("actions.click", viewName);
			}, 10);
		},

		clearCache: function(appName) {
			PCNG.events.trigger("clearCache", appName);
		},

		clearCacheItem: function(options) {
			PCNG.events.trigger("clearCacheItem", options);
		}
	});


	return BaseView;
});