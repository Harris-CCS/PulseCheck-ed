## lib31.t
##
## Tests basic functions of lib31
##

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use strict;
use Test::More 'no_plan';
use TestMethods;
use File::Copy;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Patient');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
require_ok('lib31.ibx');

my $site = $IBEX::AUTH::USER_SITE = 255;
my $ibex = IBEX::Time::timestamp();
my $scan_idx_type = 'AL';
my $test_scan = 'scan';
my $test_scanroot = get_root_root() . 't\\' . $test_scan;
my %pat = (
  'ibex'    => $ibex,
  'lname'   => 'Doe',
  'fname'   => 'John',
  'mname'   => 'M',
  'suffix'  => 'Jr',
  'site'    => $site,
  'medrec'  => '999',
  'acctnum' => '99999999999',
  'age'     => 0,
  'ageunits' => '',
  'gender'  => 'M',
  'bed'     => '',
  'resident' => 0,
  'doctor'  => 0,
  'dob'     => '',
  'primarynurse' => 0,
  'triagenurse' => 0,
  'chargenurse' => 0,
  'eun'     => '',
  'admitday' => 0,
  'race'    => '',
  'ssn'     => '',
  'acuity'  => '',
  'exitcode' => '',
  'concode' => '',
  'readytogo' => '',
  'admitarea' => '',
  'admitroom' => ''
);

my $DB = IBEX::DB->create();

my $org = $DB->select_row('SELECT * FROM org WHERE site=?', $site);
my $scanroot = $org->{'scanroot'};

my $date_path = $scanroot . '\\' . IBEX::IMAGES::get_date_path($ibex);
IBEX::Utils::create_directory($date_path);
my $image_path    = get_root_root() . 't\\test_scan.jpg';
my $test_pdf_path = get_root_root() . 't\\test_pdf.pdf';
my $corrupt_image = get_root_root() . 't\\test_corrupt.tif';
my $corrupt_pdf   = get_root_root() . 't\\test_corrupt.pdf';

ok(IBEX::IMAGES::is_valid_file($image_path), "$image_path passes is_valid_file() checks");

my %copy_patient = %{$DB->select_row('SELECT * FROM pat WHERE site=?', $site)};
@copy_patient{keys %pat} = @pat{keys %pat};
table_insert('pat', \%copy_patient);

my $patient = IBEX::Patient->new({'ibex' => \%copy_patient, 'site' => $org});

my %idx_res = %{$DB->select_row("SELECT * FROM idx WHERE site=? AND name>' '", 1)};
@idx_res{'site','type','name','status','id'} = ($site, $scan_idx_type, $test_scanroot, 'A', 'SR1');
delete $idx_res{'idx_id'} if $idx_res{'idx_id'};
table_insert('idx', \%idx_res);

my $date_path = $test_scanroot . '\\' . IBEX::IMAGES::get_date_path($ibex);
IBEX::Utils::create_directory($date_path);

my $losecs = 1000;
my $outfile  = $date_path . "\\$ibex.001.jpg";
my @delete_files = ($outfile);
unlink($outfile) if (-e $outfile);
ok(!IBEX::IMAGES::scanfiles("$test_scanroot\\", $ibex), "Did not find a scan in scanroot");
copy($image_path, $outfile);

ok(IBEX::IMAGES::scanfiles("$test_scanroot\\", $ibex), "Found scan in expected location");
ok(!IBEX::IMAGES::scanfiles("$test_scanroot\\",$ibex.'1'), "Scanfiles returned nothing when scan prefix did not match");
my $new_scanroot = $test_scanroot;
$new_scanroot =~ s/\W+$//;
ok(IBEX::IMAGES::scanfiles($new_scanroot, $ibex), "Found scan when scanroot is missing trailing directory separators");

$losecs++;
my @d;
push(@d,[(qw(1 2 3))],[(qw(1 2 $ibex))],[$losecs]);
my @BOX = (qw($pat{'lname'} $pat{'fname'} $pat{'medrec'} $pat{'acctnum'}));

my $infile = $outfile;
$outfile =~ s/(\d{14})\./$1$losecs./;
my $infile2 = $infile;
$infile2 =~ s/\.001\./$losecs./;
copy($infile, $infile2);
push(@delete_files, $outfile, $infile2);
open(LIB31OUT, '>', $outfile);
ok(IBEX::IMAGES::print_scan($infile), "Success print_scan");
close LIB31OUT;
ok(-e $outfile && -s $outfile,"Success print_scan file creation");

unlink($infile) if (-e $infile);
unlink($outfile) if (-e $outfile);

ok(IBEX::IMAGES::print_images($outfile,\%pat,\@d,["$test_scanroot"]), "Success print_images");

my $patname = $patient->get_name({'truncate' => 1});
open my $f, '<', $outfile;
my ($found_medrec, $found_acctnum, $found_name);
while(<$f>) {
  if (/MedRec:\s+$pat{'medrec'}/i) {
    $found_medrec = 1;
  } elsif (/Acctnum:\s+$pat{'acctnum'}/i) {
    $found_acctnum = 1;
  } elsif (/Name:\s+$patname/i) {
    $found_name = 1;
  }
}
close $f;
ok($found_medrec, "Found patient's medrec in output file");
ok($found_acctnum, "Found patient's account number in output file");
ok($found_name, "Found patient's name (in proper format) in output file");

ok(IBEX::IMAGES::get_image_path($ibex, $site), "Success for get_image_path with ibex and site");
ok(!IBEX::IMAGES::get_image_path(undef, $site), "Failure for get_image_path without ibex");
unlink($_) foreach(@delete_files);
ok(!IBEX::IMAGES::get_image_path($ibex, $site), "No images remain for patient $ibex");

my @extension_tests = (
  ['file.JPG',    'jpg'],
  ['file',        ''   ],
  ['foo.bar.tif', 'tif'],
  ['123.pdf',     'pdf'],
  ['file.gif',    'gif'],
);
foreach(@extension_tests) {
  is(IBEX::IMAGES::file_extension($_->[0]), $_->[1], "Received expected file extension from '$_->[0]'"); 
}

my @conversion_extension_tests = (
  ['file.JPG',       'jpg'],
  ['file',           ''   ],
  ['foo.bar.tif',    'jpg'],
  ['123.pdf',        'jpg'],
  ['test_scan.jfif', 'jpg'],
  ['test_scan.tiff', 'jpg'],
  ['file.gif',       ''   ],
);
foreach(@conversion_extension_tests) {
  is(IBEX::IMAGES::conversion_extension($_->[0]), $_->[1], "Received expected conversion file extension from '$_->[0]'"); 
}

my @list_tests = (
  ['file.JPG',  2, ['file-0.jpg', 'file-1.jpg']],
  ['file1.pdf', 1, ['file1.pdf']],
  ['file',      2, ['file-0', 'file-1']],
);

foreach(@list_tests) {
  my @list = IBEX::IMAGES::multi_page_list($_->[0], $_->[1]);
  is_deeply(\@list, $_->[2], "Return from multi_page_list() has correct files");
}

ok(!IBEX::IMAGES::is_valid_file('foo.bar'), 'File with unsupported extension fails is_valid_file() checks');
ok(!IBEX::IMAGES::is_valid_file('foo.jpg'), 'File with supported extension but 0 pages (corrupt/missing) fails is_valid_file() checks');

foreach my $ext ('jpg', 'JPEG', 'jfi', 'jfif', 'tif', 'TIff', 'pdf') {
  ok(IBEX::IMAGES::is_valid_extension($ext), "File extension '$ext' is valid"); 
}
ok(!IBEX::IMAGES::is_valid_extension('psp'), "File extension 'psp' is not valid");

my $dtfl = get_root() . 'inc\\' . $site . '\\dtfl.txt';
my $dtfl_bak = $dtfl . '.bak';
rename($dtfl, $dtfl_bak) if (-e $dtfl);

my @convert_tests = (
  ['file.foo',     0],
  ['file.jpeg',    0],
  [$test_pdf_path, 5],
  ['file.tiff',    0],
  [$image_path,    1],
  [$corrupt_image, 0],
  [$corrupt_pdf,   0],
);
foreach(@convert_tests) {
  my @files = @{IBEX::IMAGES::convert_format($_->[0])};
  is(@files, $_->[1], "convert_format('$_->[0]') returned expected number of converted files"); 
  
  # Make sure the converted images are RGB
  if ($_->[1]) {
    foreach my $file (@files) {
      next unless -e $file;
      my $colorspace = colorspace($file);
      is($colorspace, 'RGB', 'Converted image has RGB colorspace');
      unlink $file if ($file =~ /temp/);
    }
  }
  if ($_->[0] !~ /\.jp/) {
    unlink @files;
  }
  if ($_->[0] =~ /\Qtest_corrupt.pdf/) {
    ok(-e $dtfl, 'DTFL entry created for failure during conversion');
  }
  unlink $dtfl; 
}

foreach my $colorspace('BW', 'GRAY', 'RGB') {
  my $colorspace_file = $image_path;
  $colorspace_file =~ s/\.jpg$/_new.jpg/;
  copy($image_path, $colorspace_file);
  
  my $size = (-s $colorspace_file);
  my $new_file = IBEX::IMAGES::convert_colorspace($colorspace_file, $colorspace);
  like($new_file, qr/\S/, "convert_colorspace() returned a file path for '$colorspace'");
  isnt($new_file, $colorspace_file, 'Returned file is not the same as the source file');
  isnt((-s $new_file), $size, 'Returned file has a different size than the original file');
  is(colorspace($new_file), $colorspace, 'Converted image has expected colorspace');
  unlink $new_file if ($new_file =~ /temp/);
}

ok(!IBEX::IMAGES::convert_colorspace('foo.bar', 'BW'), 'convert_colorspace() failed for file that does not exist');
ok(!IBEX::IMAGES::convert_colorspace($corrupt_pdf, 'GRAY'), 'convert_colorspace() failed for file that is corrupt');

unlink $dtfl;
rename($dtfl_bak, $dtfl) if (-e $dtfl_bak);

sub cleanup {
  # Remove created files
  unlink($_) foreach(@delete_files);

  # Remove the directory structure created to store test files
  my $date_path = $test_scan . '\\' . IBEX::IMAGES::get_date_path($ibex);
  my @path_parts = split(/\W+/, $date_path);
  my $i = 1;
  foreach(@path_parts) {
    my $path = $test_scanroot . '\\' . join('\\', @path_parts[-3..-$i]);
    rmdir $path;
    $i++;
  }

  # Undo database changes
  if ($DB) {
    $DB->execute('DELETE FROM pat WHERE ibex=? AND site=?', $ibex, $site);
    $DB->execute('DELETE FROM idx WHERE type=? AND site=? AND name=?', $scan_idx_type, $site, $test_scanroot);
  }
}

# Determine the colorspace of a provided image
sub colorspace {
  my $file = shift;
  
  my $cmd = get_root() . '\\utils\\ImageMagick\\identify -verbose "' . $file . '"';
  chomp(my $res = `$cmd`);
  if ($res =~ /Type: (\w+)/) {
    if ($1 eq 'Grayscale') {
      my ($histogram, %colors);
      foreach (split(/\n/, $res)) {
        if (/^\s+Histogram:/) {
          $histogram = 1;
          next;
        }
        next unless $histogram;
        last if $histogram && !/^\s*\d+:/;
        my ($count) = (/^\s*(\d+):/);
        if (/black/) {
          $colors{'black'} += $count;
        } elsif (/white/) {
          $colors{'white'} += $count;
        } else {
          $colors{'other'} += $count;
        }
      }
      if (($colors{'black'} + $colors{'white'}) > $colors{'other'}) {
        return 'BW';
      }
      return 'GRAY';
    } 
  }
  if ($res =~ /Colorspace: (\w+)/) {
    return $1; 
  }
  
  return '';
}