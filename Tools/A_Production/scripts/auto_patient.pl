################################################################################
#
# This script is used to automatically triage and/or dispo patients to/from
# the main tracking board in ED PulseCheck. It is run from a command line prompt
# on a machine that has ED PulseCheck installed (does not require apache web
# server or Tomcat). It generates reasonable patient data in most cases (current
# exception is complaint - not age specific). The num_pats option defaults to 1
# and is not needed except in the following cases: when dispo_only option is set
# and you wish to dispo the newest patient(s) must use negative values, and when
# the file option is set then this option has no meaning.
#
# Examples: 1. To (full) triage a single patient with random data and default
#              site (1), department ('ED'), and ward ('WAIT') info
#              >perl auto_patient.pl
#
#           2. To (full) triage a single patient with random data and provided
#              site, dept (code), and ward (code) info
#              >perl auto_patient.pl -site=1 -dept=ED -ward=WAIT
#
#           3. To quick (step1) triage a single patient with random data
#              >perl auto_patient.pl -quick
#
#           4. To (full) triage 20 patients with random data
#              >perl auto_patient.pl -num_pats=20
#
#           5. To dispo (remove) the oldest patient
#              >perl auto_patient.pl -dispo_only
#
#           6. To dispo (remove) the newest patient
#              >perl auto_patient.pl -dispo_only -num_pats=-1
#
#           7. To (full) triage patient(s) with data (csv) from an excel file
#              Row 1 (header) must be patient data fields. Each additional row
#              represents an individual patient's data.
#              >perl auto_patient.pl -file="C:\dev\patdata.csv"
#
#           8. To triage and then dispo a patient
#              >perl auto_patient.pl -dispo
#
################################################################################

use strict;
use warnings;
use Getopt::Long;
use Text::CSV_XS;
use IBEX::CodeShare;
use IBEX::CustomIndicators;
use IBEX::DB;
use IBEX::Org;
use IBEX::Patient;
use IBEX::PatientIndicators;

use constant TRIAGE_FUNCTIONS => [
                                  'gender',
                                  'name',
                                  'demographics',
                                  'personalNumbers',
                                  'identifiers',
                                  'dob',
                                  'indicators',
                                  'admission',
                                  'nurse',
                                  'doctor',
                                  'coordinator',
                                  'primaryCare',
                                  'complaint',
                                  'presentingProblem',
                                  'comment',
                                  'urgency',
                                  'bed',
                                  'heightWeight',
                                  'vitalSigns',
                                  'registration'						   
                                 ];

use constant LAST_NAMES => [
                             'Smith','Johnson','Williams','Jones','Brown','Davis','Miller','Wilson','Moore','Taylor',
                             'Anderson','Thomas','Jackson','White','Harris','Martin','Thompson','Garcia','Martinez','Robinson',
                             'Clark','Rodriguez','Lewis','Lee','Walker','Hall','Allen','Young','Hernandez','King',
                             'Wright','Lopez','Hill','Scott','Green','Adams','Baker','Gonzalez','Nelson','Carter',
                             'Mitchell','Perez','Roberts','Turner','Phillips','Campbell','Parker','Evans','Edwards','Collins'
];
use constant MALE_FIRST_NAMES => [
                                  'James','John','Robert','Michael','William','David','Richard','Charles','Joseph','Thomas',
                                  'Christopher','Daniel','Paul', 'Mark','Donald','George','Kenneth','Steven','Edward','Brian',
                                  'Ronald','Anthony','Kevin','Jason','Matthew'
];

use constant FEMALE_FIRST_NAMES => [
                                     'Mary','Patricia','Linda','Barbara','Elizabeth','Jennifer','Maria','Susan','Margaret','Dorothy',
                                     'Lisa','Nancy','Karen','Betty','Helen','Sandra','Donna','Carol','Ruth','Sharon',
                                     'Michelle','Laura','Sarah','Kimberly','Deborah'
];

use constant VITAL_SIGN_MAP => {
                                 'BP Systolic' => 'BPS',
                                 'BP Diastolic' => 'BPD',
                                 'MAP' => 'MAP',
                                 'Pulse' => 'Pulse',
                                 'Respiration' => 'Resp',
                                 'Temperature' => 'Temp',
                                 'Pain' => 'Pain',
                                 'O2 Saturation' => 'O21',
                                 'End-Tidal CO2' => 'EndTidal',
                               };
use constant VITAL_ATTR_MAP => {
                                 'BP' => 'BP',
                                 'MAP' => 'MAP',
                                 'Pulse' => 'Pulse',
                                 'Resp' => 'Resp',
                                 'Temp' => 'Temp',
                                 'Pain' => 'Pain',
                                 'O2 Sat' => 'O21',
                                 'End-Tidal CO2' => 'EndTidal',
                               };

my ( %INP, @params, @POSTS, $ambu_note, @merge_list,
     $greet_note, $call_note, $AMB_DATE, $amb_time,
     @chart_entry, @section_entry );

my %opt = ();
my ($SITE, $num, $file, $dept, $ward) = (1,1,'','','');
GetOptions (
             \%opt,
             'help',
             'site=s'        => \$SITE,
             'num_pats=s'    => \$num,
             'dispo',
             'dispo_only',
             'file=s',       => \$file,
             'quick',
             'dept=s'        => \$dept,
             'ward=s'        => \$ward,
           );

my $data = { 'chart_entry'=>\@chart_entry, 'posts'=>\@POSTS, 'merge_list'=>\@merge_list, 'amb_date'=>$AMB_DATE,
             'amb_time'=>$amb_time, 'ambu_note'=>$ambu_note, 'greet_note'=>$greet_note, 'call_note'=>$call_note };

my $db  = IBEX::DB::opendb_DBI();
my $IDB = IBEX::DB->allocate($db);
my $ORG = IBEX::Org->new($SITE);
my $CODE_SHARE = IBEX::CodeShare->new($IDB, $SITE);
my $age;

# Determine type of operation and call appropriate function
if ($opt{'dispo_only'}) {
  dispo_only($num);
  exit();
} elsif ($file) {
  my ( $return, $messages ) = process_file($file);
  exit();
} else {
  # limit the number of patients to 1000
  $num = $num > 1000 ? 1000 : ($num > 0 ? $num : 1);
}

foreach my $count (1 .. $num) {
  my $PATIENT = IBEX::Patient->new({'idb'=>$IDB, 'user'=>0, 'site'=>$ORG, 'ibex'=>undef});

  my %input = ('ms'=>$opt{'quick'}, 'adp'=>undef);
  my $input_ref = \%input;
  $input{'gender'} = gender();
  @input{'lname', 'fname', 'mname', 'suffix'} = name($input{'gender'});
  @input{'language', 'race', 'ethnicity'} = demographics();
  @input{'zip', 'ssn', 'phone'} = personalNumbers();
  @input{'medrec', 'acctnum', 'person', 'custom_insurance_id'} = identifiers();
  ($input{'dob_val'}, $age) = dob();
  indicators($input_ref);
  @input{'admitcode', 'ttranscode', 'paycode'} = admission();
  @input{'triagenurse', 'primarynurse', 'chargenurse', 'extender'} = nurse();
  @input{'resident', 'doctor', 'drextender', 'scribe'} = doctor();
  $input{'care_coordinator'} = coordinator();
  @input{'admdoc', 'attdoc', 'refdoc'} = primaryCare();
  complaint($input_ref, $age);
  @input{'present_prob_1', 'present_prob_2', 'present_prob_3', 'present_prob_4', 'present_prob_5'} = presentingProblem();
  $input{'comment'} = comment();
  $input{'eun'} = urgency();
  $input{'bed-1'} = bed($dept, $ward);
  @input{'wtamt', 'mtamt'} = heightWeight($input{'gender'}, $age);
  vitalSigns($input_ref, $age);
  $input{'reg_ready'} = registration();

  my ( $ret, $msgs ) = $PATIENT->triage( $input_ref, $data );

  unless ($ret) {
    print 'ibex: ',$PATIENT->ibex(),"\n";
  } else {
    print $_,"\t" foreach @{$msgs};
	print "\n";
  }

  ##############################################################################
  # ADD CALLS HERE TO MIMIC THE FOLLOWING PAGES:
  #  Admission Request
  #  Allergies/Current Meds/Reconciliation
  #  DCI
  #  Orders
  #  Med Svc
  #  Rx
  #  Problem List
  #  Chart
  #  Care Coordinator Request
  #  Flowsheet
  #  Patient Data
  #  Results
  #  Final Diagnosis
  #  Coding
  #  Others: Timers, Imaging, Forms, Labels, External Clinical Data, Charges,
  #          Comments, Diagnosis, Change Request
  ##############################################################################
  if ( $opt{'dispo'} ) {
    my %dispo_hash = ('ibex'=>$PATIENT->ibex(), 'inptype'=>'dexit', 'complaint'=>$input{'complaint'} || substr($input{'complainthr'}, 0, -3));
    $dispo_hash{$_} = $input{$_} foreach (grep {substr($_,0,3) eq 'ci_'} keys %input);
    @dispo_hash{'exittype', 'exitcode'} = discharge();
    dispo(\%dispo_hash);
  }
}

################################################################################
##########                   S U B R O U T I N E S                    ##########
################################################################################

sub dispo_only {
  my ($num) = @_;
 
  my $direction = 'ASC';
  if ($num > 1000) {
    $num = 1000;
  } elsif ($num > 0) {
  
  } elsif ($num < 0) {
    $num = abs $num;
    if ($num > 1000) {
      $num = 1000;
    }
    $direction = 'DESC';
  } else {
    $num = 1;
  }

  my $xtra_where = $opt{'dept'} ? " AND dept = '$opt{dept}'" : '';
  $xtra_where = $opt{'ward'} ? " AND ward = '$opt{ward}'" : '';
  my (@ibexes, %pat_data);
  my $sql = "SELECT top $num ibex,complaint FROM pat WHERE site = ? $xtra_where ORDER BY ibex $direction";
  while ( my $res = $IDB->select_rows( $sql, $SITE ) ) {
    push @ibexes, $res->{'ibex'};
    $pat_data{$res->{'ibex'}} = {'complaint'=>$res->{'complaint'}};
  }

  foreach my $ibex (@ibexes) {
    my %dispo_hash = ('ibex'=>$ibex, 'inptype'=>'dexit', 'complaint'=>$pat_data{$ibex}->{'complaint'});
    my $cust_inds = IBEX::PatientIndicators::get_customindicators('ibex'=>$ibex,'site'=>$SITE,'db'=>$IDB,'triaged'=>'Y');
    $dispo_hash{'ci_'.$_} = $cust_inds->{$_}->{'code'} foreach (keys %{$cust_inds});
    dispo( \%dispo_hash );
    print "dispo ibex: $ibex\n";
  }
  
  return;
}

sub process_file {
  my $file = shift;

  open my $fh,'<',$file;
  my ($header_found, @rows, $header, $cols_cntr);

  my $csv = Text::CSV_XS->new ({ binary => 1, eol => $/ });
  while (my $row = $csv->getline ($fh)) {
    if ( !$header_found ) {
      $header_found = 1;
      $header = $row;
      $cols_cntr = scalar(@{$header}) - 1;
      next;
    }
    my %updates = ();
    foreach my $cnt (0 .. $cols_cntr) {
      $updates{lc $header->[$cnt]} = $row->[$cnt];
    }
	push @rows, \%updates;
  }
  close $fh; # necessary?

  my ( $ret, $msgs ) = ( 0, [] );
  foreach my $pat (@rows) {
    $pat->{'ms'} = $opt{'quick'};
    $pat->{'adp'} = undef;
    my $dept = $pat->{'dept'} || $opt{'dept'} || 'ED';
    my $ward = $pat->{'ward'} || $opt{'ward'} || 'WAIT';
    $pat->{'bed-1'} = $dept . '|' . $ward;
    my $PATIENT = IBEX::Patient->new({'idb'=>$IDB, 'user'=>0, 'site'=>$ORG, 'ibex'=>undef});
    ( $ret, $msgs ) = $PATIENT->triage( $pat, $data );

    unless ($ret) {
      print 'ibex: ',$PATIENT->ibex(),"\n";
    } else {
      print $_,"\t" foreach @{$msgs};
      print "\n";
      last;
    }
    dispo({'ibex'=>$PATIENT->ibex(),'inptype'=>'dexit'}) if $opt{'dispo'} && !$ret;
  }
  return ( $ret, $msgs );
}

sub gender {
  my $gender = rand() < 0.5 ? 'M' : 'F';
  return $gender;
}

sub name {
  my $gender = shift;

  my ($lname, $fname, $mname, $suffix) = ('','','','');
  $lname = LAST_NAMES()->[int(rand(50))];
  if ($gender eq 'F') {
    $fname = FEMALE_FIRST_NAMES()->[int(rand(25))];
  } elsif ($gender eq 'M') {
    $fname = MALE_FIRST_NAMES()->[int(rand(25))];
  }
  return ($lname, $fname, $mname, $suffix);
}

sub demographics {
  my ($language, $race, $ethnicity) = ('','','');
  # Didn't want to create a new function so created hashrefs for each type
  ### TODO - Allow multiple races to be chosen 
  my $lang_ref = {'type'=>'L','site'=>IBEX::CodeShare::LANGUAGE(),'var'=>\$language};
  my $race_ref = {'type'=>'R','site'=>IBEX::CodeShare::RACE(),'var'=>\$race};
  my $ethn_ref = {'type'=>'EC','site'=>IBEX::CodeShare::ETHNICITY(),'var'=>\$ethnicity};

  foreach my $type_ref ($lang_ref, $race_ref, $ethn_ref) {
    my @data;
    my $sql = 'SELECT id FROM idx WHERE type = ? AND site=? AND status in (?,?) ORDER BY name';
    my $cs_site = $CODE_SHARE->get_cs_site($type_ref->{'site'});
    while ( my $res = $IDB->select_rows( $sql, $type_ref->{'type'}, $cs_site, 'A', 'D' ) ) {
      push @data, $res->{'id'};
    }
    ${$type_ref->{'var'}} = $data[int(rand(@data))];
  }

  return ($language, $race, $ethnicity);
}

sub personalNumbers {
  my $zip = int(rand(100000));
  my $ssn = int(rand(1000)) . int(rand(100)) . int(rand(10000));
  my $phone = int(rand(1000)) . int(rand(1000)) . int(rand(10000));
  return ($zip, $ssn, $phone);
}

sub identifiers {
  my ($medrec, $acctnum, $person, $custom_insurance_id) = ('MRN','ACCT','','');
  my $rand_count = int(rand(8));
  foreach (0 .. $rand_count) {
    $medrec .= int(rand(10));
  }
  foreach (0 .. 1) {
    $medrec .= chr(65 + int(rand(26)));
  }

  $rand_count = int(rand(8));
  foreach (0 .. $rand_count) {
    $acctnum .= int(rand(10));
  }
  foreach (0 .. 1) {
    $acctnum .= chr(65 + int(rand(26)));
  }
  
  return ($medrec, $acctnum, $person, $custom_insurance_id);
}

sub dob {
  my $dob = 1918;
  my $age_random_num = int(rand(100));
  my $age_group = $age_random_num >= 75 ? 2 : ($age_random_num >= 50 ? 1 : 0);
  if ($age_group == 2) {
    $dob += int(rand(60));
  } elsif ($age_group == 1) {
    $dob += 40 + int(rand(60));
  } else {
    my $adult = int(rand(40)) >= 20 ? 1 : 0;
    if ($adult) {
      $dob += 60 + int(rand(40));
    } else {
      my $young_adult = int(rand(20)) >= 10 ? 1 : 0;
      if ($young_adult) {
	    $dob += 80 + int(rand(20));
	  } else {
        my $child = int(rand(10)) >= 5 ? 1 : 0;
	    if ($child) {
	      $dob += 90 + int(rand(10));
	    } else {
	      $dob += 95 + int(rand(5));
	    }
	  }
    }
  }
  my $age = 2018 - $dob;
  $dob .= sprintf("%02d", (int(rand(12)) + 1)) . sprintf("%02d", (int(rand(28)) + 1)) . '000000';
  return ($dob, $age);
}

sub indicators {
  my $input_ref = shift;

  my (@indicators, %inds);
  my $ci_obj = IBEX::CustomIndicators->new($IDB, $SITE);
  my $ci_vals = $ci_obj->get_all_active_ci();
  foreach my $type ( sort {$ci_vals->{$a}->{'description'} cmp $ci_vals->{$b}->{'description'}} keys %{$ci_vals} ) {
    my $results = $ci_obj->get_template_data($type);
    # loop through the template data for this type
    foreach my $sub_inds (@{$results}) {
      next if $sub_inds->{'status'} ne 'A';
      push @{$inds{$type}}, $sub_inds->{'code'};
    }
    push @indicators, $type;
  }
  my $num = int(rand(@indicators));
  my $count = 0;
  my %list;
  while ($count <= $num) {
    my $rand = int(rand(@indicators));
    next if $list{$rand};
    $count++;
    $list{$rand} = 1;
    $input_ref->{'ci_'.$indicators[$rand]} = $inds{$indicators[$rand]}->[int(rand(@{$inds{$indicators[$rand]}}))];
  }

  return;
}

sub admission {
  my ($admitcode, $ttranscode, $paycode) = ('','','');

  my $adm_ref = {'type'=>'A','site'=>IBEX::CodeShare::TRIAGE(),'var'=>\$admitcode};
  my $trn_ref = {'type'=>'6','site'=>IBEX::CodeShare::TRIAGE_TRANSPORT(),'var'=>\$ttranscode};
  my $pay_ref = {'type'=>'F','site'=>IBEX::CodeShare::PAYMENT(),'var'=>\$paycode};

  foreach my $type_ref ($adm_ref, $trn_ref, $pay_ref) {
    my @data;
    my $sql = 'SELECT id FROM idx WHERE type = ? AND site=? AND status in (?,?) ORDER BY name';
    my $cs_site = $CODE_SHARE->get_cs_site($type_ref->{'site'});
    while ( my $res = $IDB->select_rows( $sql, $type_ref->{'type'}, $cs_site, 'A', 'D' ) ) {
      push @data, $res->{'id'};
    }
    ${$type_ref->{'var'}} = $data[int(rand(@data))];
  }

  return ($admitcode, $ttranscode, $paycode);
}

sub nurse {
  my ($triagenurse, $primarynurse, $chargenurse, $extender) = (0,0,0,0);
  return ($triagenurse, $primarynurse, $chargenurse, $extender);
}

sub doctor {
  my ($resident, $doctor, $drextender, $scribe) = (0,0,0,0);
  return ($resident, $doctor, $drextender, $scribe);
}

sub coordinator {
  my $care_coordinator = 0; 
  return $care_coordinator;
}

sub primaryCare {
  my ($admdoc, $attdoc, $refdoc) = ('','','');
  # Add id and follow info?
  return ($admdoc, $attdoc, $refdoc);
}

sub complaint {
  my ($input_ref, $age) = @_;

  my (@complaints, @hrcomplaints, $complainthr, $complaint);
  my $sql = 'SELECT name,status FROM complaints WHERE site = ? AND status <> ? ORDER BY name';
  my $complaint_site = $CODE_SHARE->get_cs_site(IBEX::CodeShare::COMPLAINT());
  while ( my $res = $IDB->select_rows( $sql, $complaint_site, 'I' ) ) {
    push @complaints, $res->{'name'};
    push @hrcomplaints, $res->{'name'} if $res->{'status'} eq 'Z';
  }
  my $done = 0;
  my %comp;
  while (!$done) {
    my $temp;
    %comp = ();
    if (rand(2) >= 1) {
      $complainthr = $hrcomplaints[int(rand(@hrcomplaints))];
      $comp{'complainthr'} = $complainthr . '||Z';
      $temp = $complainthr;
    } else {
      $complaint = $complaints[int(rand(@complaints))];
      $comp{'complaint'} = $complaint;
      $temp = $complaint;
    }
    if ($input_ref->{'gender'} ne 'F' && $temp =~ /labor|pregnan|vagin/i) {
      next;
    } elsif ($input_ref->{'gender'} ne 'M' && $temp =~ /testicu/i) {
      next;
    }
    $done = 1;
  }
  @{$input_ref}{keys %comp} = (values %comp);

  return;
}

sub presentingProblem {
  my ($present_prob_1, $present_prob_2, $present_prob_3, $present_prob_4, $present_prob_5) = (0,0,0,0,0);
  return ($present_prob_1, $present_prob_2, $present_prob_3, $present_prob_4, $present_prob_5);
}

sub comment {
  my $comment = '';
  return $comment;
}

sub urgency {
  my @urgencies;
  my $sql = "SELECT id FROM idx WHERE type=? AND site=? AND status in (?,?) ORDER BY name";
  my $urgency_site = $CODE_SHARE->get_cs_site(IBEX::CodeShare::URGENCY());
  while ( my $res = $IDB->select_rows( $sql, 'Z', $urgency_site, 'A', 'D' ) ) {
    push @urgencies, $res->{'id'};
  }
  my $eun = $urgencies[int(rand(@urgencies))];

  return $eun;
}

sub bed {
  my ($dept, $ward) = @_;

  ### FIX ###
  require IBEX::Department;
  require IBEX::Ward;
  my $depts = IBEX::Department::get_dept({'site' => $SITE});
  my $wards = IBEX::Ward::get_ward({'site' => $SITE});
  my $bed = ($dept ? $dept : 'ED') . '|' . ($ward ? $ward : 'WAIT');
  return $bed;
}

sub heightWeight {
  my ($gender, $age) = @_;

  my ($mtamt, $mtdec, $wtamt, $wtdec) = (0,0,0,0);
  if ($age <= 16) {
    if ($age <= 1) {
      $mtamt = int(45.7 + rand(20));
      $wtamt = int(3.6 + rand(4));
    } elsif ($age <= 4) {
      $mtamt = int(81.0 + rand(26));
      $wtamt = int(9.0 + rand(12));
    } elsif ($age <= 8) {
      $mtamt = int(120.0 + rand(36));
      $wtamt = int(15.0 + rand(20));
    } elsif ($age <= 12) {
      $mtamt = int(135.0 + rand(40));
      $wtamt = int(21.0 + rand(24));
    } else {
      $mtamt = int(142.4 + rand(50));
      $wtamt = int(42.5 + rand(28));
    }  
  } else {
    if ($gender eq 'M') {
      $mtamt = int(152.4 + rand(61));
      if ($age < 21) {
        if ($mtamt > 183) {
          $wtamt = int(62.0 + rand(42));
        } else {
          $wtamt = int(58.5 + rand(36));
        }
      } else {
        if ($mtamt > 183) {
          $wtamt = int(64.0 + rand(44));
        } else {
          $wtamt = int(60.5 + rand(38));
        }
      }
    } else {
      $mtamt = int(142.4 + rand(55));
      if ($age < 21) {
        if ($mtamt > 170) {
          $wtamt = int(49.0 + rand(30));
        } else {
          $wtamt = int(45.0 + rand(24));
        }
      } else {
        if ($mtamt > 183) {
          $wtamt = int(51.0 + rand(32));
        } else {
          $wtamt = int(47.0 + rand(26));
        }
      }
    }
  }
  my $weight = $wtamt + $wtdec;
  my $height = $mtamt + $mtdec;

  return ($weight, $height);
}

sub vitalSigns {
  my ($input_ref, $age) = @_;

  my $sql = 'SELECT id FROM vital_types WHERE name = ?';
  my $vs_site = $CODE_SHARE->get_cs_site(IBEX::CodeShare::FLOWSHEET());
  my %vitals;
  foreach my $type (keys %{VITAL_SIGN_MAP()}) {
    my $id = $IDB->select_row( $sql, $type )->{'id'};
    $vitals{$id} = VITAL_SIGN_MAP()->{$type};
  }

  $sql = 'SELECT id FROM vital_range_types WHERE name = ?';
  my (%range_type, %reverse_range_type);
  foreach my $type ('Normal low','Normal high') {
    my $id = $IDB->select_row( $sql, $type )->{'id'};
    $range_type{$type eq 'Normal low' ? 'low' : 'high'} = $id;
    $reverse_range_type{$id} = $type eq 'Normal low' ? 'low' : 'high';
  }

  my $days = $age > 0 ? $age * 365 : 180;
  my %ranges;
  foreach my $id (keys %vitals) {
    $sql = 'SELECT value,rangeTypeId FROM vital_ranges WHERE typeId = ? AND rangeTypeId IN (?,?) AND ageStart <= ? AND ageEnd >= ? AND site = ?';
    while ( my $res = $IDB->select_rows( $sql, $id, $range_type{'low'}, $range_type{'high'}, $days, $days, $vs_site) ) {
      $ranges{$id}->{$reverse_range_type{$res->{'rangeTypeId'}}} = $res->{'value'};
    }  
  }

  # Loop through all vital signs to get a random value for each
  foreach my $id (keys %vitals) {
    my $low_to_high = $ranges{$id}->{'high'} - $ranges{$id}->{'low'};
    $input_ref->{'VVE'.$vitals{$id}} = int($ranges{$id}->{'low'} + rand(int($low_to_high)));
  }

  # Vital sign attributes
  my %vital_signs;
  $sql = 'SELECT id,name FROM vital_signs WHERE site = ? AND enabled = 1';
  while ( my $res = $IDB->select_rows( $sql, $vs_site) ) {
    $vital_signs{$res->{'id'}} = $res->{'name'};
  }

  my %attribs;
  foreach my $id (keys %vital_signs) {
    $sql = 'SELECT id,name,code,type FROM vital_sign_attributes WHERE status = ? AND parentId = ? ORDER BY position';
    while ( my $res = $IDB->select_rows( $sql, 'A', $id) ) {
      push @{$attribs{$id}->{$res->{'type'}}}, $res;
    }
  }

  # Loop through all vital signs attributes to get a random value for each
  foreach my $id (keys %attribs) {
    foreach my $type (keys %{$attribs{$id}}) {
      my $count = @{$attribs{$id}->{$type}};
      my $rand = int(rand($count));
      $input_ref->{'VVEA'.VITAL_ATTR_MAP()->{$vital_signs{$id}}.($type>1?'_1':'')} = $attribs{$id}->{$type}->[$rand]->{'name'};
    }
  }
  
  return;
}

sub registration {
  my $reg_ready = '';
  return $reg_ready;
}

################################################################################
# Dispo libs and constant
################################################################################
use Text::Soundex;

use IBEX::die_handler;

use IBEX::AUTH;
use IBEX::Bed;
use IBEX::CustomIndicators;
use IBEX::DataItems;
use IBEX::Disposition;
use IBEX::Drs;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::Escape;
use IBEX::FinalDiagnosis;
use IBEX::Interfaces::Trigger;
use IBEX::OrgOptions;
use IBEX::PatientIndicators;
use IBEX::Permission;
use IBEX::Time;
use IBEX::Timers;
use IBEX::Transaction;
use IBEX::Utils;

require 'lib34.ibx';

use constant {
  BLANK_VALUE_TEXT => '(none)',
};

sub discharge {
  my ($exittype, $exitcode) = ('', '');

  my %exits;
  my $exit_site = $CODE_SHARE->get_cs_site(IBEX::CodeShare::DISPO());
  my $sql = 'SELECT dispo_type,dispo FROM dispo_type_mapping WHERE site = ? ORDER BY dispo_type,dispo';
  while ( my $res = $IDB->select_rows( $sql, $exit_site) ) {
    push @{$exits{$res->{'dispo_type'}}}, $res->{'dispo'};
  }
  my @exittype = (sort keys %exits);
  $exittype = $exittype[int(rand(@exittype))];
  $exitcode = $exits{$exittype}->[int(rand(@{$exits{$exittype}}))];
  
  return ($exittype, $exitcode);
}

################################################################################
# Possible additions to dispo:
# Indicators: ci_<...>
# Complaint: complaint
# Discharge: acuity, dtranscode, concode, exittype, exitcode
# Final Diagnosis: IBEX_FinalDiagnosis_Primary[, _code_system, _code, _name]
#                  IBEX_FinalDiagnosis_Additional_1..5[, _code_system, _code, _name]
# Notes: notestxt
# Fax To: fax
# Callback: cbreason, follow
# Visit Level/Charge Calculator?: 
################################################################################
sub dispo {
  my $input = shift;

  my $USER = 0; # $IDB $MP
  my %INP = ();

# Fields listed here will be substringed to this maximum length by make_max_length
#my %max_length = (
#  'complaint' => 80,
#);

  my (%CHGINFO, $QCODE, $HCPCS25, @FAX, $MDLIDX, $RNLIDX, $ibex);
  my $NOTES = '';
  foreach my $NAM ( keys %{$input} ) {
    my $VAL = $input->{$NAM};
    if ( substr( $NAM, 0, 2 ) eq '^Q' ) {
      $CHGINFO{ substr( $NAM, 3 ) } = $VAL;
      $QCODE = $VAL;
    }
    elsif ( $NAM eq 'medicare' ) {
      $HCPCS25 = $QCODE;
    }
    elsif ( $NAM eq 'fax' ) {
      IBEX::Utils::wlr('K') if ( $VAL =~ /\D/ );
      push( @FAX, $VAL );
    }
    elsif ( $NAM eq 'mdvis' ) {
      $MDLIDX = $VAL;
    }
    elsif ( $NAM eq 'rnvis' ) {
      $RNLIDX = $VAL;
    }
    elsif ( $NAM eq 'notestxt' ) {
      $NOTES = $VAL;
    }
    elsif ( $NAM eq 'ibex' ) {
      $ibex = $VAL;
      $ibex =~ tr/0-9//dc;
    }
    else {
      $INP{$NAM} = make_max_length( $NAM, $VAL );
    }
  }

  my $DRS = IBEX::Drs->new(); # $MP->drs();

  my $OPTS = $ORG->org_options();
  my $ROOT = $ORG->get_field('root');

  $ibex = $ibex ? $ibex : $input->{'ibex'}; ### REMOVE ###
  my $PAT = IBEX::Patient->new({'idb'=>$IDB, 'user'=>0, 'site'=>$ORG, 'ibex'=>$ibex}); # $MP->pat($ibex);

  # Handle final diagnosis input processing
  my $diagnoses = IBEX::FinalDiagnosis->process_params(\%INP);
  foreach my $id (@{IBEX::FinalDiagnosis->get_primary_ids()}) {
    if (exists $INP{$id} && $INP{$id} =~ /\S/) {
      $INP{'diagnosis'} = $INP{$id};
      last;
    }
  }

  ###   Build a hashref of data item names and their values   ###
  my $di_obj = IBEX::DataItems->new({'site'=>$SITE, 'db'=>$IDB, 'page'=>IBEX::DataItems::DISPOSITION()});
  my $data_items = $di_obj->get_hash();

  my $NEWCHART = IBEX::EMR->new($SITE, $ibex);

  my $WHERE     = "WHERE ibex='$ibex' AND site=$SITE";
  my $GOTORDNEW = substr( $ORG->get_field('orderentry'), 1, 1 );
  my $ORDTABLE  = ( $GOTORDNEW eq 'Y' ) ? 'ord_info' : 'ord';

  my $EXITDAY = (localtime)[6];
  my $DT      = IBEX::Time::timestamp_no_seconds();
  my $SYSDATE = IBEX::Time::timestamp();

  my %STOP_TIMERS;

  my $timercs = $ORG->get_field('timercs');
  my $sql = "SELECT num FROM cde WHERE type='W' AND site=? AND status='A' AND altcode like 'Y%'";
  while ( my $res = $IDB->select_rows($sql, $timercs) ) {
    $STOP_TIMERS{ $res->{'num'} } = 1;
  }

  my $MDSIGS    = 0;
  my $RNSIGS    = 0;
  my $CNTCHG    = 0;
  my $GREETTIME = 0;
  my %BEDS;
  my %MTIMERS;
  $sql = "SELECT service,type,status,name,mins,trxdate,thrudate,losecs,alienkey,svctype,riskgreen FROM trx $WHERE AND type IN ('B','I','Q','S','T') order by trxdate";
  while ( my $res = $IDB->select_rows($sql) ) {
    my $type = $res->{'type'};
    my $service = $res->{'service'};
    my $status = $res->{'status'};
    if ($type eq 'I') {
      if ($service == 300) {
        $MDSIGS++;
      }
      elsif ($service == 301) {
        $RNSIGS++;
      }
    }
    elsif ($type eq 'Q' && ( $service == 210 || $service == 220 ) && $status ne 'I') {
      $CNTCHG++;
    }
    elsif ( $type eq 'S' && $service == 1 && $status eq 'A' ) {
      $GREETTIME = $res->{'mins'};
    }
    elsif ( $type eq 'B' && !$res->{'thrudate'} ) {
      $BEDS{ $res->{'losecs'} } = $res->{'trxdate'};
    }
    elsif ( $type eq 'T' && !$res->{'thrudate'} && $res->{'trxdate'} && $STOP_TIMERS{$service} ) {
      $MTIMERS{ $res->{'losecs'} } = $res->{'trxdate'};
    }
  }

  my $ci_obj = IBEX::CustomIndicators->new($IDB, $SITE);
  my $ci_vals = $ci_obj->get_all_active_ci();

  # Folowing block logic should be revisited
  my $EXITPRINT = $ORG->get_field('drcopy');
  my $EXITNAME = '';
  if ( exists $INP{'exitcode'} && $INP{'exitcode'} =~ /\S/ ) {
    my $res = $IDB->select_row( 'SELECT name,misc FROM idx WHERE type=? AND id=? AND site=?', 'E', $INP{'exitcode'}, $ORG->get_field('exitcs') );
    $EXITNAME = substr( $res->{'name'}, 0, 40 );
    $EXITNAME =~ s/\'/''/g;
    $EXITPRINT = ( split /\|/, $res->{'misc'} )[1] || '' if exists $res->{'misc'};
    $EXITPRINT = 0 if ( $EXITPRINT eq 'N' );
    if ( $EXITPRINT =~ /\D/ || $EXITPRINT eq '' ) {
      $EXITPRINT = $ORG->get_field('drcopy');
    }
  }

  my $BEDSTATUS = ($ORG->get_field('housekeep') eq 'Y') ? IBEX::Bed::ENVIRONMENTAL_SERVICES() : IBEX::Bed::EMPTY();
  my $LOSMINS   = IBEX::Time::diff_minutes($ibex);

  my $PATRNTIMER = ( $PAT->get_field('rntimerset') > 0 ) ? $PAT->get_field('rntimerset') : $ORG->get_field('rntimer');
  my $res = $IDB->select_row( 'SELECT misc2 FROM idx WHERE type=? AND id=? AND site=?', 'Z', $PAT->get_field('eun'), $ORG->get_field('urgcs') );
  my $RNTIMER = 0;
  $RNTIMER = ( split /\|/, $res->{'misc2'} )[0] if exists $res->{'misc2'};
  my $RNTIMERSET = ( $RNTIMER > 0 ) ? $RNTIMER : 0;

  # set up custom indicator hash for update/insert late
  my $ci_hash = {};
  foreach my $type (keys %{$ci_vals}) {
    $ci_hash->{$type} = $INP{'ci_'.$type} if exists $INP{'ci_'.$type} && $INP{'ci_'.$type} =~ /\S/;
  }

  my $pat_indicators = IBEX::PatientIndicators::get_customindicators({'ibex' => $ibex, 'site' => $SITE});
  if (keys %{$pat_indicators}) {
    foreach my $indicators (values %{$pat_indicators}) {
      $ci_hash->{$indicators->{'type'}} = $indicators->{'code'} if $data_items->{'ci_'.$indicators->{'type'}} eq 'A' ## absent
                                                                || !$ci_vals->{$indicators->{'type'}};               ## non current codes
    }
  }

  $LOSMINS = 1 if ( $LOSMINS == 0 );
  $GREETTIME += $LOSMINS;
  my $regperson     = $PAT->get_field('regperson')        || 0;
  my $facilitycoder = $PAT->get_field('facilitycoder')    || 0;
  my $profeecoder   = $PAT->get_field('profeecoder')      || 0;
  my $SOUNDEX       = soundex( $PAT->get_field('lname') ) || 'Z000';

  $NEWCHART->move_chart_on_dispo(); # Throws a dtfl if unable to move chart from active table to archive.

  $IDB->execute('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
  # $IDB->execute( $IBEX::DBSTARTTRANS || 'BEGIN TRANSACTION' );
  $IDB->execute( 'BEGIN TRANSACTION' );
  
  my $dept = $PAT->get_field('dept');
  my $ward = $PAT->get_field('ward');
  my $bed = $PAT->get_field('bed');
  
  # If this patient was in a bed, update the bed status unless there is another
  # patient in the bed.
  if ($bed =~ /\S/) {
    my $occupied = IBEX::Bed::get_occupied_beds_areas({'site' => $SITE, 'dept' => $dept, 'ward' => $ward, 'bed' => $bed});
    my $key = join('|', $dept, $ward, $bed);
    if (exists $occupied->{$key} && @{$occupied->{$key}} == 1) {
      IBEX::Bed::update_bed({'site' => $SITE, 'dept' => $dept, 'ward' => $ward, 'bed' => $bed, 'new_status' => $BEDSTATUS});
    }
  }
  if ( $ORG->get_field('ptrackip') && $ORG->get_field('ptrackport') > 0 ) {
    $IDB->execute("UPDATE idx SET misc='' WHERE type='Q' AND site=$SITE AND misc='$ibex'");
  }

  my $feun = $IDB->select_row("Select eun from etl_paturgency_audit where site='$SITE' and ibex='$ibex' and eun!='' order by time")->{'eun'};

  $sql = 'SELECT doctor,resident,drextender FROM trx WHERE ibex=? AND site=? AND type=? and service=?';
  my $service = {
    'doctor'     => 20,
    'drextender' => 21,
    'resident'   => 22,
  };
  my $first_doctors = {};
  foreach my $doc (keys %{$service}) {
    $first_doctors->{$doc} = $PAT->get_field('first'.$doc) || $IDB->select_row($sql,$ibex,$SITE,'S',$service->{$doc})->{$doc} || 0;
  }

  my $height = $PAT->get_field('height') || 0;

  # Make sure that all fields that use data from user input actually exist before inserting into hst.
  # If not use data from pat or set it to empty string
  for (qw/exitcode exittype acuity concode dtranscode follow cbreason/) {
    unless ( exists $INP{$_} ) {
      $INP{$_} = $PAT->get_field($_) || '';
    }
  }
  
  # Make sure the custom indicators that use data from user input actually exist before inserting into hst
  # If not use data from pat_indicators or set it to empty string
  foreach my $indicators (values %{$pat_indicators}) {
    unless ( exists $INP{'ci_' . $indicators->{'type'}} ) {
      $INP{'ci_' . $indicators->{'type'}} = $indicators->{'code'};
    }
  }

  # Convert the ibex and exitdate strings to the appropriate formats.
  my $ibex_dt      = IBEX::Time::sql_datetime($ibex);
  my $exitdate_sdt = IBEX::Time::sql_datetime($DT);

  my $SQL = "INSERT INTO hst(ibex,medrec,unit,age,ageunits,gender,admitcode,
                          exitcode,exittype,exitdate,lname,fname,mname,suffix,resident,drextender,doctor,
                          dob,complaint,primarynurse,triagenurse,chargenurse,extender,eun,
                          acuity,site,admitday,losmins,exitday,paycode,concode,zip,language,
                          race,ssn,acctnum,admitarea,admitroom,soundex,weight,height,phone,
                          diagnosis,admid,attid,refid,flag,bill,ttranscode,dtranscode,survey,
                          person,withdraw,bilstatus,hstresult,extranet,gtime,follow,
                          admdoc,attdoc,refdoc,cms,regperson,firstdoctor,firstresident,
                          firstdrextender,bilstatus2,dept,ward,etlflag,facilitycoder,
                          profeecoder,patnotes,cbreason,bilstatusnotes,bilstatusnotes2, id_image,feun,
                          present_prob_1, present_prob_2, present_prob_3, present_prob_4, present_prob_5,
                          carebridge, carebridge_doc_change, ccd_confirmation,
                          ibex_dt, exitdate_sdt, medrecon_needed, ethnicity, bmi,
                          pharmacy, insurance, rcopia_drug_history, rcopia, epcs_addr_ok, 
                          scribe_status, scribe, erx_med_hst_consent,
                          care_coordinator, care_coordinator_status, custom_insurance_id,
                          vsmap, vsmaplevel, vsendtidal, vsendtidallevel)
                   VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                          ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                          ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                          ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                          ?, ?, ?, ?, ?, ?)";

  $IDB->execute(
    $SQL,                                     $ibex,                               $PAT->get_field('medrec'),
    $PAT->get_field('unit'),                  $PAT->get_field('age'),              $PAT->get_field('ageunits'),
    $PAT->get_field('gender'),                $PAT->get_field('admitcode'),        $INP{'exitcode'},
    $INP{'exittype'},                         $DT,                                 $PAT->get_field('lname'),
    $PAT->get_field('fname'),                 $PAT->get_field('mname'),            $PAT->get_field('suffix'),
    $PAT->get_field('resident'),              $PAT->get_field('drextender'),       $PAT->get_field('doctor'),
    $PAT->get_field('dob'),                   $INP{'complaint'},                   $PAT->get_field('primarynurse'),
    $PAT->get_field('triagenurse'),           $PAT->get_field('chargenurse'),      $PAT->get_field('extender'),
    $PAT->get_field('eun'),                   $INP{'acuity'},                      $SITE,
    $PAT->get_field('admitday'),              $LOSMINS,                            $EXITDAY,
    $PAT->get_field('paycode'),               $INP{'concode'},                     $PAT->get_field('zip'),
    $PAT->get_field('language'),              $PAT->get_field('race'),             $PAT->get_field('ssn'),
    $PAT->get_field('acctnum'),               $PAT->get_field('admitarea'),        $PAT->get_field('admitroom'),
    $SOUNDEX,                                 $PAT->get_field('weight'),           $height,
    $PAT->get_field('phone'),                 $PAT->get_field('diagnosis'),        $PAT->get_field('admid'),
    $PAT->get_field('attid'),                 $PAT->get_field('refid'),            $PAT->get_field('flag'),
    'N',                                      $PAT->get_field('ttranscode'),       $INP{'dtranscode'},
    $PAT->get_field('survey'),                $PAT->get_field('person'),           $PAT->get_field('withdraw'),
    $PAT->get_field('bilstatus'),             '',                                  '',
    $GREETTIME,                               $INP{'follow'},                      $PAT->get_field('admdoc'),
    $PAT->get_field('attdoc'),                $PAT->get_field('refdoc'),           $PAT->get_field('cms'),
    $regperson,                               $first_doctors->{'doctor'},          $first_doctors->{'resident'},
    $first_doctors->{'drextender'},           $PAT->get_field('bilstatus2'),       $PAT->get_field('dept'),
    $PAT->get_field('ward'),                  'N',                                 $facilitycoder,
    $profeecoder,                             $PAT->get_field('ord45'),            $INP{'cbreason'},
    $PAT->get_field('bilstatusnotes'),        $PAT->get_field('bilstatusnotes2'),  $PAT->get_field('id_image'),
    $feun,                                    $PAT->get_field('present_prob_1'),   $PAT->get_field('present_prob_2'),
    $PAT->get_field('present_prob_3'),        $PAT->get_field('present_prob_4'),   $PAT->get_field('present_prob_5'),
    $PAT->get_field('carebridge'),            $PAT->get_field('carebridge_doc_change'), $PAT->get_field('ccd_confirmation'),
    $ibex_dt,                                 $exitdate_sdt,                       $PAT->get_field('medrecon_needed'),
    $PAT->get_field('ethnicity'),             $PAT->get_field('bmi'),              $PAT->get_field('pharmacy'),
    $PAT->get_field('insurance'),             $PAT->get_field('rcopia_drug_history'),   $PAT->get_field('rcopia'),
    $PAT->get_field('epcs_addr_ok'),          $PAT->get_field('scribe_status'),    $PAT->get_field('scribe'),
    $PAT->get_field('erx_med_hst_consent'),   $PAT->get_field('care_coordinator'), $PAT->get_field('care_coordinator_status'),
    $PAT->get_field('custom_insurance_id'),   $PAT->get_field('vsmap'),            $PAT->get_field('vsmaplevel'),
    $PAT->get_field('vsendtidal'),            $PAT->get_field('vsendtidallevel')
  );
  my $ERR = $IDB->error();
  if ( $ERR->num() > 0 ) {
    $IDB->execute('ROLLBACK');
    IBEX::Utils::dtfl( $SQL, $ERR->text(), $ROOT, $SITE );
    IBEX::Utils::wlr('F');
  }
  $IDB->execute("DELETE FROM pat $WHERE");
  # update custom indicators
  my $ret = IBEX::PatientIndicators::set_customindicators({'ibex'=>$ibex,'site'=>$SITE,'user'=>$USER,'db'=>$IDB},{'type'=>$ci_hash});
  if ( $ret ) {
    $IDB->execute('ROLLBACK');
    IBEX::Utils::dtfl( 'IBEX::PatientIndicators::set_customindicators', $IDB->error()->text() . ".  Parameters: '" . "$ibex, $SITE, $USER" . "'", $ROOT, $SITE );
    IBEX::Utils::wlr('F');
  }
  $IDB->execute('COMMIT');
  $PAT->set_fields('exitdate'=>$DT);
  foreach my $losecs ( keys %BEDS ) {
    my $IMN = IBEX::Time::diff_minutes( $BEDS{$losecs} );
    $IDB->execute( "UPDATE trx SET mins=?,thrudate=? $WHERE AND losecs=?", $IMN, $DT, $losecs );
  }
  trx(
    'B', 30, $LOSMINS, $USER, $PAT, {
      'name' => "Discharge $EXITNAME",
      'cpt'  => $INP{'exitcode'}
    }
  );


  if ( !$INP{'override_stamp'} && ( $INP{'ovr_reason'} || $INP{'override_reason'} ) ) {
    require IBEX::CareBridge;
    my $cb = IBEX::CareBridge->new( { 'idb' => $IDB, 'pat' => $PAT->get_all_fields(), 'site' => $SITE } );
    my $reason = $INP{'override_reason'} || $INP{'ovr_reason'};    ##if the text area has a value, use that first
    $cb->override($reason);
  }

  my (@CHGDESC, @CHGNAM);
  require 'lib57.ibx';
  my $chartcoding = IBEX::Coding->new( $SITE, $ibex );
  my $visit_lvl_svc = $ORG->get_field('visitsvc');
  foreach my $CHGID ( keys %CHGINFO ) {
    my $CHGKEY = substr( $CHGINFO{$CHGID}, 0, 1 );
    my $TRXKEY = substr( $CHGINFO{$CHGID}, 1 );
    my $TRXNAME = '';
    my ( $ST, $TRXNUM );

    # If the key starts with a 'G', this is a MD Level Service that uses grp entries instead of only svc entries
    if ( $CHGKEY eq 'G' ) {
      $ST     = 'MD';
      $CHGKEY = substr( $TRXKEY, 0, 1 );
      $TRXKEY = substr( $TRXKEY, 1 );
    }

    my $res;
    if ( $CHGKEY eq 'I' ) {
      $TRXNUM = 200;
      $res    = $IDB->select_row("SELECT name FROM icd WHERE code='$TRXKEY'");
    }
    elsif ( $CHGKEY eq 'P' ) {
      $TRXNUM = 201;
      $res    = $IDB->select_row("SELECT name FROM icd WHERE code='$TRXKEY'");
    }
    elsif ( $CHGKEY eq 'S' ) {
      $TRXNUM = 210;
      $res    = $IDB->select_row('SELECT name,amt,svctype,face,apc,lvlpts,cpt FROM svc WHERE code=? AND site=?', $TRXKEY, $ORG->get_field('svccs'));
      ## Visit levels should use the triage date for the charge date
      if ($res->{'svctype'} == $visit_lvl_svc) {
        $res->{'trxdate'} = $ibex;
      }
    }
    elsif ( $CHGKEY eq 'C' ) {
      $TRXNUM = 220;
      $res    = $IDB->select_row("SELECT name,apc,lvlpts,rvu FROM cpt WHERE code='$TRXKEY'");
    }

    my %TRX = %{$res};
    next if ( !$TRX{'name'} =~ /\S/ );

    if ( $CHGINFO{$CHGID} eq $HCPCS25 ) {
      $TRX{'tid'} = '25';
      $HCPCS25 = '';
    }

    if ( $CHGKEY eq 'S' || $ST eq 'MD' ) {
      $TRX{'svctype'} = $ORG->get_field('mdvisitsvc') if ( $ST eq 'MD' );
      foreach ($visit_lvl_svc , $ORG->get_field('mdvisitsvc')) {
        if ( $_ > 0 && $_ == $TRX{'svctype'} ) {
          $IDB->execute("DELETE FROM trx $WHERE AND svctype='$_' AND type='Q' AND (cr <> 'Y' AND cr <> 'R')");
        }
      }
    }

    # Enter in chart if not RN or MD levels
    unless ( $CHGID eq $RNLIDX or $CHGID eq $MDLIDX ) {
      push @CHGDESC, $TRX{'name'};
      push @CHGNAM,  $CHGID;
    }

    $TRX{'name'} = substr $TRX{'name'}, 0, 80;
    $TRX{'alienkey'} = $TRXKEY;
    trx( 'Q', $TRXNUM, 0, $USER, $PAT, \%TRX );

    # Store the suggested and selected level charges when appropriate
    if ( $CHGID eq $RNLIDX
      && $INP{'rnlvlsuggest'}
      && $CHGINFO{$RNLIDX}
      && $CHGINFO{$RNLIDX} ne $INP{'rnlvlsuggest'} )
    {
      $chartcoding->set_suggested_level( $INP{'rnlvlsuggest'} );    ##the suggested level could be different if using Lynx
      $chartcoding->store_diff_level( $CHGINFO{$RNLIDX}, $USER, $PAT->get_all_fields() );
    }
  }

  my $default_problem_status_info;
  if ( @{$diagnoses} > 0 ) {
    my $FD = IBEX::FinalDiagnosis->new('pat'=>$PAT,'org'=>$ORG,'drs'=>$DRS);
    my $final_diag = $FD->save_diagnoses($diagnoses);
    if ($final_diag =~ /\S/) {
      IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $ORG->get_all_fields());
    }
  }

  if (  $INP{'panic'} ) {
    my $ordvals;
    $ordvals .= 'B' if ( $PAT->get_field('ord11') > 0 );
    $ordvals .= 'P' if ( $PAT->get_field('ord12') > 0 );
    $ordvals .= 'R' if ( $PAT->get_field('ord13') > 0 );
    $ordvals .= 'T' if ( $PAT->get_field('ord14') > 0 );
    $ordvals .= 'A' if ( $PAT->get_field('ord15') > 0 );
    if ( $ordvals ne '' ) {
      trx( 'V', 210, 0, $USER, $PAT, { 'name' => 'Vital Sign Override', 'alienkey' => $ordvals } );
    }
  }

  if ( 
       $OPTS->is_YES(IBEX::OrgOptions::ADV_ADM_RISK_CHART())    ## gotrisk
    && $OPTS->is_YES(IBEX::OrgOptions::ADV_ADM_RN_CHART())      ## got rn
    && $PATRNTIMER > 0 ) {
    my $rntimer = $PAT->get_field('rntimer') || time();
    my $threshold = $PATRNTIMER * 60;
    $rntimer = time() if ( $rntimer == 0 );

    my $left = $threshold - ( time - $rntimer );
    $left = int( $left / 60 );
    $left = -1 if ( $left == 0 );
    if ( $left < 0 ) {
      trx( 'R', 210, 0, $USER, $PAT, { 'name' => 'RN Timer', 'alienkey' => $left } );
    }
  }

  my ( @dispo_data, @dispo_notes );
  oan( $PAT, 'exittype',   'ET', 'exitcs', 'Disposition Type', \@dispo_data );
  oan( $PAT, 'exitcode',   'E', 'exitcs', 'Disposition', \@dispo_data );
  oan( $PAT, 'dtranscode', 5, 'dtrancs', 'Disposition Transport', \@dispo_data );
  oan( $PAT, 'concode',    'D', 'concs', 'Condition', \@dispo_data );
  oan( $PAT, 'follow',     'AQ', 'callbackcs', 'Call Back Status', \@dispo_data );
  oan( $PAT, 'cbreason',   'AP', 'callbackcs', 'Call Back Reason', \@dispo_data );

  $ci_obj = IBEX::CustomIndicators->new($IDB, $SITE);
  foreach my $type (keys %{$ci_vals}) {
    my $input_field  = exists $INP{'ci_'.$type} ? $INP{'ci_'.$type} : '';
    my $pat_field = exists $pat_indicators->{$type}->{'code'} ? $pat_indicators->{$type}->{'code'} : '';
    if ($input_field ne $pat_field) {
      my $label = $ci_vals->{$type}->{'description'};
      my $old_template = $ci_obj->get_code_data($type, $pat_field);
      my $old_desc = $old_template->{'description'};
      my $new_template = $ci_obj->get_code_data($type, $input_field);
      my $new_desc = $new_template->{'description'} || '';
      rep($old_desc, $new_desc, $label, \@dispo_data);
    }
  }

  my $suppress_audit = 1;
  my ( $section_changes, @replace_lines, @add_lines, @data_changes, @inactives, @complaint_lines );

  my $complaint = exists $INP{'complaint'} ? $INP{'complaint'} : '';
  if ( $PAT->get_field('complaint') ne $complaint ) {
    require 'lib06.ibx';
    $section_changes = IBEX::LIB06::on_data_change( $PAT->get_all_fields(), { 'site' => $SITE, 'ibex' => $ibex, 'complaint' => $INP{'complaint'} }, $USER );
    @data_changes    = @{ $section_changes->{ IBEX::LIB06::DATA_CHANGES() }->{ IBEX::LIB06::COMPLAINT_IDENTIFIER() } };
    @replace_lines   = @{ $section_changes->{ IBEX::LIB06::LINES_REPLACED_IN_CHART() }->{ IBEX::LIB06::COMPLAINT_IDENTIFIER() } };
    @add_lines       = @{ $section_changes->{ IBEX::LIB06::LINES_ADDED_TO_CHART() }->{ IBEX::LIB06::COMPLAINT_IDENTIFIER() } };
    @inactives       = @{ $section_changes->{ IBEX::LIB06::LINES_INACTIVATED_IN_CHART() }->{ IBEX::LIB06::COMPLAINT_IDENTIFIER() } };
  
    push(@complaint_lines, reverse(@inactives), @replace_lines, @add_lines);
    if (@data_changes) {
      $suppress_audit = 0;
      push(@complaint_lines, IBEX::EMR::Line->new({
          'sys_time' => $SYSDATE,
          'user'     => $USER,
          'nct'      => IBEX::EMR::NCT_TRIAGE(),
          'section'  => IBEX::EMR::SECT_TRIAGE(),
          'part'     => 'COMPLAINT',
          'data'     => \@data_changes,
        }),
      );
    }
  }

  rep( $PAT->get_field('acuity'), $INP{'acuity'} || '', 'Acuity', \@dispo_data );

  foreach ( my $IX = 0; $IX < @CHGDESC; $IX++ ) {
    push @dispo_data, $CHGNAM[$IX] . ': ' . $CHGDESC[$IX];
  }

  my $NOTEFILE = $ROOT . 'temp' . $IBEX::DIR . 'disnotes' . $ibex;
  my $OLDNOTES = '';
  if ( -e $NOTEFILE ) {
    open my $TX, '<', $NOTEFILE;
    $OLDNOTES = <$TX>;
    close $TX;
  }

  unless ( $data_items->{IBEX::DataItems::NOTES()} eq 'A' ) {
    if ( $NOTES ne $OLDNOTES ) {
      $NOTES = IBEX::Escape::chart_escape($NOTES);
      push @dispo_notes, 'NOTES CHANGED' if($OLDNOTES =~ /\S/);
      push @dispo_notes, $NOTES;
    }
  }
  else {    ###   If notes set to 'Absent', save any previously entered notes   ###
    $NOTES = $OLDNOTES
  }

  my @dispo;
  # Gather all the notes entries
  foreach ( grep { $_ =~ /\S/ } @dispo_notes) {
    push(@dispo, IBEX::EMR::Line::DataSegment->new({
            'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
            'value' => $_,
        }));
  }

  # Build Line objects that contain notes entries to be written for the Disposition section of the chart
  my @dispo_lines;
  if (@dispo) {
    $suppress_audit = 0;
    push(@dispo_lines, IBEX::EMR::Line->new({
        'sys_time' => $SYSDATE,
        'user'     => $USER,
        'nct'      => IBEX::EMR::NCT_DISPOSITION(),
        'section'  => IBEX::EMR::SECT_DISPOSITION(),
        'part'     => 'NOTES',
        'data'     => \@dispo,
      }),
    );
  }

  push @dispo_data, $ORG->get_field('removal_text');

  # Build multiple DataSegment objects that contain the dispo data
  my @dispo_entry;
  foreach ( grep { $_ =~ /\S/ } @dispo_data) {
    push(@dispo_entry, IBEX::EMR::Line::DataSegment->new({
              'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
              'value' => $_,
        }));  

    $suppress_audit = 0 if ($_ ne $ORG->get_field('removal_text'));
  }

  # Build Line objects that contain patient entries to be written for the Disposition section of the chart
  my @data_entry;
  if (@dispo_entry) {
    push(@data_entry, IBEX::EMR::Line->new({
        'sys_time' => $SYSDATE,
        'user'     => $USER,
        'nct'      => IBEX::EMR::NCT_DISPOSITION(),
        'section'  => IBEX::EMR::SECT_DISPOSITION(),
        'part'     => 'PATIENT',
        'data'     => \@dispo_entry,
      }),
    );
  }

  if (@data_entry || @dispo_lines) {
    my %bed_move = (
      'site'     => $SITE,
      'user'     => $USER,
      'remove'   => 'Disposition',
      'olddept'  => $PAT->get_field('dept'),
      'oldward'  => $PAT->get_field('ward'),
      'oldbed'   => $PAT->get_field('bed'),
    );
    push(@dispo_lines, IBEX::Bed::transfer_event(\%bed_move));
  }

  if (@complaint_lines || @data_entry || @dispo_lines) {
    my $EMR = IBEX::EMR->new($SITE, $ibex, {'idb' => $IDB, 'for_writing' => 1});
    $EMR->write_lines(@complaint_lines, @data_entry, @dispo_lines);
    IBEX::CHART::on_chart_write( $IDB, $ibex, $USER, $SITE, $ORG->get_all_fields() ) if (!$suppress_audit);
  }

  if ( $ORG->get_field('gothie') eq 'Y' && $OPTS->is_YES(IBEX::OrgOptions::CCD_QUE_REMOVAL()) ) {
    my $DRS_TYPE = $DRS->get_field('type') eq 'D' ? 'D' : 'A';
    ## create CCD document trigger
    ## format of content is pipe delimited with the following values
    ## program name with ibex removed and extension|'D'(Doctor) or 'A'(all other users)|usr id
    open my $hie, '>', join( $IBEX::DIR, $ROOT, 'link', 'hie', $SITE, $ibex );
    print $hie "38|$DRS_TYPE|$USER";
    close $hie;
  }

  unlink( $ROOT . 'temp' . $IBEX::DIR . 'disnotes' . $ibex );
  unlink( $ROOT . 'hist' . $IBEX::DIR . $SITE . $IBEX::DIR . $ibex );
  unlink( $ROOT . 'link' . $IBEX::DIR . 'mon' . $IBEX::DIR . $ibex );

  if ( $OPTS->is_MEDITECH(IBEX::OrgOptions::HIS()) ) {
    unlink( $ROOT . 'link' . $IBEX::DIR . 'mtc' . $IBEX::DIR . $ibex );
  }

  tgr($ibex, 'extranet');

  # If this patient is being removed and this site is using Core Admission
  # Request, look to see if this patient has a pending admission request.  If so,
  # set the status of the request to 'A' for admitted.
  if ( $OPTS->get_option(IBEX::OrgOptions::ADMISSION_REQ()) =~ /[CI]/ ) {
    my $res = $IDB->select_row("SELECT id FROM admission_request WHERE ibex='$ibex' AND site=$SITE AND status='P'");
    my $id = $res->{'id'};
    if ($id) {
      $IDB->execute( "UPDATE admission_request SET status='A' WHERE id=?",           $id );
      $IDB->execute( "UPDATE admission_request_diagnosis SET status='A' WHERE id=?", $id );
    }
  }

  # The dispo column in the PAT table should be updated only if user is entering
  # dispo type or dispo code and the dispo timer has not been triggered.
  # This will take care of the 24hr re-admit patients also as the dispo column is reset for re-admit patients
  if ( ($INP{'exittype'} =~ /\S/ || $INP{'exitcode'} =~ /\S/) && !$PAT->get_field('dispo') ) {
    # The Time to Disposition auto timer needs to be created only the first time
    # a dispo type or dispo code is entered for a patient
    if ( !$PAT->get_field('exitcode') && !$PAT->get_field('exittype') ) {
      IBEX::Timers::create_auto_timer( {
          'db'      => $IDB,
          'patient' => $PAT->get_all_fields(),
          'timer'   => IBEX::Timers::DISPO(),
          'user'    => keys %{$DRS->get_all_fields()} ? $DRS->get_all_fields() : 0, ### REVIST ###
        }
      );
    }
  }

  foreach my $losecs ( keys %MTIMERS ) {
    my $IMN = IBEX::Time::diff_minutes( $MTIMERS{$losecs} );
    $IMN = 1 if $IMN == 0;
    $IDB->execute( "UPDATE trx SET mins=?, thrudate=?, usrchg=?, datechg=? $WHERE AND losecs=?", $IMN, $DT, $USER, $DT, $losecs );
  }

  $IDB->execute("DELETE FROM trx $WHERE AND type='N' AND service=10");
  $IDB->execute("DELETE FROM trx $WHERE AND type='T' AND thrudate <= ' '");    #discard any manual timers that have not been stopped

  if ( $ORG->get_field('gottriadt') eq 'Y' ) {
    my $gottri = $ROOT . 'link' . $IBEX::DIR . 'tri' . $IBEX::DIR . 'A11' . $ibex;
    open my $TX, '>', $gottri;
    print $TX $USER;
    close $TX;

    $gottri = $ROOT . 'link' . $IBEX::DIR . 'tri' . $IBEX::DIR . '38_R_' . $ibex;
    open $TX, '>', $gottri;
    print $TX $USER;
    close $TX;
  }

  tgr($ibex, 'chg') if ( $OPTS->is_YES(IBEX::OrgOptions::CHG_INF_REMOVE_ED()) );
  tgr($ibex, 'txt') if ( $OPTS->is_YES(IBEX::OrgOptions::TEXT_INF_REMOVE_ED()) );
  tgr($ibex, 'bil') if ( $OPTS->is_YES(IBEX::OrgOptions::BIL_INF_REMOVE_ED()) );
  tgr($ibex, 'ecd') if ( $OPTS->is_YES(IBEX::OrgOptions::ECODE_INF_QUE_REMOVAL()) );
  tgr($ibex, 'cln') if ( $OPTS->is_YES(IBEX::OrgOptions::HL7_INF_QUE_DISCHARGE())  );
  tgr($ibex, 'pvw');
  return;
}

sub tgr {
  my $ibex = shift;
  my $interface = shift;
  
  # Write to new trigger file
  my $error = IBEX::Interfaces::Trigger::create(
    interface => $interface,
    ibex      => $ibex,
    userid    => 0, ### $DRS->get_field('num'),
    source    => '38',
    text      => '38',
    org       => $ORG
  );
  die $error if ($error);
}

sub trx {
  my ( $type, $service, $mins, $USER, $PAT, $trxdata ) = @_;

  # Define the default values for key entries that may be passed in $trxdata
  my %TRX = (
    'name'      => '',
    'amt'       => 0,
    'svctype'   => 0,
    'face'      => '',
    'apc'       => '',
    'rvu'       => 0,
    'lvlpts'    => 0,
    'cpt'       => '',
    'riskred'   => '',
    'riskgreen' => '',
    'tid'       => '',
    'alienkey'  => '',
    'trxdate'   => '',
    'thrudate'  => '',
    'service'   => $service,
    'type'      => $type,
    'mins'      => $mins,
    'qty'       => 1
  );

  # Load the passed values to store them in place of the default values
  foreach ( keys %{$trxdata} ) {
    $TRX{$_} = $trxdata->{$_};
  }

  # if the rvu does not exist and the charge code is service, try to get the rvu
  if ( $service == 210 and $TRX{'rvu'} == 0 ) {
    if ( $TRX{'cpt'} =~ /\S/ ) {
      $TRX{'rvu'} = $IDB->select_row("SELECT rvu FROM cpt WHERE code='$TRX{cpt}'")->{'rvu'};
    }

    # one more try to get the rvu
    elsif ( $TRX{'alienkey'} =~ /\S/ ) {
      $TRX{'rvu'} = $IDB->select_row("SELECT rvu FROM svc INNER JOIN cpt ON svc.cpt=cpt.code WHERE svc.code='$TRX{alienkey}'")->{'rvu'};
    }
  }

  my $LOSECS = IBEX::Transaction::add_transaction( $IDB, $SITE, $PAT->ibex, $USER, $PAT->get_all_fields(), \%TRX );
}

sub rep {
  my ( $OLD, $NEW, $LK, $dispo_data ) = @_;

  return if ( (not defined $OLD && not defined $NEW) || $OLD eq $NEW || ( $OLD !~ /\S/ && $NEW !~ /\S/ ) );
  push @{$dispo_data}, $LK . ': ' . str($NEW);
  return;
}

sub str {
  my $value = shift;

  $value = BLANK_VALUE_TEXT if ( not defined $value || $value !~ /\S/ );
  return $value;
}

sub cde {
  my ( $ID, $CS, $TYPE ) = @_;

  my $LK;
  if ( $ID =~ /\S/ ) {
    my $res = $IDB->select_row("SELECT name FROM idx WHERE type='$TYPE' AND id='$ID' AND site=$CS");
    $LK  = $res->{'name'};
  }
  return $LK;
}

sub doc {
  my $num = shift;

  my $res = $IDB->select_row("SELECT first,last FROM drs WHERE num=$num");
  my $LK = $res->{'last'} . ', ' . $res->{'first'};
  return $LK;
}

sub make_max_length {
  my ( $nam, $val ) = @_;

  my %max_length = (
    'complaint' => 80,
  );

  if ( exists $max_length{$nam} ) {
    $val = substr( $val, 0, $max_length{$nam} );
  }
  return $val;
}

sub oan {
  my ( $PAT, $FLD, $TYPE, $CS, $LBL, $dispo_data ) = @_;

  my $input_field  = exists $INP{$FLD} ? $INP{$FLD} : '';
  my $pat_field = defined $PAT->get_field($FLD) ? $PAT->get_field($FLD) : '';
  if ( $pat_field ne $input_field ) {
    my $SITE = $ORG->get_field($CS);
    my $OLD = cde( $pat_field, $SITE, $TYPE );
    my $NEW = cde( $input_field, $SITE, $TYPE ) || '';
    return ( rep( $OLD, $NEW, $LBL, $dispo_data ) );
  }
  return;
}
