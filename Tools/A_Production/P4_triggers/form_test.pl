use strict;

use P4;
use Data::Dumper;

my $form_file = shift;

my $P4 = P4->new();
$P4->SetPort('ROSS-PERFORCE:1666');
$P4->SetUser('edpctasks');
$P4->Connect();

#my $change = $P4->RunDescribe($CHANGELIST);
open FORM, '<', $form_file;
my @data = <FORM>;
close FORM;
my $new_change = $P4->ParseChange(join('',@data));

my $change_list = $new_change->{'Change'};
if ($change_list =~ /^\d+$/) {
  my $old_change = $P4->RunDescribe($change_list)->[0];
  my $old_desc = $old_change->{'desc'};
  my $new_desc = $new_change->{'Description'};
  if ($old_desc ne $new_desc) {
    if (open FILE, '>>', 'c:/perforce/triggers/form_test.txt') {
      print FILE "change list: $change_list\n";
      print FILE "old comment: $old_desc\n";
      print FILE Dumper $new_change;
      close FILE;
    }
  }
}
$P4->Disconnect();
