define(function(require) {
  var $ = require("jquery");
  var Vue = require('vue');
  var toast = require('plugins/toast');

  Vue.use(toast);

  var demoVue = new Vue();

  var Demographics = {
    searchRace: function(race, callback) {
      $.ajax({
        url: '/pcng/api/demographics/search/race/' + race,
        type: 'GET',
        contentType: 'application/json',
        cache: true,
        success: callback,
        error: function(response) {
          demoVue.$toast.error("Error while searching for race.");
        }
      });
    },
  };

  return Demographics;
});
