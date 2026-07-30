use strict;

# Package: TestMethods
#
# Purpose: Helper routines for the test framework
#
# Methods: check_html
#          check_json
#          drug_db_info
#          fetch_page
#          get_2x_files
#          get_admin_user_num
#          get_base
#          get_field
#          get_file_description
#          get_file_list
#          get_package_constants
#          get_root
#          get_root_root
#          get_test_patient
#          get_test_site
#          get_test_user
#          redirect_stderr
#          redirect_stdout
#          set_field
#          site_login
#          table_insert
#          test_object
#          vss_checkin
#          vss_checkout
#          vss_command
#          vss_file_info
#          vss_last_comment
#          vss_last_modified
#          _activate_user
#          _add_test_user
#          _check_for_existing_patient
#          _clean_file_for_vss
#          _clean_test_user_type
#          _create_fake_patient
#          _create_test_user_init
#          _get_admin_user_num
#          _get_path
#          _get_possible_list_files
#          _get_subs
#          _get_test_user_data
#          _is_current_code
#          _load_docprogs
#          _load_files
#          _read_file
#          _read_list_file
#          _write_list_file

package TestMethods;
use CommandLine;
use Cwd;

# List files created by this package expire (get deleted) after the number of
# minutes specified by this constant.
use constant LIST_FILE_EXPIRATION => 60;

use constant P4PORT => 'ross-perforce:1666';

# VSS config options
use constant {
  # Path to ss.exe
  VSS => '//picischi-public/sourcesafe_repo$/win32/ss.exe',

  # Default VSS username
  USERNAME => 'Rrarey',
};

# fake user names
use constant USER_NAME => {
    'A' => 'Administrator',
    'D' => 'Doctor',
    'N' => 'Nurse',
    'S' => 'Associate',
};

use constant DEFAULT_ORG_OPTS => 'YYNFFTNNYYPNYYYANAYNNYCNOYNANNNNNNYYYYPPNNNYYYYNYYDAPPPPXXXPPNNTYDPPAPAPPAPPPPPNYYYYYNYYPYYYYFYJVYIIPPAYYYNYN130YYYYYYNYAAAPPAAPNYPYYNAYYPPPPYYYY1YYAAAPPPAPPNYPYBYCPXXXXXXXXNNMPPPZONPNYYYYPPYY1Y31YYNRPANYIPCF11YYNNBYYYYMMYXNNPNYYN1YYNYNYMYYYNYDNYYYYYYN';

use IBEX::DB;
use IBEX::DrugDB;
use IBEX::Time;
use Test::More;
use Test::Exception;
use HTML::Lint;
use JSON;
use Exporter 'import';
our @EXPORT = qw(
  check_html
  check_json
  drug_db_info
  fetch_page
  get_2x_files
  get_base
  get_field
  get_file_description
  get_file_list
  get_root
  get_root_root
  get_test_patient
  get_test_site
  get_test_user
  redirect_stderr
  redirect_stdout
  set_field
  site_login
  table_insert
  test_object
  vss_checkin
  vss_checkout
  vss_command
  vss_file_info
  vss_last_comment
  vss_last_modified
);

# Drug database types
use constant {
  MULTUM_DRUG_DB_TYPE  => 'M',
  FDB_DRUG_DB_TYPE     => 'F',
  CAN_FDB_DRUG_DB_TYPE => '1',
};

my $list_file_prefix = 'test_files';

my (@two_x_files, %docprogs);

# The following code will inactivate any sites that were activated by get_test_site
my $original = {};
my @ibex_deletes;
END {
  my $DB = IBEX::DB->create();
  if (keys %{$original}) {
    foreach my $table (keys %{$original}) {
      my $orig = $original->{$table};
      foreach my $where (keys %{$orig}) {
        my $fields = $orig->{$where};
        if (keys %{$fields}) {
          $DB->execute("UPDATE $table SET ".join(', ', map({"$_=?"} keys(%{$fields})))." WHERE $where", values(%{$fields}));
        }
      }
    }
  }
  if (@ibex_deletes) {
    foreach my $info (@ibex_deletes) {
      $DB->execute("delete from $info->{'table'} where ibex = ?", $info->{'ibex'});
    }
  }
}
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };

$IBEX::AUTH::MasterPage->org(255);

# Method:  check_html
# Purpose: check if the html is valid
# Params:  0: html string or file (file should start with c:, \ or /)
#          1: test comments
# Returns: pass or fail
sub check_html {
  my $html = shift;
  my $comment = shift;
  my $pass = 1;

  if ($html =~ /^(\w:|\\|\/)/) {
    $html = _read_file($html);
  }

  my $lint = HTML::Lint->new();
  $lint->only_types( HTML::Lint::Error::STRUCTURE );

  $lint->parse($html);
  if (!ok( !$lint->errors, $comment )) {
    diag($_->as_string) foreach ($lint->errors);
    $pass = 0;
  }
  return $pass;
}

# Method:  check_json
# Purpose: check if the json is valid
# Params:  0: json string or file (file should start with c:, \ or /)
#          1: test comments
# Returns: pass or fail
sub check_json {
  my $json = shift;
  my $comment = shift;

  if ($json =~ /^(\w:|\\|\/)/) {
    $json = _read_file($json);
  }

  return lives_ok { from_json($json); } $comment;
}

use Data::Dumper;
sub drug_db_info {
  my $site = shift;

  my $drug_db = IBEX::DrugDB->new($site || 255);
  my $db_name = $drug_db->database_name();

  my $db = IBEX::DB->create();
  my $res = $db->select_row("SELECT * from $db_name..database_info");
  my $drug_db_type =
    ( $res->{'vendor'} eq 'VantageRx' && $res->{'domain_name'} eq 'United States' ) ? MULTUM_DRUG_DB_TYPE :
    ( $res->{'vendor'} eq 'FDB'       && $res->{'domain_name'} eq 'United States' ) ? FDB_DRUG_DB_TYPE :
    ( $res->{'vendor'} eq 'FDB'       && $res->{'domain_name'} eq 'Canadian' )      ? CAN_FDB_DRUG_DB_TYPE : 'X';
  my $version = int $res->{'data_version'};

  diag('Testing using ' . $res->{'vendor'} . ' / ' . $res->{'domain_name'} . ' data. (' . $version . ')' );

  return wantarray ? ($drug_db_type, int $version) : $drug_db_type;
}

our $fetch_count = 0;
sub fetch_page {
  my ($mech, $url) = @_;

  $url = "http://localhost/$url" unless $url =~ /^http/i;

  eval { $mech->get($url); };
  if ($@ && $@ =~ /ibex00/) {
    if (++$fetch_count < 5) {
      sleep(1);
      fetch_page($mech, $url);
    } else {
      diag("Error fetching $url: $@");
      return 0;
    }
  } elsif (!$@) {
    $fetch_count = 0;
  }

  return 1;
}


# Method:  get_2x_files
#
# Purpose: Get the list of 2.x files.
#
# Params:  1: $ROOT
#
# Returns: List of 2.x files in $ROOT
sub get_2x_files {
  my $ROOT = shift || get_root();

  get_file_list($ROOT) unless (@two_x_files);

  return @two_x_files;
}

# Method:  get_admin_user_num
# Purpose: Find a valid administrator from the site
#           first try the test user admin, then try any admin
# Params:  0: site
# Returns: admin user's num if found
sub get_admin_user_num {
  my $site = shift;

  return _get_admin_user_num( $site );
}

# Method:  get_base
# Purpose: find all the package's parent classes
# Params:  array of file lines
# Returns: list of package names
sub get_base {
  my @base;
  while (my $line = shift) {
    last if ($line =~ /^sub /);

    if ($line =~ /^use base[^'\(]*(.*)$/) {
      my $first = $1;
      $first =~ tr/'\(\);//d;
      $first =~ s/^\s*//;
      $first =~ s/\s*$//;
      @base = split /[,\s]+/, $first;
    } elsif (@base && $line =~ /^[^\w:]*([\w:]+)/) {
      push @base, $1;
    }
    if (@base && $line =~ /;\s*$/) {
      last;
    }
  }

  ## find any grandparent classes
  CLASS_LOOP: foreach my $base_class (@base) {
    my $base_name = $base_class;
    $base_name =~ s/::/\//g;
    $base_name .= '.pm';
    foreach my $inc_dir (@INC) {
      my $base_class_file_location = $inc_dir . '/' . $base_name;
      if (-e $base_class_file_location) {
        if (open my $class_file, '<', $base_class_file_location) {
          my @class_lines = <$class_file>;
          push @base, get_base(@class_lines);
          close $class_file;

          ## we found one, so look at the next base class
          next CLASS_LOOP;
        }
      }
    }
  }
  return @base;
}

# Method:  get_field
# Purpose: ger a table field
# Params:  0: table
#          1: where clause
#          2 .. x: 1 or more field names
# Returns: number of rows updated
sub get_field {
  my $table = shift;
  my $where = shift;
  my @fields = @_;

  my $DB = IBEX::DB->create();
  return ( $DB->select_row('SELECT ' . join ( ',', @fields ) . " FROM $table WHERE $where" ) );
}

# Method:  get_file_description
#
# Purpose: Return the description of a file from docprogs.txt
#
# Params:  0: Full path to file
#
# Returns: File description
sub get_file_description {
  my $file = lc(shift);

  $file =~ tr/\\/\\/s;                     # Smoosh extra delimiters
  $file =~ s/^.*?\W+ibex\W+(?:root\W+)?//; # Remove start of path
  $file =~ s/\..+$//;                      # Remove file extension

  _load_docprogs();

  return $docprogs{$file};
}

# Method:  get_file_list
#
# Purpose: Retrieve a list of files in $ROOT\root, $ROOT\root\IBEX,
#          and all subdirectories of $ROOT\root\IBEX.  2.x code and
#          files with extensions that we do not care to test are
#          automatically removed.
#
# Params:  1: $ROOT
#          2: Optional flag to force regeneration of the list and
#             not store the list file, and include files in the
#             javascript subdirectory
#
# Returns: List of files
sub get_file_list {
  my $root_root = get_root_root(shift);
  my $additional_files = shift;

  my $test_dir = $root_root . 't';

  # If we have a recent file listing, use that so we don't have to scan
  # through the directories and the files to get a list
  my ($list_file, $list_2x_file);
  my @existing_list = _get_possible_list_files($test_dir);

  # Order the files from most recent to oldest (but there should only be
  # one file if I wrote this code correctly anyway)
  foreach (sort { $b cmp $a } @existing_list) {
    /(\d{14})/;
    if ($1) {
      my $timestamp = $1;

      # We'll use this list if it's less than an hour old
      if (IBEX::Time::diff_minutes($timestamp) < LIST_FILE_EXPIRATION) {
        $list_file = $_;
        $list_2x_file = $list_file_prefix . '2x' . $timestamp;
        last if ($list_file && $list_2x_file);
      }
    }
  }

  my @files;

  # Use the list if we found it
  if ($list_file =~ /\S/ && !$additional_files) {
    @files = _read_list_file("$test_dir\\$list_file");
    @two_x_files = _read_list_file("$test_dir\\$list_2x_file");
  # Otherwise build a list and delete all other list files that may exist
  } else {
    opendir(ROOT, $root_root) || die "Could not open root $!";
    my @temp_files = map { $_ = "$root_root\\$_" } readdir(ROOT);
    closedir(ROOT);

    my @extensions = qw(ibx pm pl mpex);
    my %list;
    _load_files($root_root, 'IBEX', \%list);
    if ($additional_files) {
      _load_files($root_root, 'javascript', \%list, 1);
      push(@extensions, 'js');
    }
    push(@temp_files, (sort {$a cmp $b} keys(%list)));
    my $extension_list = join('|', @extensions);
    @files = _is_current_code(grep { /\.(?:$extension_list)$/ } @temp_files);

    _write_list_file($test_dir, @files) unless $additional_files;
  }

  return @files;
}

# Method:  get_package_constants
#
# Purpose: Retrieve a list of constants in a given package
#
# Params:  1: package whose constants you want
#
# Returns: List of files
sub get_package_constants {
  my $pkg = shift;
  return unless defined $pkg;

  my @constants;
  {
    no strict 'refs';
    my $stash = $pkg . '::';

    foreach my $name (sort keys %{$stash}) {
      ### is it a sub routine?
      my $sub = $pkg->can( $name );

      next unless defined $sub &&
           defined prototype($sub) &&
           !length prototype($sub);

      push @constants, $name;
    }
  }

  return @constants;
}

#Gets the location of ibex\root
sub get_root {
  my $root = shift || IBEX::DB->create()->select_row('select root from org where site = 1')->{'root'};
  $root .= '\\' unless $root =~ /\\$/;
  return $root;
}

sub get_root_root {
  return get_root(shift) . 'root\\';
}

# Method:  get_test_patient
# Purpose: Find a patient to test with
#           END block will delete patient
# Params:  0: patient parameters to set
#          1: patient should be archived (optional)
# Returns: IBEX::Patient object for test patient
sub get_test_patient {
  my $info = ref $_[0] eq ref {} ? shift : {};
  my $is_archived = shift;

  my $ibex = $info->{'ibex'};
  my $DB = IBEX::DB->create();
  my $table = $is_archived ? 'hst' : 'pat';

  ## get a real patient's info, not worrying about site
  my $patient_info = $DB->select_row("select * from $table");

  # Clear patient-identifying information so that we do not end up with
  # multiple instances of the same identifier on different sites.
  @{$patient_info}{'acctnum','person','medrec', $table . '_id'} = ('', '', '', '');

  # Also remove the identity column for the table.
  delete $patient_info->{$table . '_id'};

  ## set the values for passed-in parameters
  foreach my $info_key (keys %{$info}) {
    if (exists $patient_info->{$info_key}) {
      $patient_info->{$info_key} = $info->{$info_key};
    }
  }

  ## set which test script is making this patient
  $patient_info->{'bilstatusnotes'} = substr(join(',', (caller)[1, 2]), 0, 50);

  ## If we don't have a specific ibex number, find one that doesn't exist
  ## If we do have a specific one, assume it to be correct, even if the patient exists
  #my $ibex;
  if ($info->{'ibex'} !~ /^\d{14}$/) {
    while (1) {
      my $yr = int(rand(7)) + 4;  ## Stay between 2004 and 2010
      my $mn = int(rand(12));
      my $dy = int(rand(IBEX::Time::days_in_month($mn, $yr)) + 1);
      my $hh = int(rand(24));
      my $mm = int(rand(59));
      my $ss = int(rand(59));
      my $temp_ibex = sprintf('20%02d%02d%02d%02d%02d%02d', $yr, ($mn + 1), $dy, $hh, $mm, $ss);
      next unless IBEX::Time::is_sane_date($temp_ibex);
      ## if the ibex number is not in pat or hst, create it
      unless (_check_for_existing_patient($temp_ibex)) {
        $patient_info->{'ibex'} = $temp_ibex;
        _create_fake_patient($patient_info, $table);
        last;
      }
    }
  } elsif (!_check_for_existing_patient($info->{'ibex'})) {
    $patient_info->{'ibex'} = $info->{'ibex'};
    _create_fake_patient($patient_info, $table);
  }

  require IBEX::Patient;
  my $patient = IBEX::Patient->new($patient_info);
  return $patient;
}

# Method:  get_test_site
# Purpose: Check for a test site and activate it if found
#           END block will inactivate sites that were not active
# Params:  0: site requested (optional)
# Returns: site number
sub get_test_site {
  my $site = shift;
  my $DB = IBEX::DB->create();
  foreach my $s ($site, 255, 1..254) {
    next if $s < 1 || $s > 255;
    my $where = 'site='.$s;
    if (my $status = $DB->select_row('SELECT status FROM org WHERE '.$where)->{'status'}) {
      if ($status ne 'A') {
        set_field('org',$where,'status','A');
      }
      $site = $s;
      last;
    }
    $site = undef;
  }
  ok( $site, 'Found a site to use: '.$site );
  return $site;
}

# Method:  get_test_user
# Purpose: create or retrieve a test user
#           the user's initials will be TST+type
# Params:  0: site number
#          1: user type (defaults to Doctor)
#              A => Administrator
#              D => Doctor
#              N => Nurse
#              S => Associate
# Returns: user number
sub get_test_user {
  my $site = shift;
  my $type = _clean_test_user_type(shift);

  my $data;
  if ($data = _get_test_user_data($site,$type)) {
    if ($data->{'status'} ne 'A') {
      _activate_user($data->{'num'});
    }
  } else {
    $data = _add_test_user($site,$type);
  }
  return $data->{'num'};
}

# Redirects STDERR to a variable.  Returns reference to the variable.
sub redirect_stderr {
  my $out;
  close(STDERR);
  open(STDERR, '>', \$out);
  select(STDERR);
  $| = 1;

  return \$out;
}

# Redirects STDOUT to a variable.  Returns reference to the variable.
sub redirect_stdout {
  my $out;
  close(STDOUT);
  open(STDOUT, '>', \$out);
  select(STDOUT);
  $| = 1;

  return \$out;
}

# Method:  set_field
# Purpose: set a table field that will automatically be reverted at the end of the testcase
# Params:  0: table
#          1: where clause
#          2: field name, or reference to a hash ('field' => 'value') of multiple fields
#          3: value. Ignored if (2) is a hashref.
#          4: index if field is a grid field, hash ref: ('field' => 'index') for multiple fields
# Returns: number of rows updated
sub set_field {
  my $table = shift;
  my $where = shift;
  my $field = shift;
  my $value = shift;
  my $index = shift;

  my $DB = IBEX::DB->create();
  my (%fields, %indices);
  if (ref $field eq ref {}) {
    %fields = %{$field};
  } else {
    $fields{$field} = $value;
  }
  if (defined $index) {
    if (ref $index eq ref {}) {
      %indices = %{$index};
    } else {
      $indices{$field} = $index;
    }
  }

  my %sets;
  foreach my $col (keys %fields) {
    $value = $fields{$col};
    if (exists $indices{$col} && $indices{$col} =~ /^\d+$/) {
      my $index = $indices{$col};
      my $base = $DB->select_row("SELECT $col FROM $table WHERE $where")->{$col};
      substr $base, $index, length($value), $value;
      $value = $base;
    }
    if (!exists $original->{$table}->{$where}->{$col}) {
      my $orig = $DB->select_row("SELECT $col FROM $table WHERE $where")->{$col};
      if ($orig ne $value) {
        $original->{$table}->{$where}->{$col} = $orig;
      }
    }
    $sets{$col} = $value;
  }

  return unless %sets;

  my $sql = "UPDATE $table SET " . join(',', map { "$_=?" } keys %sets) . " WHERE $where";
  return $DB->execute($sql, values %sets);
}

# Log a provided Test::WWW::Mechanize object into a site using provided credentials.
sub site_login {
  my ($mech, $SITE, $username, $password) = @_;

  my $grid = 'W' x 120;
  my $pw = crypt $password, $password;

  my $logdate = substr(IBEX::Time::timestamp(), 0, 8);
  set_field('org', "site=$SITE", 'status', 'A');

  set_field('drs', "site=$SITE AND loginid='$username'", 'grid', $grid);
  set_field('drs', "site=$SITE AND loginid='$username'", 'ctr', 1);
  set_field('drs', "site=$SITE AND loginid='$username'", 'timeout', 'A');
  set_field('drs', "site=$SITE AND loginid='$username'", 'status', 'A');
  set_field('drs', "site=$SITE AND loginid='$username'", 'datestamp', $logdate);
  set_field('drs', "site=$SITE AND loginid='$username'", 'forcepw', 'N');
  set_field('drs', "site=$SITE AND loginid='$username'", 'password', $pw);

  fetch_page($mech, "http://localhost/ibex23.mpex?n=$SITE");
  $mech->field('i',$username);
  $mech->field('gilmore',$password);
  $mech->field('n', $SITE);
  $mech->submit();

  unless($mech->uri() =~ /index|ibex57|bb03|ibex34/) {
    diag("Could not log in to site $SITE.  Cannot continue");
    my $error = "[Could not retrieve error message]";
    eval { $error = $mech->value('e'); };
    diag("Error: $error");
    return 0;
  }

  my $db = IBEX::DB->create();
  $mech->{'user_num'} = $db->select_row("SELECT num FROM drs WHERE site=$SITE AND loginid='$username'")->{'num'};

  return 1;
}

# Method:  table_insert
# Purpose: Inserts data into the specified database table
# Params:  0: Table name (can include database name, like 'multum..multum_denorm')
#          1: Reference to a hash of column name => value information for the insert
#          2: Optional flag to allow MSSQL IDENTITY_INSERTs for tables like rx
# Returns: The return from IBEX::DB::execute
our %schema = ();
sub table_insert {
  my ($table, $data, $identity_insert_override) = @_;
  $identity_insert_override = 0 if !defined $identity_insert_override;

  my $DB = IBEX::DB->allocate();
  unless(exists $schema{$table}) {
    while(my $res = $DB->select_rows('SELECT column_name AS name, data_type AS type, character_maximum_length AS length FROM information_schema.columns WHERE table_name=?', $table)) {
      $schema{$table}->{$res->{'name'}} = $res;
    }
  }
  foreach my $col (keys %{$data}) {
    unless (exists $schema{$table}->{$col}) {
      delete $data->{$col};
      next;
    }
    my $info = $schema{$table}->{$col};
    if ($info->{'type'} =~ /char$/i && $info->{'length'} > -1 && length($data->{$col}) > $info->{'length'} ) {
      $data->{$col} = substr($data->{$col}, 0, $info->{'length'});
    }
  }
  $DB->execute("SET IDENTITY_INSERT $table ON") if $identity_insert_override;
  my $sql = "INSERT INTO $table (" . join(',', map { "[$_]" } keys %{$data}) . ') VALUES (' . join(',', (('?') x keys %{$data})) . ')';
  my $ret = $DB->execute($sql, values %{$data});
  my $err = $DB->error();
  if ($err) {
    my $source = join(' line ', (caller())[1,2]);
    print STDERR "SQL Error from $source:\n  Statement: $sql\n  Params: ", join(',', map { defined($_) ? "'$_'" : "NULL" } values %{$data}), "\n  Error: $err\n";
  }
  $DB->execute("SET IDENTITY_INSERT $table OFF") if $identity_insert_override;

  return $ret;
}

# Method:  test_object
# Purpose: Does a generic test on the object:
#           use_ok
#           create object and isa_ok
#           can_ok
# Params:  0: package name
#          1+: parameters to send to package->new
# Returns: The created object
sub test_object {
  my $package = shift;
  my @params = @_;
  my @subs = _get_subs($package);

  use_ok( $package );
  ok( my $object = $package->new(@params), 'can create object '.$package );
  isa_ok( $object, $package, 'object $object' );
  can_ok( $object, @subs );
  return $object;
}

# Method:  vss_checkin
# Purpose: Check a file in to VSS.
# Params:  0: File name/path.  Path is not required if file is in $/Ibex Root
#             in VSS, but must be included if it's elsewhere.
#          1: Checkin comment
#          2: (optional) username
# Returns: N/A
sub vss_checkin {
  my ($file, $comment, $username) = @_;

  $file = _clean_file_for_vss($file);

  my $comment_prefix = 'Automated Testing Checkin';
  $comment = ($comment =~ /\S/) ? "$comment_prefix - $comment" : $comment_prefix;

  vss_command('Checkin', $username, "\"\$/Ibex Root/$file\"", "-C\"$comment\"");
}

# Method:  vss_checkout
# Purpose: Check a file out from VSS.
# Params:  0: File name/path.  Path is not required if file is in $/Ibex Root
#             in VSS, but must be included if it's elsewhere.
#          1: (optional) username
# Returns: N/A
sub vss_checkout {
  my ($file, $username) = @_;

  $file = _clean_file_for_vss($file);

  vss_command('Workfold', $username, '"' . cwd() . '"');
  vss_command('Checkout', $username, "\"\$/Ibex Root/$file\"");
}

# Method:  vss_command
#
# Purpose: Run VSS commands and return results
#
# Params:  0: Command
#          1: (optional) username - fails over to USERNAME constant if not provided
#          2: File
#          3: Extra parameters
#
# Returns: Results of command
sub vss_command {
  my ($cmd, $username, $file, @args) = @_;

  $username ||= USERNAME;
  $username = ucfirst($username);

  my $password = lc($username);

  unshift(@args, '-y' . $username . ',' . $password);
  push(@args, '-I-');

  my $args = join(' ', $file, @args);
  my $exec = VSS . ' ' . $cmd . ' ' . $args;

  my $handle;
  if(! open($handle, $exec .' 2>&1 |')){
    diag('ss.exe can not be found: ' . $!);
    return (0);
  }
  my $result;
  while (<$handle>) {
    $result .= $_ if /\S/;
  }
  close($handle);

  my @results = split(/\n/, $result);

  return (@results > 1 || wantarray) ? @results : $results[0];
}

# Method:  vss_file_info
#
# Purpose: Retrieve the information for a specific version of a file in VSS.
#          If a version number is not provided, it will default to the most
#          recent version.
#          NOTE: This will skip over file roll backs
#
# Params:  1: Filesystem path to file
#          2: (Optional) version number
#
# Returns: Hash reference with the following information:
#           - action:  Action taken on the file
#           - comment: The user's comments
#           - date:    Date of checkin
#           - path:    VSS path to file
#           - time:    Time of checkin
#           - user:    User name
#           - version: Version number
sub vss_file_info {
  my $file = shift;
  my $version = shift;

  my $p4 = P4Wrapper::CommandLine->new({'port' => P4PORT});

  return $p4->file_info($file);
}

# Method:  vss_last_comment
# Purpose: Retrieve the last comment
# Params:  0: File name/path.  Path is not required if file is in $/Ibex Root
#             in VSS, but must be included if it's elsewhere.
# Returns: Comment applied to most recent version of a file in VSS
sub vss_last_comment {
  my $file = shift;

  my $info = vss_file_info($file);

  return $info->{'comment'};
}

# Method:  vss_last_modified
# Purpose: Determine the user responsible for the last modification made
#          to a file in VSS.
# Params:  0: File name/path.  Path is not required if file is in $/Ibex Root
#             in VSS, but must be included if it's elsewhere.
#          1: Flag to return results for automated tests.
# Returns: User name or (in the case of param 1) a string that says
#          " (Last Modified by: user name)", or a blank if something goes wrong.
sub vss_last_modified {
  my ($file, $for_tests) = @_;

  my $p4 = P4Wrapper::CommandLine->new({'port' => P4PORT});

  return $p4->last_modified($file, $for_tests);
}

# Method:  _activate_user
# Purpose: set user's status to 'A'
# Params:  0: user num
# Returns: none
sub _activate_user {
  my $user = shift;

  IBEX::DB->create()->execute('UPDATE drs SET status=\'A\' WHERE num=?',$user);
  return;
}

# Method:  _add_test_user
# Purpose: create a new test user
#           until we create a Create User object, it runs through ibex26.ibx
# Params:  0: site
#          1: user type (A,D,N,S)
# Returns: user drs hashref if successful, none if unsuccessful
sub _add_test_user {
  my $site = shift;
  my $type = _clean_test_user_type(shift);
  my $init = _create_test_user_init($type);

  my $admin = _get_admin_user_num($site);
  return if !$admin;

  set_field('drs', "num=$admin", 'grid', ('W' x 120));
  my $idb = IBEX::DB->create();
  my $data = $idb->select_row('SELECT generic FROM org WHERE site=?',$site)->{'generic'};
  my ($cookie, $glhawk) = IBEX::AUTH::setcookie('u', $admin, $data);
  $ENV{'HTTP_COOKIE'} = $cookie;
  my %query = (
    't'       => $type,
    'init'    => $init,
    'loginid' => $init,
    'first'   => USER_NAME->{$type},
    'last'    => 'Test',
    'tmout'   => 'N',
    'addr1'   => '',
    'addr2'   => '',
    'addr3'   => '',
    'city'    => '',
    'state'   => '',
    'zip'     => '',
    'phone'   => '',
    'fax'     => '',
    'email'   => '',
  );
  $ENV{'QUERY_STRING'} = join '&', map {"$_=$query{$_}"} keys %query;
  my $path = get_root_root();#.'ibex26.ibx';
  my $run = 'perl -I'.get_root_root().' '.get_root_root().'ibex26.ibx';
  my $next = `$run`;
  if ($next =~ /ibex48/) {
    return _get_test_user_data($site,$type);
  }
  return;
}

# Method:  _check_for_existing_patient
# Purpose: Check if a patient exists already
# Params:  0: ibex number
# Returns: boolean indicating the patient exists
sub _check_for_existing_patient {
  my $ibex = shift;
  my $DB = IBEX::DB->create();

  return $DB->select_row('select ibex from pat where ibex = ?', $ibex)->{'ibex'} ||
         $DB->select_row('select ibex from hst where ibex = ?', $ibex)->{'ibex'};
}

# Method:  _clean_file_for_vss
# Purpose: Take a full file path and clean it up for use in VSS.
# Params:  0: File path
# Returns: Modified file path
sub _clean_file_for_vss {
  my $file = shift;

  $file =~ s/\\/\//g;
  $file =~ s/^.+root\/+//i;
  $file =~ s/^\/+//;

  # File resides in $ROOT and appears to be user-facing Perl,
  # so let's try to clean it up more and associate it with an
  # actual file in VSS if it looks like someone is renaming
  # files and putting them into the filesystem
  if ($file !~ /[\/\\]/ && $file =~ /\.(?:mpex|ibx|pm|pl)/i) {
    # Remove anything after a valid extension
    $file =~ s/(\.mpex|ibx|pm|pl).*$/$1/i;

    # Remove anything that deviates from our usual naming convention
    if ($file =~ /((bb|hand|ibex|index|lib|med|rep|site|sitehand)[0-9a-z][0-9a-z])/i) {
      my $name = $1;
      $file =~ s/^.+\./$name./;
    }
  }

  return $file;
}

# Method:  _clean_test_user_type
# Purpose: make sure the type is correct
# Params:  0: user type (A,D,N,S)
# Returns: a valid type
sub _clean_test_user_type {
  my $type = uc shift;
  if (!exists USER_NAME->{$type}) {
    $type = 'D';
  }
  return $type;
}

# Method:  _create_fake_patient
# Purpose: Check if a patient exists already
# Params:  0: patient hash ref
#          1: table for insert (optional)
# Returns: boolean indicating the patient exists
sub _create_fake_patient {
  my $patient_info = shift;
  my $table = shift || 'pat';

  if (table_insert($table, $patient_info)) {
    push @ibex_deletes, {'ibex' => $patient_info->{'ibex'}, 'table' => $table};
  }

  return;
}

# Method:  create_test_user_init
# Purpose: make initials
# Params:  0: user type (A,D,N,S)
# Returns: test user initials
sub _create_test_user_init {
  my $type = shift;
  return 'TST'._clean_test_user_type($type);
}

# Method:  _get_admin_user_num
# Purpose: Find a valid administrator from the site
#           first try the test user admin, then try any admin
# Params:  0: site
# Returns: admin user's num if found
sub _get_admin_user_num {
  my $site = shift;

  my $admin;
  foreach my $any (0, 1) {
    if ($admin = _get_test_user_data($site, 'A', $any)) {
      if ($admin->{'status'} ne 'A') {
        _activate_user($admin->{'num'});
      }
      last;
    }
  }
  return $admin->{'num'};
}

# Method:  _get_path
# Purpose: get the path to the pm file
# Params:  0: TBuilder package name
# Returns: file path
sub _get_path {
  my $package = shift;

  my $path;
  foreach my $dir (@INC) {
    $path = $dir.'/'.$package.'.pm';
    $path =~ s/::/\//g;
    last if -e $path;
    $path = '';
  }
  return $path;
}

# Method:  _get_possible_list_files
#
# Purpose: Read the provided test directory and return a list of files that
#          look like test file lists
#
# Params:  1: Test dir ($ROOT\root\t)
#          2: Boolean indicating whether or not files containing lists of 2.x
#             code files should be included in the return list
#
# Returns: List of test file lists files
sub _get_possible_list_files {
  my ($test_dir, $include_2x_code) = @_;

  my $additional = $include_2x_code ? '2x' : '';
  opendir(T, $test_dir) || die "Could not open test dir $test_dir $!";
  my @list = grep { /^$list_file_prefix($additional)?\d{14}$/ } readdir(T);
  closedir(T);

  return @list;
}

# Method:  _get_subs
# Purpose: find all the subs in this package and its parents
# Params:  0: package name
# Returns: list of method names
sub _get_subs {
  my $package = shift;
  my $path = _get_path($package);
  my %subs;
  open FILE, '<', $path or return;
  my @file = <FILE>;
  close FILE;
  foreach my $line (@file) {
    if ($line =~ /^sub\s(\w+)/) {
      $subs{$1} = 1;
    }
  }
  my @base = get_base(@file);
  foreach my $base (@base) {
    my @subs = _get_subs($base);
    foreach my $sub (@subs) {
      $subs{$sub} = 1;
    }
  }
  return keys %subs
}

# Method:  _get_test_user_data
# Purpose: Find a test user's data or any user's data if indicated
# Params:  0: site
#          1: user type (A,D,N,S)
#          2: flag, (true to find any active user of the requested type)
# Returns: users drs hashref if found
sub _get_test_user_data {
  my $site = shift;
  my $type = shift;
  my $any = shift;

  my $sql = 'SELECT * FROM drs WHERE site=? AND ';
  my @fields = ($site);
  if ($any) {
    $sql .= 'type=? AND status=?';
    push @fields, $type, 'A';
  } else {
    $sql .= 'init=?';
    push @fields, _create_test_user_init($type);
  }
  my $data = IBEX::DB->create()->select_row($sql, @fields);
  if (!exists $data->{'num'}) {
    $data = 0;
  }
  return $data;
}

# Method:  _is_current_code
#
# Purpose: Confuse you, because this is does not return a boolean. Whoever
#          wrote this method should rename it.
#
# Params:  None
#
# Returns: List of current files
sub _is_current_code {
  my @files;
  foreach my $file (@_) {
    my $old_code;

    next if (-s $file > 512000000);

    # Skip 2.x code
    open my $fh, '<', $file;
    foreach(<$fh>) {
      if (/^\s*#+.*2\.x/) {
        $old_code = 1;
        last;
      }
    }
    close($fh);

    if($old_code) {
      push @two_x_files, $file;
    } else {
      push @files, $file;
    }
  }

  return @files;
}

# Method:  _load_docprogs
#
# Purpose: Parse $/Ibex Dev/docprogs.txt and turn it into a hash of
#          programs and their descriptions.
#
# Params:  None
#
# Returns: None
sub _load_docprogs {
  my $docprogs_file = '//192.168.224.7/e$/ibex/dev/docprogs.txt';

  return if %docprogs;

  open my $d, '<', $docprogs_file;
  my $cur_dir;
  while(<$d>) {
    next unless /\S/;
    if (/Directory$/i && !/^\s*ibex\w/) {
      $cur_dir = lc((split(/\s+/, $_))[0]) . '\\';
      $cur_dir =~ tr/\\/\\/s;
      next;
    }

    chomp;
    my (undef, $description) = split(/\s+/, $_, 2);

    s/\s+.+$//;
    next unless /\S/;

    $_ =~ s/\..+$//;
    $_ = $cur_dir . $_;

    $docprogs{lc $_} = $description;
  }
  close $d;
}

# Method:  _load_files
#
# Purpose: Create a hash of files found in the specified directory
#          subdirectory and (optionally) recursing down through all
#          subdirectories
#
# Params:  1: Root location
#          2: Subdirectory
#          3: Reference to a hash where file names will be stored
#          4: Optional flag to not go through subdirectories
#
# Returns: None
sub _load_files {
  my ( $root, $dir, $list, $no_subs ) = @_;

  opendir my $DIR, "$root\\$dir";
  foreach my $file ( readdir $DIR ) {
    next if $file =~ /^\.{1,2}$/;
    if ( -d "$root\\$dir\\$file" ) {
      _load_files ( $root, "$dir\\$file", $list ) unless $no_subs;
    } else {
      $list->{$root . '\\' . $dir . '\\' . $file} = 1;
    }
  }
  closedir $DIR;

  return;
}

# Method:  _read_file
# Purpose: open read file if one exists
# Params:  0: file name
# Returns: file contents as scalar
sub _read_file {
  my $file_name = shift;
  return if !-e $file_name;
  open(my $fh, $file_name);
  my $file_data = do { local $\; <$fh> };
  close $fh;
  return $file_data;
}

# Method:  _read_list_file
#
# Purpose: Create a list of files to test by reading a list file off of the
#          disk
#
# Params:  1: Path to list file
#
# Returns: List of files
sub _read_list_file {
  my $list_file = shift;

  my @files;
  open my $file_list, '<', $list_file;
  foreach my $file (<$file_list>) {
    chomp;
    push(@files, $file);
  }
  close($file_list);

  return @files;
}

# Method:  _write_list_file
#
# Purpose: Write new current code and 2.x list files to the disk, and delete
#          all expired list files.
#
# Params:  1: Path to test directory ($ROOT\root\t)
#
# Returns: None
sub _write_list_file {
  my $test_dir = shift;
  my @files = @_;

  my @current_list = _get_possible_list_files($test_dir, 1);
  unlink $_ foreach(@current_list);

  my $list_file = $list_file_prefix . IBEX::Time::timestamp();
  open my $fh, '>', $list_file;
  print $fh join("\n", @files);
  close($fh);

  my $list_2x_file = $list_file_prefix . '2x' . IBEX::Time::timestamp();
  open $fh, '>', $list_2x_file;
  print $fh join "\n", @two_x_files;
  close $fh;

  return;
}

1;
