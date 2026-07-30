# Automated tests for the IBEX::Demographic module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Demographics');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Patient');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

# globals
my $DB = IBEX::DB->allocate();
my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();
my $TYPE = 'R';
my $DESCS;
my $demos = get_demo_codes($SITE, $DB);

### Test set_demographics_by_type() and get_demographics_by_type()
#     test error cases of get_demographics_by_type()
is(IBEX::Demographics::get_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>$SITE,
                                                 'type'=>'nonsense',
                                                 'db'  =>$DB,
                                                 'triaged'=>'Y'}),undef,'Bad type field');
is(IBEX::Demographics::get_demographics_by_type({'ibex'=>'012345678901234',
                                                 'site'=>$SITE,
                                                 'type'=>$TYPE,
                                                 'db'  =>$DB,
                                                 'triaged'=>'Y'}),undef,'Bad ibex field');
is(IBEX::Demographics::get_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>'',
                                                 'type'=>$TYPE,
                                                 'db'  =>$DB,
                                                 'triaged'=>'Y'}),undef,'Bad site field');

#     test error cases of set_demographics_by_type()
is(IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>$SITE,
                                                 'type'=>'ABC',
                                                 'db'  =>$DB},
                                                {'id'=>[],
                                                 'triaged'=>'Y'}),
                                                 undef,
                                                 'Bad type field');
is(IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>'',
                                                 'type'=>$TYPE},
                                                {'id'=>{},
                                                 'ibex'=>'',
                                                 'triaged'=>'',
                                                 'delete'=>1}),
                                                 undef,
                                                 'Bad site field');

                                                      
#     test success cases
my $ids = get_random_vals($demos->{$TYPE});
ok(!IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                  'site'=>$SITE,
                                                  'type'=>$TYPE,
                                                  'db'  =>$DB},
                                                  {}),
                                                  'Called set_demographics_by_type() for invalid insert');
is_deeply([],get_data_from_db($IBEX,$SITE,$TYPE,'Y',$DB),'Verified that the invalid set/insert does nothing');

ok(!IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                  'site'=>$SITE,
                                                  'type'=>$TYPE,
                                                  'db'  =>$DB},
                                                  {'id'=>$ids,
                                                  'triaged'=>'Y'}),
                                                  'Called set_demographics_by_type() for valid insert');
is_deeply($ids,get_data_from_db($IBEX,$SITE,$TYPE,'Y',$DB),'Verified that the set/insert matches the db');

my $res = IBEX::Demographics::get_demographics_by_type({'ibex'=>$IBEX,
                                                        'site'=>$SITE,
                                                        'type'=>$TYPE,
                                                        'db'  =>$DB,
                                                        'triaged'=>'Y'});
my @temp = sort @{$res};
is_deeply($ids,\@temp, 'Called get_demographics_by_type() for valid select');
my %data = ('ibex'=>$IBEX,'site'=>$SITE,'type'=>$TYPE,'triaged'=>'Y');
my $res = IBEX::Demographics::get_demographics_by_type(%data);
my @temp = sort @{$res};
is_deeply($ids,\@temp, 'Called get_demographics_by_type() using hash');

ok(!IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                  'site'=>$SITE,
                                                  'type'=>$TYPE,
                                                  'triaged'=>'Y'},
                                                  {'delete'=>1}),
                                                  "Called set_demographics_by_type() for valid delete");
is_deeply([],get_data_from_db($IBEX,$SITE,$TYPE,'Y',$DB),'Verified that the set/delete matches the db');

$ids = get_random_vals($demos->{$TYPE});
my $acct_num = '123456';
ok(!IBEX::Demographics::set_demographics_by_type({'ibex'=>$acct_num,
                                                  'site'=>$SITE,
                                                  'type'=>$TYPE,
                                                  'db'  =>$DB},
                                                  {'id'=>$ids,
                                                  'triaged'=>'N'}),
                                                  'Called set_demographics_by_type() for valid insert');
is_deeply($ids,get_data_from_db($acct_num,$SITE,$TYPE,'N',$DB),'Verified that the set/insert matches the db');
ok(!IBEX::Demographics::set_demographics_by_type({'ibex'=>$acct_num,
                                                  'site'=>$SITE,
                                                  'type'=>$TYPE,
                                                  'db'  =>$DB,
                                                  'triaged'=>'N'},
                                                  {'ibex'=>$IBEX,
                                                  'triaged'=>'Y'}),
                                                  'Called set_demographics_by_type() for valid insert');
is_deeply($ids,get_data_from_db($IBEX,$SITE,$TYPE,'Y',$DB),'Verified that the set/update matches the db');
is_deeply([],get_data_from_db($acct_num,$SITE,$TYPE,'N',$DB),'Verified that the set/update matches the db');
is(IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>$SITE,
                                                 'type'=>$TYPE,
                                                 'db'  =>$DB},
                                                {'id'=>$ids}),
                                                 undef,
                                                 'Called set_demographics_by_type() with duplicate data');
is(IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>$SITE,
                                                 'type'=>$TYPE,
                                                 'db'  =>$DB},
                                                {'id'=>[]}),
                                                 undef,
                                                 'Called set_demographics_by_type() with duplicate data');
is_deeply([],get_data_from_db($IBEX,$SITE,$TYPE,'Y',$DB),'Verified that the set matches the db');
is(IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX,
                                                 'site'=>$SITE,
                                                 'type'=>$TYPE,
                                                 'db'  =>$DB},
                                                {'id'=>$ids}),
                                                 undef,
                                                 'Called set_demographics_by_type() with valid data');

### Test prep_on_data_change()
my $descripts = get_random_vals($DESCS->{$TYPE});
my $old_data = {IBEX::Patient::RACE() => $descripts};
my $new_data = {IBEX::Patient::RACE() => $descripts};
my %old = %{$old_data};
my %new = %{$new_data};
IBEX::Demographics::prep_on_data_change($old_data, $new_data);
is($old_data->{IBEX::Patient::RACE()},(join ',',sort @{$descripts}), 'old data matches');
is_deeply($new_data->{IBEX::Patient::RACE()},[sort @{$descripts}], 'new data matches');
my $pat = IBEX::Patient->new({'site'=>$SITE,'idb'=>$DB});
$pat->ibex($IBEX);
$pat->demo($IBEX);
$res = IBEX::Demographics::get_demographics_by_type(('ibex'=>$IBEX,
                                                     'site'=>$SITE,
                                                     'type'=>$TYPE));
%{$old_data} = %old;
%{$new_data} = %new;
IBEX::Demographics::prep_on_data_change($old_data, $new_data, $pat);
is($old_data->{IBEX::Patient::RACE()},(join ',',sort @{$res}), 'old data matches');
is_deeply($new_data->{IBEX::Patient::RACE()},[sort @{$descripts}], 'new data matches');
$new_data->{IBEX::Patient::RACE()} = [];
IBEX::Demographics::prep_on_data_change($old_data, $new_data, $pat);
is_deeply($new_data->{IBEX::Patient::RACE()},[], 'new data matches');
$new_data->{IBEX::Patient::RACE()} = '';
IBEX::Demographics::prep_on_data_change($old_data, $new_data, 1);
is($new_data->{IBEX::Patient::RACE()},'', 'new data matches');

sub get_demo_codes {
  my $site = shift;
  my $db   = shift;

  my $demos;
  while (my $res = $db->select_rows(
                     'SELECT id,type,name FROM idx WHERE site=? AND status=?',
                     $site, 'A') ) {
    push @{$demos->{$res->{'type'}}}, $res->{'id'};
    push @{$DESCS->{$res->{'type'}}}, $res->{'name'};
  }

  unless ( $demos->{$TYPE} ) {
    while (<DATA>) {
      $_ =~ /^(\S+)\s(\S+)\s(\S+)$/;
      my $type = $1;
      my $id = $2;
      my $desc = $3;
      my $sql = 'INSERT INTO idx (type,site,id,status,name) VALUES (?,?,?,?,?)';
      $db->execute($sql,$type,$site,$id,'A',$desc);
      push @{$demos->{$type}}, $id;
      push @{$DESCS->{$type}}, $desc
    } 
  }
  return $demos;
}

sub get_data_from_db {
  my $ibex = shift;
  my $site = shift;
  my $type = shift;
  my $triaged = shift;
  my $db = shift;

  my @ids;
  while (my $res = $db->select_rows(
                     'SELECT id FROM demographics WHERE type=? AND site=? AND ibex=? AND triaged=? ORDER BY id',
                     $type, $site, $ibex, $triaged) ) {
    push @ids, $res->{'id'};
  }

  return \@ids;    
}

sub get_random_vals {
  my $arr  = shift;
  my $size = shift;

  my $count;
  if ( $size && $size <= @{$arr} ) {
    $count = $size;
  } else {
    $count = int(rand(@{$arr})) + 1;
  }
  my (%vals, $cnt, @ret);
  while ($cnt < $count) {
    my $val = int(rand(@{$arr}));
    next if ($vals{$val});
    $vals{$val} = 1;
    $cnt++;
    push @ret, $arr->[$val];
  }
  @ret = sort @ret;
  return \@ret;
}

sub cleanup {
    $DB->execute('DELETE FROM demographics WHERE site=?', $SITE);
}

__DATA__
R A Asian
R B AfricanAmerican/Black
R C Caucasian/White
R H Hispanic
R M Martian
R U Unknown