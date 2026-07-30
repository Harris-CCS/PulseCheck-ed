use strict;

use P4RemoteSync;

use constant {
  P4_USER   => 'edpctasks',
};

my $P4_PORT = shift;
my $FORM_FILE = shift;

my $P4_sync = P4RemoteSync->new({
  'port' => $P4_PORT,
  'user' => P4_USER(),
  'log'  => 'c:/perforce/triggers/label_failures.log',
});

$P4_sync->sync_label($FORM_FILE);
