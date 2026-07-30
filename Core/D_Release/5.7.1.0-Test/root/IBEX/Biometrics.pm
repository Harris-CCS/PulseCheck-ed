use strict;

## Package: IBEX::Biometrics
##
## Purpose: Handle setup of the Biometrics login control
##
## Methods: new
##          cookie
##          done_function
##          get_display
##          hidden_js
##          mode
##          port
##          server
##          site
##          user
##          _get_activex_object
##          _get_bio_script
##
## Tests: IBEX_Biometrics.t
package IBEX::Biometrics;

use IBEX::RenderObject::Element;

use constant {
  LOGIN => 'L',
  ENROLL => 'E',
};

use constant PARAMS => ['cookie', 'done_function', 'hidden_function', 'mode', 'port', 'server', 'site', 'user', 'autoload', 'autoscan'];

## Method: new
##
## Purpose: Create a new object for displaying Biometrics
##
## Parameters: 0+ - a hash or hash reference with the different properties
##
## Returns: a new IBEX::Biometrics object
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {}, $class;

  foreach my $param (@{PARAMS()}) {
    if (exists $params->{$param}) {
      $self->$param($params->{$param});
    }
  }

  return $self;
}

## Method: cookie
##
## Purpose: Get/Set the cookie param
##
## Parameters: 0 - the new cookie value
##
## Returns: The cookie value
sub cookie {
  my $self = shift;
  my $cookie = shift;

  if (defined $cookie) {
    $self->{'cookie'} = $cookie;
  }

  return $self->{'cookie'};
}

## Method: done_function
##
## Purpose: Get/Set the javascript function to call when
##          the biometrics Done event is raised
##
## Parameters: 0 - the javascript function to call
##
## Returns: The javascript function
sub done_function {
  my $self = shift;
  my $function = shift;

  if (defined $function) {
    $self->{'done_function'} = $function;
  }

  return $self->{'done_function'};
}

## Method: get_display
##
## Purpose: Get the display of the biometrics
##
## Parameters: None
##
## Returns: The HTML output of the biometrics
sub get_display {
  my $self = shift;

  my $container_div = IBEX::RenderObject::Element->new('div', {'id' => 'biometrics_display'});
  $container_div->set_style({
    'text-align' => 'left',
    'width'      => 377,
  });

  my $bio_script = IBEX::RenderObject::Element->new('script', {
    'language' => 'javascript',
    'innerHTML' => $self->_get_bio_script(),
  });

  $container_div->append_child($bio_script);

  return $container_div->get_html;
}

## Method: hidden_js
##
## Purpose: Get/Set the javascript to call when
##          the biometrics object doesn't display
##
## Parameters: 0 - the javascript to run
##
## Returns: The javascript to run
sub hidden_js {
  my $self = shift;
  my $js = shift;

  if (defined $js) {
    $self->{'hidden_js'} = $js;
  }

  return $self->{'hidden_js'};
}

## Method: mode
##
## Purpose: Get/Set the mode param
##
## Parameters: 0 - the new mode value
##
## Returns: The mode value
sub mode {
  my $self = shift;
  my $mode = shift;

  if (defined $mode) {
    $self->{'mode'} = $mode;
  }
  elsif (!exists $self->{'mode'}) {
    $self->{'mode'} = LOGIN;
  }

  return $self->{'mode'};
}

## Method: port
##
## Purpose: Get/Set the port param
##
## Parameters: 0 - the new port value
##
## Returns: The port value
sub port {
  my $self = shift;
  my $port = shift;

  if (defined $port) {
    $self->{'port'} = $port;
  }

  return $self->{'port'};
}

## Method: server
##
## Purpose: Get/Set the server param
##
## Parameters: 0 - the new server value
##
## Returns: The server value
sub server {
  my $self = shift;
  my $server = shift;

  if (defined $server) {
    $self->{'server'} = $server;
  }

  return $self->{'server'};
}

## Method: site
##
## Purpose: Get/Set the site param
##
## Parameters: 0 - the new site value
##
## Returns: The site value
sub site {
  my $self = shift;
  my $site = shift;

  if (defined $site) {
    $self->{'site'} = $site;
  }

  return $self->{'site'};
}

## Method: user
##
## Purpose: Get/Set the user param
##
## Parameters: 0 - the new user value
##
## Returns: The user value
sub user {
  my $self = shift;
  my $user = shift;

  if (defined $user) {
    $self->{'user'} = $user;
  }

  return $self->{'user'};
}

## Method: autoload
##
## Purpose: Get/Set the autoload param
##
## Parameters: 0 - the new autoload value
##
## Returns: The autoload value
sub autoload {
  my $self = shift;
  my $autoload = shift;

  if (defined $autoload) {
    $self->{'autoload'} = $autoload;
  }

  return $self->{'autoload'};
}

## Method: autoscan
##
## Purpose: Get/Set the autoscan param
##
## Parameters: 0 - the new autoscan value
##
## Returns: The autoscan value
sub autoscan {
  my $self = shift;
  my $autoscan = shift;

  if (defined $autoscan) {
    $self->{'autoscan'} = $autoscan;
  }

  return $self->{'autoscan'};
}

## Method: _get_bio_script
##
## Purpose: Get the javascript for hiding the biometrics or setting the Done handler
##
## Parameters: None
##
## Returns: The javascript for hiding the biometrics
sub _get_bio_script {
  my $self = shift;
  
  my $done_function = $self->done_function;
  my $hidden_js = $self->hidden_js;

  my $site = $self->site;
  my $userId = $self->user;
  my $session = (IBEX::AUTH::cookietype())[1];

  my $script;

  $script = 'jQuery(function() {';
  $script .= $self->autoload ? 'loadBiometrics();' : 'loadBiometricsButton();';
  $script .= 'scanBiometrics();' if $self->autoscan;
  $script .= '});';
  
  $script .= <<JS;
  function loadBiometricsButton() {
    var \$biometrics_display = jQuery('#biometrics_display');
    var biometricsButton = '<div style="width: 100%; text-align: center;"><input type="button" onclick="scanBiometrics();" value="Biometrics Authentication"></div>';
    \$biometrics_display.html(biometricsButton);
  }

  function loadBiometrics() {
    var \$biometrics_display = jQuery('#biometrics_display');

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

    \$biometrics_display.html(displayHtml);

    setImageSrc();
    setStatus("Biometrics is available");
    parent.jQuery('#medAuthPopup', parent.document).trigger('adjustSize');
    parent.jQuery('#reauthPopup', parent.document).trigger('resize');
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
  }

  function processBioScan(data) {
    if (data.fmdHex.length > 0) {
      authenticate(data.fmdHex, data.fingerBase64, data.successBase64, data.failBase64);
    } else {
      loadBiometricsButton();
    }
  }

  function authenticate(fmd, src, successSrc, failureSrc) {
    setStatus('Authenticating...');
    setImageSrc(src);

    var bioMsgTimeout = 1500;

    jQuery.ajax({
        type: 'POST',
        url: '/pcng/api/authentication/biometrics/authenticate',
        contentType: 'application/json',
        headers: {
          'cookie': 'seedG77a=u$session'
        },
        data: JSON.stringify({
          site: '$site',
          userId: '$userId',
          fmd: fmd
        }),
        success: function(data) {
          if (data.status == 'ok') {
            setImageSrc(successSrc);
            setStatus('Authentication succeeded.');
            $done_function(fmd);
            return 'ok';
          } else {
            setImageSrc(failureSrc);
            setStatus('Authentication failed.');
            setTimeout(function() {
              setImageSrc();
              setStatus('Biometrics is available');
              scanBiometrics();
JS

  $script .= 'scanBiometrics();' if $self->autoload;

$script .= <<JS;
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
JS

  return $script;
}

1;
