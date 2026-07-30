# Tests lib19 IBEX::GRID class normal in-memory operations (creation, display,
# filtering, sorting, hiding).
# A different test will test the serialization capability
#			serialize()
#			read_from_file()
#			deserialize()
#
# A different test will test calculation columns
#			add_calculation_column()
#			add_calculation_cell()
#
# A different test will test ARRAY and CELL funcitons like display rows, styles, and set_html

use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
require_ok('lib19.ibx');

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use constant BASELINE_COLUMN_COUNT => 13;
use constant BASELINE_SQL_QUERY => 'this is an sql query';

my $DB = IBEX::DB->create();
my $SITE = 255;
$IBEX::AUTH::USER_SITE = $SITE;

my $res = $DB->select_row("SELECT TOP 1 short_date_fmt, long_date_fmt FROM drs WHERE site=?", $SITE);
$DB->execute("UPDATE drs SET short_date_fmt='', long_date_fmt='' WHERE site=?", $SITE);

our $ROOT = get_root();

@BASELINE_COL_TYPES =
	(
	$IBEX::GRID::AGE,
	$IBEX::GRID::NUMERIC,
	$IBEX::GRID::CHAR,
	$IBEX::GRID::CHAR,
	$IBEX::GRID::CHAR,
	$IBEX::GRID::HHMM,
	$IBEX::GRID::AGE,
	$IBEX::GRID::CHAR,
	$IBEX::GRID::NUMERIC,
	$IBEX::GRID::DATE,
	$IBEX::GRID::CHAR,		#because it is called 'ibex' that column reverts to CHAR
	$IBEX::GRID::NUMERIC,
	$IBEX::GRID::NUMERIC
	);
@BASELINE_COLUMN_NAMES = qw(age_col decimal_col text_col1 text_col2 text_col3 LOS_col
	age_col2 text_num_col num_col date_col1 ibex decimal_col2 int_col
	);
@TEST = (
	[qw(39 1 col_1 col2 col_3 5:30 45Y 45 56.3 20050623 200506291541 56.67 342)],
	[qw(28 2 col_1b col2b col_3b :15 34Y 23 10.6 20050401 200506291441 34.45 76745)],
	[qw(45 3.44 col_1c col2c col_3c 2:13 18M 67 -45 20030401 200506291341 12.44 23423)],
	[qw(45 1 col_1 col2 col_3d 1:00 20W 22 7.6 20041201 200506291241 10.32 344)],
	[qw(22D 0 Col_1e col2e col_3e :58 14D 21 0 20041115 200506291141 1.34)],
	['1','4.11111', 'col_1f','','col_3f','1:21','3',34.5,2,20040817,200506291041,0.67],
	['43','2.34','col_1f','','col_3f','','3Y',45,'',20040817,200506290941,43.16],
	['39','1.12','col_1g','','col_3g','','2D',-45.6,''],
	['50','3.55','col_1h dakdsjakl sdasdjk ','','col_3h','','6Y','200501020r','',2004081701,200506290741],
	[''],
	[''],
	[''],
);
@BASELINE_FOOTER_COLUMNS = ('pre_age_column', 'pre_column' , 'footer1', 'footer2', 'footer3', 'footer4', 'footer5', 'footer6', 'footer7','footer8','ibex','decimal','integer');

#Test Data
#column0 = age column (sparse age unit usage)
#column1 = number column with decimals (more than two past decimal point)
#column2 = text column (with large value with spaces)
#column3 = text column (with blank values)
#column4 = text column
#column5 = LOS column (with blank values)
#column6 = age column (good usage of ageunits)
#column7 = text column (mostly numeric except for one value)
#column8 = numeric column (blank values, negative numbers, decimals)
#column9 = date column (one longer value, blank value)
#column10 = date column (ibex number one blank value)
#column11 = numeric column

{
my $G = IBEX::GRID->new();
add_rows($G);
$HEADER = add_header($G);
$G->set_sqlquery(BASELINE_SQL_QUERY);
is($G->get_sqlquery(),BASELINE_SQL_QUERY, "sql query set and get");


#sanity check on data, check row and column count
{
	my @base_line;
	my $baseline_type_count = grep { defined($_) } @BASELINE_COL_TYPES;
	is($baseline_type_count, BASELINE_COLUMN_COUNT, "baseline columns types");
	$G->unhide_all();		#the ibex column below would be hidden otherwise

	is($G->column_count(),BASELINE_COLUMN_COUNT, "column count is accurate");

	my $test = join '', sort{ $a cmp $b } map{ $_->get_value() } $G->get_header();
	my $base = join '', sort{ $a cmp $b } @BASELINE_COLUMN_NAMES;
	is($test,$base,"get_header() is correct");

	my $i;
	for($i=0;$i<BASELINE_COLUMN_COUNT;$i++){
		is($G->get_column_type($i),$BASELINE_COL_TYPES[$i],"column type is accurate: $i");
	}

	my $count;
	my $frow;
	while($frow = $G->fetch_row()){
	my $row = $G->get_row();
	ok($row eq $frow,"fetch_row() return matches get_row() return");
	my $brow = $TEST[$count];
	my $cc=0;
	foreach my $acell ($row->get_cells()){
		my $test_value = $brow->[$cc];
		$test_value =~ s/\s+$//;		#GRID strips trailing spaces from values
		isa_ok($acell,'IBEX::GRID::CELL');
		is($acell->get_value(),$test_value, "data validation col: $count, row: $cc");
		is($acell->get_type(),$BASELINE_COL_TYPES[$cc],"column type of cell is accurate: $cc $test_value");
		$cc++;
	}
		$count++;
	}
	is($count,scalar(@TEST),"row count");
	is($G->row_count(),scalar(@TEST), " row count by row_count()");
	is($G->row_count(),$count, " row count by row_count() testing manual counting of rows against automatic");
}


TODO: {	#sanity check on data, fetchrow() can be called twice on same GRID object
	local $TODO = 'can not currently call fetchrow() on the same grid object twice once it reaches the end of the rows';
	my $count;
	while($G->fetch_row()){
		$count++;
	}
	is($count,scalar(@TEST),"row count (second iteration of fetchrow())");
};

}

{	#Column count with hiding anfd unhiding
my $G = IBEX::GRID->new();
add_rows($G);
add_header($G);
#column count
is($G->column_count(),scalar(@{ $TEST[0] }), "column count");
my $row = $G->fetch_row();

	my $count=0;
	foreach my $acell ($row->get_cells()){
		$count++;
	}
	is($count,BASELINE_COLUMN_COUNT - 1, "proper column length with hidden column");
	is($count,$G->get_header(), "proper column length with hidden column get_header()");

	$G->unhide_all();

	for my $hide (0..BASELINE_COLUMN_COUNT - 1){
		$G->hide_columns($hide);

		my $count=0;
		foreach my $acell ($row->get_cells()){
			$count++;
		}
		is($count,BASELINE_COLUMN_COUNT - ($hide+1), "proper column length with hidden column $hide");
	}

	for my $hide (0..BASELINE_COLUMN_COUNT - 1){
		$G->unhide_columns($hide);
		my $count=0;
		foreach my $acell ($row->get_cells()){
			$count++;
		}
		is($count,$hide + 1, "proper column length with unhidden columns $hide");
	}
}

#set_header before add_rows
foreach my $atype (@BASELINE_COL_TYPES){
my $G = IBEX::GRID->new();
my @new_col_types = map{ $atype; }@BASELINE_COL_TYPES;
$G->set_header([@BASELINE_COLUMN_NAMES],[@new_col_types]);
$G->unhide_all();
add_rows($G);
	my $i;
	for($i=0;$i<BASELINE_COLUMN_COUNT;$i++){
		is($G->get_column_type($i),$atype,"set_header first column type is accurate: $i");
		is($G->get_column_type($BASELINE_COLUMN_NAMES[$i]),$atype,"set_header first, column by name, column type is accurate: $i");
	}
}

#set_header after add_rows
foreach my $atype (@BASELINE_COL_TYPES){
my $G = IBEX::GRID->new();
my @new_col_types = map{ $atype; }@BASELINE_COL_TYPES;
$G->unhide_all();
add_rows($G);
my $hrow = $G->set_header([@BASELINE_COLUMN_NAMES],[@new_col_types]);
isa_ok($hrow, 'IBEX::GRID::ARRAY');
	my $i;
	for($i=0;$i<BASELINE_COLUMN_COUNT;$i++){
		is($G->get_column_type($i),$atype,"set_header after add_rows column type is accurate: $i");
		is($G->get_column_type($BASELINE_COLUMN_NAMES[$i]),$atype,"set_header after add_rows, column by name, column type is accurate: $i");
	}
}

#set column types after inserted
foreach my $atype (@BASELINE_COL_TYPES){
my $G = IBEX::GRID->new();
my @new_col_types = map{ $atype; }@BASELINE_COL_TYPES;
$G->unhide_all();
add_rows($G);
	my $i;
	for($i=0;$i<BASELINE_COLUMN_COUNT;$i++){
		$G->set_column_type($i,$atype);
		is($G->get_column_type($i),$atype,"set_header after add_rows column type is accurate: $i");
	}
}

#column_name_to_number and number_to_name
{
my $G = IBEX::GRID->new();
add_header($G);
add_rows($G);
$G->unhide_all();
my $gcount=0;
foreach my $aname (@BASELINE_COLUMN_NAMES){
	my $num = $G->column_name_to_number($aname);
	is($num,$gcount, "column_name_to_number returned correct number for column");
	$gcount++;
}
eval{ $G->column_name_to_number('goofy head') };
ok($@,"bad column name should have errored");

for(0..BASELINE_COLUMN_COUNT){
	is($G->column_number_to_name($_), $BASELINE_COLUMN_NAMES[$_],"column_number_to_name correct");
}

$G->hide_columns(10);		#works even though column hidden
$gcount=0;
foreach my $aname (@BASELINE_COLUMN_NAMES){
	my $num = $G->column_name_to_number($aname);
	is($num,$gcount, "column_name_to_number returned correct number for column with hidden");
	$gcount++;
}
is($G->column_count(),BASELINE_COLUMN_COUNT, "correct column count" );
}

#unique_values() and add_footer() and fetch_footer() and get_footer() and has_sorts() and has_filters()
{
my $G = IBEX::GRID->new();
add_header($G);
add_rows($G);
$G->unhide_all();
for my $col (0..BASELINE_COLUMN_COUNT){
	next if($col == 1 || $col == 8 || $col == 9 || $col == 11);			#decimals and dates can not be checked because of get_display_value() returns human readable value
	my %col_hash;
	foreach my $atest (@TEST){
		my $test_value = $atest->[$col];
		$test_value =~ s/\s+$//;		#GRID strips trailing spaces from values
		$col_hash{$test_value} = 1;
	}
	my $base = join('',sort{ $a cmp $b } keys(%col_hash));
	my $test = join('', sort{ $a cmp $b } $G->unique_values($col));
	is($test,$base, "unique values are good for column $col");
}
add_footer($G);
is($G->column_count(),BASELINE_COLUMN_COUNT, "column count after footer is correct");
is($G->row_count(), scalar(@TEST),"row count after footer is correct");
my $foot = $G->fetch_footer();
my $test = join '', sort{ $a cmp $b } map{ $_->get_value() } $foot->get_cells();
my $base = join('', sort{ $a cmp $b } @BASELINE_FOOTER_COLUMNS);
is($test,$base,"fetch_footer works");
ok($foot eq $G->get_footer(), "fetch_footer return matches get_footer()");

ok(! $G->has_filters(), "no filters");
ok(! $G->has_sorts(), "no sorts");
}


{
#baseline output for with no filter for tab, comma, and HTML
#script used to generate this baseline:
#{
#open(BASELINE,'>baseline.txt');
#my $G = IBEX::GRID->new();
#add_header($G);
#add_rows($G);
#add_footer($G);
#print BASELINE baseline_strip($G->render_tab());
#print BASELINE baseline_strip($G->render_comma());
#print BASELINE baseline_strip($G->render_html());
#close(BASELINE);
#}

my $BASELINE = q[age_coldecimal_coltext_col1text_col2text_col3LOS_colage_col2text_num_colnum_coldate_col1ibexdecimal_col2int_col391col_1col2col_35:3045Y4556.300ThuJun23,200520050629154156.670342282col_1bcol2bcol_3b:1534Y2310.600FriApr01,200520050629144134.45076745453.440col_1ccol2ccol_3c2:1318M67-45TueApr01,200320050629134112.44023423451col_1col2col_3d1:0020W227.600WedDec01,200420050629124110.32034422D0Col_1ecol2ecol_3e:5814D210MonNov15,20042005062911411.34014.111col_1fcol_3f1:21334.52TueAug17,20042005062910410.670432.340col_1fcol_3f3Y45TueAug17,200420050629094143.160391.120col_1gcol_3g2D-45.6503.550col_1hdakdsjaklsdasdjkcol_3h6Y200501020rTueAug17,200401:00200506290741pre_age_columnpre_columnfooter1footer2footer3footer4footer5footer6footer7footer8ibexdecimalinteger"age_col","decimal_col","text_col1","text_col2","text_col3","LOS_col","age_col2","text_num_col","num_col","date_col1","ibex","decimal_col2","int_col""39","1","col_1","col2","col_3","5:30","45Y","45","56.300","ThuJun23,2005","200506291541","56.670","342""28","2","col_1b","col2b","col_3b",":15","34Y","23","10.600","FriApr01,2005","200506291441","34.450","76745""45","3.440","col_1c","col2c","col_3c","2:13","18M","67","-45","TueApr01,2003","200506291341","12.440","23423""45","1","col_1","col2","col_3d","1:00","20W","22","7.600","WedDec01,2004","200506291241","10.320","344""22D","0","Col_1e","col2e","col_3e",":58","14D","21","0","MonNov15,2004","200506291141","1.340""1","4.111","col_1f","","col_3f","1:21","3","34.5","2","TueAug17,2004","200506291041","0.670""43","2.340","col_1f","","col_3f","","3Y","45","","TueAug17,2004","200506290941","43.160""39","1.120","col_1g","","col_3g","","2D","-45.6","""50","3.550","col_1hdakdsjaklsdasdjk","","col_3h","","6Y","200501020r","","TueAug17,200401:00","200506290741""""""""pre_age_column","pre_column","footer1","footer2","footer3","footer4","footer5","footer6","footer7","footer8","ibex","decimal","integer"<TRCLASS="grid_header"><THCLASS="gridmy_grid_left"VALIGN="BOTTOM"><AHREF="ig_sf=1"><IMGCLASS="icon"SRC="/rmi/images/filter.gif"TITLE="Showfilter"></A>&nbsp;&nbsp;<STYLE>TH.my_grid_left,TD.my_grid_left{text-align:left;vertical-align:middle;text-color:inherit;}</STYLE><AHREF="ig_s=0">age_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',0);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="ig_s=1">decimal_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',1);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=2">text_col1</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=3">text_col2</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=4">text_col3</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="ig_s=5">LOS_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',5);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=6">age_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',6);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=7">text_num_col</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="ig_s=8">num_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',8);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="ig_s=9">date_col1</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="ig_s=11">decimal_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',11);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="ig_s=12">int_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',12);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH></TR><TRCLASS="data_row0"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3</TD><TDCLASS="grid_num">5:30</TD><TDCLASS="grid">45Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">56.300</TD><TDCLASS="grid">ThuJun23,2005</TD><TDCLASS="grid_num">56.670</TD><TDCLASS="grid_num">342</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">28</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">col_1b</TD><TDCLASS="grid">col2b</TD><TDCLASS="grid">col_3b</TD><TDCLASS="grid_num">:15</TD><TDCLASS="grid">34Y</TD><TDCLASS="grid">23</TD><TDCLASS="grid_num">10.600</TD><TDCLASS="grid">FriApr01,2005</TD><TDCLASS="grid_num">34.450</TD><TDCLASS="grid_num">76745</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">45</TD><TDCLASS="grid_num">3.440</TD><TDCLASS="grid">col_1c</TD><TDCLASS="grid">col2c</TD><TDCLASS="grid">col_3c</TD><TDCLASS="grid_num">2:13</TD><TDCLASS="grid">18M</TD><TDCLASS="grid">67</TD><TDCLASS="grid_num">-45</TD><TDCLASS="grid">TueApr01,2003</TD><TDCLASS="grid_num">12.440</TD><TDCLASS="grid_num">23423</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">45</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3d</TD><TDCLASS="grid_num">1:00</TD><TDCLASS="grid">20W</TD><TDCLASS="grid">22</TD><TDCLASS="grid_num">7.600</TD><TDCLASS="grid">WedDec01,2004</TD><TDCLASS="grid_num">10.320</TD><TDCLASS="grid_num">344</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">22D</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">Col_1e</TD><TDCLASS="grid">col2e</TD><TDCLASS="grid">col_3e</TD><TDCLASS="grid_num">:58</TD><TDCLASS="grid">14D</TD><TDCLASS="grid">21</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">MonNov15,2004</TD><TDCLASS="grid_num">1.340</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">1</TD><TDCLASS="grid_num">4.111</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">1:21</TD><TDCLASS="grid">3</TD><TDCLASS="grid">34.5</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">0.670</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">43</TD><TDCLASS="grid_num">2.340</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">3Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">43.160</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1.120</TD><TDCLASS="grid">col_1g</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3g</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">2D</TD><TDCLASS="grid">-45.6</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">50</TD><TDCLASS="grid_num">3.550</TD><TDCLASS="grid">col_1hdakdsjaklsdasdjk</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3h</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">6Y</TD><TDCLASS="grid">200501020r</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,200401:00</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="grid_footer"><TDCLASS="grid">pre_age_column</TD><TDCLASS="grid_num">pre_column</TD><TDCLASS="grid">footer1</TD><TDCLASS="grid">footer2</TD><TDCLASS="grid">footer3</TD><TDCLASS="grid_num">footer4</TD><TDCLASS="grid">footer5</TD><TDCLASS="grid">footer6</TD><TDCLASS="grid_num">footer7</TD><TDCLASS="grid">footer8</TD><TDCLASS="grid_num">decimal</TD><TDCLASS="grid_num">integer</TD></TR><scripttype="text/javascript"src="/javascript/reports.js"></script>];
my $G = IBEX::GRID->new();
add_header($G);
add_rows($G);
add_footer($G);
my $test = baseline_strip($G->render_tab()) . baseline_strip($G->render_comma()) . baseline_strip($G->render_html());
is($test,$BASELINE,"render_tab(), render_comma(), render_html()")
}


{
#baseline output for render_html() with filter controls suppress_controls() add_submit()
#script used to generate the baseline:
#{
#open(BASELINE,'>baseline.txt');
#my $G = IBEX::GRID->new();
#add_header($G);
#add_rows($G);
#add_footer($G);
#print BASELINE baseline_strip($G->render_html('t=d&my=url'));
#print BASELINE baseline_strip($G->render_html('t=d&my=url',1));
#close(BASELINE);
#}

my $BASELINE = q[<TRCLASS="grid_header"><THCLASS="gridmy_grid_left"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_sf=1"><IMGCLASS="icon"SRC="/rmi/images/filter.gif"TITLE="Showfilter"></A>&nbsp;&nbsp;<STYLE>TH.my_grid_left,TD.my_grid_left{text-align:left;vertical-align:middle;text-color:inherit;}</STYLE><INPUTTYPE=HIDDENNAME="my"VALUE="url"><INPUTTYPE=HIDDENNAME="t"VALUE="d"><AHREF="t=d&my=urlig_s=0">age_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',0);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=1">decimal_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',1);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=2">text_col1</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=3">text_col2</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=4">text_col3</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=5">LOS_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',5);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=6">age_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',6);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=7">text_num_col</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=8">num_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',8);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=9">date_col1</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=11">decimal_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',11);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=12">int_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',12);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH></TR><TRCLASS="data_row0"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3</TD><TDCLASS="grid_num">5:30</TD><TDCLASS="grid">45Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">56.300</TD><TDCLASS="grid">ThuJun23,2005</TD><TDCLASS="grid_num">56.670</TD><TDCLASS="grid_num">342</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">28</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">col_1b</TD><TDCLASS="grid">col2b</TD><TDCLASS="grid">col_3b</TD><TDCLASS="grid_num">:15</TD><TDCLASS="grid">34Y</TD><TDCLASS="grid">23</TD><TDCLASS="grid_num">10.600</TD><TDCLASS="grid">FriApr01,2005</TD><TDCLASS="grid_num">34.450</TD><TDCLASS="grid_num">76745</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">45</TD><TDCLASS="grid_num">3.440</TD><TDCLASS="grid">col_1c</TD><TDCLASS="grid">col2c</TD><TDCLASS="grid">col_3c</TD><TDCLASS="grid_num">2:13</TD><TDCLASS="grid">18M</TD><TDCLASS="grid">67</TD><TDCLASS="grid_num">-45</TD><TDCLASS="grid">TueApr01,2003</TD><TDCLASS="grid_num">12.440</TD><TDCLASS="grid_num">23423</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">45</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3d</TD><TDCLASS="grid_num">1:00</TD><TDCLASS="grid">20W</TD><TDCLASS="grid">22</TD><TDCLASS="grid_num">7.600</TD><TDCLASS="grid">WedDec01,2004</TD><TDCLASS="grid_num">10.320</TD><TDCLASS="grid_num">344</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">22D</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">Col_1e</TD><TDCLASS="grid">col2e</TD><TDCLASS="grid">col_3e</TD><TDCLASS="grid_num">:58</TD><TDCLASS="grid">14D</TD><TDCLASS="grid">21</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">MonNov15,2004</TD><TDCLASS="grid_num">1.340</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">1</TD><TDCLASS="grid_num">4.111</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">1:21</TD><TDCLASS="grid">3</TD><TDCLASS="grid">34.5</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">0.670</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">43</TD><TDCLASS="grid_num">2.340</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">3Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">43.160</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1.120</TD><TDCLASS="grid">col_1g</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3g</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">2D</TD><TDCLASS="grid">-45.6</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">50</TD><TDCLASS="grid_num">3.550</TD><TDCLASS="grid">col_1hdakdsjaklsdasdjk</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3h</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">6Y</TD><TDCLASS="grid">200501020r</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,200401:00</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="grid_footer"><TDCLASS="grid">pre_age_column</TD><TDCLASS="grid_num">pre_column</TD><TDCLASS="grid">footer1</TD><TDCLASS="grid">footer2</TD><TDCLASS="grid">footer3</TD><TDCLASS="grid_num">footer4</TD><TDCLASS="grid">footer5</TD><TDCLASS="grid">footer6</TD><TDCLASS="grid_num">footer7</TD><TDCLASS="grid">footer8</TD><TDCLASS="grid_num">decimal</TD><TDCLASS="grid_num">integer</TD></TR><scripttype="text/javascript"src="/javascript/reports.js"></script><TRCLASS="grid_header"><THCLASS="gridmy_grid_left"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_sf=0"><IMGCLASS="icon"SRC="/rmi/images/filter.gif"TITLE="Clearallfiltersandsorts"></A>&nbsp;&nbsp;<STYLE>TH.my_grid_left,TD.my_grid_left{text-align:left;vertical-align:middle;text-color:inherit;}</STYLE><INPUTTYPE=HIDDENNAME="my"VALUE="url"><INPUTTYPE=HIDDENNAME="t"VALUE="d"><AHREF="t=d&my=urlig_s=0">age_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',0);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=1">decimal_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',1);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=2">text_col1</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=3">text_col2</A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=4">text_col3</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=5">LOS_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',5);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=6">age_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',6);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=7">text_num_col</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=8">num_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',8);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=9">date_col1</A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=11">decimal_col2</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',11);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH><THCLASS="grid_num"VALIGN="BOTTOM"><AHREF="t=d&my=urlig_s=12">int_col</A><BR><ATITLE="Graphcolumndata,asappropriate"HREF="#"onClick="show_graph('',12);"><IMGSRC=rmi/images/small-chart.gifBORDER=0></A></TH></TR><TRCLASS="grid_header"><TDCLASS="grid_entry_linkmy_grid_left">&nbsp;<INPUTTYPE="image"NAME="g19g"CLASS="icon"SRC="/rmi/images/do_filter.gif"TITLE="Applyfilter">&nbsp;&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=0">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=1">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=2">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=3">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=4">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=5">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=6">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=7">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=8">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=9">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=11">hide</A></TD><TDCLASS="grid_entry_link">&nbsp;<ACLASS="tabbed_link"HREF="t=d&my=urlig_h=12">hide</A></TD></TR><TRCLASS="grid_header"><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f0"MAXLENGTH="3"SIZE="3"><SELECTNAME="ig_f0"><OPTIONVALUE="Y">years</OPTION><OPTIONVALUE="M">months</OPTION><OPTIONVALUE="W">weeks</OPTION><OPTIONVALUE="D">days</OPTION></SELECT><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f0"MAXLENGTH="3"SIZE="3"><SELECTNAME="ig_f0"><OPTIONVALUE="Y">years</OPTION><OPTIONVALUE="M">months</OPTION><OPTIONVALUE="W">weeks</OPTION><OPTIONVALUE="D">days</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f1"SIZE="3"><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f1"SIZE="3"></TD><TDCLASS="grid_entry_link"><SELECTMULTIPLESIZE=4NAME="ig_f2"><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="col_1">col_1</OPTION><OPTIONVALUE="col_1b">col_1b</OPTION><OPTIONVALUE="col_1c">col_1c</OPTION><OPTIONVALUE="Col_1e">Col_1e</OPTION><OPTIONVALUE="col_1f">col_1f</OPTION><OPTIONVALUE="col_1g">col_1g</OPTION><OPTIONVALUE="col_1h%20dakdsjakl%20sdasdjk">col_1hdakdsjaklsdasdjk</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><SELECTMULTIPLESIZE=4NAME="ig_f3"><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="col2">col2</OPTION><OPTIONVALUE="col2b">col2b</OPTION><OPTIONVALUE="col2c">col2c</OPTION><OPTIONVALUE="col2e">col2e</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><SELECTMULTIPLESIZE=4NAME="ig_f4"><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="col_3">col_3</OPTION><OPTIONVALUE="col_3b">col_3b</OPTION><OPTIONVALUE="col_3c">col_3c</OPTION><OPTIONVALUE="col_3d">col_3d</OPTION><OPTIONVALUE="col_3e">col_3e</OPTION><OPTIONVALUE="col_3f">col_3f</OPTION><OPTIONVALUE="col_3g">col_3g</OPTION><OPTIONVALUE="col_3h">col_3h</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f5"SIZE="3"><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f5"SIZE="3">minutes</TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f6"MAXLENGTH="3"SIZE="3"><SELECTNAME="ig_f6"><OPTIONVALUE="Y">years</OPTION><OPTIONVALUE="M">months</OPTION><OPTIONVALUE="W">weeks</OPTION><OPTIONVALUE="D">days</OPTION></SELECT><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f6"MAXLENGTH="3"SIZE="3"><SELECTNAME="ig_f6"><OPTIONVALUE="Y">years</OPTION><OPTIONVALUE="M">months</OPTION><OPTIONVALUE="W">weeks</OPTION><OPTIONVALUE="D">days</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><SELECTMULTIPLESIZE=4NAME="ig_f7"><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="200501020r">200501020r</OPTION><OPTIONVALUE="21">21</OPTION><OPTIONVALUE="22">22</OPTION><OPTIONVALUE="23">23</OPTION><OPTIONVALUE="34.5">34.5</OPTION><OPTIONVALUE="45">45</OPTION><OPTIONVALUE="-45.6">-45.6</OPTION><OPTIONVALUE="67">67</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f8"SIZE="3"><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f8"SIZE="3"></TD><TDCLASS="grid_entry_link"><SELECTNAME="ig_f9"><OPTIONVALUE=""></OPTION><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="20030401">TueApr01,2003</OPTION><OPTIONVALUE="20040817">TueAug17,2004</OPTION><OPTIONVALUE="2004081701">TueAug17,200401:00</OPTION><OPTIONVALUE="20041115">MonNov15,2004</OPTION><OPTIONVALUE="20041201">WedDec01,2004</OPTION><OPTIONVALUE="20050401">FriApr01,2005</OPTION><OPTIONVALUE="20050623">ThuJun23,2005</OPTION></SELECT><BR>to<BR><SELECTNAME="ig_f9"><OPTIONVALUE=""></OPTION><OPTIONVALUE="-1">...blank...</OPTION><OPTIONVALUE="20030401">TueApr01,2003</OPTION><OPTIONVALUE="20040817">TueAug17,2004</OPTION><OPTIONVALUE="2004081701">TueAug17,200401:00</OPTION><OPTIONVALUE="20041115">MonNov15,2004</OPTION><OPTIONVALUE="20041201">WedDec01,2004</OPTION><OPTIONVALUE="20050401">FriApr01,2005</OPTION><OPTIONVALUE="20050623">ThuJun23,2005</OPTION></SELECT></TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f11"SIZE="3"><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f11"SIZE="3"></TD><TDCLASS="grid_entry_link"><INPUTTYPE="TEXT"VALUE=""NAME="ig_f12"SIZE="3"><BR>to<BR><INPUTTYPE="TEXT"VALUE=""NAME="ig_f12"SIZE="3"></TD></TR><TRCLASS="data_row0"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3</TD><TDCLASS="grid_num">5:30</TD><TDCLASS="grid">45Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">56.300</TD><TDCLASS="grid">ThuJun23,2005</TD><TDCLASS="grid_num">56.670</TD><TDCLASS="grid_num">342</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">28</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">col_1b</TD><TDCLASS="grid">col2b</TD><TDCLASS="grid">col_3b</TD><TDCLASS="grid_num">:15</TD><TDCLASS="grid">34Y</TD><TDCLASS="grid">23</TD><TDCLASS="grid_num">10.600</TD><TDCLASS="grid">FriApr01,2005</TD><TDCLASS="grid_num">34.450</TD><TDCLASS="grid_num">76745</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">45</TD><TDCLASS="grid_num">3.440</TD><TDCLASS="grid">col_1c</TD><TDCLASS="grid">col2c</TD><TDCLASS="grid">col_3c</TD><TDCLASS="grid_num">2:13</TD><TDCLASS="grid">18M</TD><TDCLASS="grid">67</TD><TDCLASS="grid_num">-45</TD><TDCLASS="grid">TueApr01,2003</TD><TDCLASS="grid_num">12.440</TD><TDCLASS="grid_num">23423</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">45</TD><TDCLASS="grid_num">1</TD><TDCLASS="grid">col_1</TD><TDCLASS="grid">col2</TD><TDCLASS="grid">col_3d</TD><TDCLASS="grid_num">1:00</TD><TDCLASS="grid">20W</TD><TDCLASS="grid">22</TD><TDCLASS="grid_num">7.600</TD><TDCLASS="grid">WedDec01,2004</TD><TDCLASS="grid_num">10.320</TD><TDCLASS="grid_num">344</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">22D</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">Col_1e</TD><TDCLASS="grid">col2e</TD><TDCLASS="grid">col_3e</TD><TDCLASS="grid_num">:58</TD><TDCLASS="grid">14D</TD><TDCLASS="grid">21</TD><TDCLASS="grid_num">0</TD><TDCLASS="grid">MonNov15,2004</TD><TDCLASS="grid_num">1.340</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">1</TD><TDCLASS="grid_num">4.111</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">1:21</TD><TDCLASS="grid">3</TD><TDCLASS="grid">34.5</TD><TDCLASS="grid_num">2</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">0.670</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">43</TD><TDCLASS="grid_num">2.340</TD><TDCLASS="grid">col_1f</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3f</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">3Y</TD><TDCLASS="grid">45</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,2004</TD><TDCLASS="grid_num">43.160</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">39</TD><TDCLASS="grid_num">1.120</TD><TDCLASS="grid">col_1g</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3g</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">2D</TD><TDCLASS="grid">-45.6</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">50</TD><TDCLASS="grid_num">3.550</TD><TDCLASS="grid">col_1hdakdsjaklsdasdjk</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">col_3h</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">6Y</TD><TDCLASS="grid">200501020r</TD><TDCLASS="grid_num">&nbsp;</TD><TDCLASS="grid">TueAug17,200401:00</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row0"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="data_row1"><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD><TDCLASS="grid">&nbsp;</TD></TR><TRCLASS="grid_footer"><TDCLASS="grid">pre_age_column</TD><TDCLASS="grid_num">pre_column</TD><TDCLASS="grid">footer1</TD><TDCLASS="grid">footer2</TD><TDCLASS="grid">footer3</TD><TDCLASS="grid_num">footer4</TD><TDCLASS="grid">footer5</TD><TDCLASS="grid">footer6</TD><TDCLASS="grid_num">footer7</TD><TDCLASS="grid">footer8</TD><TDCLASS="grid_num">decimal</TD><TDCLASS="grid_num">integer</TD></TR><scripttype="text/javascript"src="/javascript/reports.js"></script>];
my $G = IBEX::GRID->new();
add_header($G);
add_rows($G);
add_footer($G);
my $test = baseline_strip($G->render_html('t=d&my=url'));
my $show_controls_test = baseline_strip($G->render_html('t=d&my=url',1));
is($test . $show_controls_test,$BASELINE,"render_html() with url and render_html() with url and show filter controls");
isnt($test,$show_controls_test, "regular and show_controls are not the same");
$G->suppress_controls();
my $suppress_test = baseline_strip($G->render_html('t=d&my=url',1));
isnt($suppress_test,$show_controls_test, "suppress controls on column 1is not the same as showing all controls");
$G->add_submit();
isnt(baseline_strip($G->render_html('t=d&my=url',1)), $suppress_test, "add_submit() is not the same as show_controls");
}

#add_filter(), remove_filter(), get_fitler_strings(), has_filter()
{
	my @filters = (
		[4],
		[2,[1,1,2]],
		[1,[2,3.5,7]],
		[3,[2,1.5,4.4]],
		[2,[3,'A','C']],
		[1,[4,6,'M',6,'Y']],
		[4,[5,'value01','value02','value03','value04']],
		[0,[5,'valu','val','value']],
		[1,[6,'20060228','20060401']],
		[2,[6,'20060228','20060430']],
		[1,[7,'2006011034','2006021034']],
	);
	my $loop = 0;
	foreach my $afilt (@filters){
		my @test = (
				[qw(row1 1 1.1 A 1D value01 20060125 20060125)],
				[qw(row2 2 2.1 B 2W value02 20060225 2006022501)],
				[qw(row3 3 3.1 C 3M value03 20060325 2006032501)],
				[qw(row4 4 4.1 D 4Y value04 20060425 2006042501)],
		);
		my $G = IBEX::GRID->new();
		add_rows($G,\@test);
		if($afilt->[1]){
			$G->add_filter(@{ $afilt->[1] });
			ok($G->has_filters(), "has filter $loop");
			ok($G->get_filter_strings(), "have filter strings $loop");
		}
		is($G->row_count(),$afilt->[0], "correct number of rows after filter $loop");
		if($afilt->[1]){
			$G->remove_filter(@{ $afilt->[1] });
		}
		ok(! $G->has_filters(), "! has filter $loop");
		ok(! $G->get_filter_strings(), "! have filter strings $loop");
		is($G->row_count(),4,"correct number of rows after remove_filter() $loop");
		$loop++;
	
	  my $file = $ROOT . 'root\\t\\file.grid';
  	our $IBEXGRID = $G;
  	my $out = redirect_stdout();
  	lib19html_render($file, 'ibex37');
  	like(${$out}, qr/<[^>]+>/, 'HTML content printed after lib19html_render');
  	
  	$IBEXGRID->{'filters'} = [['A','B']];
  	my $out = redirect_stdout();
  	lib19html_render($file, 'ibex37');
  	like(${$out}, qr/<[^>]+>/, 'HTML content printed after lib19html_render');
  	
  	$IBEXGRID->{'sorts'} = [['A','B']];
  	my $out = redirect_stdout();
  	lib19html_render($file, 'ibex37');
  	like(${$out}, qr/<[^>]+>/, 'HTML content printed after lib19html_render');
  	
  	my $out = redirect_stdout();
  	ok(lib19qs_extract($file, 'ig_s=1'), 'Can call lib19qs_extract ig_s');
  	ok(!lib19qs_extract($file, 'ig_sf=1'), 'Can call lib19qs_extract ig_sf');
  	ok(!lib19qs_extract($file, 'ig_sf=2'), 'Can call lib19qs_extract ig_sf');
  	ok(lib19qs_extract($file, 'ig_sf=0'), 'Can call lib19qs_extract ig_sf');
  	ok(!lib19qs_extract($file, 'ig_h=1'), 'Can call lib19qs_extract ig_h');
  	ok(lib19qs_extract($file, 'ig_faa=1'), 'Can call lib19qs_extract ig_faa');
    unlink $file;
	}
}

#add multiple filters, remove_all_filter()
{
	my @filters = (
		[1,1,2],
		[3,'A','C'],
	);
		my @test = (
				[qw(row1 1 1.1 A 1D value01 20060125 20060125)],
				[qw(row2 2 2.1 B 2W value02 20060225 2006022501)],
				[qw(row3 3 3.1 C 3M value03 20060325 2006032501)],
				[qw(row4 4 4.1 D 4Y value04 20060425 2006042501)],
		);
	my $G = IBEX::GRID->new();
	add_rows($G,\@test);

	foreach my $afilt (@filters){
		$G->add_filter(@{$afilt});
	}

	is(1,$G->row_count(),"correct row count after two filters");

	$G->remove_all_filter();

	is(4,$G->row_count(),"correct row count after removing all filters");
}

#add_sort(), remove_sort()
{
	for my $asort (1..7){
		my @test = (
				[qw(row2 2 2.1 B 2W value02 20060225 20060225)],
				[qw(row1 1 1.1 A 1D value01 20060125 2006012501)],
				[qw(row3 3 3.1 C 3M value03 20060325 2006032501)],
				[qw(row4 4 4.1 D 4Y value04 20060425 2006042501)],
		);
		my $G = IBEX::GRID->new();
		add_rows($G,\@test);
		$G->add_sort($asort);
		ok($G->has_sorts(), "has sorts $asort");
		ok($G->get_sort_strings(), "have sort strings $asort");
		is($G->fetch_row()->get_cell(0)->get_value(),'row1', "correct value after sort $asort");

		$G->add_sort($asort);
		ok($G->has_sorts(), "has sorts $asort");
		ok($G->get_sort_strings(), "have sort strings $asort");
		is($G->fetch_row()->get_cell(0)->get_value(),'row4', "correct value after sort $asort");

		$G->remove_sort($asort);
		ok(! $G->has_sorts(), "! has sorts $asort");
		ok(! $G->get_sort_strings(), "! have sort strings $asort");

		is($G->fetch_row()->get_cell(0)->get_value(),'row2',"correct value after remove_sort() $asort");
	}
}

#add_sort(), remove_sort()
{
		my @test = (
				[qw(row2 2 2.1 B 2W value02 20060225 20060225)],
				[qw(row1 1 3.1 A 1D value03 20060125 2006012501)],
				[qw(row3 3 1.1 C 3M value01 20060325 2006032501)],
				[qw(row4 4 1.1 D 4Y value04 20060425 2006042501)],
		);
		my $G = IBEX::GRID->new();
		add_rows($G,\@test);
		$G->add_sort(2);
		$G->add_sort(5);

		ok($G->has_sorts(), "has sorts $asort");
		ok($G->get_sort_strings(), "have sort strings $asort");
		is($G->fetch_row()->get_cell(0)->get_value(),'row3', "correct value after sort multiple");

		$G->add_sort(5);

		is($G->fetch_row()->get_cell(0)->get_value(),'row4', "correct value after sort multiple desc");

		$G->remove_all_sort();

		is($G->fetch_row()->get_cell(0)->get_value(),'row2',"correct value after remove_all_sort() $asort");
}

#add filters and sorts
{
	my @filters = (
		[1,2,3],
		[3,'B','D','C'],
	);
		my @test = (
				[qw(row6 1 1.1 A 1D value01 20060125 20060125)],
				[qw(row2 2 2.1 B 2W value02 20060225 2006022501)],
				[qw(row5 3 3.1 C 3M value03 20060325 2006032501)],
				[qw(row4 4 4.1 D 4Y value04 20060425 2006042501)],
		);
	my $G = IBEX::GRID->new();
	add_rows($G,\@test);

	foreach my $afilt (@filters){
		$G->add_filter(@{$afilt});
	}

	$G->add_sort(1);

	is(2,$G->row_count(),"correct row count after two filters");
	is($G->fetch_row()->get_cell(0)->get_value(),'row2',"correct value after sort $asort");

	$G->add_sort(1);

	is($G->fetch_row()->get_cell(0)->get_value(),'row5',"correct value after sort desc $asort");

	$G->remove_all_filter();
	$G->remove_all_sort();

	is(4,$G->row_count(),"correct row count after removing all filters");
	is($G->fetch_row()->get_cell(0)->get_value(),'row6',"correct value after remove_all_sort() $asort");
}

# Test various subroutines for printing stuff
# calWidget
my $out = redirect_stdout();
my $inputname = 'fooinput';
my $inputval = 'barval';
my $changeloc;
my $formnum = 0;
calWidget($inputname, $inputval, $changeloc, $formnum);
like(${$out}, qr/name="$inputname"/, "Found input name for calWidget");
like(${$out}, qr/Value="$inputval"/, "Found input value for calWidget");
unlike(${$out}, qr/changeloc/, "Did not find changeloc call for calWidget");
like(${$out}, qr/\Qdocument.forms[$formnum/, "Found expected form number for calWidget");

$out = redirect_stdout();
$changeloc = 1;
$formnum = 2;
calWidget($inputname, $inputval, $changeloc, $formnum);
like(${$out}, qr/name="$inputname"/, "Found input name for calWidget");
like(${$out}, qr/Value="$inputval"/, "Found input value for calWidget");
like(${$out}, qr/changeloc/, "Found changeloc call for calWidget");
like(${$out}, qr/\Qdocument.forms[$formnum/, "Found expected form number for calWidget");

# calJS
$out = redirect_stdout();
$formnum = 0;
calJS($formnum);
like(${$out}, qr/\Qdocument.forms[$formnum]/, "Found expected form number for calJS");

$out = redirect_stdout();
$formnum = 10;
calJS($formnum);
like(${$out}, qr/\Qdocument.forms[$formnum]/, "Found expected form number for calJS");

# bbq
$out = redirect_stdout();
my $rowlabel = 'Foo Row!';
bbq($rowlabel);
like(${$out}, qr/<TD CLASS="rowlabel">$rowlabel/, "Found expected row label for bbq");
like(${$out}, qr/onClick="\w*q\(\d\);"/, "Found onClick calls from bbq");

# mos
my $selmon = '01';
my $selname = 'month_sel';
my $selfield = 'month_field';
my %ret = mos($selmon, $selname, $selfield);
is(scalar(@{$ret{'month_data'}}), 12, 'Got 12 month entries from mos');
is($ret{'month_data'}->[int($selmon)-1]->{'selmonth'}, 1, 'Correct month is selected');
foreach(@{$ret{'month_data'}}) {
  my $month = IBEX::Time::abbrev_months(int($_->{'mnum'})-1);
  is($_->{'mval'}, $month, "Got expected month name ($month)");
}

# dys
my $selday = '14';
my %ret = dys($selday);
is(scalar(@{$ret{'day_data'}}), 31, 'Got 31 day entries from dys');
is($ret{'day_data'}->[int($selday)-1]->{'selday'}, 1, 'Correct day is selected');
foreach(1..31) {
  my $day = sprintf('%02d', $_);
  is($ret{'day_data'}->[int($_)-1]->{'dnum'}, $day, "Got expected day number ($day)");
}

# yrs
my $selyear = 2002;
my $selname = 'year_sel';
my $selfield = 'year_field';
my $begyear = 2000;
my $curryear = 2012;
my %ret = yrs($selyear, $selname, $selfield, $begyear, $curryear);
is(scalar(@{$ret{'year_data'}}), ($curryear - $begyear) + 1, 'Got expected number of entries from yrs');
foreach(@{$ret{'year_data'}}) {
  if ($_->{'ynum'} == $selyear) {
    ok($_->{'selyear'}, 'selyear flag set for correct year');
  } else {
    ok(!$_->{'selyear'}, 'selyear flag not set for incorrect year');
  }
}

# hrsf
my $selhr = 12;
my %ret = hrsf($selhr);
is(scalar(@{$ret{'hrsf_data'}}), 24, 'Got 24 entries from hrsf');
foreach(@{$ret{'hrsf_data'}}) {
  like($_->{'hfnum'}, qr/^\d{2}:00$/, 'Got expected hour display format from hrsf');
  like($_->{'hfval'}, qr/^\d{2}0000$/, 'Got expected hour value format from hrsf');
}
ok($ret{'hrsf_data'}->[int($selhr)]->{'selhrf'}, "Expected hour ($selhr) is selected from hrsf");

# hrst  
$selhr = '09';
my $selname = 'hrst_sel';
my %ret = hrst($selhr, $selname);
is(scalar(@{$ret{'hrst_data'}}), 24, 'Got 24 entries from hrst');
foreach(@{$ret{'hrst_data'}}) {
  like($_->{'htnum'}, qr/^\d{2}:00$/, 'Got expected hour display format from hrst');
  like($_->{'htval'}, qr/^\d{2}5959$/, 'Got expected hour value format from hrst');
}
ok($ret{'hrst_data'}->[int($selhr)-1]->{'selhrt'}, "Expected hour ($selhr) is selected from hrst");

# Test lib19_form
my $non_human = $DB->select_row("SELECT num FROM drs WHERE substring(shw,33,1)<>'Y'")->{'num'};
my $human = $DB->select_row("SELECT num FROM drs WHERE substring(shw,33,1)='Y'")->{'num'};

my $out = redirect_stdout();
$IBEX::AUTH::USER = $non_human;
lib19_form('ibex37', undef, 'C', 'rep75');
like(${$out}, qr/value="ibex37" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep75" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name=t value=csv CHECKED>/i, "CSV radio selected");
like(${$out}, qr/NAME="human" VALUE="Y">/i, "User-friendly display not selected");

my $out = redirect_stdout();
$IBEX::AUTH::USER = $human;
lib19_form('ibex49', undef, 'T', 'rep79');
like(${$out}, qr/value="ibex49" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep79" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name=t value=txt CHECKED>/i, "Tab-delimited radio selected");
like(${$out}, qr/NAME="human" VALUE="Y" CHECKED>/i, "User-friendly display selected");

my $out = redirect_stdout();
lib19_form('ibex50', undef, undef, 'rep80');
like(${$out}, qr/value="ibex50" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep80" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name=t value=xls CHECKED>/i, "Excel radio selected");
like(${$out}, qr/NAME="human" VALUE="Y" CHECKED>/i, "User-friendly display selected");

# Test lib19_dropdown
my $grid = IBEX::Permission::EXCLUDE_PERM() x 120;
my $ORG = {
  'opts' => (IBEX::Permission::EXCLUDE_PERM() x 255),
};

my $out = redirect_stdout();
lib19_dropdown($grid);
unlike(${$out}, qr/<SELECT/i, "No dropdowns found without necessary permissions");

my $out = redirect_stdout();
substr($grid, IBEX::Permission::TRIAGE(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
ok(!%{$enter_opts}, "No Enter dropdown options displayed");
ok(!%{$display_opts}, "No Display dropdown options displayed");

my $out = redirect_stdout();
substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_RN_CHART(), 1, IBEX::OrgOptions::YES());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
ok(!%{$enter_opts}, "No Enter dropdown options displayed");
my @display_options = ('nurse', 'vsum');
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
my @enter_options = ('rn', 'nn');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_MD_CHART(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
push(@display_options, 'files');
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'chart', 'xray', 'lab', 'cor');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::EXCLUDE_PERM());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::EXCLUDE_PERM());
substr($grid, IBEX::Permission::VISIT_HISTORY(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts);
_check_opts($display_opts, 'visits', 'visitl');

our $GLPAGE = 'ibex76';
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts);
_check_opts($display_opts, 'visits', 'visitl');

$GRD{2000} = 'X';
is(lib19g_nrq(2000, 'foo', 'bar', 'w'), undef, 'Expected undef return from lib19g_nrq');
is(lib19g_nrq(2000, 'foo', 'bar', 'x'), undef, 'Expected undef return from lib19g_nrq');
is(lib19g_nrq(2000, 'foo', 'bar', 'y'), undef, 'Expected undef return from lib19g_nrq');
is(lib19g(2000, 'foo', 'bar', 'y'), undef, 'Expected undef return from lib19g');
my $out = redirect_stdout();
$GRD{2000} = 'W';
lib19g_nrq(2000, 'foo', 'bar', 'w');
like(${$out}, qr/<option value=foo>bar<\/option>/i, 'Expected print from lib19_nrq');

$GLPAGE = undef;
my $out = redirect_stdout();
$ORG->{'gotrx'} = IBEX::OrgOptions::YES();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::WRITE_PERM());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@display_options, 'visits', 'visitl');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'alg');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PRESCRIPTIONS(), 1, IBEX::Permission::READ_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PRESCRIPTIONS(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'rx');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotmeds'} = IBEX::OrgOptions::YES();
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotrx'} = IBEX::OrgOptions::NO();
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = (grep { $_ ne 'rx' } @enter_options);
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotrx'} = IBEX::OrgOptions::YES();
my $out = redirect_stdout();
substr($grid, IBEX::Permission::CHANGE_PATIENT(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'curmeds', 'rx');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::MED_RECONCILIATION(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'medrec');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::MEDICATION_SVC(), 1, IBEX::Permission::WRITE_PERM());
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'medord');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'scanroot'} = 'E:\\';
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::IMAGING(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'scan');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADMISSION_REQ(), 1, IBEX::OrgOptions::CORE());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::ADMISSION_REQUEST(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'adm');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADMISSION_REQ(), 1, IBEX::OrgOptions::CORE_INTERFACE());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::TWO_STEP_TRIAGE(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::TRIAGE(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'readmit', '24hour', 'readmit2');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::LOG_CHART_VIEWS(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::AUDIT_CHART_VIEWS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@display_options, 'vues');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CHARGE_RPTS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'chrgs');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CHART_CODING(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'cpt');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::FINAL_DIAGNOSIS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'final');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::FORMS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'forms');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::INSTRUCTIONS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'inst');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::ORDERS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'ord', 'task');
push(@display_options, 'results');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::PATIENT_DOCUMENTS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'dsign');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::PATIENT_NOTES(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'comments');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::GREETER_PAGE_SORT(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::GREET(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::GREETER_PAGE_SORT(), 1, IBEX::OrgOptions::SORT_BY_DATE());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'greet');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::CALL_IN_SORT(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CALL_IN(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::CALL_IN_SORT(), 1, IBEX::OrgOptions::DATE());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'callin');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_RN_CHART(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@display_options = grep { $_ !~ /^(nurse)$/ } @display_options;
@enter_options = grep { $_ !~ /^(rn|as|nn)$/ } @enter_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::PULSECHECK_LITE(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = grep { $_ !~ /^(chrgs|cpt|final|forms|greet|callin|inst|task|ord|dsign|comments)$/ } @enter_options;
@display_options = grep { $_ !~ /^(results)$/ } @display_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_MD_CHART(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
lib19_dropdown($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = grep { $_ !~ /^(chart|xray|lab|cor)$/ } @enter_options;
@display_options = grep { $_ !~ /^(files|vsum)$/ } @display_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

sub add_rows{
	my $obj = shift;
	my @data = @TEST;
	if($_[0]){ @data = @{$_[0]}; }
	my $count = 0;
	foreach my $arow (@data){
		my $this_row = $obj->add_row(@{$arow});
		isa_ok($this_row,'IBEX::GRID::ARRAY');
		$count++;
	}
	is($count,$obj->row_count(),"correct number of rows after loading in add_rows() in test routine");
}

sub add_header {
	my $obj = shift;
	$obj->set_header([@BASELINE_COLUMN_NAMES]);
}

sub add_footer {
	my $obj = shift;
	my $this_footer = $obj->add_footer(@BASELINE_FOOTER_COLUMNS);
	isa_ok($this_footer,'IBEX::GRID::ARRAY');
}
sub baseline_strip {
	my $string = shift;
	$string =~ s/\s//g;
	$string =~ s/\t//g;
	$string;
}

sub cleanup {
  if ($DB && $res) {
    $DB->execute("UPDATE drs SET short_date_fmt=?, long_date_fmt=? WHERE site=?", $res->{'short_date_fmt'}, $res->{'long_date_fmt'}, $SITE);
  }
}

sub _check_opts {
  my $opts_hash = shift;
  my @opts_checks = @_;

  my $dd_type = $opts_hash->{'nurse'} ? 'Display' : 'Enter';
  is(keys(%{$opts_hash}), @opts_checks, "Expected number of options present in $dd_type dropdown from " . (caller())[2]);
  foreach(@opts_checks) {
    ok($opts_hash->{$_}, "$_ option present in $dd_type dropdown");
    delete $opts_hash->{$_};
  }

  unless(ok(!keys(%{$opts_hash}), "No options left over in $dd_type dropdown")) {
    diag("  Unexpected options left over in $dd_type dropdown: " . join(', ', map { "'$_'" } sort { lc $a cmp lc $b } keys (%{$opts_hash})));
  }
}

sub _get_ed {
  my $str_ref = shift;

  my @matches = (${$str_ref} =~ /(<SELECT.*?<\/SELECT>)/gsi);

  return @matches;
}

sub _get_opts {
  my @selects = @_;

  my @ret;

  foreach(@selects) {
    my %opts;
    my @lines = split(/\n+/, $_);
    foreach(@lines) {
      my ($value, $name) = ($_ =~ /<OPTION VALUE=([^"].*?[^"])>(.+)<\/OPTION>/i);
      next unless ($value =~ /\S/ && $name =~ /\S/);
      $opts{$value} = $name;
    }
    push(@ret, \%opts);
  }

  return @ret;
}

__DATA__
