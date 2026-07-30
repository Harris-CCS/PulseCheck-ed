use strict;

use Test::More qw/no_plan/;

BEGIN { 
  use_ok('IBEX::SuperSearch');
  use_ok('JSON');
  use_ok('TestMethods');
  use_ok('Test::Exception');
}

my $name = 'testing_name';
my $value = 'Foo!';
my $class = 'pcp_search';

my %params = ('name' => $name);

dies_ok(sub { IBEX::SuperSearch->new() }, 'new() dies without params');

my $placeholder = 'Default Value';
my $search = test_object('IBEX::SuperSearch', {'name' => $name, 'placeholder' => $placeholder});
my $display = $search->get_display();
like($display, qr/\Qvalue="$placeholder"/i, "Placeholder used as value when no value provided");
like($display, qr/\Qplaceholder="$placeholder"/i, "Placeholder set for input element");
like($display, qr/\Qclass="placeholder_text"/i, "'placeholder_text' class set for input element");

$search = test_object('IBEX::SuperSearch', {'name' => $name, 'placeholder' => $placeholder, 'value' => $value});
$display = $search->get_display();
like($display, qr/\Qvalue="$value"/i, "Value set for input element when provided");
like($display, qr/\Qplaceholder="$placeholder"/i, "Placeholder set for input element");
unlike($display, qr/\Qclass="placeholder_text"/i, "'placeholder_text' class not set for input element when using supplied value");

$search = test_object('IBEX::SuperSearch', {'name' => $name, 'placeholder' => $placeholder, 'class' => $class});
$display = $search->get_display();
like($display, qr/\Qclass="$class placeholder_text"/i, "'placeholder_text' class added to supplied class");

$search = test_object('IBEX::SuperSearch', \%params);
like($search->{'id'}, qr/^$params{'name'}.+/, 'name starts off the id when id is not supplied');
check_html($search->get_display(), 'get_display() is valid html with only name');

## test adding the <input> attributes
foreach my $input_attr (qw(id value)) {
  $params{$input_attr} = 'testing_' . $input_attr;
  ok($search = IBEX::SuperSearch->new(\%params), "new() works with $input_attr set");
  is($search->{$input_attr}, $params{$input_attr}, "$input_attr was properly set when supplied");  
}

foreach my $numeric_input_attr (qw(size maxlength)) {
  $params{$numeric_input_attr} = scalar keys %params;
  ok($search = IBEX::SuperSearch->new(\%params), "new() works with $numeric_input_attr set");
  is($search->{$numeric_input_attr}, $params{$numeric_input_attr}, "$numeric_input_attr was properly set when supplied");  
}

## Test boolean results
check_for_false('');
check_for_false(0);
check_for_false(undef);
my $undefined_var;
check_for_false($undefined_var);

check_for_true(1);
check_for_true('a');
check_for_true(1 == 1);

foreach my $ref_type (keys %{IBEX::SuperSearch::REF_TYPES()}) {
  foreach my $js_param (keys %{IBEX::SuperSearch::MAPPED_PARAMS()}) {
    foreach my $fake_param (get_fake_param_data($js_param, $ref_type)) {
      my %params_copy = %params;
      $params_copy{$js_param} = $fake_param;
      
      ## If we're trying to pass a hash or array when we shouldn't or we should pass a hash or array and we aren't, make sure new() dies
      if ($ref_type ne IBEX::SuperSearch::MAPPED_PARAMS()->{$js_param}->{'type'} && (
            ($ref_type eq IBEX::SuperSearch::HASH() || IBEX::SuperSearch::MAPPED_PARAMS()->{$js_param}->{'type'} eq IBEX::SuperSearch::HASH() ||
             $ref_type eq IBEX::SuperSearch::ARRAY() || IBEX::SuperSearch::MAPPED_PARAMS()->{$js_param}->{'type'} eq IBEX::SuperSearch::ARRAY()
            )
          )
      ) {
        dies_ok(sub { IBEX::SuperSearch->new(\%params_copy) }, "new() dies with $js_param as a $ref_type");
      }
      else {
        lives_ok(sub { $search = IBEX::SuperSearch->new(\%params_copy) }, "new() doesn't die with $js_param as $ref_type");
        check_html($search->get_display(), "get_display() is valid html with $js_param as a $ref_type");
        my $stored_param = IBEX::SuperSearch::MAPPED_PARAMS()->{$js_param}->{'type'} eq IBEX::SuperSearch::BOOLEAN() ? $search->_convert_to_bool($fake_param) : $fake_param;
        is_deeply($search->{'_params'}->{IBEX::SuperSearch::MAPPED_PARAMS()->{$js_param}->{'map'}}, $stored_param, "$js_param => $fake_param was stored properly");
      }
    }
  }
}

my $bad_js_param = 'bad_js_param';
$search->_map_param($bad_js_param, "it shouldn't work at all");
ok(!exists $search->{'_params'}->{$bad_js_param}, 'A js param that does not exist in MAPPED_PARAMS does not get set');

sub check_for_false {
  my $val = shift;
  
  ## use is_deeply because JSON::false() is an object
  is_deeply(IBEX::SuperSearch::_convert_to_bool($val), JSON::false(), "[$val] returns false");
}

sub check_for_true {
  my $val = shift;
  
  ## use is_deeply because JSON::true() is an object
  is_deeply(IBEX::SuperSearch::_convert_to_bool($val), JSON::true(), "[$val] returns true");
}

sub get_fake_param_data {
  my $param = shift;
  my $param_type = shift;
  
  my @fake_params;
  if ($param_type eq IBEX::SuperSearch::SCALAR()) {
    push @fake_params, $param . '_fake'; 
  }
  elsif ($param_type eq IBEX::SuperSearch::HASH()) {
    push @fake_params, {$param => 'fake'}; 
  }
  elsif ($param_type eq IBEX::SuperSearch::BOOLEAN()) {
    push @fake_params, 0, 'treat_as_true';
  }
  elsif ($param_type eq IBEX::SuperSearch::ARRAY()) {
    push @fake_params, [$param], 
  }
  return @fake_params;
}