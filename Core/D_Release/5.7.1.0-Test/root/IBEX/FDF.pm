use strict;

## Package: IBEX::FDF
##
## Purpose: This class contructs an Adobe FDF file populated with PulseCheck's
##          standard fields. Converted to a reusable object from ibex1n in
##          order to be used from PDF forms and Prescription writer.
##
## Methods: new
##          add_fdf
##          get_http_header
##          output
##          _drs
##          _drs_lookup
##          _get_pat_and_org
##          _init
##
## Tests: IBEX_FDF.t
package IBEX::FDF;

use IBEX::DB;
use IBEX::Drs;
use IBEX::Org;
use IBEX::Patient;
use IBEX::Time;
use IBEX::Utils;
use IBEX::OrgOptions;

use constant {
  FDF_HTTP_HEADER => "Content-type: application/vnd.fdf\nPragma: no-cache\nExpires: -1\n\n",
  FDF_START       => '%FDF-1.2' . "\n" . '1 0 obj' . "\n" . '<</FDF' . "\n" . '<</Fields' . "\n" . '  [' . "\n",
  FDF_STOP        => '  ]' . "\n" . '>>' . "\n" . '>>' . "\n" . 'endobj' . "\n" . 'trailer' . "\n" . '<</Root 1 0 R>>' . "\n" . '%%EOF' . "\n",
};

## Method: new
##
## Purpose: Create a new IBEX::FDF object
##
## Parameters: 0 - Optional IBEX::DB database handle
##             1 - Patient's ibex number
##             2 - User's site number
##             3 - User number
##
## Returns: An IBEX::FDF object if successful, undef otherwise
sub new {
  my ($class, $db, $ibex, $site, $user) = @_;

  $db = IBEX::DB->allocate($db);
  my ($pat, $org) = _get_pat_and_org($db, $ibex, $site);

  return undef unless $pat and $org;

  my $self = bless {}, $class;
  $self->_init($db, $user, $pat, $org);

  return $self;
}

## Method: add_fdf
##
## Purpose: Add an FDF field and value to the object
##
## Parameters: 0 - FDF field name
##             1 - FDF field value
##
## Returns: 0 if value does not contain non-whitespace, or the result of
##            pushing the field onto the list of fields
sub add_fdf {
  my ($self, $nam, $val) = @_;

  return 0 unless $val =~ /\S/;

  return push @{ $self->{'fdfs'} }, '   <</T(' . $nam . ')/V(' . $val . ')>>' . "\n";

}

## Method: get_http_header
##
## Purpose: Get the FDF HTTP header
##
## Parameters: None
##
## Returns: The FDF HTTP header scalar
sub get_http_header {
  return FDF_HTTP_HEADER;
}

## Method: output
##
## Purpose: Outputs the FDF
##
## Parameters: None
##
## Returns: The FDF output scalar
sub output {
  my $self = shift;

  return FDF_START . join('', @{ $self->{'fdfs'} }) . FDF_STOP;
}

## Method: _drs
##
## Purpose: Internal routine to add user-related fields to the FDF
##
## Parameters: 0 - Field name prefix (doc_, nur_, drs_)
##             1 - User number for doctor
##
## Returns: 1 if doctor information is found, 0 otherwise
sub _drs {
  my ($self, $db, $field, $user_num) = @_;

  my $drsres = $self->_drs_lookup($db, $user_num);

  if ($drsres->{'num'}) {
    $self->add_fdf($field . 'num',            $drsres->{'num'});
    $self->add_fdf($field . 'init',           $drsres->{'init'});
    $self->add_fdf($field . 'first',          $drsres->{'first'});
    $self->add_fdf($field . 'last',           $drsres->{'last'});
    $self->add_fdf($field . 'name_lf',        $drsres->{'last'} . ', ' . $drsres->{'first'});
    $self->add_fdf($field . 'name_fl',        $drsres->{'first'} . ' ' . $drsres->{'last'});
    $self->add_fdf($field . 'addr1',          $drsres->{'addr1'});
    $self->add_fdf($field . 'addr2',          $drsres->{'addr2'});
    $self->add_fdf($field . 'addr3',          $drsres->{'addr3'});
    $self->add_fdf($field . 'city',           $drsres->{'city'});
    $self->add_fdf($field . 'state',          $drsres->{'state'});
    $self->add_fdf($field . 'zip',            $drsres->{'zip'});
    $self->add_fdf($field . 'city_state_zip', $drsres->{'city'} . ', ' . $drsres->{'state'} . ' ' . $drsres->{'zip'});
    $self->add_fdf($field . 'phone',          $drsres->{'phone'});
    $self->add_fdf($field . 'fax',            $drsres->{'fax'});
    $self->add_fdf($field . 'email',          $drsres->{'email'});
    $self->add_fdf($field . 'hospid',         $drsres->{'hospid'});
    $self->add_fdf($field . 'hospid_2',       $drsres->{'hospid2'});
    $self->add_fdf($field . 'dea',            $drsres->{'dea'});
    $self->add_fdf($field . 'mln',            $drsres->{'mln'});
    $self->add_fdf($field . 'npi',            $drsres->{'npi'});
    $self->add_fdf($field . 'country',        $drsres->{'country'});

    return 1;
  } else {
    return 0;
  }
}

## Method: _drs_lookup
##
## Purpose: Internal routine to look up user information. Caches lookup results.
##
## Parameters: 0 - IBEX::DB database handle
##             1 - User number for doctor
##
## Returns: A reference to a hash of user information if user is found. Will
##          die from IBEX::Drs constructor otherwise.
sub _drs_lookup {
  my ($self, $db, $user_num) = @_;

  unless(exists $self->{'_drs_lookups'}->{$user_num}) {
    $self->{'_drs_lookups'}->{$user_num} = IBEX::Drs->new($user_num)->get_all_fields();
  }

  return $self->{'_drs_lookups'}->{$user_num};
}

## Method: _get_pat_and_org
##
## Purpose: Internal routine to look up patient and site information
##
## Parameters: 0 - IBEX::DB database handle
##             1 - Patient's ibex number
##             2 - Site number
##
## Returns: An array with an IBEX::Patient object in the first position, and
##          an IBEX::Org object in the second position. If a problem is
##          encountered with either lookup, each position is undef.
sub _get_pat_and_org {
  my ($db, $ibex, $site) = @_;

  my $org = IBEX::Org->new($site);
  if ($org) {
    return (undef, undef) unless $org->get_field('name') =~ /\S/;
  }

  my $patient = IBEX::Patient->new({'ibex' => $ibex, 'site' => $org});
  if ($patient) {
    return (undef, undef) unless $patient->get_field('ibex');
  }

  return ($patient, $org);
}

## Method: _init
##
## Purpose: Internal routine to initialize the FDF
##
## Parameters: 0 - IBEX::DB database handle
##             1 - User number
##             2 - IBEX::Patient object with patient information
##             3 - IBEX::Org object with site information
##
## Returns: None
sub _init {
  my ($self, $db, $user, $pat, $org) = @_;

  my ($SS, $MN, $HH, $DD, $MM, $YY) = IBEX::Time::formatted_times();
  my $AMPM = ($HH < 12) ? 'AM' : 'PM';
  my $DAY = (localtime)[6];

  my $patnamelf = $pat->get_name({'truncate' => 1});
  my $patnamefl = $pat->get_name({'truncate' => 1, 'reverse' => 1});

  my %ageunit = (
    'Y' => 'years',
    'M' => 'months',
    'W' => 'weeks',
    'D' => 'days',
  );

  # For PDF forms: the ibex number is padded with a unique key used for
  # detecting an erroneous second POST from Adobe Acrobat. See the
  # comments in ibex1p.
  $self->add_fdf('pdf_ibex', $pat->get_field('ibex') . IBEX::Utils::crand(32));

  $self->add_fdf('dte_ct', substr($YY, 0, 2));
  $self->add_fdf('dte_yy', substr($YY, 2, 2));
  $self->add_fdf('dte_mm', $MM);
  $self->add_fdf('dte_dd', $DD);
  $self->add_fdf('dte_ctyy',         $YY);
  $self->add_fdf('dte_dd_nm',        IBEX::Time::abbrev_days($DAY));
  $self->add_fdf('dte_dd_nml',       IBEX::Time::full_days($DAY));
  $self->add_fdf('dte_mm_nm',        IBEX::Time::abbrev_months($MM - 1));
  $self->add_fdf('dte_mm_nml',       IBEX::Time::full_months($MM - 1));
  $self->add_fdf('dte_mmddyy_sl',    $MM . '/' . $DD . '/' . substr($YY, 2, 2));
  $self->add_fdf('dte_mmddctyy_sl',  $MM . '/' . $DD . '/' . $YY);
  $self->add_fdf('dte_mmddctyy_nm',  IBEX::Time::abbrev_months($MM - 1) . ' ' . $DD . ', ' . $YY);
  $self->add_fdf('dte_mmddctyy_nml', IBEX::Time::full_months($MM - 1) . ' ' . $DD . ', ' . $YY);
  $self->add_fdf('dte_ddmmyy_sl',    $DD . '/' . $MM . '/' . substr($YY, 2, 2));
  $self->add_fdf('dte_ddmmctyy_sl',  $DD . '/' . $MM . '/' . $YY);
  $self->add_fdf('dte_ddmmctyy_nm',  $DD . ' ' . IBEX::Time::abbrev_months($MM - 1) . ' ' . $YY);
  $self->add_fdf('dte_ddmmctyy_nml', $DD . ' ' . IBEX::Time::full_months($MM - 1) . ' ' . $YY);
  $self->add_fdf('tme_hh',           $HH);
  $self->add_fdf('tme_mn',           $MN);
  $self->add_fdf('tme_hhmn',         $HH . $MN);
  $self->add_fdf('tme_hhmn_cl',      $HH . ':' . $MN);
  $self->add_fdf('tme_ampm',         $AMPM);
  $self->add_fdf('tme_ampm_dt',      substr($AMPM, 0, 1) . '.' . substr($AMPM, 1, 1) . '.');

  $self->add_fdf('org_name', $org->get_field('name'));

  # Add all patient fields to the FDF, possibly masking medrec and CIN
  foreach my $field (keys %{$pat->get_all_fields()}) {
    my $val = $pat->get_field($field);
    if ($field eq 'weight') {
      $val = abs($val) . ' est.' if $val < 0;
    } elsif ($field eq 'medrec' || $field eq 'custom_insurance_id') {
      require IBEX::Print;
  	  if ($field eq 'medrec') {
          $val = IBEX::Print::mask_medrec($val);
  	  }
  	  if ($field eq 'custom_insurance_id') {
  	    $self->{'org_opts'} = IBEX::OrgOptions->new($org->get_field('opts'));
  		my $CANADIAN = $self->{'org_opts'}->is_YES( IBEX::OrgOptions::CANADIAN() );
  	    $val = IBEX::Print::mask_cin($val) if ($CANADIAN);
  	  }
    } elsif ($field eq 'gender') {
        $val = $pat->get_gender(); 
    }
  
    $self->add_fdf("pat_$field", $val);
  }
  
  #patient demographics - race
  my $races = $pat->get_demo(IBEX::Patient::RACE());
  $self->add_fdf('pat_race', join(',', sort keys %{$races}));

  my @selected_races;
  foreach my $race (sort { $a->{'name'} cmp $b->{'name'} } values %{$races}) {
    push @selected_races, $race->{'name'};
  }
  $self->add_fdf('pat_race_nm', join(',', @selected_races));
  
  #patient demographics - ethnicity
  my $ethnicities = $pat->get_demo(IBEX::Patient::ETHNICITY());
  $self->add_fdf('pat_ethnicity', join(',', sort keys %{$ethnicities}));

  my @selected_ethnicities;
  foreach my $ethnicity (sort { $a->{'name'} cmp $b->{'name'} } values %{$ethnicities}) {
    push @selected_ethnicities, $ethnicity->{'name'};
  }
  $self->add_fdf('pat_ethnicity_nm', join(',', @selected_ethnicities));
  
  #patient demographics - birth sex
  $self->add_fdf('pat_birth_sex',   $pat->get_gender());
  $self->add_fdf('pat_birth_sex_nm',$pat->get_gender(1));

  #patient demographics - sexual orientation
  my $sexual_orientations = $pat->get_demo(IBEX::Patient::SEXUAL_ORIENTATION());
  $self->add_fdf('pat_sexual_orientation', join(',', sort keys %{$sexual_orientations}));

  my @selected_sexual_orientations;
  foreach my $sexual_orientation (sort { $a->{'name'} cmp $b->{'name'} } values %{$sexual_orientations}) {
    push @selected_sexual_orientations, $sexual_orientation->{'name'};
  }
  $self->add_fdf('pat_sexual_orientation_nm', join(',', @selected_sexual_orientations));
  
  #patient demographics - gender identity
  my $gender_identities = $pat->get_demo(IBEX::Patient::GENDER_IDENTITY());
  $self->add_fdf('pat_gender_identification', join(',', sort keys %{$gender_identities}));

  my @selected_gender_identities;
  foreach my $gender_identity (sort { $a->{'name'} cmp $b->{'name'} } values %{$gender_identities}) {
    push @selected_gender_identities, $gender_identity->{'name'};
  }
  $self->add_fdf('pat_gender_identification_nm', join(',', @selected_gender_identities));


  $self->add_fdf('pat_name_lf',     $patnamelf);
  $self->add_fdf('pat_name_fl',     $patnamefl);
  $self->add_fdf('pat_gender_nm',   $pat->get_gender(1));
  $self->add_fdf('pat_ageunits_nm', $ageunit{ $pat->get_field('ageunits') });

  # Only add DOB fields if the DOB is 8 digits
  if (length($pat->get_field('dob')) == 8) {
    $self->add_fdf('pat_dob_ct',   substr($pat->get_field('dob'), 0, 2));
    $self->add_fdf('pat_dob_yy',   substr($pat->get_field('dob'), 2, 2));
    $self->add_fdf('pat_dob_mm',   substr($pat->get_field('dob'), 4, 2));
    $self->add_fdf('pat_dob_dd',   substr($pat->get_field('dob'), 6, 2));
    $self->add_fdf('pat_dob_ctyy', substr($pat->get_field('dob'), 0, 4));
  }

  # Only add vsdate fields if vsdata is present
  if ($pat->get_field('vsdate')) {
    $YY = substr($pat->get_field('vsdate'), 0,  4);
    $MM = substr($pat->get_field('vsdate'), 4,  2);
    $DD = substr($pat->get_field('vsdate'), 6,  2);
    $HH = substr($pat->get_field('vsdate'), 8,  2);
    $MN = substr($pat->get_field('vsdate'), 10, 2);

    $self->add_fdf('vs_mmddctyy_nm', IBEX::Time::abbrev_months($MM - 1) . ' ' . $DD . ', ' . $YY);
    $self->add_fdf('vs_ddmmctyy_nm', $DD . ' ' . IBEX::Time::abbrev_months($MM - 1) . ' ' . $YY);
    $self->add_fdf('vs_hhmn_cl',     $HH . ':' . $MN);
  }
  $self->add_fdf('vs_date', $pat->get_field('vsdate'));

  # Only add BP if systolic and diastolic values are present
  if ($pat->get_field('vsdia') and $pat->get_field('vssys')) {
    $self->add_fdf('vs_bp',   $pat->get_field('vssys') . '/' . $pat->get_field('vsdia'));
  }

  $self->add_fdf('vs_sys',   $pat->get_field('vssys'));
  $self->add_fdf('vs_dia',   $pat->get_field('vsdia'));
  $self->add_fdf('vs_pulse', $pat->get_field('vspulse'));
  $self->add_fdf('vs_resp',  $pat->get_field('vsresp'));
  $self->add_fdf('vs_temp',  $pat->get_field('vstemp'));
  $self->add_fdf('vs_pain',  $pat->get_field('vspain'));
  $self->add_fdf('vs_o2',    $pat->get_field('vso2'));

  $self->_drs($db, 'doc_', $pat->get_field('doctor'));
  $self->_drs($db, 'nur_', $pat->get_field('primarynurse'));
  $self->_drs($db, 'drs_', $user);

  return;
}

1;
