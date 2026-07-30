use Test::More 'no_plan';
use TestMethods;

require_ok('lib19.ibx');

## This test program is for checking all methods not
## directly tested by the other lib19 test programs
## which are:
##	lib19_currency.t
##	lib19_ibex_grid.t
##	lib19_ibex_grid_1-13370204.t
##	lib19_ibex_grid_cell_1-11272241.t
##
##	Written by: Brad Harum
##
##
##

@BASELINE_COLUMN_NAMES = qw(age_col decimal_col text_col1 text_col2 text_col3 LOS_col
	age_col2 text_num_col num_col date_col1 ibex decimal_col2 int_col
	);

ok($IBEX::GRID::CHAR eq 'T',"Ibex::Grid \$CHAR value set");
ok($IBEX::GRID::NUMERIC eq 'N',"Ibex::Grid \$NUMERIC value set");
ok($IBEX::GRID::CURRENCY eq 'CT',"Ibex::Grid \$CURRENCY value set");
ok($IBEX::GRID::DATE eq 'D',"Ibex::Grid \$DATE value set");
ok($IBEX::GRID::AGE eq 'A',"Ibex::Grid \$AGE value set");
ok($IBEX::GRID::HHMM eq 'HHMM',"Ibex::Grid \$HHMM value set");
ok($IBEX::GRID::COUNT eq 'C',"Ibex::Grid \$COUNT value set");
ok($IBEX::GRID::SUM eq 'S',"Ibex::Grid \$SUM value set");
ok($IBEX::GRID::AVERAGE eq 'A',"Ibex::Grid \$AVERAGE value set");
ok($IBEX::GRID::MEDIAN eq 'M',"Ibex::Grid \$MEDIAN value set");
ok($IBEX::GRID::MAX eq 'MX',"Ibex::Grid \$MAX value set");
ok($IBEX::GRID::MIN eq 'MN',"Ibex::Grid \$MIN value set");
ok($IBEX::GRID::MODE eq 'MD',"Ibex::Grid \$MODE value set");
ok($IBEX::GRID::FILTER =~ /filter\.gif/i,"Ibex::Grid \$FILTER value set");
ok($IBEX::GRID::FILTER_APPLY =~ /do_filter\.gif/i,"Ibex::Grid \$FILTER_APPLY value set");
ok($IBEX::GRID::SORT_ASC =~ /down\.gif/i,"Ibex::Grid \$SORT_ASC value set");
ok($IBEX::GRID::SORT_DESC =~ /up\.gif/i,"Ibex::Grid \$SORT_DESC value set");
ok($IBEX::GRID::AGE_UNITS{'D'} eq 'days',"Ibex::Grid \$AGE_UNITS{'D'} key value set");
ok($IBEX::GRID::AGE_UNITS{'W'} eq 'weeks',"Ibex::Grid \$AGE_UNITS{'W'} key value set");
ok($IBEX::GRID::AGE_UNITS{'M'} eq 'months',"Ibex::Grid \$AGE_UNITS{'M'} key value set");
ok($IBEX::GRID::AGE_UNITS{'Y'} eq 'years',"Ibex::Grid \$AGE_UNITS{'Y'} key value set");
ok($IBEX::GRID::AGE_UNITS{''} eq 'years',"Ibex::Grid \$AGE_UNITS{''} key value set");
ok($IBEX::GRID::AGE_UNITS{' '} eq 'years',"Ibex::Grid \$AGE_UNITS{' '} key value set");
my $obj = IBEX::GRID->new();

$obj->{'use_storable'} = 1;
ok(ref($obj),"IBEX::GRID new(), Object Set, object=$obj");
ok($obj->{'use_storable'},"IBEX::GRID, use_storable is set successful");

my $a = $obj->serialize();
ok($a =~ /ibex::grid/i,"IBEX::GRID, serialize() successful");
ok($obj->deserialize($a),"IBEX::GRID, deserialize() successful");
ok($obj->set_sqlquery('select'),"set_sqlquery(), method successful");
ok($obj->{'sql'} eq 'select',"set_sqlquery() method");
ok($obj->get_sqlquery eq 'select',"get_sqlquery method");
ok($obj->_check_obj(),"_check_obj() method");
ok(! IBEX::GRID::_age_in_range(0), "_age_in_range(0), method successful failure");
ok(! IBEX::GRID::_age_in_range(141), "_age_in_range(141), method successful failure");
foreach my $t (1..10) {
	ok(IBEX::GRID::_age_in_range($t), "_age_in_range($t), method successful");
}

my $file = 'testobj';
ok($obj->write_to_file($file), "write_to_file('$file'), method successful w/ storable");
my $objT = $obj->read_from_file($file);
ok(ref($objT),"read_from_file(), method successful, object=$objT w/ storable");

my $new_obj = IBEX::GRID->new($file);
isa_ok($new_obj, 'IBEX::GRID', 'Created new object from file');

my $new_obj;
$file = 'foobar';
open my $f, '>', $file;
close $f;
eval {
  $new_obj = IBEX::GRID->new($file);
};
is($new_obj, undef, 'undef returned from IBEX::GRID->new with bad filename');
unlink $file;

$obj->{'use_storable'} = 0;
ok($obj->write_to_file($file), "write_to_file('$file'), method successful w/o storable");
my $objT = $obj->read_from_file($file);
ok(ref($objT),"read_from_file(), method successful, object=$objT w/o storable");

$obj->{'use_storable'} = 1;

ok(ref($obj->set_header([@BASELINE_COLUMN_NAMES],[@new_col_types])),"set_header(), method successful");

my %TH = (
	$IBEX::GRID::SUM     => $IBEX::GRID::HHMM,
	$IBEX::GRID::AVERAGE => $IBEX::GRID::AGE,
	$IBEX::GRID::MEDIAN  => $IBEX::GRID::DATE,
	$IBEX::GRID::MIN     => $IBEX::GRID::CURRENCY,
	$IBEX::GRID::MAX     => $IBEX::GRID::NUMERIC,
	$IBEX::GRID::MODE    => $IBEX::GRID::NUMERIC
	);

my $objB = IBEX::GRID::ARRAY->new();

my $r = $objB->add_calculation_cell($IBEX::GRID::COUNT,$IBEX::GRID::CHAR);
ok(! $obj->{'calc'},"add_calculation_cell(), COUNT,CHAR successful failure \$self\-\>{'calc'}");

foreach my $key (keys(%TH)) {
	ok($objB->add_calculation_cell($key,$TH{$key}),"add_calculation_cell(), successful CALC=$key, TYPE=$TH{$key}");
	ok(ref($objB->{'calc'}) eq "ARRAY","add_calculation_cell(), \$self\-\>{'calc'}, properly populated");
}
ok($obj->add_calculation_column($IBEX::GRID::COUNT,$IBEX::GRID::CHAR),"add_calculation_column(), method successful");

$obj->set_sqlquery("select num from drs");
ok($obj->{'sql'} =~ /select num from drs/ig,"IBEX::GRID, set_sqlquery() successful");
ok($obj->get_sqlquery() eq "select num from drs","IBEX::GRID, get_sqlquery() successful");
ok($obj->_check_obj(),"IBEX::GRID, _check_obj() successful");
$obj->{'track_max'} = 5;
ok($obj->_track_max(6) && $obj->{'track_max'} == 6,"IBEX::GRID, _track_max() successful");
my @addrow = qw[39 1 col_1 col2 col_3 5:30 45Y 45 56.3 20050623 200506291541 56.67 342];
ok(ref($obj->add_row(@addrow)),"IBEX::GRID, add_row() object returned");
ok(ref($obj->_add_row('rows',\@addrow)),"IBEX::GRID, _add_row() object returned");
ok(IBEX::GRID::_value_escape("  	\n&nbsp\;TEST  ") eq 'TEST',"IBEX::GRID, _value_escape() successful");
ok(scalar($obj->_fetch_row_all) >= 1,"IBEX::GRID, _fetch_row_all() successful");
$obj->{'in_loop'} = 1;
$obj->{'loop_pointer'} = 1;
$obj->{'footer_loop_pointer'} = 1;
@{$obj->{'final_rows'}} = qw[5 10 15];
$obj->_reset_loop();
my $fail = 0;
map{if ($_ != undef) {$fail=1;}} @{$obj->{'final_rows'}};
ok(! $obj->{'in_loop'},"IBEX::GRID, _reset_loop in_loop value reset successful");
ok(! $obj->{'loop_pointer'},"IBEX::GRID, _reset_loop loop_pointer value reset successful");
ok(! $obj->{'footer_loop_pointer'},"IBEX::GRID, _reset_loop footer_loop_pointer value reset successful");
ok(! $fail,"IBEX::GRID, _reset_loop final_rows value reset successful");
@{$obj->{'final_rows'}} = ();
$obj->_filter_sort_rows();
foreach my $i (@{$obj->{'final_rows'}}) {
	ok(ref($i),"IBEX::GRID, _filter_sort_rows successful");
}

$obj->add_sort(2);
$obj->add_sort(5);

my @tmpsorts = @{$obj->{'sorts'}};

my @pre = $obj->_fetch_row_all();

foreach my $i (@pre) {
	ok($obj->_grid_filter($_),"IBEX::GRID, _grid_filter() successful");
}

my $one = 'b';
my $two = 'a';
($one,$two) = IBEX::GRID::_swap_char($one,$two);
ok($one eq 'a',"IBEX::GRID, _swap_char, successful");

my $one = 2;
my $two = 1;
($one,$two) = IBEX::GRID::_swap_num($one,$two);
ok($one == 1,"IBEX::GRID, _swap_num, successful");

ok($obj->_hide_unhide(1,1),"IBEX::GRID, _hide_unhide() successful");
ok(! IBEX::GRID::_at_least_zero(),"IBEX::GRID, _at_least_zero() successful");
ok($obj->render_tab(),"IBEX::GRID, render_tab(), header, rows and footer successful");
ok($obj->render_html_header(),"IBEX::GRID, render_html_header() successful");
ok(IBEX::GRID::_blank_uniq(1),"IBEX::GRID, _blank_uniq() successful");
ok(IBEX::GRID::_date_uniq(20060418081605),"IBEX::GRID, _date_uniq() successful");

my $tmp = IBEX::GRID::_txt('test',10,20,'testvalue');

ok($tmp =~ /test/i,"IBEX::GRID, _txt() successful");
ok($tmp =~ /10/i,"IBEX::GRID, _txt() successful");
ok($tmp =~ /20/i,"IBEX::GRID, _txt() successful");
ok($tmp =~ /testvalue/i,"IBEX::GRID, _txt() successful");

ok(IBEX::GRID::_base_link('?','action=1'),"IBEX::GRID, _base_link() successful");
ok(IBEX::GRID::_get_url_param('http://www.ibex.com/?action') eq 'action',"IBEX::GRID, _get_url_param() successful");
ok($obj->apply_query_string('http://www.ibex.com/?ig_sf=1&ig_s=1'),"IBEX::GRID, _apply_query_string() successful");
ok($obj->render_html_rows(),"IBEX::GRID, render_html_rows() successful");
ok($obj->render_html_footers(),"IBEX::GRID, render_html_footers() successful");
ok($obj->set_gridfilename('path\testgridfile') && $obj->{'filename'} eq 'path\testgridfile',"IBEX::GRID, set_gridfilename() successful");
ok($obj->get_fullgridfilename() eq 'path\testgridfile',"IBEX::GRID, get_fullgridfilename() successful");
ok($obj->get_gridfilename() eq 'testgridfile',"IBEX::GRID, get_gridfilename() successful");

my $tmp = ['50','3.55','col_1h dakdsjakl sdasdjk ','','col_3h','','6Y','200501020r','',2004081701,200506290741];
ok(! $obj->_eval_types($tmp),"IBEX::GRID, _eval_types() successful");
ok($obj->is_numeric(5),"IBEX::GRID, is_numeric() successful");

ok($obj->is_date(20060418081605),"IBEX::GRID, is_date() successful");
ok(! $obj->is_date(20060),"IBEX::GRID, is_date() successful failure");

ok($obj->is_age(35),"IBEX::GRID, is_age(35) successful");
ok($obj->is_age('35W'),"IBEX::GRID, is_age(35W) successful");
ok(! $obj->is_age('35A'),"IBEX::GRID, is_age(35A) successful failure");
ok($obj->is_char(),"IBEX::GRID, is_char() successful");
ok($obj->is_hhmm('10:10'),"IBEX::GRID, is_hhmm(10:10) successful");
ok(! $obj->is_hhmm('A0:10'),"IBEX::GRID, is_hhmm(A0:10) successful failure");

ok($obj->_eval_type('22D','HHMM'),"IBEX::GRID, _eval_type, successful");
ok($obj->_eval_type(0,'HHMM'),"IBEX::GRID, _eval_type, successful");
ok($obj->_eval_type('Col_1e','HHMM'),"IBEX::GRID, _eval_type, successful");

ok(IBEX::GRID::_valid_type('T'),"IBEX::GRID::_valid_calc(T) successful");
ok(IBEX::GRID::_valid_type('N'),"IBEX::GRID::_valid_calc(N) successful");
ok(IBEX::GRID::_valid_type('CT'),"IBEX::GRID::_valid_calc(CT) successful");
ok(IBEX::GRID::_valid_type('D'),"IBEX::GRID::_valid_calc(D) successful");
ok(IBEX::GRID::_valid_type('A'),"IBEX::GRID::_valid_calc(A) successful");
ok(IBEX::GRID::_valid_type('HHMM'),"IBEX::GRID::_valid_calc(HHMM) successful");
ok(! IBEX::GRID::_valid_type('XX'),"IBEX::GRID::_valid_calc(XX) successful failure");
ok(IBEX::GRID::_valid_calc('C'),"IBEX::GRID::_valid_calc(C) successful");
ok(IBEX::GRID::_valid_calc('A'),"IBEX::GRID::_valid_calc(A) successful");
ok(IBEX::GRID::_valid_calc('M'),"IBEX::GRID::_valid_calc(M) successful");
ok(IBEX::GRID::_valid_calc('MX'),"IBEX::GRID::_valid_calc(MX) successful");
ok(IBEX::GRID::_valid_calc('MN'),"IBEX::GRID::_valid_calc(MN) successful");
ok(IBEX::GRID::_valid_calc('MD'),"IBEX::GRID::_valid_calc(MD) successful");
ok(! IBEX::GRID::_valid_calc('XX'),"IBEX::GRID::_valid_calc(XX) successful failure");

my @tga = qw(39 1 col_1 col2 col_3 5:30 45Y 45 56.3 20050623 200506291541 56.67 342);
my @coltypes = qw(N N T T T HHMM A N N D D N N);
my $gaobj = IBEX::GRID::ARRAY->new(\@tga,\@coltypes,[],'','');
ok(ref($gaobj),"IBEX::GRID::ARRAY, object set successful");

map{
	ok($gaobj->add_cell($_),"IBEX::GRID::ARRAY, add_cell($_) successful");
}@tga;

map{
	ok($gaobj->_make_cell($_),"IBEX::GRID::ARRAY, _make_cell($_) successful");
}@tga;

foreach (0..10) {
	ok($gaobj->get_cell($_),"IBEX::GRID::ARRAY, get_cell($_) successful");
	my $c = (grep{ ref($_) && $_->get_column() == $_[0] } $gaobj->get_cells($_))[0];
	ok(ref($c),"IBEX::GRID::ARRAY, get_cells($c) successful");
}

ok($gaobj->get_cell_by_name(),"IBEX::GRID::ARRAY, get_cell_by_name() successful");
my @tmp = qw(age_col decimal_col text_col1 text_col2 text_col3 LOS_col age_col2 text_num_col num_col date_col1 ibex decimal_col2 int_col);
ok($gaobj->_set_cells(\@tmp),"IBEX::GRID::ARRAY, _set_cells() successful");
ok($gaobj->add_display_row('<CENTER><B>TEST DATA</B></CENTER>'),"IBEX::GRID::ARRAY, add_display_row() successful");
ok($gaobj->get_display_rows(),"IBEX::GRID::ARRAY, get_display_rows() successful");
ok($gaobj->count(),"IBEX::GRID::ARRAY, count() successful");
ok($gaobj->set_html_style('grid my_grid_left'),"IBEX::GRID::ARRAY, set_html_style() successful");
ok($gaobj->get_html_style(),"IBEX::GRID::ARRAY, get_html_style() successful");
ok(IBEX::GRID::ARRAY::_series_calc('A',qw(1 2 3)),"IBEX::GRID::ARRAY, _series_calc() successful");
ok(IBEX::GRID::ARRAY::_series_calc('A',qw(a b c))==0,"IBEX::GRID::ARRAY, _series_calc() successful failure");

my @tmp = qw(39 1 col_1 col2 col_3 5:30 45Y 45 56.3 20050623 200506291541 56.67 342);
my @rt = qw(A N T T T HHMM A N N D D N N);
my $i = 1;

my %sv = (
	"2W" 	   => 14,
	"1D" 	   => 1,
	"3M" 	   => 91,
	"4Y" 	   => 1460,
	"A" 	   => 'A',
	"B" 	   => 'B',
	"C" 	   => 'C',
	"D" 	   => 'D',
	"1.1" 	   => 1.1,
	"1.2"	   => 1.2,
	"1.3"	   => 1.3,
	"1.4"	   => 1.4,
	"20060225" => 20060225000000
	);

my %svt = (
	"2W" 	   => 'A',
	"1D" 	   => 'A',
	"3M" 	   => 'A',
	"4Y" 	   => 'A',
	"A" 	   => 'T',
	"B" 	   => 'T',
	"C" 	   => 'T',
	"D" 	   => 'T',
	"1.1" 	   => 'N',
	"1.2"	   => 'N',
	"1.3"	   => 'N',
	"1.4"	   => 'N',
	"20060225" => 'D'
	);

map{push(@sv,$_);}keys(%sv);

foreach (@tmp) {
	my $obj = IBEX::GRID::CELL->new($_,$i,\@rt,[],1,undef,undef);
	ok(ref($obj),"IBEX::GRID::CELL, object set successful");
	#$i++;

	my $key = shift(@sv);
	$obj->{'value'} = $key;
	${$obj->{'type'}} = $svt{$key};
	my $t = ${$obj->{'hide'}};${$obj->{'hide'}} = 1;
	ok($obj->is_hidden(),"IBEX::GRID::CELL, is_hidden() successful");
	${$obj->{'hide'}} = $t;
	ok($obj->get_column(),"IBEX::GRID::CELL, get_column() successful I=$i");
	#ok($obj->get_name(),"IBEX::GRID::CELL, get_name() successful");
	ok($obj->get_type() eq $svt{$key},"IBEX::GRID::CELL, get_type() successful");
	if ($svt{$key} eq 'A') {
		ok(IBEX::GRID::CELL::_age_convert($key) eq $sv{$key},"IBEX::GRID::CELL, _age_convert() $key=$sv{$key} successful");
	}

	ok($obj->get_eval_value(0) eq $sv{$key},"IBEX::GRID::CELL, get_eval_value($key) = $sv{$key} successful");
	ok($obj->get_display_value(),"IBEX::GRID::CELL, get_display_value() successful");
	foreach my $bcn (@BASELINE_COLUMN_NAMES) {
		ok($obj->set_value($bcn),"IBEX::GRID::CELL, set_value($bcn) successful");
	}

	$obj->{'calc'} = 'A';
	ok($obj->set_html_href('ig_s=' . $i),"IBEX::GRID::CELL, set_html_href() successful");
	ok($obj->get_html_href(),"IBEX::GRID::CELL, set_html_href() successful");
	ok($obj->set_html_prefix('<INPUT TYPE=RADIO NAME="n" VALUE="'. $i .'>'),"IBEX::GRID::CELL, set_html_prefix() successful");
	ok($obj->get_html_prefix(),"IBEX::GRID::CELL, get_html_prefix() successful");

	ok($obj->set_suffix('<SPAN CLASS="bookmark">&#223;</SPAN>'),"IBEX::GRID::CELL, set_suffix() successful");
	ok($obj->get_suffix(),"IBEX::GRID::CELL, get_suffix() successful");

	ok($obj->set_html_style('grid my_grid_left'),"IBEX::GRID::CELL, set_html_style() successful");
	ok($obj->get_html_style(),"IBEX::GRID::CELL, get_html_style() successful");

	ok($obj->set_description("TITLE \" $i"),"IBEX::GRID::CELL, set_description() successful");
	ok($obj->get_description() !~ /\"/g,"IBEX::GRID::CELL, get_description() successful");
	
	my $calc = $obj->{'calc'};
	ok($obj->set_calculation($IBEX::GRID::COUNT), 'IBEX::GRID::CELL, set_calculation with good type successful');
	ok($obj->set_calculation('foobar'), 'IBEX::GRID::CELL, set_calculation with bad type successful');
	$obj->{'calc'} = $calc;
	
	my $sub_total = 10;
	ok($obj->set_sub_total($sub_total), 'IBEX::GRID::CELL, set_sub_total successful');
	is($obj->get_sub_total(), $sub_total, 'IBEX::GRID::CELL, get_sub_total successful');

	ok($obj->_set_fields("KEY".$i,$i),"IBEX::GRID::CELL, _set_fields() successful");
	my $type = $obj->get_type();
	if($type ne $IBEX::GRID::NUMERIC && $type ne $IBEX::GRID::CURRENCY && $type ne $IBEX::GRID::HHMM) {
		ok(! $obj->get_calculation(),"IBEX::GRID::CELL, get_calculation() successful failure");
	} else {
		ok($obj->get_calculation(),"IBEX::GRID::CELL, get_calculation() successful");
	  }
	ok($obj->get_value() ne '',"IBEX::GRID::CELL, get_value() successful");
	$i++;
}

unlink $file;

