use strict;

## Package: IBEX::Protocols
##
## Purpose: Load/Store information for protocols
##
## Methods: new
##          content
##          get_last_change
##          load
##          name
##          save
##          status
##          _get_or_set_value
##
## Tests:
package IBEX::Protocols;

## Method: new
##
## Purpose: create a new IBEX::Protocol object
##
## Parameters: 0 - an IBEX::DB object
##             1 (optional) - the protocol's id. Setting is the same as IBEX::Protocols->new()->load($id);
##
## Returns: an IBEX::Protocols object
sub new {
  my $class = shift;
  my $db = shift;
  my $id = shift;

  my $self = bless {'db' => $db}, $class;

  if ($id) {
    $self->load($id);
  }

  return $self;
}

## Method: content
##
## Purpose: Getter/stter for the object's content
##
## Parameters: 0 (optional) - the new content for the protocol
##
## Returns: the protocol's content
sub content {
  my $self = shift;
  my $content = shift;

  return $self->_get_or_set_value('content', $content);
}

## Method: get_last_change
##
## Purpose: Get a string with a timestamp and user showing when the protocol last changed
##
## Parameters: None
##
## Returns: A string to show who last changed the protocol and when
sub get_last_change {
  my $self = shift;

  my $sql = q[select top 1 aud.dte, drs.last + ', ' + drs.first as name from aud left join drs on aud.usr=drs.num where prog = ? and audkey = ? order by dte desc];
  my $res = $self->{'db'}->select_row($sql, 'protocol', $self->{'id'});

  require IBEX::Time;

  return IBEX::Time::date2str($res->{'dte'}) . ' by ' . $res->{'name'};
}

## Method: load
##
## Purpose: Load the data for the protocol
##
## Parameters: 0 - the protocol's ID
##
## Returns: None
sub load {
  my $self = shift;
  my $id = shift;

  $self->{'id'} = $id;

  my $data = $self->{'db'}->select_row('select name, content, status from protocols where id = ?', $id);
  $self->{'name'} = $data->{'name'};
  $self->{'content'} = $data->{'content'};
  $self->{'status'} = $data->{'status'};

  return;
}

## Method: name
##
## Purpose: Getter/stter for the object's name
##
## Parameters: 0 (optional) - the new name for the protocol
##
## Returns: the protocol's name
sub name {
  my $self = shift;
  my $name = shift;

  return $self->_get_or_set_value('name', $name);
}

## Method: save
##
## Purpose: Save the changes (if any) for a protocol
##
## Parameters: None
##
## Returns: A boolean indicating whether or not the save was successful
##          If there aren't any changes, 1 is returned
sub save {
  my $self = shift;

  return 1 unless $self->{'has_changed'};

  my $id = $self->{'id'};
  my ($good_save, $sql);

  my $site = $IBEX::AUTH::USER_SITE;
  ## If we have an id, update the row, otherwise, do an insert
  if ($id) {
    $sql = 'update protocols set name=?, content=?, status=? where id=?';
    $good_save = $self->{'db'}->execute($sql, @{$self}{'name', 'content', 'status', 'id'});
  }
  else {
    $sql = 'insert into protocols(name, content, status, site) values(?, ?, ?, ?); select @@IDENTITY as the_id;';
    $good_save = $id = $self->{'db'}->select_row($sql, @{$self}{'name', 'content', 'status'}, $site)->{'the_id'};
  }

  require IBEX::Audit;
  require IBEX::Time;

  my @params = (
    "Name=$self->{'name'}",
    "Status=$self->{'status'}",
    "Content=$self->{'content'}",
  );

  IBEX::Audit::audit($self->{'db'}, $site, IBEX::Time::timestamp(), $IBEX::AUTH::USER, $ENV{'REMOTE_ADDR'}, 'protocol', $id, (join '|', @params));

  unless ($good_save) {
    require IBEX::Utils;
    IBEX::Utils::dtfl($sql, $self->{'db'}->error(), IBEX::Utils::get_root(), $IBEX::AUTH::USER_SITE);
  }

  return $good_save;
}

## Method: status
##
## Purpose: Getter/stter for the object's status
##
## Parameters: 0 (optional) - the new status for the protocol
##
## Returns: the protocol's status
sub status {
  my $self = shift;
  my $status = shift;

  return $self->_get_or_set_value('status', $status);
}

## Method: _get_or_set_value
##
## Purpose: Getter/setter for the object's values
##
## Parameters: 0 - the key whose value is changing
##             1 - the new value
##
## Returns: The value of the key
sub _get_or_set_value {
  my $self = shift;
  my $key = shift;
  my $value = shift;

  if (defined $value && $self->{$key} ne $value) {
    $self->{'has_changed'} = 1;
    $self->{$key} = $value;
  }

  return $self->{$key};
}

1;