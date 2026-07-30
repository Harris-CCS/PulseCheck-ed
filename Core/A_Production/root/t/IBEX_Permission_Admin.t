use strict;

use Test::More qw/no_plan/;
use TestMethods;

my $site = 255;
my $idb = IBEX::DB->create();

BEGIN {
        use_ok('IBEX::DB');
        use_ok('IBEX::OrgOptions::Admin');
        use_ok('IBEX::Permission');
        use_ok('IBEX::Permission::Admin');
      }

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

ok(
    my $obj = IBEX::Permission::Admin->new(),
    'can create object IBEX::Permission::Admin'
);

isa_ok( $obj, 'IBEX::Permission::Admin', 'object $obj' );
can_ok(
    $obj,                              '_get_perms_by_lbl',
    'get_administration_perms_by_lbl', 'get_all_permissions_by_idx',
    'get_operation_perms_by_lbl',      'get_reports_perms_by_lbl',
    'set_perm',                        'update_user_db'
);

is_deeply($obj,
          IBEX::Permission::Admin->new(IBEX::Permission::DEFAULT_PERM_GRID()),
          'No param to new returns default grid');

my $res = $idb->select_row("select top 1 num, grid from drs where site = $site");
my $user = $res->{'num'};
my $orig_grid = $res->{'grid'};

my $org = $idb->select_row("select * from org where site = $site");##migh as well get everything from org

# And now to test the methods/subroutines.
ok( $obj->_get_perms_by_lbl('' => ''), 'can call $obj->_get_perms_by_lbl()' );

ok( $obj->get_all_permissions_by_idx(),
    'can call $obj->get_all_permissions_by_idx() without params' );

ok(
    $obj->get_administration_perms_by_lbl($org),
    'can call $obj->get_administration_perms_by_lbl()'
);

my $valid_org_opts = IBEX::OrgOptions::Admin::VALID_OPTS();

##Let's check the perms with all the org.opts values!
foreach my $nct_opt ('Y', 'N') {
  $org->{'nct'} = $nct_opt;

  foreach my $max_dept (1, 20) {
    $org->{'maxdepts'} = $max_dept;
    foreach my $opt (keys %{$valid_org_opts}) {
      my $opts = ref $valid_org_opts->{$opt} eq ref [] ? $valid_org_opts->{$opt} :
                     [@{$valid_org_opts->{$opt}->{'ternary'}->[0]}, @{$valid_org_opts->{$opt}->{'ternary'}->[1]}];
      foreach my $opt_value (@{$opts}) {
        substr($org->{'opts'}, $opt, 1, $opt_value->{'value'});

        my %administration_oo = $obj->get_administration_perms_by_lbl($org);
        my %administration_non_oo = IBEX::Permission::Admin::get_administration_perms_by_lbl($org);
        my %administration_perms = $obj->_get_perms_by_lbl(%administration_non_oo);

        ok(should_not_show(\%administration_oo,
                           \%administration_perms),
                           "OO get_operation_perms_by_lbl works the same as non-OO with org.opt $opt and value $opt_value->{'value'}");

        ok(
            $obj->get_operation_perms_by_lbl($org),
            'can call $obj->get_operation_perms_by_lbl()'
        );

        foreach my $gotmeds ('Y', 'N') {
          $org->{'gotmeds'} = $gotmeds;
          my %operation_oo = $obj->get_operation_perms_by_lbl($org);
          my %operation_non_oo = IBEX::Permission::Admin::get_operation_perms_by_lbl($org);
          my %operation_perms = $obj->_get_perms_by_lbl(%operation_non_oo);
  
          ok(should_not_show(\%operation_oo,
                              \%operation_perms),
                              "OO get_operation_perms_by_lbl works the same as non-OO with org.opt $opt and value $opt_value->{'value'}");
        }

        ok(
            $obj->get_reports_perms_by_lbl($org),
            'can call $obj->get_reports_perms_by_lbl()'
        );

        my %report_oo = $obj->get_reports_perms_by_lbl($org);
        my %report_non_oo = IBEX::Permission::Admin::get_reports_perms_by_lbl($org);
        my %report_perms = $obj->_get_perms_by_lbl(%report_non_oo);

        ok(should_not_show(\%report_oo,
                           \%report_perms),
                           "OO get_reports_perms_by_lbl works the same as non-OO with org.opt $opt and value $opt_value->{'value'}");
      }
    }
  }
}

ok( !$obj->set_perm( '', '' ), 'can call $obj->set_perm()' );

my $perm_package = 'IBEX::Permission';

foreach my $perm_idx (map { $perm_package->$_ } TestMethods::get_package_constants($perm_package)) {
  next unless $perm_idx =~ /^\d+$/ && $perm_idx != IBEX::Permission::PERM_GRID_SIZE();

  foreach my $rwx (IBEX::Permission::READ_PERM(), IBEX::Permission::WRITE_PERM(), IBEX::Permission::EXCLUDE_PERM()) {
    ok($obj->set_perm($perm_idx, $rwx), "Can set $perm_idx with value $rwx");
  }
  ok(!$obj->set_perm($perm_idx, 'fake and wrong perm value'), "Cannot set $perm_idx with value fake perm value");
}

ok(! $obj->update_user_db( '', '', '' ), 'update_user_db() fails with no params' );
ok(! $obj->update_user_db( $idb, '', '' ), 'update_user_db() fails with no user params' );
ok(! $obj->update_user_db( $idb, $user, '' ), 'update_user_db() fails with no update user' );
ok(! $obj->update_user_db( $idb, $user, $org ), 'update_user_db() fails with what a non-digit user' );
ok( $obj->update_user_db( $idb, $user, $user ), 'update_user_db() does an update' );

##restore the drs.grid to what it was
sub cleanup {
  if ($idb && $orig_grid) {
    $idb->execute('update drs set grid = ? where num = ?', $orig_grid, $user);
  }
}

sub should_not_show {
  my $oo_perms = shift;
  my $non_oo_perms = shift;

  foreach (keys %{$oo_perms}) {
    if ($oo_perms->{$_}->{'value'} eq IBEX::Permission::Admin::HIDDEN()) {
      if (exists $non_oo_perms->{$_}) {
        diag("$_ exists in the package call when it is hidden in the method call");
        return;
      }
    }
    elsif (! exists $non_oo_perms->{$_}) {##the key is missing, which is bad
      diag("missing $_ from the package call");
      return;
    }
  }
  return 1;
}