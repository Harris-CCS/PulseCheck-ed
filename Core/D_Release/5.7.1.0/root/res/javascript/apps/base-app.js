define(["jquery", "lib/pcng"],
function($, PCNG) {
	var PulsecheckBaseApp = {};
	

	PulsecheckBaseApp.App = PCNG.App.extend({
		_initialize: function(options) {
			this.listenTo(PCNG.events, "actions.click", this.renderView);
			this.listenTo(PCNG.events, "clearCache", this.clearCache);
			this.listenTo(PCNG.events, "clearCacheItem", this.clearCacheItem);
			this.listenTo(PCNG.events, "addToCache", this.addToCacheEvent);

			var view = PCNG.getView();
			this.renderView(view);
		},
		
		renderView: function(viewName, options) {
			if (_.isUndefined(viewName)) {
				viewName = this.defaultView;
			}
      		viewName = viewName.toLowerCase();

			if (_.isNull(this.actions[viewName]) || _.isUndefined(this.actions[viewName])) {
				viewName = this.defaultView;
			}

			if(!_.isUndefined(this.view)) {
				this.view.remove();
			}

			if (_.isUndefined(options)) {
				options = PCNG.parseGetParams();
			}

			var renderView = this.actions[viewName].call(this, options);			

			if (_.isUndefined(renderView) && renderView !== false) {
				PCNG.updateHistory(viewName, this.defaultView);
				this.$el.html(this.view.render().el);
			}
		},

		toast: function(message) {
	      $("#toast").html(message)
	                 .fadeIn(400)
	                 .delay(2000)
	                 .fadeOut(500, function(){
	                      $(this).html('');
	                  });
		},

		createCache: function(appName) {
			if (_.isUndefined(appName)) {
				return; // Not sure what app to clear -> return
			}

			this.appName = appName;
			if (_.isUndefined(window.cache)) {
				window.cache = {};
			}

			window.cache[appName] = {};
		},

		clearCache: function(appName) {

			if (!_.isUndefined(appName)) {
				this.createCache(appName);
				return;
			}

			// Assumes createCache was run first
			this.createCache(this.appName);
		},

		addToCache: function(key, object) {
			window.cache[this.appName][key] = object; 
		},

		addToCacheEvent: function(options) {
			var cachedAppName = this.appName;
			this.appName = options.appName;
			this.addToCache(options.key, options.object);
			this.appName = cachedAppName;
		},

		getFromCache: function(key) {
			return window.cache[this.appName][key];
		},

		defaultView: 'index'
	});

	return PulsecheckBaseApp;
});
