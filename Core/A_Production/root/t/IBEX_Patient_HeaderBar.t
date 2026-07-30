use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Patient');
use_ok('IBEX::Patient::HeaderBar');
use IBEX::Patient::Constants qw(:all);

my $db = IBEX::DB->create();
my $site = get_test_site();

my $header = test_object('IBEX::Patient::HeaderBar');

isa_ok( $header->_pat(), 'IBEX::Patient', '_pat()' );

$header = test_object('IBEX::Patient::HeaderBar', IBEX::Patient->new());

my $user = get_test_user($site);
$IBEX::AUTH::USER = $user;
$IBEX::AUTH::USER_SITE = $site;

diag( '*** Testing on site: '.$site.' ***' );
foreach my $table ('pat','hst') {
  my $count = 10;
  my $sql = 'SELECT * FROM '.$table.' WHERE site=?';
  while (my $pat = $db->select_rows($sql,$site)) {
    last if !$count--;
 
    $pat->{'broselow'} = 1;
    set_field('org', "site=$site", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::BROSELOW());
    set_field('org', "site=$site", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::GREET_TIME_IN_LOS());

    reload_org();

    ok($header = IBEX::Patient::HeaderBar->new({'ibex' => $pat}), 'Create a HeaderBar object from a pat hash.');
    like($header->get_display('html'), qr/\Qbroselow1.gif/, 'Found broselow image in header bar display');

    delete $pat->{'broselow'};
    ok($header = IBEX::Patient::HeaderBar->new({'ibex' => $pat, 'site' => $site}), 'Create a HeaderBar object from a pat hash.');

    unlike($header->get_display('html'), qr/\Qbroselow1.gif/, 'Did not find broselow image in header bar display');
    unless($header->_pat->archived) {
      $header->param('aerial', 1);
      like($header->get_display('html'), qr/\QLOS+/, 'Found LOS+ label');
    }

    # this is the cheap way out
    my @params = ('no_link','chart_lock');
    if (!$header->_pat->archived) {
      push @params, 'aerial';
    }
    foreach my $p (@params, 'foo') {
      foreach my $set (0,1) {
        if ($p eq 'foo') {
          ok(!$header->param($p, $set), 'Did not set invalid param');
          next;
        }
        ok($header->param($p,$set) == $set, 'set '.$p.'='.$set.'.' );
        check_html( $header->get_display('html'), 'get_display(html) returns valid html.' );
        throws_ok(sub { $header->get_display('json'); }, qr/\S/, 'Error from get_display(json). TODO: Fix this.');
        isa_ok( $header->get_display(), 'IBEX::RenderObject::Element', 'get_display()' );
      }
    }

    set_field('org', "site=$site", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::BROSELOW());

    reload_org();

    $pat->{'broselow'} = 1;
    $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
    unlike($header->get_display('html'), qr/\Qbroselow1.gif/, 'Did not find broselow image in header bar display');

    unless($header->_pat->archived) {
      $pat->{'id_image'} = YES();
      $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
      like($header->get_display('html'), qr/\Qmode=pimg&search=$pat->{'ibex'}/, 'Found patient ID image display');

      set_field('org', "site=$site", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::GREET_TIME_IN_LOS());
      reload_org();

      $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
      $header->param('aerial', 1);
      like($header->get_display('html'), qr/\QLOS/, 'Found LOS label');
      unlike($header->get_display('html'), qr/\QLOS+/, 'Did not find LOS+ label');

      foreach my $drs_field (keys %{DRS_LOOKUP()}, 'invalid') {
        my $dr = $db->select_row('SELECT TOP 1 * FROM drs WHERE site=? ORDER BY NEWID()', $site);
        next unless %{$dr};
        $pat->{$drs_field} = $dr->{'num'};
        $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
        $header->param('aerial', 1);
        my $output = $header->get_display('html');
        next if $header->_pat->org->get_field(DRS_LOOKUP()->{$drs_field}->{ORG()}) ne YES();
        like($output, qr/\Q$dr->{'init'}/, "Found drs initials for '$drs_field'");
      }

      $pat->{'prevcbstatus'} = 'A';
      $pat->{'prevcbreason'} = 'Death';
      $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
      $header->param('aerial', 1);
      my $output = $header->get_display('html');
      like($output, qr/\Q$pat->{'prevcbreason'}/, 'Found previous callback reason');
    }

    $pat->{'id_image'} = NO();
    $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
    unlike($header->get_display('html'), qr/\Qmode=pimg&search=$pat->{'ibex'}/, 'Did not find patient ID image display');

    $pat->{'readmit'} = YES();
    $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
    like($header->get_display('html'), qr/\Qcms_explain_bold/, 'Found patient name bolding for readmit');

    $pat->{'readmit'} = NO();
    $header = IBEX::Patient::HeaderBar->new({'ibex' => $pat});
    unlike($header->get_display('html'), qr/\Qcms_explain_bold/, 'Did not find patient name bolding for readmit');
  }
}

## Method: reload_org
##
## Purpose: Reload the org object in $IBEX::AUTH::MasterPage so it has the latest data
##
## Parameters: none
##
## Returns: none
sub reload_org {
  $IBEX::AUTH::MasterPage->org($site);
  return;
}
