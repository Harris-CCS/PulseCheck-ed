###############################################################################
###                            HIPAA_scrub.pl                               ###
###                                                                         ###
### Description: This script will "scrub" real patient data so that the     ###
###              personal info is replaced with randomly generated info.    ###
###                                                                         ###
### Usage:       >perl HIPAA_scrub.pl -a (scrub all patients)               ###
###                                   -i (hst_id and pat_id columns in use) ###
###                                   -m<mrn> (start at mrn)                ###
###                                   -p (add encrypted password to all     ###
###                                       users) DON'T USE                  ###
###                                   -s<comma separated site list>         ###
###                                   -t<partial ibex string>               ###
###                                                                         ###
###               Combinations of (i,m,s,t) options are allowed             ### 
###############################################################################

use strict;

use IO::Handle;
use DBI;
use Getopt::Std;
use Time::Local;
use POSIX qw(strftime);

use constant {
    FNAME   => 'fname',
    MNAME   => 'mname',
    LNAME   => 'lname',
    SUFFIX  => 'suffix',

    IBEX     => 'ibex',
    MEDREC   => 'medrec',
    ACCTNUM  => 'acctnum',
    PERSON   => 'person',
    SSN      => 'ssn',
    PHONE    => 'phone',
    ZIP      => 'zip',
    DOB      => 'dob',
    AGE      => 'age',
    AGEUNITS => 'ageunits',
    GENDER   => 'gender',

    DAYS   => 'D',
    WEEKS  => 'W',
    MONTHS => 'M',
    YEARS  => 'Y',

    FEMALE  => 'F',
    MALE    => 'M',

    REPEAT  => '0',
    UNIQUE  => '1',

    FILE_CHART_TYPE => 1,
    DB_CHART_TYPE   => 2,
};

use constant FIRST_NAMES => {
    MALE()   => [qw(James John Robert Michael William David Richard Charles Joseph Thomas Christopher Daniel Paul Mark Donald George Kenneth Steven Edward Brian Ronald Anthony Kevin Jason Matthew)],
    FEMALE() => [qw(Mary Patricia Linda Barbara Elizabeth Jennifer Maria Susan Margaret Dorothy Lisa Nancy Karen Betty Helen Sandra Donna Carol Ruth Sharon Michelle Laura Sarah Kimberly Deborah)],
};

use constant MIDDLE_INITS => ['', 'A' .. 'Z'];

use constant LAST_NAMES => [qw(Smith Johnson Williams Jones Brown Davis Miller Wilson Moore Taylor Anderson Thomas Jackson White Harris Martin Thompson Garcia Martinez Robinson Clark Rodriguez Lewis Lee Walker)];

use constant FIELDS => {
    MEDREC()  => ['0-9,A-Z', 7,  UNIQUE()],
    ACCTNUM() => ['0-9,A-Z', 8,  REPEAT()],
    PERSON()  => ['0-9',     5,  REPEAT()],
    SSN()     => ['0-9',     9,  REPEAT()],
    PHONE()   => ['0-9',     10, REPEAT()],
    ZIP()     => ['0-9',     5,  REPEAT()],
};

use constant MINIMUM_PATIENT_COLS  => 'fname,mname,lname,suffix,ibex,medrec,acctnum,person,ssn,phone,zip,dob,age,ageunits,gender,site';
use constant MINIMUM_CHARTING_COLS => 'id,nct,section,part,data';
my $USED = {};

my $last_medrec;
my $last_fake;
my $MEDREC_KEEP = {};
my $CHART_REMAP = {
    '1' => {
        'section' => 'TRIAGE',
        'part'    => 'PATIENT',
        'replace' => {
            'NAME'                  => \&full_name,
            'DOB'                   => \&dob_to_string,
            'AGE'                   => \&age_with_units,
            'MEDICAL RECORD NUMBER' => MEDREC(),
            'ACCOUNT NUMBER'        => ACCTNUM(),
            'PERSON ID'             => PERSON(),
            'SSN'                   => SSN(),
            'ZIP CODE'              => ZIP(),
            'PHONE'                 => PHONE(),
        }
    },
    '9' => {
        'section' => 'ADMIN',
        'part'    => 'PATIENT DATA CHANGE',
        'replace' => {
            'Name'                  => \&full_name,
            'Date of Birth'         => \&dob_to_string,
            'Medical Record Number' => MEDREC(),
            'Account Number'        => ACCTNUM(),
            'Person ID'             => PERSON(),
            'SSN'                   => SSN(),
            'Zip Code'              => ZIP(),
            'Phone'                 => PHONE(),
        }
    }
};

my $COUNTER = {
    'hst' => {
        'rows'   => 0,
        'charts' => 0,
    },
    'pat' => {
        'rows'   => 0,
        'charts' => 0,
    },
};

my %opts;
getopts('aim:ps:t:', \%opts);

unless (%opts) {
  print<<"HELP";
  -a               : All patients
  -i               : ID columns (hst_id,pat_id) available
  -m [mrn]         : Medical Record Number greater than
  -p               : User passwords
  -s [site number] : Patients from this site
  -t [ibex number] : Patients with this triage date
HELP
  exit;
}

STDOUT->autoflush(1);
print 'Start time: '.current_time()."\n";

my $log_base = 'HIPAA_scrub_'.time;
my $dump = $log_base . '.log';
open my $log, ">", $dump or die "Could not open $dump.\n";
$log->autoflush(1);
print $log 'Start time: '.current_time()."\n";

# Do the following SQL Server connection tries to get Multiple Active Result Sets (MARS)
my $connect_error;
open OLDSTDERR, ">&STDERR";
close STDERR;
open STDERR, ">", \$connect_error or die "Couldn't redirect STDERR.\n";
my $dbh;

$dbh = DBI->connect('dbi:ODBC:ibex', undef, undef, {'ChopBlanks' => 1});
close STDERR;
# open STDERR, ">" . $log_base . '_error.log';
if (!$dbh) {
    die "$connect_error\nCannot connect to db: $!\n";
}

$dbh->{AutoCommit} = 1;
$dbh->{LongReadLen} = 8 * 1024 * 1024;
$dbh->{LongTruncOk} = 1;


if ($opts{'p'}) {
  my $password = '555';
  my $pepper;
  my $crypt_pass = crypt($password, $pepper);
  my $sth = $dbh->prepare('update drs set password = ?');
  $sth->execute($crypt_pass);
  exit if (!$opts{'a'} && !$opts{'s'} && !$opts{'t'});
}

my @wheres;
if ($opts{'t'}) {
  push @wheres, "ibex >= '".$opts{'t'}."' and ibex < '".($opts{'t'} + 1)."'";
}
if ($opts{'s'}) {
  my @sites = split /,/, $opts{'s'};
  push @wheres, 'site in (' . join(',', map {"'$_'"} @sites) . ')';
}
if ($opts{'m'}) {
  push @wheres, "medrec > '".$opts{'m'}."'";
}
my $id_used = 0;
if ($opts{'i'}) {
  $id_used = 1;
}

my $where = @wheres ? join(' AND ', @wheres) : '';
print $log "\nWHERE CLAUSE: $where\n";

my $count = 0;
foreach my $table ('hst', 'pat') {
    my $sql = "SELECT count(*) AS count FROM $table";
    $sql .= ' WHERE '.$where if $where;
    $count += $dbh->selectrow_hashref($sql)->{'count'};
}
print "Patients found: $count\n";

my $org = $dbh->selectall_hashref('SELECT * FROM org', 'site');
my $keep_sql = "SELECT distinct medrec FROM pat WHERE medrec <> ''";
$keep_sql .= ' AND '.$where if $where;
my $keep_hash = $dbh->selectall_hashref($keep_sql, 'medrec');

my $where_clause = $where ? " WHERE $where " : '';

my %charting_ibexes;
foreach my $table ('active_charts', 'archive_charts') {
    my $sth_id = $dbh->prepare("select distinct ibex from charting..$table $where_clause");
    $sth_id->execute();
    while (my $pat = $sth_id->fetchrow_hashref()) {
        $charting_ibexes{$pat->{'ibex'}} = $table;
    }
    $sth_id->finish();
}

my $percent = 0;
print $percent.'%';
foreach my $table ('hst', 'pat') {
    my $id = '';
    if ( $id_used ) { 
      $id = $table eq 'hst' ? 'hst_id' : 'pat_id';
    }
    my $sql = 'SELECT '.MINIMUM_PATIENT_COLS().($id ? ',' : '')."$id FROM $table";
    $sql .= ' WHERE '.$where if $where;
    $sql .= ' ORDER BY medrec, ibex';
    my $sth_select = $dbh->prepare($sql);
    $sth_select->execute();
    my @patient_data;
    while (my $pat = $sth_select->fetchrow_hashref()) {
        push @patient_data, $pat;
    }
    $sth_select->finish();

    foreach my $pat (@patient_data) {
        my $ibex = $pat->{IBEX()};
        print $log "$ibex: ";
        my $fake = fake_patient_info($pat);

        ##Replace the values for pat/hst with the random ones, but don't
        ## put in a value if the patient didn't have it.
        my @fields;
        my @changed;
        foreach my $field (keys %{$fake}) {
            if ($pat->{$field} =~ /\S/) {
                push @fields, $field."='".$fake->{$field}."'";
                push @changed, $field;
            }
        }

        my $update_where = $id ? ("$id=".$pat->{$id}) : ("ibex='".$pat->{'ibex'}."'");
        my $sql = "UPDATE $table SET ".join(',', @fields)." WHERE $update_where";
        my $sth_update = $dbh->prepare($sql);
        if ($sth_update->execute()) {
            $COUNTER->{$table}->{'rows'}++;
            print $log join(', ', @changed);
        }
        else {
            print $log "failed executing: $sql\n";
            next;
        }
        $sth_update->finish;
        $fake->{IBEX()} = $pat->{IBEX()};
        $fake->{'site'} = $pat->{'site'};
        if (my $ret = scrub_pat_chart($fake)) {
            $COUNTER->{$table}->{'charts'}++;
            if ($ret == FILE_CHART_TYPE()) {
                $COUNTER->{$table}->{'charts_file'}++;
            } else {
                $COUNTER->{$table}->{'charts_db'}++;
            }
            print $log ', chart';
        }
        print $log "\n";
        my $progress = int(100*($COUNTER->{'hst'}->{'rows'}+$COUNTER->{'pat'}->{'rows'})/$count);
        if ($progress > $percent) {
            $percent = $progress;
            print "\b\b\b$percent%";
        }
    }
	undef @patient_data;
}

print "\nEnd time: ".current_time()."\n";
print $log "\nEnd time: ".current_time()."\n";

my $results_table = print_scrub_stats();
print $results_table;
print $log $results_table;
close $log;

# Get current time
sub current_time {
    return strftime("%b %d, %Y %H:%M:%S", localtime);
}

# Print stats
sub print_scrub_stats {
    my $table_str;
    $table_str  = "\n*** Updated ***\n";
    $table_str .= "Table\tRows\tCharts\tFiles\tDBs\n";
    $table_str .= "-----\t----\t------\t-----\t---\n";
    foreach my $table (keys %{$COUNTER}) {
        if ($COUNTER->{$table}->{'rows'}) {
            $table_str .= $table."\t";
            $table_str .= $COUNTER->{$table}->{'rows'}."\t";
            $table_str .= $COUNTER->{$table}->{'charts'}."\t";
            $table_str .= $COUNTER->{$table}->{'charts_file'}."\t";
            $table_str .= $COUNTER->{$table}->{'charts_db'}."\n";
        }
    }
    return $table_str;
}

# Remove patient identifying data from the chart file if found.
sub scrub_pat_chart {
    my $patient = shift;
    my $ibex = $patient->{IBEX()};
    my $site = abs $patient->{'site'};

    return undef if $org->{$site}->{'firstnct'} > $ibex;

    my $table = $charting_ibexes{$ibex} ? $charting_ibexes{$ibex} : '';

    if (!$table) {
      my ($year, $mon, $day) = unpack 'A4A2A2', $ibex;
      my $chart_file = $org->{$site}->{'root'} . 'inc\\' . $site . '\\nct\\' . $year . '\\' . $mon . '\\' . $ibex . '.txt';
      return undef if !-e $chart_file;

      open my $file, "<", $chart_file or die "Could not read $chart_file.\n";
      my @file = <$file>;
      chomp @file;
      close $file;

      my (@newfile, $changed_line);
      foreach my $line (@file) {
          next if $line !~ /^\d{8}/;

          my @pipe = split /\|/, $line;
          my $nct = $pipe[1];
          if (!exists $CHART_REMAP->{$nct}) {
              push @newfile, $line;
              next;
          }

          my $remap = $CHART_REMAP->{$nct};
          my $section = $pipe[2];
          my $part = $pipe[3];
          if ($section ne $remap->{'section'} || $part ne $remap->{'part'}) {
              push @newfile, $line;
              next;
          }

          my @data = split /&/, $pipe[4];
          my $replace = $remap->{'replace'};
          my (@newdata, $changed_data);
          foreach my $data (@data) {
              if ($data !~ /^(\^s=?)([^:]+)(:(\^TRIAGEHEADER\d+=|=| ))(.*)$/) {
                  push @newdata, $data;
                  next;
              }
              my $writer = $1;
              my $name = $2;
              my $meta = $3;
              my $value = $5;
              if (!exists $replace->{$name} || $value !~ /\S/ || $value eq '(none)') {
                  push @newdata, $data;
                  next;
              }
              $value = ref $replace->{$name} ? $replace->{$name}->($patient) : $patient->{$replace->{$name}};
              $changed_data = 1;
              push @newdata, join '', $writer,$name,$meta,$value;
          }
          if ($changed_data) {
              $pipe[4] = join '&', @newdata;
              $line = join '|', @pipe;
              $changed_line = 1;
          }
          push @newfile, $line;
      }
      undef @file;
      if ($changed_line) {
          open $file, ">", $chart_file or die "Could not write $chart_file.\n";
          print $file join "\n", @newfile;
          close $file;
      }
      undef @newfile;
    }
    else {
        my $sql = 'SELECT '.MINIMUM_CHARTING_COLS()." FROM charting..$table WHERE ibex=?";
        my $sth_chart = $dbh->prepare($sql);
        $sth_chart->execute($ibex);
        my @new_lines;
        while (my $line = $sth_chart->fetchrow_hashref()) {
            my $nct = $line->{'nct'};
            next if !exists $CHART_REMAP->{$nct};

            my $remap = $CHART_REMAP->{$nct};
            my $section = $line->{'section'};
            my $part = $line->{'part'};
            next if $section ne $remap->{'section'} || $part ne $remap->{'part'};

            my @data = split /&/, $line->{'data'};
            my $replace = $remap->{'replace'};
            my (@newdata, $changed);
            foreach my $data (@data) {
                if ($data !~ /^(\^s=?)([^:]+)(:(\^TRIAGEHEADER\d+=|=| ))(.*)$/) {
                    push @newdata, $data;
                    next;
                }
                my $writer = $1;
                my $name = $2;
                my $meta = $3;
                my $value = $5;
                if (!exists $replace->{$name} || $value !~ /\S/ || $value eq '(none)') {
                    push @newdata, $data;
                    next;
                }
                $value = ref $replace->{$name} ? $replace->{$name}->($patient) : $patient->{$replace->{$name}};
                $changed = 1;
                push @newdata, join '', $writer,$name,$meta,$value;
            }
            if ($changed) {
                $line->{'data'} = join '&', @newdata;
                push @new_lines, {'id'=>$line->{'id'}, 'data'=>$line->{'data'}};
            }
            undef @newdata;
        }
        $sth_chart->finish();
        if (@new_lines) {
            $dbh->begin_work;
            my $sth_update = $dbh->prepare("UPDATE charting..$table SET data = ? WHERE id=?");
            foreach my $line (@new_lines) {
                unless($sth_update->execute($line->{'data'}, $line->{'id'})) {
                    $dbh->rollback;
                    die "Could not update charting..$table for id: $line->{'id'}";
                }
            }

            $dbh->commit;
        }
        undef @new_lines;
    }

    return $table ? DB_CHART_TYPE() : FILE_CHART_TYPE();
}

# Create the full name from the patient hash
sub full_name {
    my $pat = shift;
    my $name = $pat->{LNAME()}.', '.$pat->{FNAME()};
    $name .= ' '.$pat->{MNAME()} if $pat->{MNAME()} =~ /\S/;
    $name .= ' '.$pat->{SUFFIX()} if $pat->{SUFFIX()} =~ /\S/;
    return $name;
}

# Create the string version of the date from the patient hash
sub dob_to_string {
    my $pat = shift;
    my ($year, $mon, $day) = unpack('A4A2A2', $pat->{DOB()});
    return strftime("%a %b %d, %Y", 0, 0, 0, $day, $mon - 1, $year - 1900);
}

# Create the age with units from the patient hash
sub age_with_units {
    my $pat = shift;
    my $age = $pat->{AGE()};
    $age .= $pat->{AGEUNITS()} if $pat->{AGEUNITS()} ne YEARS();
    return $age;
}

# Create a hash of fake data for a patient.
sub fake_patient_info {
  my $current = shift;
  my $t_date = substr($current->{IBEX()}, 0, 8);
  #print 'ibex: '.$current->{IBEX()}."\n";

  my $patient;

  # Reuse patient data if it's a repeating Medrec
  if ($current->{MEDREC()} =~ /\S/) {
      if ($current->{MEDREC()} eq $last_medrec) {
          $patient = $last_fake;
      }
      elsif (exists $MEDREC_KEEP->{$current->{MEDREC()}}) {
          $patient = $MEDREC_KEEP->{$current->{MEDREC()}};
      }
      if ($patient) {
          delete $patient->{IBEX()};
          delete $patient->{'site'};
          $patient->{ACCTNUM()} = _get_random(ACCTNUM());
          if ($current->{DOB()} =~ /\S/) {
              @{$patient}{AGE(), AGEUNITS()} = _calc_age($patient->{DOB()}, $t_date);
          }
          return $patient;
      }
  }
  $patient = _get_random_name($current->{GENDER()});

  ##make sure we don't have a birthdate more recent than the triage date
  while (!exists $patient->{DOB()} || $patient->{DOB()} > $t_date) {
      $patient->{DOB()} = _get_random_dob();
  }
  if ($current->{DOB()} =~ /\S/) {
      @{$patient}{AGE(), AGEUNITS()} = _calc_age($patient->{DOB()}, $t_date);
  }

  foreach my $field (keys %{FIELDS()}) {
      $patient->{$field} = _get_random($field);
  }

  if ($current->{MEDREC()} =~ /\S/) {
      $last_medrec = $current->{MEDREC()};
      $last_fake = $patient;
      $MEDREC_KEEP->{$current->{MEDREC()}} = $patient if exists $keep_hash->{$current->{MEDREC()}};
  }

  return $patient;
}

# Create a fake name based on gender
sub _get_random_name {
  my $gender = shift;

  my $name = {
      LNAME() => __rand_val(LAST_NAMES()),
      MNAME() => __rand_val(MIDDLE_INITS()),
  };
  if ($gender =~ /\S/ && exists FIRST_NAMES()->{$gender}) {
    $name->{FNAME()} = __rand_val(FIRST_NAMES()->{$gender});
  }
  else {
    my @all_names = (@{FIRST_NAMES()->{FEMALE()}}, @{FIRST_NAMES()->{MALE()}});
    $name->{FNAME()} = __rand_val(\@all_names);
  }

  return $name;
}

# Create a fake birthday
sub _get_random_dob {
  my $this_year = (localtime(time))[5] + 1900;
  my $dob_year = __rand_val([($this_year - 125) ..  $this_year]);
  my $dob_mon  = sprintf "%02d", __rand_val([1 .. 12]);

  my @month_days = ( 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 );
  if ($dob_year % 4 == 0 && ($dob_year % 100 != 0 || $dob_year % 400 == 0)) {
    $month_days[1] = 29;
  }
  my $dob_day = sprintf "%02d", __rand_val([1 .. $month_days[$dob_mon - 1]]);

  return $dob_year . $dob_mon . $dob_day;
}

# Create a fake field based on the FIELDS constant
sub _get_random {
    my $field = shift;
    return if !exists FIELDS()->{$field};

    my $range = FIELDS()->{$field}->[0];
    my $length = FIELDS()->{$field}->[1];
    my $unique = FIELDS()->{$field}->[2];

    my @valid;
    my @values = split ',', $range;

    foreach my $value (@values) {
        if ($value =~ /-/) {
            my ($first, $last) = split '-', $value;
            push @valid, $first .. $last;
        }
        else {
            push @valid, $value;
        }
    }
    my $random = '';
    while (!$random) {
        $random .= __rand_val(\@valid) for (1 .. $length);
        if ($unique) {
            if (exists $USED->{$field}->{$random}) {
                $random = '';
            }
            else {
                $USED->{$field}->{$random} = 1;
            }
        }
    }
    return $random;
}

# Calculate the age based on the birthday and triage day
sub _calc_age {
    my $b_date = shift;
    my $t_date = shift;
    my @age;

    my ($b_year, $b_mon, $b_day) = unpack('A4A2A2', $b_date);
    my ($t_year, $t_mon, $t_day) = unpack('A4A2A2', $t_date);

    my $adjust_years = $t_mon.$t_day < $b_mon.$b_day; # partial year
    my $years = $t_year - $b_year - $adjust_years;

    if ($years > 2) { ##years first
        @age = ($years, YEARS());
    }
    else {
        ##Convert time to seconds and figure out how many days old the patient is
        my $b_sec = timelocal( 0, 0, 0, $b_day, $b_mon - 1, $b_year - 1900 );
        my $t_sec = timelocal( 0, 0, 0, $t_day, $t_mon - 1, $t_year - 1900 );

        my $days = sprintf '%d', ($t_sec - $b_sec) / (60 * 60 * 24);
        if ($days <= 28) {
            @age = ($days, DAYS());
        }
        elsif ($days < 92) {
            @age = (int($days / 7), WEEKS());
        }
        else {
            my $adjust_months = $t_day < $b_day; # Correct for partial months
            my $months = ($t_year - $b_year) * 12 + $t_mon - $b_mon - $adjust_months;
            @age = ($months, MONTHS());
        }
    }
    return @age;
}

# Select a random value from the input arrayref
sub __rand_val {
  my $array = shift;
  return $array->[int(rand(scalar(@{$array})))];
}
