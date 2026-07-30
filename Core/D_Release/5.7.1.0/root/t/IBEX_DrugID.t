# Automated tests for IBEX::DrugID
use strict;

use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::DB');
use_ok('IBEX::DrugID');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use constant {
  TEST_LIMIT => 100,
};

my $db = IBEX::DB->create();
my $cnt = $db->select_row('SELECT COUNT(*) AS cnt FROM multum..fdb_ndcdnum')->{'cnt'};

# Test constructor
my $drugId = IBEX::DrugID->new();
if ($cnt) {
  isa_ok($drugId, 'IBEX::DrugID', 'Got IBEX::DrugID object from constructor');
} else {
  is($drugId, undef, 'Got undef back from constructor');
  diag("multum..fdb_ndcdnum table is empty. Cannot continue.");
  exit;
}

# Test dnum_hicl
is($drugId->dnum_hicl('abc123'), IBEX::DrugID::NONE_FOUND(), 'Got expected NONE_FOUND response from bad dnum (substring)');
like($drugId->get_last_error(), qr/.+ is not a Multum drug_id/i, 'Error message set');

is($drugId->dnum_hicl('d1'), IBEX::DrugID::NONE_FOUND(), 'Got expected NONE_FOUND response from bad dnum (length)');
like($drugId->get_last_error(), qr/.+ is not a Multum drug_id/i, 'Error message set');

my ($cnt, %dnums);
my $sql = 'SELECT DISTINCT multum_dnum, fdb_hicl FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY multum_dnum, fdb_hicl';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$dnums{$res->{'multum_dnum'}}}, $res->{'fdb_hicl'}); 
  last if (++$cnt > TEST_LIMIT);
}
test_mapping('dnum_hicl', \%dnums);

# Test gcn_multum
my ($cnt, %gcns);
my $sql = 'SELECT DISTINCT fdb_gcn, multum_multum FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY fdb_gcn, multum_multum';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$gcns{$res->{'fdb_gcn'}}}, $res->{'multum_multum'}); 
  last if (++$cnt > TEST_LIMIT);
}
test_mapping('gcn_multum', \%gcns);

# Test hicl_dnum
my ($cnt, %hicls);
my $sql = 'SELECT DISTINCT fdb_hicl, multum_dnum FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY fdb_hicl, multum_dnum';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$hicls{$res->{'fdb_hicl'}}}, $res->{'multum_dnum'});
  last if (++$cnt > TEST_LIMIT); 
}
$cnt = 0;
$sql = 'SELECT DISTINCT fdb_hicl, multum_dnum FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY fdb_hicl DESC, multum_dnum';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$hicls{$res->{'fdb_hicl'}}}, $res->{'multum_dnum'});
  last if (++$cnt > TEST_LIMIT); 
}
test_mapping('hicl_dnum', \%hicls);

# Test multum_gcn
is($drugId->multum_gcn(0), IBEX::DrugID::NONE_FOUND(), 'Got expected NONE_FOUND response from bad multum number');
my ($cnt, %multums);
my $sql = 'SELECT DISTINCT multum_multum, fdb_gcn FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY multum_multum, fdb_gcn';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$multums{$res->{'multum_multum'}}}, $res->{'fdb_gcn'});
  last if (++$cnt > TEST_LIMIT);
}
test_mapping('multum_gcn', \%multums);

# Test ndc_gcn
my ($cnt, %ndcs);
my $sql = 'SELECT DISTINCT ndc, fdb_gcn FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY ndc, fdb_gcn';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$ndcs{$res->{'ndc'}}}, $res->{'fdb_gcn'});
  last if (++$cnt > TEST_LIMIT);
}
test_mapping('ndc_gcn', \%ndcs);

# Test ndc_hicl
my ($cnt, %ndcs);
my $sql = 'SELECT DISTINCT ndc, fdb_hicl FROM multum..fdb_ndcdnum WHERE multum_multum>? ORDER BY ndc, fdb_hicl';
while(my $res = $db->select_rows($sql, 0)) {
  push(@{$ndcs{$res->{'ndc'}}}, $res->{'fdb_hicl'});
  last if (++$cnt > TEST_LIMIT); 
}
test_mapping('ndc_hicl', \%ndcs);

sub cleanup {

}

sub test_mapping {
  my ($method, $data) = @_;
  
  foreach my $key (sort { lc $a cmp lc $b } keys %{$data}) {
    $drugId->{'error'} = undef;
    my $test_val = $key;
    $test_val =~ s/^0+// unless $method =~ /^ndc/;
    my $res = $drugId->$method($test_val);
    if (@{$data->{$key}} > 1) {
      is($res, IBEX::DrugID::NONE_FOUND(), $method . '(' . $test_val . ') - NONE_FOUND response for multiple mapping error');
      like($drugId->get_last_error(), qr/Multiple mappings found/i, 'Error message set');
    } else {
      is($res, $data->{$key}->[0], $method . '(' . $test_val . ') - Match');
    }
  }
  
  return;
}