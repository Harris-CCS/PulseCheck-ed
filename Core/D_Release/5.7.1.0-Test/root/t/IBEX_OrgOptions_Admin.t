use strict;

use Test::More qw/no_plan/;
use Test::Exception;

use TestMethods;

my $orgopt_package = 'IBEX::OrgOptions';
my $orgopt_admin_package = 'IBEX::OrgOptions::Admin';
my $site = 255;

BEGIN {
  use_ok('IBEX::OrgOptions::Admin');
  use_ok('IBEX::OrgOptions');
  use_ok('IBEX::DB');
}

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

##Skip the constants which are numbers but not org.opts indices
my %constants_with_numbers = ('BYPASS'         => 1,
                              'FIRST_LEVEL'    => 1,
                              'SECOND_LEVEL'   => 1,
                              'THIRD_LEVEL'    => 1,
                              'OPTS_GRID_SIZE' => 1,
                             );


my $db = IBEX::DB->create();
ok(my $orig_opts = $db->select_row("select opts from org where site = $site")->{'opts'}, "Got original org.opts for site $site");

my @OrgOption_constants = TestMethods::get_package_constants($orgopt_package);
my @opt_index = grep { $orgopt_package->$_ =~ /^\d{1,3}$/ && ! exists $constants_with_numbers{$_} } @OrgOption_constants;
my @multi_opt = grep { $orgopt_package->$_ =~ /^\w{4,254}$/ && ! exists $constants_with_numbers{$_} } @OrgOption_constants;

ok(
    my $obj = IBEX::OrgOptions::Admin->new(),
    'can create object IBEX::OrgOptions::Admin with no params'
);
isa_ok( $obj, 'IBEX::OrgOptions::Admin', 'object $obj' );
can_ok( $obj, '_check_valid_opt', 'save_options', 'set_option' );

ok(
    $obj = IBEX::OrgOptions::Admin->new(IBEX::OrgOptions::DEFAULT_OPTS_GRID),
    'can create object IBEX::OrgOptions::Admin with default grid'
);
isa_ok( $obj, 'IBEX::OrgOptions::Admin', 'object $obj' );
can_ok( $obj, '_check_valid_opt', 'save_options', 'set_option' );

my $opts = IBEX::OrgOptions->new(IBEX::OrgOptions::DEFAULT_OPTS_GRID());
ok($obj = IBEX::OrgOptions::Admin->new($opts), 'can create object IBEX::OrgOptions::Admin from IBEX::OrgOptions object');

foreach my $option (@opt_index) {
  ok(exists IBEX::OrgOptions::Admin::VALID_OPTS()->{$orgopt_package->$option}, "$option has valid options listed");

  my @check_options;
  my $valid_options = IBEX::OrgOptions::Admin::VALID_OPTS()->{$orgopt_package->$option};
  if (ref $valid_options eq ref []) {
    @check_options = @{$valid_options};
  }
  elsif (ref $valid_options eq ref {}) {
    push @check_options, @{$valid_options->{'ternary'}->[0]}, @{$valid_options->{'ternary'}->[1]};
  }

  foreach my $opt_value (@check_options) {
    ok($opt_value->{'value'} =~ /^\d+$/ ||
       (grep { $opt_value->{'value'} eq $orgopt_package->$_ } @OrgOption_constants),
       "$option has $orgopt_package constants or digits as values");
  }
}

# Test the multi-dropdown option constants
foreach my $option (@multi_opt) {
  ok(exists IBEX::OrgOptions::Admin::VALID_MULTI_OPTS()->{$orgopt_package->$option}, "$option has valid options listed");

  my @check_options;
  my $valid_options = IBEX::OrgOptions::Admin::VALID_MULTI_OPTS()->{$orgopt_package->$option};
  if (ref $valid_options eq ref []) {
    @check_options = @{$valid_options};
  }

  foreach my $opt_value (@check_options) {
    ok($opt_value->{'value'} =~ /^\d+$/ ||
       (grep { $opt_value->{'value'} == $orgopt_package->$_ } @OrgOption_constants),
       "$option has $orgopt_package constants or digits as values");
  }
}

ok( !$obj->set_option( '', '' ), 'cannot call $obj->set_option() with blank params' );

my $skip_check = '~';
my $ternary_idx = (grep { ref IBEX::OrgOptions::Admin::VALID_OPTS()->{$_} eq ref {} && exists IBEX::OrgOptions::Admin::VALID_OPTS()->{$_}->{'ternary'} } (0 .. IBEX::OrgOptions::OPTS_GRID_SIZE()))[0]; 
for (1 .. scalar keys %{IBEX::OrgOptions::Admin::VALID_OPTS()}) {
  foreach my $idx (
    int(rand(IBEX::OrgOptions::OPTS_GRID_SIZE())),
    int(rand(IBEX::OrgOptions::OPTS_GRID_SIZE())),
    $ternary_idx,
  ) {
    my (@check_vals, @check_options);
    if (exists IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}) {
      if (ref IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx} eq ref []) {
        @check_options = @{IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}};
        @check_vals = ($skip_check);
      }
      elsif (ref IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx} eq ref {}) {
        push @check_options, IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}->{'ternary'}->[0], IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}->{'ternary'}->[1];
        push @check_vals,
          IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}->{'check'},
          chr(ord(IBEX::OrgOptions::Admin::VALID_OPTS()->{$idx}->{'check'}) + 1);
      }
  
      my @all_opts = (map { ref $_ eq ref [] ? @{$_} : $_} @check_options);
      my $val_idx = int(rand(scalar @all_opts));
      my $value = $all_opts[$val_idx]->{'value'};
      ok( $obj->set_option( $idx, $value ), 'can call $obj->set_option() with valid params' );
      is( substr($obj->get_string(), $idx, 1), $value, "value properly set for index $idx with value $value" );
      ok( !$obj->set_option( $idx, '=' ), 'cannot call $obj->set_option() with invalid value' );
      is( substr($obj->get_string(), $idx, 1), $value, "value is still correct for index $idx with value $value" );
    }
    else {
      @check_vals = ($skip_check);
      my $value = IBEX::OrgOptions::YES();
      ok( !$obj->set_option( $idx, $value ), "cannot call $obj->set_option() on invalid index $idx" );
    }
    
    my $c;
    foreach my $check_val (@check_vals) {
      my $html = $obj->build_dropdown($idx, $check_val);
      check_html($html, 'build_dropdown() returns valid html');
      unless($check_val eq $skip_check) {
        my @options = @{$check_options[$c]};
        foreach(@options) {
          my $expected = qr/<option value=\'$_->{'value'}\'\s*(?: selected=\'selected\'\s*)?>\Q$_->{'description'}<\/option>\E/i;
          like($html, $expected, "Found expected option/value $_->{'description'}/$_->{'value'} in output");
          $html =~ s/$expected//;
        }
        $html =~ s/<select name=\'[^\']+\'>//i;
        $html =~ s/<\/select>//i;
        unlike($html, qr/\S/, 'Output contained no unexpected option/value pairs');
        $c++;
      }
    }
  }
}

foreach my $name ( sort { lc $a cmp lc $b } keys %{IBEX::OrgOptions::Admin::VALID_MULTI_OPTS()}, 'FOOBAR', '') {
  my $html = $obj->build_multi_dropdown($name);
  if (exists IBEX::OrgOptions::Admin::VALID_MULTI_OPTS()->{$name}) {
    like($html, qr/\S/, 'Got HTML back from build_multi_dropdown with valid option');
    check_html($html, 'build_multi_dropdown() returns valid html');
  } else {
    is($html, undef, 'Got undef return from build_multi_dropdown without valid option');
  }
  next unless $html =~ /\S/;
  foreach my $opt (@{IBEX::OrgOptions::Admin::VALID_MULTI_OPTS()->{$name}}) {
    my $position = $opt->{'value'};
    ok($obj->set_index($position, IBEX::OrgOptions::NO()), "Set option at position $position to no");
    my $html = $obj->build_multi_dropdown($name);
    unlike($html, qr/value="$position" selected/i, "Option at position $position is not selected in dropdown");
    ok($obj->set_index($position, IBEX::OrgOptions::YES()), "Set option at position $position to yes");
    my $html = $obj->build_multi_dropdown($name);
    like($html, qr/value="$position" selected/i, "Option at position $position is selected in dropdown");    
  }
}

ok( !$obj->save_options( '', '' ), 'cannot call $obj->save_options() with blank params' );
ok( !$obj->save_options( $site, $db ), 'cannot call $obj->save_options() with invalid params' );
ok( !$obj->save_options( $db, '' ), 'cannot call $obj->save_options() with invalid site' );
ok( !$obj->save_options( $db, 's' ), 'cannot call $obj->save_options() with invalid site' );
ok( !$obj->save_options( $db, 300 ), 'cannot call $obj->save_options() with invalid site' );
ok( $obj->save_options( '', $site ), 'can call $obj->save_options() without db' );
dies_ok( sub { $obj->save_options( 's', $site ) }, 'cannot call $obj->save_options() with invalid db' );
ok( $obj->save_options( $db, $site ), 'can call $obj->save_options()' );

sub cleanup {
  if ($db && $orig_opts) {
    $db->execute('update org set opts = ? where site = ?', $orig_opts, $site);
  }
}
