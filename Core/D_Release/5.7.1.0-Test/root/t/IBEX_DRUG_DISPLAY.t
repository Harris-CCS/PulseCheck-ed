# Tests the functionality in IBEX::DRUG::DISPLAY (lib51)
#
# R. Rarey 06/21/2010
use strict;

use Test::More 'no_plan';
use_ok('lib51');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Escape');
use_ok('IBEX::HTML::TEMPLATE');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
use_ok('TestMethods');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $DB       = IBEX::DB->create();
my $SITE     = 255;
my $ORG      = $DB->select_row( "SELECT * FROM org WHERE site=?", $SITE );

my $IBEX        = IBEX::Time::timestamp();
my $IBEX_HST    = IBEX::Time::subtract_days(365, $IBEX);
my $DATE        = substr($IBEX, 0, 12);
my $MEDREC      = '75937509';
my $ACCTNUM     = '0123949';
my $ACCTNUM_HST = '023984122';
my $PERSON      = '89123k9b';
my $PERSON_HST  = 'masd341';

my %inserts;

# Create the test patient
# The first patient from any site will do - just get all the item names
my %PAT = %{ $DB->select_row("SELECT * FROM pat WHERE site=1") };
$PAT{'ibex'}    = $IBEX;
$PAT{'medrec'}  = $MEDREC;
$PAT{'acctnum'} = $ACCTNUM;
$PAT{'person'}  = $PERSON;
$PAT{'site'}    = $SITE;
$PAT{'lname'}   = 'Test';
$PAT{'fname'}   = 'IBEX_DRUG';
$PAT{'mname'}   = '';
$DB->execute( 'INSERT INTO pat (' . join(',', keys %PAT) . ") VALUES ('" . join("','", values %PAT) . "')" );

my %HST = %{ $DB->select_row('SELECT * FROM hst WHERE site=1') };
$HST{'ibex'}    = $IBEX_HST;
$HST{'medrec'}  = $MEDREC;
$HST{'acctnum'} = $ACCTNUM_HST;
$HST{'person'}  = $PERSON_HST;
$HST{'site'}    = $SITE;
$HST{'lname'}   = 'Test';
$HST{'fname'}   = 'IBEX_DRUG';
$HST{'mname'}   = '';
$DB->execute( 'INSERT INTO hst (' . join(',', keys %HST) . ") VALUES ('" . join("','", values %HST) . "')" );

my $DRS = $DB->select_row( 'SELECT * FROM drs WHERE site=?', $SITE );

my $EMR = IBEX::EMR->new($SITE, $IBEX_HST);
#our $hst_chart_file = IBEX::CHART::get_chart_file($SITE, $IBEX_HST);
our $hst_chart_file = $EMR->{'emr_file'};
open my $c, '<', $hst_chart_file;
our @hst_chart_lines = <$c>;
close $c;

insert_test_data('alg');

substr( $DRS->{'grid'}, IBEX::Permission::MEDICATION_SVC(), IBEX::Permission::WRITE_PERM() );

my %args = (
  'style'         => 'row',
  'ibex'          => $IBEX,
  'org'           => $ORG,
  'drs'           => $DRS,
  'pat'           => \%PAT,
  'site'          => $SITE,
  'rx_hold_check' => 2,
  'target'        => 'E',
  'medrec'        => $MEDREC,
);

# Testing no_medrec
$ORG->{'gotmeds'} = 'N';
$ORG->{'gotrx'}   = 'N';
my $drug_display = IBEX::DRUG::DISPLAY->new(%args);
is( $drug_display->no_medrec(), undef, "no_medrec displays nothing when site does not have meds and rx" );

$ORG->{'gotmeds'} = 'Y';
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->no_medrec(), undef, "no_medrec displays something when site has meds and not rx" );

$ORG->{'gotrx'}   = 'Y';
$ORG->{'gotmeds'} = 'N';
$drug_display     = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->no_medrec(), undef, "no_medrec displays something when site does not have meds but has rx" );

$ORG->{'gotmeds'} = 'Y';
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->no_medrec(), undef, "no_medrec displays something when site has meds and rx" );

my $tmpl = IBEX::HTML::TEMPLATE::create( get_root_root() . '\\lib51_no_medrec.tmpl' );
$args{'template'} = $tmpl;
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$drug_display->no_medrec();
my $output = $tmpl->output();
like( $output, qr/You may not be viewing all entered/, 'no_medrec populated template properly' );

$args{'medrec_check_only'} = 1;
$drug_display = IBEX::DRUG::DISPLAY->new(%args);

delete $args{'medrec_check_only'};
$args{'hie_check_only'} = 1;
$drug_display = IBEX::DRUG::DISPLAY->new( \%args );

substr( $DRS->{'grid'}, IBEX::Permission::MEDICATION_SVC(), IBEX::Permission::READ_PERM() );
delete @args{ 'hie_check_only', 'template' };

# Testing hie_confirmation
$drug_display = IBEX::DRUG::DISPLAY->new( \%args );
my @all_links = (
  { 'flag' => 'A', 'title' => 'Allergy Data Not Confirmed',            'perm' => IBEX::Permission::ALLERGIES() },
  { 'flag' => 'M', 'title' => 'Current Medication Data Not Confirmed', 'perm' => IBEX::Permission::CHANGE_PATIENT() },
  { 'flag' => 'O', 'title' => 'External Data Not Viewed',              'perm' => IBEX::Permission::ORDERS() },
);

foreach my $gothie ( IBEX::OrgOptions::YES(), IBEX::OrgOptions::NO() ) {
  $ORG->{'gothie'} = $gothie;
  $PAT{'ccd_confirmation'} = '';
  foreach my $l (@all_links) {
    foreach my $perm ( 'Y', 'Z', 'A', IBEX::Permission::EXCLUDE_PERM(), IBEX::Permission::READ_PERM(), IBEX::Permission::WRITE_PERM() ) {
      substr( $DRS->{'grid'}, $l->{'perm'}, 1, $perm );
      if ( $perm eq 'Z' ) {
        $PAT{'ccd_confirmation'} .= 'F';
      }
      elsif ( $perm eq 'A' ) {
        $PAT{'ccd_confirmation'} .= $l->{'flag'};
        $args{'style'} = 'row';
      }
      elsif ( $perm eq IBEX::Permission::WRITE_PERM() ) {
        $args{'style'} = 'table';
      }
      my $drug_display = IBEX::DRUG::DISPLAY->new( \%args );
      my $output       = $drug_display->hie_confirmation() || '';
      if ( $PAT{'ccd_confirmation'} =~ /$l->{'flag'}/ ) {
        if ( $gothie eq 'Y' ) {
          like( $output, qr/\Q$l->{'title'}/, "hie_confirmation shows title when pat has flag and HIE is on" );
          if ( $perm eq IBEX::Permission::READ_PERM() || $perm eq IBEX::Permission::WRITE_PERM() ) {
            like( $output, qr/href="[^"]+">\Q$l->{'title'}<\/a>/, "Title is linked when user has proper permission" );
          }
          else {
            unlike( $output, qr/href="[^"]+">\Q$l->{'title'}<\/a>/, "Title is not linked when user lacks proper permission" );
          }
        }
        else {
          unlike( $output, qr/\Q$l->{'title'}/, "hie_confirmation doesn't show title when pat has flag but HIE is off" );
        }
      }
      else {
        unlike( $output, qr/\Q$l->{'title'}/, "hie_confirmation doesn't show title when pat does not have flag" );
      }
    }
  }
}
# Testing free_text_alerts
$ORG->{'gotmeds'} = 'N';
$ORG->{'gotrx'}   = 'N';
$drug_display     = IBEX::DRUG::DISPLAY->new(%args);
is( $drug_display->free_text_alerts(), undef, "free_text_alerts returns nothing when site does not have meds and rx" );

$ORG->{'gotmeds'} = 'Y';
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->free_text_alerts(), undef, "free_text_alerts returns something when site has meds and not rx" );

$ORG->{'gotrx'}   = 'Y';
$ORG->{'gotmeds'} = 'N';
$drug_display     = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->free_text_alerts(), undef, "free_text_alerts returns something when site does not have meds, has rx" );

$ORG->{'gotmeds'} = 'Y';
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
isnt( $drug_display->free_text_alerts(), undef, "free_text_alerts returns something when site has meds and rx" );

my $structured_alg = $inserts{'alg'}->[0];
my $ft_alg         = $inserts{'alg'}->[2];
my $structured_cm  = $inserts{'alg'}->[3];
my $ft_cm          = $inserts{'alg'}->[4];

my $sql = "INSERT INTO alg (" . join( ',', keys( %{$ft_alg} ) ) . ') VALUES (' . join( ',', map { "'$_'" } values( %{$ft_alg} ) ) . ')';
$DB->execute($sql);
$DB->execute('DELETE FROM alg WHERE type=? AND ibex=? AND drug=?', IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, IBEX::AlgMed::FREE_TEXT());
%IBEX::Drug::alg_cache = ();
$drug_display          = IBEX::DRUG::DISPLAY->new(%args);
my $output = $drug_display->free_text_alerts();
like($output, qr/\Q$ft_alg->{'name'}/, "free_text_alerts shows FT allergy '$ft_alg->{'name'}'" );
like($output, qr/This patient has the following free text Allergy entries/, "free_text_alerts shows FT allergies warning");
like($output, qr/Allergy entries/,     "free_text_alerts shows allergy entries label" );
unlike($output, qr/Medication entries/, "free_text_alerts does not show current meds label" );

$DB->execute( "DELETE FROM alg WHERE ibex=? OR ibex=?", $IBEX, $IBEX_HST );
my $sql = "INSERT INTO alg (" . join( ',', keys( %{$ft_cm} ) ) . ') VALUES (' . join( ',', map { "'$_'" } values( %{$ft_cm} ) ) . ')';
$DB->execute($sql);
%IBEX::Drug::alg_cache = ();
$drug_display          = IBEX::DRUG::DISPLAY->new(%args);
my $output = $drug_display->free_text_alerts( { 'colspan' => 1000 } );
like($output, qr/\Q$ft_cm->{'name'}/,  "free_text_alerts shows FT current med '$ft_cm->{'name'}'" );
like($output, qr/td colspan="?1000"?/, "free_text_alerts handled colspan argument" );
like($output, qr/This patient has the following free text Medication entries/, "free_text_alerts shows FT current meds warning");
unlike($output, qr/Allergy entries/, "free_text_alerts shows allergy entries label" );
like($output, qr/Medication entries/, "free_text_alerts shows current meds label" );

my $sql = "INSERT INTO alg (" . join( ',', keys( %{$ft_alg} ) ) . ') VALUES (' . join( ',', map { "'$_'" } values( %{$ft_alg} ) ) . ')';
$DB->execute($sql);
%IBEX::Drug::alg_cache = ();
my $tmpl = IBEX::HTML::TEMPLATE::create( get_root_root() . '\\lib51_free_text.tmpl' );
$args{'template'} = $tmpl;
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$drug_display->free_text_alerts();
my $output = $tmpl->output();
like( $output, qr/\Q$ft_alg->{'name'}/, "free_text_alerts shows FT allergy '$ft_alg->{'name'}' in template" );
like( $output, qr/Allergy entries/,     "free_text_alerts shows allergy entries label" );
like( $output, qr/Medication entries/,  "free_text_alerts shows current meds label" );

## test current allergies (alg_hist)
$DB->execute('DELETE FROM alg WHERE ibex=? OR ibex=?', $IBEX, $IBEX_HST);
insert_test_data('alg');
my $alg = get_alg_entries($IBEX, IBEX::AlgMed::ALLERGIES());
$ORG->{'gotrx'}   = 'N';
$ORG->{'gotmeds'} = 'N';

my %args = (
  'style'       => 'table',
  'table_width' => 3,
  'ibex'        => $IBEX,
  'org'         => $ORG,
  'drs'         => $DRS,
  'pat'         => \%PAT,
  'site'        => $SITE,
  'medrec'      => $PAT{'medrec'},
);
$drug_display = IBEX::DRUG::DISPLAY->new(%args);

my $alg_hist = $drug_display->alg_hist();
is( $alg_hist, undef, "'gotrx' and 'gotmeds' is set to 'N' should return ''" );

$ORG->{'gotmeds'} = 'Y';
$ORG->{'gotrx'}   = 'N';

substr($DRS->{'grid'}, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::EXCLUDE_PERM());
my $alg_hist = $drug_display->alg_hist();
unlike($alg_hist, qr/ibex1s\.ibx\?.+aorm=A/, 'No link to allergies page without necessary permission');

substr($DRS->{'grid'}, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::WRITE_PERM());
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$alg_hist = $drug_display->alg_hist();
check_display($alg, $alg_hist);

my $hst_alg = get_alg_entries($IBEX_HST, IBEX::AlgMed::ALLERGIES());
$args{'ibex'} = $IBEX_HST;
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$alg_hist = $drug_display->alg_hist();
like($alg_hist, qr/ibex1s.ibx\?p=$IBEX&aorm=A.+Most Recent Known Allergies \(\d+\)<\/a>/i, 'Previous visit view shows link to most recent visit');
check_display($hst_alg, $alg_hist);

$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$drug_display->{'style'} = 'not_table';
$alg_hist = $drug_display->alg_hist();
like($alg_hist, qr/ibex1s.ibx\?p=$IBEX&aorm=A.+Most Recent Known Allergies \(\d+\)<\/a>/i, 'Previous visit view shows link to most recent visit in non-table mode');
check_display($hst_alg, $alg_hist);

delete $args{'medrec'};
$args{'ibex'} = 1;
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$alg_hist = $drug_display->alg_hist();
like($alg_hist, qr/ibex1s\.ibx\?p=$args{'ibex'}&aorm=A.+No recorded allergies/i, 'No recorded allergies link displayed');

substr($DRS->{'grid'}, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::EXCLUDE_PERM());
$alg_hist = $drug_display->alg_hist();
unlike($alg_hist, qr/ibex1s\.ibx\?p=$args{'ibex'}&aorm=A.+No recorded allergies/i, 'No recorded allergies link not displayed w/o perm');
like($alg_hist, qr/No recorded allergies/i, 'No recorded allergies text displayed w/o perm');

$args{'medrec'} = $MEDREC;
$args{'ibex'} = $IBEX;
substr($DRS->{'grid'}, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::WRITE_PERM());

$ORG->{'gotmeds'} = 'N';
$ORG->{'gotrx'}   = 'Y';

$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$alg_hist = $drug_display->alg_hist();
check_display($alg, $alg_hist);

$ORG->{'gotmeds'} = 'Y';
$ORG->{'gotrx'}   = 'Y';

$drug_display = IBEX::DRUG::DISPLAY->new(
  'style'       => 'table',
  'table_width' => 3,
  'ibex'        => $IBEX,
  'org'         => $ORG,
  'drs'         => $DRS,
  'pat'         => \%PAT,
  'site'        => $SITE,
  'medrec'      => $MEDREC,
);
$alg_hist = $drug_display->alg_hist();
check_display($alg, $alg_hist);

$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$alg_hist = $drug_display->alg_hist();
check_display($alg, $alg_hist);

my %args = (
  'style'       => 'row',
  'table_width' => 3,
  'ibex'        => $IBEX,
  'org'         => $ORG,
  'drs'         => $DRS,
  'pat'         => \%PAT,
  'site'        => $SITE,
  'medrec'      => $PAT{'medrec'},
);
$drug_display = IBEX::DRUG::DISPLAY->new(%args);

$alg_hist = $drug_display->alg_hist();
check_display($alg, $alg_hist);

$args{'template'} = IBEX::HTML::TEMPLATE::create( get_root_root() . '\\lib51_alg_hist.tmpl');
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$drug_display->{'data_row'} = 1;
$drug_display->alg_hist();
delete $args{'template'};

## test current meds (curr_drug)
%IBEX::Drug::alg_cache = ();
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$DB->execute('DELETE FROM alg WHERE ibex=? OR ibex=?', $IBEX, $IBEX_HST);
insert_test_data('alg');
my $curr_med = get_alg_entries($IBEX, IBEX::AlgMed::CURRENT_MEDICATIONS());

substr($DRS->{'grid'}, IBEX::Permission::CHANGE_PATIENT(), 1, IBEX::Permission::EXCLUDE_PERM());
my $curr_drug = $drug_display->curr_drug();
unlike($curr_drug, qr/ibex1s\.ibx\?.+aorm=M/, 'No link to current meds page without necessary permission');

substr($DRS->{'grid'}, IBEX::Permission::CHANGE_PATIENT(), 1, IBEX::Permission::WRITE_PERM());
my $curr_drug = $drug_display->curr_drug();
check_cm_display($curr_med, $curr_drug);

my $curr_drug = $drug_display->curr_drug();

check_cm_display($curr_med, $curr_drug);

$drug_display->{'template'} = IBEX::HTML::TEMPLATE::create(get_root_root() . '\\lib51_curr_drug.tmpl');
my $curr_drug = $drug_display->curr_drug();
$curr_drug = $drug_display->{'template'}->output();
check_cm_display($curr_med, $curr_drug);
delete $drug_display->{'template'};

$DB->execute('DELETE FROM alg WHERE ibex=? OR ibex=?', $IBEX, $IBEX_HST);
my $test_med_with_details = {
  'ibex'  => $IBEX,
  'site'  => $SITE,
  'name'  => 'Selected Med',
  'med_name'  => 'Detailed Med',
  'dose'  => 10,
  'unit'  => 'gram(s)',
  'route' => 'Rte',
  'sched' => 'Daily',
  'usr'   => 1,
  'class' => 1,
  'cat'   => 2,
  'drug'  => 'd01282',
  'taken' => 'Yesterday',
  'type'  => IBEX::AlgMed::CURRENT_MEDICATIONS(),
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  'status' => IBEX::AlgMed::ACTIVE(),
  'usrchg' => 1,
  'dateadd' => $DATE,
  'datechg' => '',
};
table_insert('alg', $test_med_with_details);
my $curr_drug = $drug_display->curr_drug();
check_cm_display({$test_med_with_details->{'name'} => $test_med_with_details}, $curr_drug);

$ORG->{'gotmeds'} = 'N';

$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$curr_drug = $drug_display->curr_drug();
is( $curr_drug, undef, "'gotmeds' is set to 'N' should return ''" );

$ORG->{'gotmeds'} = 'Y';
$args{'style'} = 'table';
$DB->execute('DELETE FROM alg WHERE ibex=? OR ibex=? AND type=?', $IBEX, $IBEX_HST, IBEX::AlgMed::CURRENT_MEDICATIONS());
$drug_display = IBEX::DRUG::DISPLAY->new(%args);
$curr_drug = $drug_display->curr_drug();
like($curr_drug, qr/<a href="ibex1s.ibx\?p=$args{'ibex'}.+aorm=M".+No recorded medications<\/a>/i, '"No recorded medications" link to Current Meds page found');
$args{'style'} = 'row';
$ORG->{'gotmeds'} = 'N';

# Test curr_med_serv
my @meds = (
  {'name' => 'FT Med'},
  {'name' => 'Tylenol',      'dosage' => '100', 'unit' => 'mg',  'route' => 'PO', 'given' => '10'},
  {'name' => 'Combo Drug 1', 'dosage' => '1',   'unit' => 'G',   'route' => 'IV', 'given' => '2',
   'components' => [],
  },
  {'name' => 'Combo Drug 2', 'dosage' => '1',   'unit' => 'mcg', 'route' => 'OM', 'given' => '4',
   'components' => [
    {'name' => 'Component 2 1', 'dose' => '10', 'unit' => 'INH'},
   ],
  },
  {'name' => 'Combo Drug 3', 'dosage' => '4',   'unit' => 'L', 'route' => 'IM', 'given' => '5',
   'components' => [
    {'name' => 'Component 3 1', 'dose' => '1', 'unit' => 'g'},
    {'name' => 'Component 3 2', 'dose' => '2', 'unit' => 'mL'},
   ],
  },
);

# TODO: There are obvious bugs in the non-template HTML output of this routine.
# Is it not used?
$drug_display->{'org'}->{'gotmeds'} = 'N';
my $output = $drug_display->curr_med_serv();
is($output, undef, 'No output from curr_med_serv when org.gotmeds = N');

foreach my $grid ((IBEX::Permission::EXCLUDE_PERM() x 120), (IBEX::Permission::WRITE_PERM() x 120)) {
  delete $drug_display->{'style'};
  $drug_display->{'med_svc_info'} = [];
  $drug_display->{'drs'}->{'grid'} = $grid;
  $drug_display->{'org'}->{'gotmeds'} = 'Y';
  my $output = $drug_display->curr_med_serv();
  is($output, '', 'No output without med_svc_info');

  $drug_display->{'med_svc_info'} = \@meds;
  $output = $drug_display->curr_med_serv();
  like($output, qr/\|/, 'Non-table output has pipes');
  foreach(@meds) {
    like($output, qr/\b\Q$_->{'name'}\E\b/, "Found med '$_->{'name'}' in output");
  }

  $drug_display->{'style'} = 'table';
  $output = $drug_display->curr_med_serv();
  unlike($output, qr/\|/, 'Table output has no pipes');
  foreach(@meds) {
    like($output, qr/\b\Q$_->{'name'}\E\b/, "Found med '$_->{'name'}' in output");
  }

  $drug_display->{'show_given'} = 1;
  $drug_display->{'med_svc_info'} = [];
  $output = $drug_display->curr_med_serv();
  like($output, qr/No Medication Services given/i, 'Found "No Medication Services given..." message');
  if ($grid =~ /X/) {
    unlike($output, qr/<a href[^>]+ibex4p/, 'Did not find link to Med Svc without permissions');
  } else {
    like($output, qr/<a href[^>]+ibex4p/, 'Found link to Med Svc with permissions');
  }

  $drug_display->{'show_given'} = 0;
  $output = $drug_display->curr_med_serv();
  like($output, qr/No Medication Services orders/i, 'Found "No Medication Services orders..." message');
  if ($grid =~ /X/) {
    unlike($output, qr/<a href[^>]+ibex4p/, 'Did not find link to Med Svc without permissions');
  } else {
    like($output, qr/<a href[^>]+ibex4p/, 'Found link to Med Svc with permissions');
  }
}

$drug_display->{'template'} = $tmpl;
my $output = $drug_display->curr_med_serv();
unlike($output . '', qr/\S/, 'No output whatsoever when a template is being used');

# Test curr_rx
delete $drug_display->{'style'};
my $output = $drug_display->curr_rx();
unlike($output . '', qr/\S/, 'No output without prescriptions and style');

$drug_display->{'org'}->{'gotrx'} = 'N';
my $output = $drug_display->curr_rx();
is($output, undef, "No output when org.gotrx is 'N'");
$drug_display->{'org'}->{'gotrx'} = 'Y';

delete $drug_display->{'template'};
$drug_display->{'style'} = 'table';
foreach my $grid ((IBEX::Permission::EXCLUDE_PERM() x 120), (IBEX::Permission::WRITE_PERM() x 120)) {
  $drug_display->{'drs'}->{'grid'} = $grid;
  my $output = $drug_display->curr_rx();
  like($output, qr/No recorded prescriptions/, 'Found "no recorded prescriptions" message');
  if ($grid =~ /X/) {
    unlike($output, qr/<a href[^>]+ibex07/, 'Did not find link to Rx without permissions');
  } else {
    like($output, qr/<a href[^>]+ibex07/, 'Found link to Rx with permissions');
  }
}

my %default_rx = %{$DB->select_row('SELECT TOP 1 * FROM rx WHERE status=? ORDER BY sysdate DESC', 'A')};
my @RX = (
  {'ibex' => $IBEX, 'name' => 'Tylenol : something : 3 : IV', 'dose' => '',  'form' => '', 'schedule' => 'Every day', 'site' => $SITE},
  {'ibex' => $IBEX, 'name' => 'OJ : something : : PO',        'dose' => '2', 'form' => '', 'schedule' => '',          'site' => $SITE},
);
foreach my $rx (@RX) {
  foreach my $def_key (keys %default_rx) {
    unless(exists $rx->{$def_key}) {
      $rx->{$def_key} = $default_rx{$def_key};
    }
  }
  $rx->{'losecs'} += int(rand(1000));
  table_insert('rx', $rx, 1);
}

foreach my $style ('', 'table') {
  delete $drug_display->{'template'};
  $drug_display->{'style'} = $style;
  my $output = $drug_display->curr_rx();
  if ($style =~ /\S/) {
    unlike($output, qr/\|/, 'Table output has no pipes');
  } else {
    like($output, qr/\|/, 'Non-table output has pipes');
  }
  foreach(@RX) {
    my @parts = split(/ : /, $_->{'name'});
    my $name = $parts[0];
    like($output, qr/\b\Q$name\E\b/, "Found Rx '$name' in output");
  }

  $drug_display->{'template'} = $tmpl;
  $output = $drug_display->curr_rx();
  unlike($output . '', qr/\S/, 'No output whatsoever when a template is being used');
}

sub check_cm_display {
  my ($curr_med, $output) = @_;

  my $line = (caller())[2];
  foreach (keys %{$curr_med}) {
    my $info = $curr_med->{$_};
    if ($info->{'status'} eq 'A' ) {
      if ($info->{'multi'}) {
        unlike($output, qr/\Q*$info->{'name'}\E/, "$line: Multi current med $info->{'name'} not displayed");
      } else {
        if ($info->{'actionstatus'} eq 'C') {
          like($output, qr/\Q$info->{'med_name'}\E/, "$line: Current med $info->{'name'} is displaying when active and confirmed");
        } else {
          unlike($output, qr/\Q$info->{'name'}\E/, "$line: Current med $info->{'name'} is not displaying when active but unconfirmed");
        }
        if ($info->{'alt_name'} =~ /\S/) {
          like($output, qr/\Q($info->{'alt_name'})\E/, "$line: Current med $info->{'name'} alternate name displayed ($info->{'alt_name'})");
        }
        if ($info->{'entered'} =~ /\S/) {
          like($output, qr/\Q$info->{'entered'}\E/, "$line: Current med $info->{'name'} has 'entered' comment info");
        }
        if ($info->{'cmt'} =~ /\S/) {
          like($output, qr/\Q$info->{'cmt'}\E/, "$line: Current med $info->{'name'} has comment info");
        }
        if ($info->{'dose'} =~ /\S/ || $info->{'unit'} =~ /\S/) {
          my $match = '- Dose: ' . IBEX::Escape::html_escape($info->{'dose'}) . ' ' . $info->{'unit'};
          like($output, qr/\Q$match\E/, "$line: Current med $info->{'name'} has dose and unit");
        }
        if ($info->{'route'} =~ /\S/) {
          my $match = '- Route: ' . $info->{'route'};
          like($output, qr/\Q$match\E/, "$line: Current med $info->{'name'} has route");
        }
        if ($info->{'sched'} =~ /\S/) {
          my $match = '- Schedule: ' . $info->{'sched'};
          like($output, qr/\Q$match\E/, "$line: Current med $info->{'name'} has schedule");
        }
        if ($info->{'taken'} =~ /\S/) {
          my $match = '- Last Taken: ' . $info->{'taken'};
          like($output, qr/\Q$match\E/, "$line: Current med $info->{'name'} has last taken");
        }
        if ($info->{'nonmed'} eq 'Y') {
          my $match_text = IBEX::AlgMed::NONMED_TEXT();
          like($output, qr/\Q$info->{'name'}\E.+\Q$match_text\E/, "$line: Current med $info->{'name'} has nonmed text");
        }
      }
    } else {
      unlike($output, qr/\Q$info->{'name'}\E/, "$line: Current med $info->{'name'} is not displaying when inactive");
    }
  }
}

sub check_display {
  my ($alg, $output) = @_;

  $output =~ s|</span>\n|</span>|g;
  my $line = (caller())[2];
  foreach (keys %{$alg}) {
    my $info = $alg->{$_};
    if ( $info->{'status'} eq 'A' ) {
      my $check_name = $info->{'from'} =~ /\S/ && $info->{'from'} ne $info->{'name'} ? $info->{'from'} : $info->{'name'};
      if ( $info->{'actionstatus'} eq 'U' ) {
        like($output, qr[\Q$info->{'name'} (Unconfirmed)\E], "$line: Allergy '$info->{'name'}' is not displaying as unconfirmed and active");
      } else {
        like($output, qr[\Q<i>$check_name</i>\E], "$line: Allergy '$check_name' is displaying as confirmed and active");
      }
      if ($info->{'show_from'}) {
        like($output, qr/\Q(From: $info->{'from'})\E/, "$line: Component allergy $info->{'name'} displays parent tiptext ($info->{'from'})");
        like($output, qr/><i>\Q$info->{'from'}\E<\/i>/, "$line: Component allergy $info->{'name'} displays parent ($info->{'from'})");
      } else {
        unlike($output, qr/\Q$info->{'name'} (From:.+/, "$line: Allergy $info->{'name'} does not display parent");
      }
      if ($info->{'entered'} =~ /\S/) {
        like($output, qr/- \Q$info->{'entered'}\E/, "$line: Allergy $info->{'name'} has 'entered' comment info");
      }
      if ($info->{'alt_name'} =~ /\S/) {
        like($output, qr/\Q($info->{'alt_name'})\E/, "$line: Allergy $info->{'name'} alternate name displayed ($info->{'alt_name'})");
      }
    } else {
      unlike($output, qr/\Q$info->{'name'}\E/, "$line: Allergy $info->{'name'} is displaying but is inactive");
    }
  }
}

sub cleanup {
  if ($DB) {
    $DB->execute('DELETE FROM ibex..hst WHERE ibex=?',       $IBEX_HST);
    $DB->execute('DELETE FROM ibex..pat WHERE ibex=?',       $IBEX);
    $DB->execute('DELETE FROM ibex..alg_audit WHERE ibex=?', $IBEX);
    $DB->execute('DELETE FROM rx WHERE site=? AND ibex=?',   $SITE, $IBEX);
    
    foreach my $tbl (keys %inserts) {
      foreach my $entry (@{$inserts{$tbl}}) {
        $DB->execute("DELETE FROM $tbl WHERE ibex=? AND name=?", @{$entry}{'ibex','name'});
      }
    }
  }
  
  if ($hst_chart_file && @hst_chart_lines) {
    open my $c, '>', $hst_chart_file;
    print $c @hst_chart_lines;
    close $c;
  }
}

sub get_alg_entries {
  my ($ibex, $type) = @_;

  my %alg;
  while (my $res = $DB->select_rows('SELECT * FROM alg WHERE ibex=? AND type=?', $ibex, $type)) {
    $alg{$res->{'name'}} = {
      'name'         => IBEX::Escape::html_escape($res->{'name'}),
      'status'       => $res->{'status'},
      'actionstatus' => $res->{'actionstatus'},
      'show_from'    => ($res->{'parent_name'} && lc $res->{'parent_name'} ne lc $res->{'name'}),
      'from'         => IBEX::Escape::html_escape($res->{'parent_name'}),
      'alt_name'     => IBEX::Escape::html_escape($res->{'alt_name'}),
      'multi'        => ($res->{'multi'} eq 'Y'),
    };

    my ( $dname, $cmt ) = ( split / -- /, $res->{'cmt'}, 2 );
    my $entered_cmt;
    unless (  $dname =~ /^Entered (?:brand|class|category):.+$/ ) {
      if ( $_->{'entered_name'} && $_->{'entered_name'} ne $_->{'name'} ) {
        $entered_cmt  = 'Entered ';
        $entered_cmt .= $_->{'alg_drug_id'} ? 'brand' : $_->{'cat'} ? 'category' : 'class';
        $entered_cmt .= ': ' . $_->{'entered_name'};
      }
    }
    if ($entered_cmt) {
      $alg{$res->{'name'}}->{'entered'} = IBEX::Escape::html_escape($entered_cmt);
    }
    if ($res->{'cmt'} =~ /\S/) {
      $alg{$res->{'name'}}->{'cmt'} = IBEX::Escape::html_escape($entered_cmt);
    }
  }

  return \%alg;
}

sub insert_test_data {
  my $tbl = shift;

  %inserts = (
    'alg' => [
      {
        'ibex'         => $IBEX,
        'class'        => '18',
        'cat'          => '38',
        'drug'         => 'd00170',
        'usrchg'       => '0',
        'usr'          => '0',
        'dateadd'      => $DATE,
        'datechg'      => '',
        'status'       => 'A',
        'site'         => $SITE,
        'name'         => 'Aspirin',
        'type'         => IBEX::AlgMed::ALLERGIES(),
        'cmt'          => '',
        'multi'        => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'dose'         => '',
        'taken'        => '',
        'recstat'      => '',
        'recnotes'     => '',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      },
        {
        'ibex'         => $IBEX,
        'class'        => '1',
        'cat'          => '3',
        'drug'         => '0',
        'usrchg'       => '0',
        'usr'          => '0',
        'dateadd'      => $DATE,
        'datechg'      => '',
        'status'       => 'A',
        'site'         => $SITE,
        'name'         => 'Penicillins',
        'type'         => IBEX::AlgMed::ALLERGIES(),
        'cmt'          => '',
        'multi'        => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'dose'         => '',
        'taken'        => '',
        'recstat'      => '',
        'recnotes'     => '',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'ibex'         => $IBEX,
        'class'        => '19',
        'cat'          => '39',
        'drug'         => 'ft',
        'usrchg'       => '0',
        'usr'          => '0',
        'dateadd'      => $DATE,
        'datechg'      => '',
        'status'       => 'A',
        'site'         => $SITE,
        'name'         => 'Aspirin!',
        'type'         => IBEX::AlgMed::ALLERGIES(),
        'cmt'          => '',
        'multi'        => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'dose'         => '',
        'taken'        => '',
        'recstat'      => '',
        'recnotes'     => '',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      },
      {
        'ibex'         => $IBEX,
        'class'        => '160',
        'cat'          => '220',
        'drug'         => 'd04299',
        'usrchg'       => '0',
        'usr'          => '0',
        'dateadd'      => $DATE,
        'datechg'      => '',
        'status'       => 'A',
        'site'         => $SITE,
        'name'         => 'Viagra',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'cmt'          => '',
        'multi'        => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'dose'         => '',
        'taken'        => '',
        'recstat'      => '',
        'recnotes'     => '',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      },
      {
        'ibex'         => $IBEX,
        'class'        => '161',
        'cat'          => '221',
        'drug'         => 'ft',
        'usrchg'       => '0',
        'usr'          => '0',
        'dateadd'      => $DATE,
        'datechg'      => '',
        'status'       => 'A',
        'site'         => $SITE,
        'name'         => 'V!agra!',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'cmt'          => '',
        'multi'        => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'dose'         => '',
        'taken'        => '',
        'recstat'      => '',
        'recnotes'     => '',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'drug' => 'd00128',
        'usrchg' => '1',
        'name' => '1 Hour Cold',
        'entered_name' => '5 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX_HST,
        'alg_drug_id' => '10',
        'site' => $SITE,
      },
      {
        'drug' => 'd00119',
        'usrchg' => '1',
        'parent_name' => '12 Hour Cold',
        'name' => '12 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '2',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00120',
        'usrchg' => '1',
        'parent_name' => 'Cold Meds',
        'name' => '13 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00121',
        'usrchg' => '1',
        'parent_name' => '0',
        'name' => '14 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00122',
        'usrchg' => '1',
        'name' => '15 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'cmt' => 'Entered brand: Nyquil -- Cold Meds',
        'site' => $SITE,
      },
      {
        'drug' => 'd00123',
        'usrchg' => '1',
        'name' => '16 Hour Cold',
        'entered_name' => '0',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00124',
        'usrchg' => '1',
        'name' => '17 Hour Cold',
        'entered_name' => 'Zyquil',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00125',
        'usrchg' => '1',
        'name' => '18 Hour Cold',
        'entered_name' => '18 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00126',
        'usrchg' => '1',
        'name' => '19 Hour Cold',
        'entered_name' => '17 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'alg_drug_id' => '10',
        'site' => $SITE,
      },
      {
        'drug' => 'd00129',
        'usrchg' => '1',
        'name' => '2 Hour Cold',
        'entered_name' => '6 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '0',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '0',
        'usr' => '1',
        'ibex' => $IBEX_HST,
        'site' => $SITE,
      },
      {
        'drug' => 'd00127',
        'usrchg' => '1',
        'name' => '20 Hour Cold',
        'entered_name' => '24 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '0',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '0',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00130',
        'usrchg' => '1',
        'parent_name' => '7 Hour Cold',
        'name' => '3 Hour Cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '2',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX_HST,
        'site' => $SITE,
      },
      {
        'drug' => 'd00170',
        'usrchg' => '1',
        'name' => 'Aspirin',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '18',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '38',
        'usr' => '1',
        'severity' => 'ALGSEV0125',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd03359',
        'usrchg' => '1',
        'name' => 'Cough & Cold',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::INACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => IBEX::AlgMed::FREE_TEXT(),
        'usrchg' => '1',
        'name' => 'Grass',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'cmt' => 'my comment',
        'site' => $SITE,
      },
      {
        'drug' => 'd00118',
        'usrchg' => '1',
        'name' => 'Half day cold',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'alt_name' => 'Half day shizzle',
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'reaction' => 'ALGRXN0123',
        'drug' => 'd00103',
        'usrchg' => '1',
        'name' => 'Ketoconazole',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'class' => '20',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '41',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => IBEX::AlgMed::FREE_TEXT(),
        'usrchg' => '1',
        'name' => 'Latex',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'status' => IBEX::AlgMed::INACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00116',
        'usrchg' => '1',
        'name' => 'Penicillin',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::ALLERGIES(),
        'source' => 'ALGSRC0101',
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00170',
        'usrchg' => '1',
        'name' => 'Aspirin',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'class' => '18',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '38',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'taken' => 'Noonish',
        'drug' => 'd03359',
        'usrchg' => '1',
        'name' => 'Cough & Cold',
        'actionstatus' => '',
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::INACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'multi' => 'N',
      },
      {
        'drug' => IBEX::AlgMed::FREE_TEXT(),
        'usrchg' => '1',
        'name' => 'Grass',
        'actionstatus' => '',
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'multi' => 'N',
      },
      {
        'drug' => 'd00103',
        'usrchg' => '1',
        'name' => 'Ketoconazole',
        'actionstatus' => '',
        'class' => '20',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '41',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'taken' => 'Yesterday',
        'drug' => IBEX::AlgMed::FREE_TEXT(),
        'usrchg' => '1',
        'name' => 'Latex',
        'actionstatus' => '',
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::INACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'multi' => 'Y',
      },
      {
        'drug' => 'd00116',
        'usrchg' => '1',
        'name' => 'Penicillin',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '3',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00216',
        'usrchg' => '1',
        'name' => 'Multi Pen',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'multi' => 'Y',
      },
      {
        'drug' => 'd00217',
        'usrchg' => '1',
        'name' => 'Some drug',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'alt_name' => 'Alternate CM Name',
      },
      {
        'drug' => 'd00218',
        'usrchg' => '1',
        'name' => 'Some other drug',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'ibex' => $IBEX,
        'site' => $SITE,
        'cmt' => 'Entered class: Narcotics -- Drug seeker',
      },
      {
        'drug' => 'd00219',
        'usrchg' => '1',
        'name' => 'Milk',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'entered_name' => 'Lactose Liquid',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00221',
        'usrchg' => '1',
        'name' => 'Milk 2',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'entered_name' => 0,
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00223',
        'usrchg' => '1',
        'name' => 'Milk 3',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'entered_name' => 'Milk 3',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00224',
        'usrchg' => '1',
        'name' => 'Milk 4',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '0',
        'usr' => '1',
        'entered_name' => 'Lactose 4',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => 'd00219',
        'usrchg' => '1',
        'name' => 'Orange Juice',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '5',
        'usr' => '1',
        'entered_name' => 'Vitamin C',
        'alg_drug_id'  => '123',
        'ibex' => $IBEX,
        'site' => $SITE,
      },
      {
        'drug' => IBEX::AlgMed::FREE_TEXT(),
        'usrchg' => '1',
        'name' => 'Nonmed, no recon',
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
        'class' => '1',
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'status' => IBEX::AlgMed::ACTIVE(),
        'cat' => '6',
        'usr' => '2',
        'ibex' => $IBEX,
        'site' => $SITE,
        'nonmed' => 'Y',
      },
    ]
  );

  foreach my $entry (@{$inserts{$tbl}}) {
    foreach my $not_null ('dateadd', 'datechg') {
      $entry->{$not_null} = ' ' unless exists $entry->{$not_null};
    }
    table_insert($tbl, $entry);
  }
}
