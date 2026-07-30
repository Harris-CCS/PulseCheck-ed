define(function(require){

	var $ = require("jquery");
	var Backbone = require("backbone");
	var PCNG = require("lib/pcng");

	var Templates = require("lib/templates");

	var AdminSearchModule = require("lib/modules/adminSearch");

	var ExtractView = Backbone.View.extend({
		template: Templates.getTemplate("preferred-diagnosis.extract-template"),
		url: "pcng/api/preferreddiagnosis/extract?",
		initialize: function(options) {
			PCNG.setTitle("Extract Preferred Diagnoses");

		},

		events: {
			"click #extract-link": "getExtract"
		},

		render: function() {

			this.$el.html(this.template({
				code_systems: bootstrappedData.code_systems
			}));

			return this;
		},

		getExtract: function(event) {
			var codeSystems = AdminSearchModule.serializeForm("preferred-diagnosis-extract");

			$("#extract-link").attr("href", this.url + this.urlEncode(codeSystems));

			setTimeout(function(){
				$("#extract-link").attr("href", "#Extract");
			})
		},

		urlEncode: function(obj) {
		  var str = [];
		  for(var p in obj)
		    if (obj.hasOwnProperty(p)) {
		      str.push(encodeURIComponent(p) + "=" + encodeURIComponent(obj[p]));
		    }
		  return str.join("&");
		}

	});


	return ExtractView;


});