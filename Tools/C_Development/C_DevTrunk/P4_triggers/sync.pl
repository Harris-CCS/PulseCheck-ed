use strict;

use Cwd 'abs_path';
use File::Basename;
use P4RemoteSync;

use constant P4_USER => 'edpctasks';

my $TYPE = shift;
my $P4_PORT= shift;
my $SYNC = shift;
my $PATH = dirname(abs_path($0));
my $MANUAL = `whoami` !~ /${\(P4_USER)}$/;

my $P4_sync = P4RemoteSync->new({
  'port' => $P4_PORT,
  'user' => P4_USER(),
  'path' => $PATH,
  'manual' => $MANUAL,
});

if ($TYPE eq 'change') {
  $P4_sync->sync_change($SYNC);
}
elsif ($TYPE eq 'label') {
  $P4_sync->sync_label($SYNC);
}
