define(function(require) {
  var $ = require("jquery");
  var Vue = require('vue');

  var toast = require('plugins/toast');

  Vue.use(toast);

  var mobileVue = new Vue();

  var token;

  $.ajax({
      url: '/api/auth/login',
      type: 'POST',
      data: JSON.stringify({
        "Username" :"gma",
        "Password" : "gma"
      }),
      contentType: 'application/json',
      crossDomain: true,
      xhrFields: {
        withCredentials: true
      },
      cache: false,
      success: setToken,
      error: function(response) {
        mobileVue.$toast.error("Could not get list of master accounts.");
      }
  });

  var pcxml;

  function setToken(data) {
    token = data.access_token;
    $.ajax({
      url: '/api/auth/site',
      type: 'POST',
      beforeSend: function (xhr) {
          xhr.setRequestHeader('Authorization', 'Bearer ' + token);
      },
      data: JSON.stringify({
        "SiteId" : 1
      }),
      contentType: 'application/json',
      crossDomain: true,
      xhrFields: {
        withCredentials: true
      },
      cache: false,
      success: getPCXML,
      error: function(response) {
        mobileVue.$toast.error("Could not get list of master accounts.");
      }
    });
  }

  function getPCXML(){
    $.ajax({
      url: '/api/site/pulsecheck',
      type: 'GET',
      beforeSend: function (xhr) {
          xhr.setRequestHeader('Authorization', 'Bearer ' + token);
      }
    })
    .done(function(data){
      pcxml = JSON.parse(data);
    });
  }

  var Jefferson = {
    getPulseCheck: function() {
      return pcxml
    }
  };

  return Jefferson;
});
