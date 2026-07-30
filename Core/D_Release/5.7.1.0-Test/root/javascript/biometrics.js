var biometricsSettings = {
  mode: '',
  site: '',
  userId: '',
  disableButton: false
};

function loadBiometricsButton() {
  var $biometrics_display = jQuery('#biometrics_display');
  var biometricsButton = '<div style="width: 100%; text-align: center;"><input type="button" onclick="scanBiometrics();" value="Biometrics Authentication"></div>';
  $biometrics_display.html(biometricsButton);
}

function loadBiometrics() {
  var $biometrics_display = jQuery('#biometrics_display');

  var view;
  if (biometricsSettings.mode == 'identify' || biometricsSettings.mode == 'authenticate') {
    view = 'authentication';
  } else if (biometricsSettings.mode == 'register') {
    view = 'enrollment';
  }

  var displayHtml = '<table style="height: 100px;">'
                + '<tr>'
                  + '<td>'
                    + '<image id="fmdImage" alt="" /><br/>'
                  + '</td>'
                  + '<td>'
                    + '<div id="biometricsStatus" style="width: 200px; height: 20px; font-size: 18px;"></div>'
                  + '</td>'
                + '</tr>'
              + '</table>';

  $biometrics_display.html(displayHtml);

  setImageSrc();
  setStatus("Biometrics is available");
}

function scanBiometrics() {
  loadBiometrics();
  jQuery.ajax({
    method: 'POST',
    url: 'http://127.0.0.1:2000',
    data: {
      command: 'biometrics scan'
    },
    dataType: 'jsonp',
    jsonpCallback: 'processBioScan'
  });
  jQuery('.biometricsLink').hide();
}

function processBioScan(data) {
  if (data.fmdHex.length > 0) {
    authenticate(data.fmdHex, data.fingerBase64, data.successBase64, data.failBase64);
  } else if (!biometricsSettings.disableButton) {
    loadBiometricsButton();
  }
  jQuery('.biometricsLink').show();
}

function authenticate(fmd, src, successSrc, failureSrc) {
  setStatus('Authenticating...');
  setImageSrc(src);

  var bioMsgTimeout = 1500;
  var action;

  jQuery.ajax({
      type: 'POST',
      url: '/pcng/api/authentication/biometrics/' + biometricsSettings.mode,
      contentType: 'application/json',
      data: JSON.stringify({
        site: biometricsSettings.site,
        userId: biometricsSettings.userId,
        fmd: fmd
      }),
      success: function(data) {
        if (data.status == 'ok') {
          setImageSrc(successSrc);
          setStatus('Authentication succeeded.');
          data.fmd = fmd;
          ibexBio_Done(data);
          return 'ok';
        } else {
          setImageSrc(failureSrc);
          setStatus('Authentication failed.');
          setTimeout(function() {
            setImageSrc();
            setStatus('Biometrics is available');
            scanBiometrics();
          }, bioMsgTimeout);
        }
      }
  });
}

function setStatus(status) {
  jQuery('#biometricsStatus').html(status);
}

function setImageSrc(src) {
  if (src != null && src.length > 0) {
    jQuery('#fmdImage').attr('src', src);
  } else {
    jQuery('#fmdImage').attr('src', '/res/images/bio_ready.png');
    jQuery('#fmdImage').css('max-width', '80px');
    jQuery('#fmdImage').css('max-height', '80px');
  }
}