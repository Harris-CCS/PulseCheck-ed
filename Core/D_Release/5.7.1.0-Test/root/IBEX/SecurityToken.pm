use strict;
use Data::UUID;
use Digest::SHA1;

package IBEX::SecurityToken;

use constant REQUIRED => {
  'save' => ['token', 'session_id', 'type'],
  'load' => ['token']
};

sub new {
  my $class = shift;
  # Valid parameter keys:
  # dbh        => database handle, required
  # token      => existing token, required for loading
  # session_id => current session ID, required for saving
  # type       => type of token, required for saving
  # content    => content to be hashed for token verification
  my $params = shift;

  die "Database handle required" unless $params->{'dbh'};

  my $self = bless {}, $class;
  $self->_init($params);
  if ($self->{'token'}) {
    $self->_load();
  }
  else {
    $self->_create();
    $self->_save();
  }
  return $self;
}

sub verify {
  my $self = shift;
  my $content = shift;

  return Digest::SHA1::sha1_hex($content) eq $self->{'content_hash'};
}

sub delete {
  my $self = shift;

  my $sql = "DELETE FROM security_tokens WHERE token = ?";
  $self->{'dbh'}->execute($sql, $self->{'token'});
}

sub _init {
  my $self = shift;
  my $params = shift;

  foreach my $key (keys %{$params}) {
    $self->{$key} = $params->{$key};
  }
}

sub _load {
  my $self = shift;

  $self->_check_required('load');
  my $sql = "SELECT created_at, session_id, type, content_hash FROM security_tokens WHERE token = ?";
  my $row = $self->{'dbh'}->select_row($sql, $self->{'token'});
  if ($row) {
    foreach my $column (keys %{$row}) {
      $self->{$column} = $row->{$column};
    }
  }
  else {
    die "Token not found";
  }
}

sub _create {
  my $self = shift;

  my $uuid = Data::UUID->new();
  $self->{'token'} = $uuid->create_str();
  if ($self->{'content'}) {
    $self->{'content_hash'} = Digest::SHA1::sha1_hex($self->{'content'});
  }
}

sub _save {
  my $self = shift;

  $self->_check_required('save');
  my $sql = "INSERT INTO security_tokens (token, session_id, type, content_hash) VALUES (?, ?, ?, ?)";
  $self->{'dbh'}->execute($sql, $self->{'token'}, $self->{'session_id'}, $self->{'type'}, $self->{'content_hash'});
}

sub _check_required {
  my $self = shift;
  my $action = shift;

  foreach my $field (@{REQUIRED()->{$action}}) {
    die "$field is required" unless $self->{$field};
  }
}

1;