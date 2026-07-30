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

## This is what defines what each segment should be changed to
##
##  segment type => {
##    field position (3, e.g.) => 'Hard coded value', ## use a hard-coded value
##    field position (4, e.g.) => \&sub_name, ## Call this sub routine
##    field position (5, e.g.) => sub { return 'something' }, ## Call this anonymous sub routine
##    field position (6, e.g.) => [sub field mapping with stuff to do], ## it's a caret-delimited list, so this is how to deal with each of the sub-positions
##  }
use constant SEGMENT_MAPPING => {
  'PID' => {
    3 => '9999999',
    5 => [
      \&get_random_first_name,
      \&get_random_last_name,
      \&get_random_middle_init,
    ],
    7 => \&get_random_dob,
    8 => sub { return _rand_val([MALE, FEMALE]); },
    9 => 'WHAT should this be???????????????????????',
    10 => 'XX',
    11 => [
      '100 Fake Street',
      '',
      'Nowhere Land',
      'IL',
      \&get_random_zip,
    ],
    13 => \&get_random_phone,
    17 => 'UNK',
    18 => sub { return get_random(ACCTNUM()); },
  },

  'PV1' => {
    3 => [
      'ICU',
      '999-99',
    ],
    7 => [
      sub { return get_random_number(4); },
      sub { return get_random_last_name() . ' MD'; },
      '',
      \&get_random_first_name,
    ],
    8 => [
      sub { return get_random_number(4); },
      sub { return get_random_last_name() . ' MD'; },
      '',
      \&get_random_first_name,
    ],
    19 => '9999999',
  },

  'ORC' => {
    2 => '000000',
    3 => '000000',
    10 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
    ],
    11 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
    ],
    12 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
      '',
      '',
      '',
      'MD',
    ],
    14 => \&get_random_phone,
  },

  'OBR' => {
    2 => sub { return get_random_number(6); },
    3 => sub { return get_random_number(6); },
    4 => [
      'TEST1',
      'Fake Test only',
      'FAKE',
      'L',
      '57782-5',
      'LN',
    ],
    16 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
      '',
      '',
      '',
      'MD',
    ],
    28 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
      '',
      '',
      '',
      'MD',
    ],
    31 => 'Testing reason',
    32 => 'Fake Interp',
    33 => 'Fake Assist',
    34 => 'Fake tech',
  },

  'OBX' => {
    3 => [
      'FAKE',
      'FAKE TEST',
    ],
    5 => \&fake_result_counter,
    15 => [
      'ID',
      'PRODUCERS TEXT',
    ],
    16 => [
      sub { return get_random_number(4); },
      \&get_random_last_name,
      \&get_random_first_name,
    ]
  }

};


my %opts;
getopts('f:', \%opts);

unless (%opts) {
  print<<"HELP";
  -f [file] : HL7 file to be scrubbed and replaced
HELP
  exit;
}

print 'Start time: '.current_time()."\n";

my $USED;

open my $file, '<', $opts{'f'} || die "Could not open file $opts{'f'}: $!";
my @new_content;
foreach my $line (<$file>) {
  if (exists SEGMENT_MAPPING->{substr($line, 0, 3)}) {
    chomp $line;
    my @fields = split /\|/, $line;
    my $segment = $fields[0];

    my @new_line = ($segment);
    foreach my $pos (1 .. @fields - 1) {
      if (exists SEGMENT_MAPPING->{$segment}->{$pos}) {
        push @new_line, get_new_value(SEGMENT_MAPPING->{$segment}->{$pos});
      }
      else {
        push @new_line, $fields[$pos];
      }
    }
    push @new_content, join '|', @new_line, "\n";
  }
  else {
    push @new_content, $line;
  }
}
close $file;

open $file, '>', $opts{'f'};
print $file @new_content;
close $file;

print "\nEnd time: ".current_time()."\n";

print_scrub_stats();

# Get current time
sub current_time {
  return strftime("%b %d, %Y %H:%M:%S", localtime);
}

# Print stats
##
## Right now, it doesn't do anything.  If this is changed to take a directory, it may make more sense.
sub print_scrub_stats {
  # print "\n*** Updated ***\n";
  # print "Table\trows\tcharts\n";
  # print "-----\t----\t------\n";

  return;
}

sub get_new_value {
  my $how_to_fake_it = shift;

  my $new_value;
  if (ref $how_to_fake_it eq ref []) {
    my @new_field;
    foreach (@{$how_to_fake_it}) {
      push @new_field, get_new_value($_);
    }
    $new_value = join '^', @new_field;
  }
  elsif (ref $how_to_fake_it eq 'CODE') {
    $new_value = $how_to_fake_it->();
  }
  else {
    $new_value = $how_to_fake_it;
  }

  return $new_value;
}

my $result_counter = 0;
sub fake_result_counter {
  return 'Result ' . sprintf '%02d', ++$result_counter;
}

# Create a fake field based on the FIELDS constant
sub get_random {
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
  my $random;
  while (!$random) {
    $random .= _rand_val(\@valid) for (1 .. $length);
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

# Create a fake birthday
sub get_random_dob {
  my $this_year = (localtime(time))[5] + 1900;
  my $dob_year = _rand_val([($this_year - 125) ..  $this_year]);
  my $dob_mon  = sprintf "%02d", _rand_val([1 .. 12]);

  my @month_days = ( 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 );
  if ($dob_year % 4 == 0 && ($dob_year % 100 != 0 || $dob_year % 400 == 0)) {
    $month_days[1] = 29;
  }
  my $dob_day = sprintf "%02d", _rand_val([1 .. $month_days[$dob_mon - 1]]);

  return $dob_year . $dob_mon . $dob_day;
}

sub get_random_first_name {
  return _rand_val(FIRST_NAMES->{_rand_val([MALE, FEMALE])});
}

sub get_random_last_name {
  return _rand_val(LAST_NAMES);
}

sub get_random_middle_init {
  return _rand_val(MIDDLE_INITS);
}

sub get_random_number {
  my $length = shift;
  my $number;
  for (1 .. $length) {
    $number .= int rand 10;
  }
  return $number;
}

sub get_random_phone {
  return get_random(PHONE);
}

sub get_random_zip {
  return get_random(ZIP);
}

# Select a random value from the input arrayref
sub _rand_val {
  my $array = shift;
  require 'c:\ibex\root\IBEX\die_handler.pm';
  return $array->[int(rand(scalar @{$array}))];
}