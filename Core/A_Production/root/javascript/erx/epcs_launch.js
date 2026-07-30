function epcs_launch(resource, tokens, redirectUrl) {
  jQuery.ajax({
    url: 'pcng/api/configuration/site',
    type: 'GET',
    dataType: 'json',
    success: function(data) {
      if (data.erxUIUrl) {
        if (!window.location.origin) {
          window.location.origin = window.location.protocol + '//' + window.location.hostname + (window.location.port ? ':' + window.location.port: '');
        }

        if (data.erxUIUrl && data.erxUIUrl.length > 0) {
          var launchUri = encodeURI(
            data.erxUIUrl + '/' + resource + '?'
            + 'requestKey=' + tokens.join('||')
            + '&postbackUrl=' + window.location.origin + '/postback_handler.ibx'
          );

          document.cookie = 'command=return';
          document.cookie = 'redirectUrl=' + redirectUrl;

          window.location.href = launchUri;
        } else {
          alert('Unable to launch e-Rx UI.');
        }
      } else {

      }
    },
    error: function(xhr, textStatus, errorThrown) {

    }
  });
}