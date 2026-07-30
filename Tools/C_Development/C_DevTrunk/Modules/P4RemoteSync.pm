use strict;

package P4RemoteSync;

use P4RemoteSync::Client;
use parent 'P4Wrapper';

use constant FIELDS => {
  %{P4Wrapper::FIELDS()},
  'path' => P4Wrapper::REQUIRED(),
  'manual' => P4Wrapper::OPTIONAL(),
};

sub sync_change {
  my $self = shift;
  my $change_root = shift;

  $change_root =~ s/\/[\.\*]+$//;

  my $synced;
  my $match_clients = 'edpctasks_*_sync';
  $match_clients .= '_x' if $self->{'manual'};
  my $clients = $self->get_clients($match_clients);
  foreach my $client (@{$clients}) {
    my $sync = P4RemoteSync::Client->new({
      'port'   => $self->{'port'},
      'user'   => $self->{'user'},
      'path'   => $self->{'path'},
      'client' => $client,
      'async'  => 1,
    });
    $synced += $sync->sync({
      'change' => $change_root,
    });
  }
  return $synced;
}

sub sync_label {
  my $self = shift;
  my $label_name = shift;

  $label_name = $self->get_label_name($label_name);

  my $synced;
  my $match_clients = 'edpctasks_*_label';
  $match_clients .= '_x' if $self->{'manual'};
  my $clients = $self->get_clients($match_clients);
  foreach my $client (@{$clients}) {
    my $sync = P4RemoteSync::Client->new({
      'port'   => $self->{'port'},
      'user'   => $self->{'user'},
      'path'   => $self->{'path'},
      'client' => $client,
      'async'  => 1,
    });
    $synced += $sync->sync({
      'label' => $label_name,
    });
  }
  return $synced;
}

sub get_label_name {
  my $self = shift;
  my $name = shift;

  if (-e $name) {
    if (open my $form, '<', $name) {
      my @data = <$form>;
      close $form;
      my $P4 = $self->get_p4();
      my $data = $P4->ParseLabel(join('', @data));
      $name = $data->{'Label'};
    }
  }
  return $name;
}

1;
