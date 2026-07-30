use strict;

package P4Wrapper;

use Mail::Mailer;
use P4;

use constant {
  REQUIRED => 1,
  OPTIONAL => 0,

  SMTP_SERVER => 'mailo2.uhc.com',
};

use constant FIELDS => {
  'port' => REQUIRED(),
  'user' => REQUIRED(),
  'log'  => OPTIONAL(),
  'P4'   => OPTIONAL(),
};

sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {}, $class;
  my $fields = $self->FIELDS();
  foreach my $field (keys %{$fields}) {
    if (exists $params->{$field}) {
      my $value = $params->{$field};
      $self->{$field} = $value;
    }
    elsif ($fields->{$field}) {
      die "$field is required!";
    }
  }
  $self->_init();

  return $self;
}

sub add_errors {
  my $self = shift;
  my @errors = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@errors) {
    $self->add_log(\@errors);
    push @{$self->{'_errors'}}, @errors;
  }
  return;
}

sub add_log {
  my $self = shift;
  my @messages = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  return if !$self->{'log'};
  if (open my $LOG, '>>', $self->{'log'}) {
    print $LOG "\n\n*** ".localtime()." ***\n";
    foreach my $message (@messages) {
      print $LOG $message."\n";
    }
    close $LOG;
  }
  return;
}

sub clear_errors {
  my $self = shift;
  $self->{'_errors'} = [];
  return;
}

sub get_errors {
  my $self = shift;

  return if !@{$self->{'_errors'}};
  return wantarray ? @{$self->{'_errors'}} : $self->{'_errors'};
}

sub get_client {
  my $self = shift;
  my $name = shift;

  my $P4 = $self->get_p4();
  my $client = $P4->FetchClient($name);
  if ($P4->ErrorCount()) {
    $self->add_errors($P4->Errors());
    return;
  }
  return $client;
}
  
sub get_clients {
  my $self = shift;
  my $match = shift;

  my $params = $self->make_filter($match);
  
  my $P4 = $self->get_p4();
  my $client_list = $P4->RunClients(@{$params});
  if ($P4->ErrorCount()) {
    $self->add_errors($P4->Errors());
    return;
  }
  my @clients;
  foreach my $data (@{$client_list}) {
    push @clients, $data->{'client'};
  }
  return \@clients;
}

sub get_label {
  my $self = shift;
  my $name = shift;

  my $P4 = $self->get_p4();
  my $label = $P4->FetchLabel($name);
  if ($P4->ErrorCount()) {
    $self->add_errors($P4->Errors());
    return;
  }
  return $label;
}

sub get_labels {
  my $self = shift;
  my $match = shift;

  my $params = $self->make_filter($match);

  my $P4 = $self->get_p4();
  my $label_list = $P4->RunLabels(@{$params});
  if ($P4->ErrorCount()) {
    $self->add_errors($P4->Errors());
    return;
  }
  my @labels;
  foreach my $data (@{$label_list}) {
    push @labels, $data->{'label'};
  }
  return \@labels;
}

sub get_p4 {
  my $self = shift;

  my $P4 = $self->{'P4'} || $self->{'_P4'};
  if (!$P4) {
    $P4 = P4->new();
    $P4->SetPort($self->{'port'});
    $P4->SetUser($self->{'user'});
    if ($P4->Connect()) {
      $self->{'_P4'} = $P4;
    }
    else {
      $self->add_errors('Could not connect to P4 with P4Perl.');
    }
  }

  return $P4;
}

sub make_filter {
  my $self = shift;
  my $match = shift;

  if ($match && !ref $match) {
    $match = {
      'filter' => $match,
    };
  }
  my @params;
  push @params, '-u', $match->{'user'} if $match->{'user'};
  push @params, '-E', $match->{'filter'} if $match->{'filter'};

  return \@params;
}

sub send_email {
  my $self   = shift;
  my $header = shift;
  my $body   = shift;

  my $mailer = Mail::Mailer->new('smtp', 'Server' => SMTP_SERVER());
  $mailer->open($header);
  print $mailer $body;
  return $mailer->close();
}

sub DESTROY {
  my $self = shift;

  if ($self->{'_P4'}) {
    $self->{'_P4'}->Disconnect();
  }
  return;
}

sub _init {
  my $self = shift;
  $self->clear_errors();
  return;
}

1;
