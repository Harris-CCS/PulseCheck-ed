define(function(require) {
  var $ = require("jquery");
  var Vue = require('vue');

  var toast = require('plugins/toast');

  Vue.use(toast);

  var mobileVue = new Vue();

  var Mobile = {
    getAccounts: function(callback) {
      $.ajax({
        url: '/api/accounts',
        type: 'GET',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        success: callback,
        error: function(response) {
          mobileVue.$toast.error("Could not get list of master accounts.");
        }
      });
    },
    getUsers: function(accountId, callback) {
      $.ajax({
        url: '/api/account/' + accountId + '/users',
        type: 'GET',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        success: callback,
        error: function(response) {
          mobileVue.$toast.error("Could not get list of users.");
        }
      });
    },
    removeUser: function(accountInfo, userId) {
      $.ajax({
        url: '/api/account/' + accountInfo.ID + '/users/' + userId,
        type: 'DELETE',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        error: function(response) {
          mobileVue.$toast.error("Could not remove user.");
        }
      });
    },
    removeAccount: function(accountInfo) {
      $.ajax({
        url: '/api/account/' + accountInfo.ID,
        type: 'DELETE',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        error: function(response) {
          mobileVue.$toast.error("Could not remove account.");
        }
      });
    },
    getDevices: function(callback) {
      $.ajax({
        url: '/api/devices',
        type: 'GET',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        dataType: 'json',
        success: callback,
        error: function(response) {
          mobileVue.$toast.error("Could not get list of devices.");
        }
      });
    },
    removeDevice: function(deviceInfo) {
      $.ajax({
        url: '/api/devices/' + deviceInfo.DeviceId,
        type: 'DELETE',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        error: function(response) {
          mobileVue.$toast.error("Could not remove device.");
        }
      });
    },
    createAccount: function(accountInfo, callback) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/account/create',
        type: 'POST',
        contentType: 'application/json',
        data: JSON.stringify({Email: accountInfo.Email, Account:accountInfo}),
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        success: function(data) {
          callback(data);
          mobileVue.$toast.update(key, 'Successfully created account', 'success');
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not create account", "error");
        }
      });
    },
    updateAccount: function(accountInfo) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/account/' + accountInfo.ID,
        type: 'PUT',
        contentType: 'application/json',
        data: JSON.stringify(accountInfo),
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        success: function() {
          mobileVue.$toast.update(key, 'Successfully updated account', 'success');
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not update account", 'error');
        }
      });
    },
    updateDevice: function(device) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/devices/' + device.DeviceId,
        type: 'PUT',
        contentType: 'application/json',
        data: JSON.stringify(device),
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        success: function() {
          mobileVue.$toast.update(key, "Successfully updated device", 'success');
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not update device", 'error');
        }
      });
    },
    searchUsers: function(accountInfo, name, callback) {
      $.ajax({
        url: '/api/account/' + accountInfo.ID + '/users/search',
        type: 'GET',
        contentType: 'application/json',
        data: {name:name},
        crossDomain: true,
        cache: false,
        xhrFields: {
          withCredentials: true
        },
        success: callback,
        error: function(response) {
          mobileVue.$toast.error("Could not search for users.");
        }
      });
    },
    addAccountUser: function(accountInfo, user) {
      $.ajax({
        url: '/api/account/' + accountInfo.ID + '/users',
        type: 'POST',
        contentType: 'application/json',
        data: JSON.stringify({Id:user.Id }),
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        error: function(response) {
          mobileVue.$toast.error("Could not add user to account.");
        }
      });
    },
    resetPassword: function(accountInfo) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/account/' + accountInfo.ID + '/password-reset',
        type: 'GET',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        success: function() {
          mobileVue.$toast.update(key, "Password has been reset", "success");
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not reset password", "error");
        }
      });
    },
    resendDeviceAuthorization: function(accountInfo) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/account/' + accountInfo.ID + '/send-authorization',
        type: 'GET',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        success: function() {
          mobileVue.$toast.update(key, "Device authorization code has been sent", "success");
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not resend device authorization", "error");
        }
      });
    },
    getAccountByToken: function(token, callback) {
      $.ajax({
        url: '/api/accounts/token/' + token,
        type: 'GET',
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        cache: false,
        error: function(response) {
          mobileVue.$toast.error("Could not find account.");
        }
      });
    },
    updatePassword: function(password) {
      var key = mobileVue.$toast.wait();
      $.ajax({
        url: '/api/account/password',
        type: 'PUT',
        beforeSend: function(request) {
          request.setRequestHeader("Authorization", "Bearer " + bootstrappedData.token);
        },
        data: JSON.stringify(password),
        contentType: 'application/json',
        crossDomain: true,
        xhrFields: {
          withCredentials: true
        },
        success: function() {
          mobileVue.$toast.update(key, "Updated password", "success");
        },
        error: function(response) {
          mobileVue.$toast.update(key, "Could not update password.\n" + response.responseJSON.Message, "error");
        }
      });
    }
  };

  return Mobile;
});
