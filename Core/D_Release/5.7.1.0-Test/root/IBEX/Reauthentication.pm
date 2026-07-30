use strict;

use IBEX::OrgOptions;
use lib52;
use IBEX::SecurityToken;

package IBEX::Reauthentication;

use constant VALID_AUTH_METHODS => {
  IBEX::OrgOptions::BIO_AUTH()         => 1,
  IBEX::OrgOptions::BIO_AND_PWD_AUTH() => 1,
  IBEX::OrgOptions::BIO_OR_PWD_AUTH()  => 1,
  IBEX::OrgOptions::PWD_AUTH()         => 1
};

sub new {
  my $class = shift;
  my $params = shift;

  die "Database handle required" unless $params->{'dbh'};
  die "Org object required" unless $params->{'org'};

  my $self = bless {}, $class;
  $self->_init($params);
  return $self;
}

sub _init {
  my $self = shift;
  my $params = shift;

  foreach my $key (keys %{$params}) {
    $self->{$key} = $params->{$key};
  }
  $self->_clear_errors();
}

sub reauthenticate {
  my $self = shift;
  my $params = shift;

  die "Authentication method required" unless $params->{'auth_method'};
  die "Session ID required" unless $params->{'session_id'};
  die "Token type required" unless $params->{'token_type'};
  die "Content required" unless $params->{'content'};

  $self->_clear_errors();
  my $return = 0;
  if ($params->{'auth_method'} eq IBEX::OrgOptions::PWD_AUTH()) {
    $return = $self->_auth_password($params->{'user_id'}, $params->{'password'});
  }
  elsif ($params->{'auth_method'} eq IBEX::OrgOptions::BIO_AUTH()) {
    $return = $self->_auth_biometric($params->{'biometrics'});
  }
  elsif ($params->{'auth_method'} eq IBEX::OrgOptions::BIO_OR_PWD_AUTH()) {
    if ($params->{'password'}) {
      $return = $self->_auth_password($params->{'user_id'}, $params->{'password'});
    }
    elsif ($params->{'biometrics'}) {
      $return = $self->_auth_biometric($params->{'biometrics'});
    }
    else {
      $self->_add_error("Must supply password or biometrics");
    }
  }
  elsif ($params->{'auth_method'} eq IBEX::OrgOptions::BIO_AND_PWD_AUTH()) {
    $return = $self->_auth_password($params->{'user_id'}, $params->{'password'}) &&
              $self->_auth_biometric($params->{'biometrics'});
  }
  else {
    die "Invalid authentication method";
  }
  if ($return) {
    $return = IBEX::SecurityToken->new({
      'dbh' => $self->{'dbh'},
      'session_id' => $params->{'session_id'},
      'type' => $params->{'token_type'},
      'content' => $params->{'content'}
    });
  }
  return $return;
}

sub _auth_password {
  my $self = shift;
  my $user_id = shift;
  my $password = shift;

  unless ($user_id) {
    $self->_add_error("No user ID was supplied.");
    return 0;
  }
  unless ($password) {
    $self->_add_error("No password was supplied.");
    return 0;
  }
  eval {
    my $password_login = IBEX::LOGIN->new($self->{'org'}->get_field('site'), $self->{'dbh'}, $self->{'org'}->get_all_fields());
    $password_login->login_num($user_id, $password);
  };
  if ($@) {
    $self->_add_error($@);
    return 0;
  }
  return 1;
}

sub _auth_biometric {
  my $self = shift;
  my $biometrics = shift;

  unless ($biometrics) {
    $self->_add_error("No biometrics was supplied.");
    return 0;
  }
  eval {
    my $biometrics_login = IBEX::LOGIN::BIOMETRICS->new($biometrics, $self->{'dbh'}, $self->{'org'}->get_field('site'));
    $biometrics_login->login();
  };
  if ( $@ ) {
    $self->_add_error($@);
    return 0;
  }
  return 1;
}

sub verify {
  my $self = shift;
  my $params = shift;

  die "Token required" unless $params->{'token'};
  die "Content required" unless $params->{'content'};

  $self->_clear_errors();
  my $security_token = IBEX::SecurityToken->new({
    'dbh' => $self->{'dbh'},
    'token' => $params->{'token'}
  });
  $security_token->delete();
  return $security_token->verify($params->{'content'});
}

sub _clear_errors {
  my $self = shift;

  $self->{'errors'} = [];
}

sub _add_error {
  my $self = shift;
  my $error = shift;

  push @{$self->{'errors'}}, $error;
}

sub errors {
  my $self = shift;

  return wantarray ? @{$self->{'errors'}} : join(', ', @{$self->{'errors'}});
}

1;