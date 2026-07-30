# Tests for the IBEX::UPLOAD module

use Test::More 'no_plan';
use_ok('Win32::ODBC');
use_ok('TestMethods');
require_ok('lib45.ibx');

$DB = new Win32::ODBC('ibex');
$ROOT = get_root();
ok($ROOT,    "got root");
ok(-d $ROOT, "root is a valid directory");

%test_hash = (
  'a' => { 'transform'   => [ "s\/\\-\/\/g", "s\/\\s+\/\/g" ],
           'validate'    => ["/^\\d{11,11}\$/"],
           'order'       => -1,
           'required'    => 'yes',
           'maxlength'   => 11,
           'minlength'   => 11,
           'displayname' => 'A code',
  },
  'b' => { 'transform'   => [ "s\/\\-\/\/g", "s\/\\s+\/\/g" ],
           'validate'    => ["/^\\d*\$/"],
           'order'       => -1,
           'required'    => 'no',
           'maxlength'   => 20,
           'minlength'   => 0,
           'displayname' => 'B code',
  },
  'c' => { 'transform'   => [ "s\/\\-\/\/g", "s\/\\s+\/\/g" ],
           'validate'    => ["/^\\d*\$/"],
           'order'       => -1,
           'required'    => 'no',
           'maxlength'   => 20,
           'minlength'   => 0,
           'displayname' => 'C code',
  },
);

# Column numbering starts at 1 for uploads, so all of these entries will fail
# because the internal 'bogus' value for column 0 will not pass the mapped
# column validation lists above.
%test_map = (
  1 => { 0 => 'b',    1 => 'b',    2 => 'c' },
  2 => { 0 => 'a',    1 => 'a',    2 => 'c' },
  3 => { 0 => 'skip', 1 => 'b',    2 => 'c' },
  4 => { 0 => 'a',    1 => 'c',    2 => 'c' },
  5 => { 0 => 'a',    1 => 'skip', 2 => 'c' },
  6 => { 0 => 'b',    1 => 'a',    2 => 'c' },
  7 => { 0 => 'a',    1 => 'b',    2 => 'c' },
);

create_upload();

my $upobj = new IBEX::UPLOAD($upfile, \%test_hash, $ROOT);
ok(defined($upobj), 'new() works');
for (sort keys %test_map) {
  my %mapp = %{ $test_map{$_} };
  $upobj->upload(\%mapp);
  $DB->Sql(
    "CREATE TABLE #frmtemp (
	[ndc] [char] (17) NOT NULL ,
	[dnum] [char] (10) NOT NULL ,
	[svc] [char] (20) NOT NULL ,
	[aliencode] [char] (20) NOT NULL ,
	[usradd] [int] NOT NULL ,
	[dateadd] [char] (14) NOT NULL ,
	[multum] [int] NULL ,
	[site] [tinyint] NULL ,
	[inpat] [char] (1) NULL ,
	[outpat] [char] (1) NULL ,
	[pyxis] [char] (1) NULL
  ) ON [PRIMARY]"
  );
  my $cnt = 0;
  while (defined($row = $upobj->getnextrow())) {
    my %upload = %$row;
    if (scalar(keys(%upload)) > 1) {
      $DB->Sql('use multum');
      $DB->Sql("SELECT multum, dnum FROM multum_ndcdnum WHERE ndc = '$upload{a}'");
      $DB->FetchRow();
      my $dnum   = $DB->Data('dnum');
      my $multum = $DB->Data('multum');
      $DB->Sql('use tempdb');
      $DB->Sql(
        "insert into #frmtemp(ndc,dnum,svc,aliencode,usradd,dateadd,multum,site,inpat,outpat,pyxis)
	         values('$upload{a}','$dnum','$upload{b}','$upload{c}',1685,'$date','$multum',1,'N','N','N')");
      ($ERN, $ERT, $ERC) = $DB->Error();
      if   ($ERN > 0) { $upobj->adderr("$ERT"); }
      else            { $cnt++; }
    }
  }

  open(TEMPUP, $ROOT . 'temp' . $IBEX::DIR . 'lib45_upload.txt');
  my $errstr = "";
  my $rcnt   = 0;
  while (<TEMPUP>) {
    if ($_ =~ /^Required/ || $_ =~ /^Multiple/) {
      $err = 1;
      if ($_ =~ /^Required:\s(.+)$/) {
        my $str = $1;
        $errstr .= "$str is required for the upload.\n";
      }
      if ($_ =~ /^Multiple\sMapping:\s(.+)$/) {
        my $str1 = $1;
        $errstr .= "$str1 mapped twice.\n";
      }
    }
    $rcnt++ if (split(/\t/, $_))[1] =~ /^I/;
  }
  my $totalerr = $rcnt + @{ $upobj->{'err'} };
  if ($totalerr > 0) {
    $errstr .= "Formulary added = $cnt\n";
    $errstr .= "Failed entries = $totalerr\n";
  }
  if ($errstr =~ /\S/) {
    isnt($errstr, '', "Errors occurred during the upload process\n$errstr");
  } else {
    ok($cnt, "Upload succeeded.Formulary added = $cnt");
  }
}

chdir($ROOT . '\\root');

create_upload();
# This upload starts at 1, so it should work, but we're going to use it for
# adding errors.
my $upobj = new IBEX::UPLOAD($upfile, \%test_hash, $ROOT);
$upobj->upload({ 1 => 'a',    2 => 'b',    3 => 'c' });
my $err_text = "This is bad";
while (defined($row = $upobj->getnextrow())) {
  my %upload = %$row;
  $upobj->adderr($err_text);
}

# Test basic preview display
my $preview = $upobj->preview();
my $row_count = (grep { /\S/ && /\w+/ }@upload_content);
foreach(@upload_content)  {
  foreach(split(/\s+/, $_)) {
    chomp;
    next unless /\S/;
    like($preview, qr/\Q<TD CLASS="grid">$_<\/TD>/, "Found upload content ($_) in preview");
  }
}
like($preview, qr/Total rows: $row_count/i, "Preview lists all $row_count rows");

# Test result limiting in preview
foreach my $limit (1 .. $row_count - 1) {
  my $preview = $upobj->preview($limit);
  my @rows = ($preview =~ /<TR CLASS="data_row\d">/g);
  like($preview, qr/Rows displayed: $limit\b/i, "Preview lists row limit ($limit)");
  like($preview, qr/Total rows: $row_count/i, "Preview lists all $row_count rows when limited");
  is(@rows, $limit, "Correct number of rows displayed when limited");
}

# Test error display
my $err = $upobj->showerr();
like($err, qr/\QFailed entries = $row_count/i, "Error display shows all rows failed");
my @matches = ($err =~ /<TR CLASS="data_row\d">/g);
is(@matches, $row_count, "Found expected number of error rows");

my $err4 = $upobj->showerr('This is invalid');

my $err = $upobj->showerr(IBEX::UPLOAD::UPLOAD_OPEN_ERR());
like($err, qr/^\s*[^<]+<br>\s*$/, "Simple error output for UPLOAD_OPEN_ERR looks correct");

my $err2 = $upobj->showerr(IBEX::UPLOAD::UPLOAD_FILE_EMPTY());
isnt($err2, $err, "UPLOAD_FILE_EMPTY error differs from UPLOAD_OPEN_ERR error");
like($err2, qr/^\s*[^<]+<br>\s*$/, "Simple error output for UPLOAD_FILE_EMPTY looks correct");

my $err3 = $upobj->showerr(IBEX::UPLOAD::TEMP_FILE_OPEN_ERR());
isnt($err3, $err, "TEMP_FILE_OPEN_ERR error differs from UPLOAD_OPEN_ERR error");
isnt($err3, $err2, "TEMP_FILE_OPEN_ERR error differs from UPLOAD_FILE_EMPTY error");
like($err3, qr/^\s*[^<]+<br>\s*$/, "Simple error output for TEMP_FILE_OPEN_ERR looks correct");

# Should give UPLOAD_OPEN_ERR output
unlink($upobj->{'upfile'});
my $preview = $upobj->preview();
is($preview, $err, "Proper error message displayed when upload file is missing");

# Should give UPLOAD_FILE_EMPTY output
open my $t, '>', $upobj->{'upfile'};
close $t;
my $preview = $upobj->preview();
is($preview, $err2, "Proper error message displayed when upload file is empty");

my $user_output = display_upload('user');
like($user_output, qr/\Qaction="ibex3i.ibx"/i, 'Found expected form action for user');
like($user_output, qr/\Qvalue="Upload User IDs"/i, 'Found expected submit value for user');

my $test_output = display_upload('test');
like($test_output, qr/\Qaction=""/i, 'Found empty action with invalid upload type');
like($test_output, qr/\Qvalue="Upload\E\s*"/i, 'Found default submit value for invalid upload type');

create_upload();
my $upobj = new IBEX::UPLOAD($upfile, \%test_hash, $ROOT);
$test_hash{'c'}->{'and'} = 'a';
$upobj->upload({ 1 => 'a',    2 => 'b',    3 => 'c' });
my $err = $upobj->showerr();
like($err, qr/\Q_and_/i, "Column AND'ing present");

create_upload();
my $upobj = new IBEX::UPLOAD($upfile, \%test_hash, $ROOT);
delete $test_hash{'c'}->{'and'};
$test_hash{'c'}->{'required'} = 'yes';
$test_hash{'c'}->{'displayname'} = undef;
$test_hash{'c'}->{'or'} = 'b';
$test_hash{'c'}->{'unique'} = 'yes';
$test_hash{'c'}->{'order'} = 1;
$upobj->upload({ 1 => 'a',    2 => 'b',    3 => 'c' });
my $err = $upobj->showerr();
like($err, qr/\Q_or_/i, "Column OR'ing present");

create_upload();
$test_hash{'c'}->{'displayname'} = 'C code';
$test_hash{'c'}->{'order'} = -1;
my $upobj = new IBEX::UPLOAD($upfile, \%test_hash, $ROOT);
$upobj->upload({ 1 => 'c',    2 => 'b',    3 => 'c' });
my $err = $upobj->showerr();
like($err, qr/$req is required for the upload/i, "Required column displayed in error");
like($err, qr/$dup mapped twice/i, "Repeat mapping of column displayed in error");
like($err, qr/Failed entries\s*=\s*0/i, "No failed entries");

create_upload(1);
$test_hash{'a'}->{'required'} = 'no';
$test_hash{'b'}->{'required'} = 'no';
$test_hash{'c'}->{'required'} = 'no';
$test_hash{'a'}->{'validate'} = [];
$test_hash{'b'}->{'validate'} = [];
$test_hash{'c'}->{'validate'} = [];
my $upobj = $upobj->new($upfile, \%test_hash, $ROOT);
$upobj->upload({ 1 => 'b'});
$upobj->{'err'} = [];
my $err = $upobj->showerr();
like($err, qr/Failed entries\s*=\s*0/i, "No failed entries");

sub create_upload {
  my $limit = shift;

  $upfile = $ROOT . 'temp' . $IBEX::DIR . 'upload.txt';
  unlink($upfile);
  @content = @upload_content = <DATA> unless(@upload_content);
  if ($limit) {
    @content = $upload_content[-1];
  }
  open my $UPFILE, '>', $upfile;
  print $UPFILE @content;
  close $UPFILE;
}

__DATA__
000-56017475	456	2353245
57866109003	634564	568932
49483000501	2345	6456
00039006011	2345
53489035501	2134	dfgsd
61748001401
00006001958
74300000442	123456
00002035102	asdf	fadsf
54569480700	1302245
67546021221	ECC2000
123456			1234556	123456
						1111222
111111			2222222	333333

111					111
98765432101	1234	5678
67546021221
54569480700	49483000501
49483000501	2345	6456
