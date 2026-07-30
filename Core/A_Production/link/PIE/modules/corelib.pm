## contains a number of utility
## methods used by both inbound
## and outbound interfaces
##

package corelib;

use strict;
use POE;
use Time::Local;
use Win32::File qw/GetAttributes SetAttributes/;
use POSIX qw(strftime setlocale LC_ALL LC_CTYPE ceil);
use constant CURRENT_LOCALE => setlocale(LC_CTYPE);
use File::Spec;
use Time::HiRes qw(gettimeofday);
use IBEX::Org;
use IBEX::OrgOptions;

use constant {
    ALG_MED_CHECK_IGNORE => qr/### IGNORE ALLERGY MED CHECK ###/,
};

use constant ALG_MED_CHECK_KEYWORDS => [
  'cat_type',             # @allergy.cat_type, @medication.cat_type
  'cmt',                  # @allergy.cmt
  'dose',                 # @medication.dose
  'last_taken',           # @medication.last_taken
  'reaction',             # @allergy.reaction, @medication.reaction
  'route',                # @medication.route
  'schedule',             # @medication.schedule
  'severity',             # @allergy.severity
  'type_code',            # @allergy.type_code, @medication.type_code
  'units',                # @medication.units
  'allergyadd',           # HL7 Flag to Add/Update Allergies (allergyadd)
  'allergycode',          # Update Allergies: (allergycode)
  'allergymsgs',          # Message Types for Allergies (allergymsgs)
  'allergyremove',        # HL7 Flag to Inactivate Allergies (allergyremove)
  'fdbAGID',              # HL7 flag for Allergy Group ID (fdbAGID)
  'fdbDNID',              # HL7 flag for Allergy Drug Name ID (fdbDNID)
  'fdbHIC',               # HL7 flag for Allergy Ingredient ID (fdbHIC)
  'fdbHICL',              # HL7 flag for Allergy Ingredient List ID (fdbHICL)
  'ftallergyupdate',      # Update/Inactivate Allergy By Matching (ftallergyupdate)
  'iamalias',             # Alias for IAM segments (iamalias)
  'iaralias',             # Alias for IAR segments (iaralias)
  'snomedcodesystems',    # Identifiers for SNOMED (snomedcodesystems)
  'alg',                  # alg table
  'med',                  # med table
];

use constant {
    # Database types
    MULTUM_DB  => 'MULTUM',
    FDB_DB     => 'FDB',
    CAN_FDB_DB => 'FDB',
    MEDISPAN_DB => 'MEDISPAN',
    UNKNOWN_DB => 'UNKNOWN',
};

sub new {
	my $class = shift;
	my $dbh   = shift;
	my $self  = {};
	bless( $self, $class );

	$self->{db} =  $dbh || {};
	$self->{trace}->{trace_on} = 0;

	ref($self) ? $self : undef;
}

#=== METHOD ===============================================
#         NAME: drug_db
#  DESCRIPTION: Return which drug database a site uses
#      RETURNS: drug database (MULTUM/FDB) 
#   PARAMETERS: $site - PulseCheck site ID
#==========================================================
sub drug_db {
  my $site = shift;

  unless (defined $site) {
    die "Unable to get_org.  No site defined."  
  }
  
  my $vendor = IBEX::Org->new( $site )->org_options()->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR);
  if ( $vendor eq IBEX::OrgOptions::FDB )
  {
    return FDB_DB();
  } elsif ( $vendor eq IBEX::OrgOptions::MULTUM ) {
    return MULTUM_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::CAN_FDB() ) {
    return CAN_FDB_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::MEDISPAN() ) {
    return MEDISPAN_DB();
  }

  die sprintf "Unknown Drug DB Vendor: %s", $vendor;
}

## NOTE: This routine was migrated to TPED::DB class.  This
##	 function remains for customized modules at client sites.
##
sub exec_sql {
	my $self   = shift;
	my $sql    = shift;
	my $altdsn = shift; ## alternate DSN

	my $results = [];
	eval {
		$results =  $self->{'db'}->exec_sql("$sql",$altdsn);
	};

	if ($@) {
		print STDERR __PACKAGE__."::exec_sql() $@\r\n";
	}

	return $results;
}

sub timestamp {
	my $self = shift;
	my ($ss,$mn,$hh,$dd,$mm,$yy,undef,undef,undef) = localtime();
	return sprintf("%04d%02d%02d%02d%02d%02d",$yy+1900,$mm+1,$dd,$hh,$mn,$ss);
}

sub timestamp_no_secs {
	return _time( 0, $_[0] );
}

sub subtract_minutes {
	return _add_time('M', '-'.$_[0], $_[1]);
}

sub subtract_days {
    return _add_time('D', '-'.$_[0], $_[1]);
}

sub _add_time {
	my $units     = shift;
	my $diffamt   = shift;
	my $startdate = shift || timestamp_no_secs();

	return '' unless is_sane_date($startdate) && $diffamt =~ /^-?\d+$/;

	my %multfactors  = ('M' => 60, 'H' => 3600, 'D' => 86400);
	my $multfactor   = $multfactors{$units} || 1;
	my $secondstoadd = $multfactor * $diffamt;

	my ($syear, $smnth, $sday, $shr, $smin, $ssec) = parse_time_info($startdate);
	my $starttime = eval { timelocal($ssec, $smin, $shr, $sday, $smnth-1, $syear-1900); };
	return '' if $@;

	my $endtime = $starttime + $secondstoadd;
	return timestamp_no_secs($endtime);
}

# "Internal" subroutine for handling timestamps.
#
# Parameters:
#    0: Whether or not the timestamp should contain seconds.
#    1: (optional) Perl-format time to use, instead of current time.
#
# Note that if a passed-in time is invalid, the return value will be an
# empty string.
sub _time {
  my $fmt = "%Y%m%d%H%M" . ( $_[0] ? "%S" : "" );
  my @timeval = localtime( $_[1] || time );
  return ( @timeval ) ? strftime( $fmt, @timeval ) : "";
}

sub is_sane_date {
     my $date = shift;
     return 0 if $date =~ /\D/;
     return 0 if length( $date ) < 6;
     my $curr_y = (localtime)[5] + 1900;
     my ($y, $m, $d, $hh, $mm, $ss) = unpack 'A4A2A2A2A2A2', $date;
     return 0 unless $y >= 1800 and $y <= ($curr_y+30);
     return 0 unless $m > 0 and $m < 13;
     my @mthdays = (31,28,31,30,31,30,31,31,30,31,30,31);
     my @days_in_month = (
          [ @mthdays ],               # Normal year
          [ @mthdays ],               # Leap year
        );
     $days_in_month[1][1] = 29;       # Add Feb days for leap year
     if (length($date) > 6) {
      return 0 unless $d >= 1 and $d <= $days_in_month[ is_leap_year( $y ) ][ $m-1 ];
     }
     return 1;
}

sub diff_minutes {
	my $start_date = shift;
	my $end_date = shift || timestamp();
	return '' unless (is_sane_date($start_date) || is_sane_date($end_date));
	return _diff('M',$start_date,$end_date);
}

sub _diff {
	my $unit = shift;
	my $start_date = shift;
	my $end_date = shift;

	my %divisors = ('S'=>1, 'M'=>60, 'H'=>3600);
	my $divisor = $divisors{$unit} || 1;

	my ($syear,$smnth,$sday,$shr,$smin,$ssec) = parse_time_info($start_date);
	my ($eyear,$emnth,$eday,$ehr,$emin,$esec) = parse_time_info($end_date);

	my $stime = eval { timelocal($ssec,$smin,$shr,$sday,$smnth-1,$syear-1900); };
	return -1 if $@;

	my $etime = eval { timelocal($esec,$emin,$ehr,$eday,$emnth-1,$eyear-1900); };
	return -1 if $@;
	my $val = int(abs($etime - $stime)/$divisor);
	return (wantarray() && $stime > $etime) ? ($val,1) : $val;
}

sub is_leap_year {
	my $YY = shift || (localtime(time))[5] + 1900;
	return (($YY%4==0) && (($YY%100!=0) || ($YY%400==0))) ? 1 : 0;
}

sub parse_time_info {
	my $input_string = shift;
	my $skip_check = shift || 0;
	if (!$skip_check) { return () unless is_sane_date($input_string); };
	my ($yr,$mnth,$day,$hr,$min,$sec) = unpack('A4A2A2A2A2A2',$input_string);
	return ($yr,$mnth,$day,$hr,$min,$sec || "00");
}

## full package path calls
## ex: corelib::remove_attributes($filename);
## will remove all file attributes
##
sub remove_attributes {
	my ($filepath) = shift(@_);
	my $attribs;
	GetAttributes("$filepath", $attribs);
	if ($attribs % 2 != 0) { ## is ro set ? ##
		SetAttributes("$filepath",0); ## removes all ##
		$attribs = 0;
		GetAttributes("$filepath", $attribs);
		return ($attribs % 2 == 0);
	} else {
		return 1;
	  }
}

## full package path calls
## ex: corelib::remove_file($filename);
##
sub remove_file {
        my $filepath = shift;
	return unless(-e "$filepath");
	unless(unlink("$filepath")) {
		if (remove_attributes("$filepath")) {
			unless(unlink("$filepath")) {
				print STDERR "[".errortime()."] Error pie remove_file failed to delete $filepath $!\r\n";
			}
		}
	}

	return;

}

sub hour_min_secs {
	my $self = shift;
	my ($ss,$mn,$hh,undef,undef,undef,undef,undef,undef) = localtime();
	return sprintf("%02d".':'."%02d".':'."%02d",$hh,$mn,$ss);
}

sub errortime {
	my $now = localtime();
	return $now;
}

sub format_path {
	my $path = shift;

	$path =~ s/\/+/\\/g;
	$path =~ s/\\+/\\/g;
	$path =~ s/\\/\\\\/g;

	if ($path =~ /^\\+/) { # unc
		$path =~ s/^\\+//;
		$path = '\\\\'.$path;
	}

	return $path; 
}

# Given a date, turn it into a string.
   # Supports international date/time formatting.
   #
   # Parameters:
   #    0: date_string: The date string
   #       Format: (ibex number) 20060418081605
   #               at the minimum, the year and month portions
   #               of the string are required.
   #    1: no_day_name: Boolean flag.  If true, the abbreviated day name
   #                    is suppressed from the output.  This is only the
   #                    case for the English US locale...  Others get
   #                    whatever %c gives 'em.
   #
   # Note that this does not call _invalid_date_string for validity
   # checking, because the value passed in can be as short as 6 characters.
   #
   # Also note: a string with an odd number of digits is considered invalid
   #
   # %a: Abbreviated weekday name
   # %b: Abbreviated month name
   # %d: Day of the month (decimal 1-31)
   # %Y: Year including century
   # %H: Hour (0-23)
   # %M: Minute (0-59)
   #
sub date2str {
      my ($date_string, $no_day_name) = @_;

      # Remove 8 trailing zeroes from date_string if present, because reports
      # dealing with a specific month out of the year will often pass in a
      # string in the format YYYYMM00000000.
      $date_string =~ s/0{8}$//;

      return '' unless is_sane_date( $date_string );
      return '' if (length $date_string) % 2;
      my ($year,$month,$day,$hour,$min) = unpack('A4A2A2A2A2',$date_string);
      my $fmt = (length($date_string) > 6) ? $no_day_name ? '%b %d,' : '%a %b %d,' : '%b';
      if (length($date_string) > 6) {
        return '' if (!(int($year) && int($month) && int($day)));
      } else {
        return '' if (!(int($year) && int($month)));
        $day = 1; # Fun strftime feature.  If day is not at least 1, month name will
                  # come back as previous month when only fed month and year.
      }

      if (CURRENT_LOCALE =~ /English_United States/) {
         $fmt .= ' %Y';
         # add time format if at least an hour value was passed in (midnight problem)
         $fmt .= ' %H:%M' if length $date_string > 8;
      } else {
         $fmt = "%c";
      }
      strftime($fmt,0,$min,$hour,$day,$month-1,$year-1900);
}

sub remove_files {
        my ($dirpath) = @_[ARG0];
	return unless(-d "$dirpath");

	unless(opendir(DIR,"$dirpath")) {
		print STDERR "[".errortime()."] Error pie removefiles failed to open $dirpath $!\r\n";
		return;
	}

	for my $file (grep !/^\./, readdir(DIR)) {
		remove_file("$dirpath\\\\$file");
	}

	closedir DIR;

	return;
}

## write_message_to_file() - Writes a message to file in the HL7 directory.
##
## parameters 3
##   1. HL7 directory
##   2. instance id
##   3. message
##
sub write_message_to_file {
  my ($directory, $instance_id, $message) = @_;
  
  # Determine timestamp including microseconds
  my @now          = localtime;
  my $microseconds = ( gettimeofday() )[1];
  my $timestamp    = sprintf('%04d%02d%02d%02d%02d%02d',
    $now[5] + 1900,
    $now[4] + 1,
    $now[3], $now[2], $now[1], $now[0], 
  );
  # Create filename
  my $directory = File::Spec->canonpath( $directory );
  my $filename = sprintf ('%s\hl7_%s_%s.txt',
    $directory, $instance_id, substr($timestamp,0,8) );
  # Open file 
  my $fh;
  my $mode = -e $filename ? '>>' : '>';
  if (! open($fh, $mode, $filename) ) {
    die "Unable to write message to file ($filename): $!";
  }
  
  # Save message
  print { $fh } join('::', $timestamp, $microseconds, $message."\n");
  
  # Close file
  close($fh);
  
}

#=== FUNCTION =============================================
#         NAME: check_allergy_medication_scripts
#  DESCRIPTION: Checks interface transform scripts for
#               files that contain allergy and
#               medication keywords.  Script files that
#               contain the ignore flag (see constant
#               ALG_MED_CHECK_IGNORE ) will not be checked.
#      RETURNS: Array of scripts that contain allergy
#               and medication keywords
#   PARAMETERS: $script_path - scripts location
#               $rules - XML::Simple hashref for
#                        <rules> section
#==========================================================
sub check_allergy_medication_scripts {
  my ( $scripts_path, $rules ) = @_;

  # Create empty array scripts
  # that contain allergy and medication
  # keywords
  my @scripts;

  # Return if rules section of config
  # is not defined
  return @scripts if ref($rules) ne 'ARRAY';

  # Create keyword regular expression
  my $keywords = sprintf( '\b(%s)\b',
    join( '|', @{ ALG_MED_CHECK_KEYWORDS() } ) );
  my $keywords_regex = qr/$keywords/i;

  # <rule type="transform">
  #     <action type="script" />
  #     <description>Same script description</description>
  #     <immutable type="false" />
  #     <required type="false" />
  #     <script name="sample_script" />
  # </rule>
  foreach my $rule ( @{ $rules } ) {

    # Skip rule is not a transaction and script
    # <rule type="transform">
    #   <action type="script" />
    # </rule>
    next if ( $rule->{ 'type' } ne 'transform' )
      || ( $rule->{ 'action' }->{ 'type' } ne 'script' );

    # Default error message
    my $error_message = sprintf( "Unable to check transform script '%s'",
      defined $rule->{ description }
      ? $rule->{ description }
      : 'NO DESCRIPTION' );

    # Skip if no script name is defined
    # <rule type="transform">
    #   <script name="sample_script" />
    # </rule>
    if ( !defined $rule->{ script }->{ name } ) {
      printf STDERR "[%s] %s: No script tag exists!\r\n",
          errortime(), $error_message;
      next;
    }

    # Skip if script file does not exist
    my $script = sprintf("%s.ibx", $rule->{ script }->{ name } );
    my $script_path = sprintf( '%s\%s',
      $scripts_path, $script );
    if ( !-e $script_path ) {
      printf STDERR "[%s] %s: Script '%s' does not exist!\r\n",
          errortime(), $error_message, $script;
      next;
    }

    # Skip if unable to open script file
    my $filehandle;
    if ( !open( $filehandle, "<", $script_path ) ) {
      printf STDERR "[%s] %s: Unable to open '%s'. %s\r\n",
          errortime(), $error_message, $script, $!;
      next;
    }

    # Search script for allergy and
    # medication keywords.
    my $contains_allergy_medication = 0;
    while (<$filehandle>) {
      my $line = $_;

      # Check for ignore flag.  If found, will
      # reset contains_allergy_medications to false
      # and exits loop
      if ( $line =~ ALG_MED_CHECK_IGNORE() ) {
        printf STDERR "[%s] Ignore check flag found. Not checking script %s for allergy and medication keywords.\r\n",
            errortime(), $script;
        $contains_allergy_medication = 0;
        last;
      }

      # Check for allergy/medication keywords
      # If found, set $contains_allergy_medication
      # to true and exit loop
      if ( $line =~ $keywords_regex ) {
        $contains_allergy_medication = 1;
        last;
      }

    }

    # Add script to @scripts array if
    # it contains allergy/medication keywords
    if ($contains_allergy_medication) {
      push @scripts, $script;
    }

    close $filehandle;
  }

  return @scripts;
}

1;
