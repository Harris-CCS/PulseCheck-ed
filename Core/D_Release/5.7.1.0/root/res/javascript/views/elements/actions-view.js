define(function(require) {
  var $ = require("jquery");
  var Backbone = require("backbone");
  var PCNG = require("lib/pcng");

  var Templates = require("lib/templates");

  var ActionsView = Backbone.View.extend({
    template: Templates.getTemplate("elements.actions-template"),
    initialize: function(options) {
      this.links = options.links;
      this.href = options.href;
      this.currentView = options.currentView;

    },
 
    events: {
      "click .action-link": "triggerChangeView"
    },

    render: function() {
    	var currentLinks = [];
    	var self = this;

    	_.each(this.links, function(link){
    		if (typeof link == "object") {
    			currentLinks.push({
    				id: link.id,
    				href: link.href,
    				text: link.text,
    				target: link.target
    			});
    			return;
    		}

    		var linkPieces = link.split(/\s+/);
    		_.each(linkPieces, function(piece, index, pieces){
    			pieces[index] = piece.charAt(0).toUpperCase() + piece.slice(1);
    		});


			if (self.currentView.replace("_", " ").toLowerCase() == linkPieces.join(" ").toLowerCase()) {
				// Current page. Display text instead of link
				currentLinks.push({
					textOnly: true,
					text: linkPieces.join(" ")
				});
			} else {
				currentLinks.push({
					id: linkPieces.join("_"),
					href: self.href + "#" + linkPieces.join("-"),
					text: linkPieces.join(" "),
					textOnly: false
				});
			}

    	});


      this.$el.html(this.template({links: currentLinks}));
      return this;
      
    },

    triggerChangeView: function(event) {

      var view = event.target.id;
      PCNG.events.trigger("actions.click", view);
    }
  });

  return ActionsView;
});
