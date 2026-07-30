use strict;

## The IBEX::Drug package collects current medications and allergies for a patient
##
## Package: IBEX::Drug
##
## Purpose: collects current medications and allergies for a patient
##
## Methods: known_allergies_printout
##          load_alg_med_table
##          load_alg_med_table_db
##          patient_drug_details
##          patient_drug_ids
##          patient_drug_string
##          patient_freetext_entries
##
## Tests: IBEX_AlgMed_IBEX_Drug.t

*patalg_str = *IBEX::Drug::patient_drug_string;

package IBEX::Drug;
use IBEX::AlgMed;
use IBEX::DB;
use IBEX::Escape;

our %alg_cache;

## Method: known_allergies_printout
##
## Purpose: Generate a list of data to be used to print the known allergies
##          information in non-Chart printouts (Rx, Medication Services, etc.)
##
## Parameters: 0 - ibex number
##             1 - medical record
##             2 - site id
##             3 - "no header" flag.  If set, the "Known Allergies:" heading
##                   is not included in the return
##
## Returns: array of known allergies information
sub known_allergies_printout {
  my ($ibex, $medrec, $site, $no_header) = @_;

  my @output;
  my @results = IBEX::Drug::patient_drug_details($ibex, $medrec, IBEX::AlgMed::ALLERGIES(), $site);
  unless($no_header) {
    push @output, ' ', (' Known Allergies: ' . (!@results ? 'No recorded allergies' : ''));
  }
  if (@results) {
    foreach(sort { lc $a->{'name'} cmp lc $b->{'name'} } @results) {
      my $details = join(', ', IBEX::AlgMed::get_allergy_details($_));
      my $alt_name = $_->{'alt_name'} =~ /\S/ ? " ($_->{'alt_name'})" : '';
      push(@output, ('     ' . $_->{'name'}
        . (($_->{'parent_name'} && lc $_->{'parent_name'} ne lc $_->{'name'}) ? " [From: $_->{'parent_name'}$alt_name]" : $alt_name)
        . ($_->{'actionstatus'} eq IBEX::AlgMed::UNCONFIRMED() ? ' (Unconfirmed)' : ''))
        . ($details =~ /\S/ ? ': '. IBEX::Escape::html_unescape($details) : '') . ' ');
    }
  }

  return @output;
}

## Method: load_alg_med_table
##
## Purpose: Load the alg/med information into an array to be processed
##
## Parameters: 0 - ibex number
##             1 - medical record
##             2 - IBEX::AlgMed::ALLERGIES for allergies or
##                 IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##             3 - site id
##             4 - flag to only show allergies/meds that were confirmed
##
## Returns: array where each entry is a hash of the values read
sub load_alg_med_table {
  my $DB = IBEX::DB->allocate();

  return load_alg_med_table_db($DB, @_);
}

## Method: load_alg_med_table_db
##
## Purpose: Load the alg/med information into an array to be processed
##
## Parameters: 0 - database handle
##             1 - ibex number
##             2 - medical record
##             3 - IBEX::AlgMed::ALLERGIES for allergies or
##                 IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##             4 - site id
##             5 - flag to only show allergies/meds that were confirmed
##
## Returns: array where each entry is a hash of the values read
sub load_alg_med_table_db {
  my ($DB, $IBEX, $MEDREC, $type, $site, $confirmed_only) = @_;

  my $SITE = $site || $IBEX::AUTH::USER_SITE || $main::SITE;
  $type ||= IBEX::AlgMed::ALLERGIES();
  my @TYPE;
  if (ref($type) eq ref []) {
    @TYPE = @{$type};
  } else {
    push(@TYPE, $type);
  }

  my $cache_key = join('|', ($IBEX, $MEDREC, $SITE));
  if (!exists $alg_cache{$cache_key} || !$IBEX::AUTH::USER) {

    my @ALG_MED_DATA;

    # If using HIE, find account number and person id for this ibex number, and
    # (if present) use that information to include HIE allergies
    my $GOTHIE = $DB->select_row("SELECT gothie FROM ibex..org WHERE site=?", $SITE)->{'gothie'};
    if ($GOTHIE eq 'Y') {
      foreach my $table ('pat', 'hst') {
        my $res = $DB->select_row("SELECT acctnum,person FROM ibex..$table WHERE ibex=? AND site=?", $IBEX, $SITE);
        if ($res->{'acctnum'} =~ /\S/ && $res->{'person'} =~ /\S/) {
          my $SQL = "SELECT * FROM ibex..hie_alg WHERE person=? AND acctnum=? AND site=? AND actionstatus=? AND status IN(?,?)";
          while (my $res = $DB->select_rows($SQL, $res->{'person'}, $res->{'acctnum'}, $SITE, IBEX::AlgMed::UNCONFIRMED(), IBEX::AlgMed::ACTIVE(), IBEX::AlgMed::NEW())) {
            $res->{'type'}  = IBEX::AlgMed::ALLERGIES();
            $res->{'cmt'} = $res->{'comment'};
            $res->{'data_source'} = IBEX::AlgMed::EXTERNAL_SOURCE();
            push(@ALG_MED_DATA, $res);
          }
          last;
        }
      }
    }

    my $SQL = "SELECT * FROM ibex..alg WHERE ibex=? AND site=? AND status<>? AND (type=? OR (type=? AND actionstatus=? OR actionstatus=?))";
    while (my $res = $DB->select_rows($SQL, $IBEX, $SITE, IBEX::AlgMed::INACTIVE(), IBEX::AlgMed::CURRENT_MEDICATIONS(), IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CONFIRMED(), IBEX::AlgMed::UNCONFIRMED())) {
      if ($res->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS()) {
        if ($res->{'actionstatus'} eq IBEX::AlgMed::REJECTED() && ($res->{'provider'} eq IBEX::AlgMed::PULSECHECK_SOURCE() || ($res->{'provider'} ne IBEX::AlgMed::PULSECHECK_SOURCE() && $res->{'usrchg'} && !$res->{'usr'}))) {
          $res->{'actionstatus'} = IBEX::AlgMed::CONFIRMED();
        }
        next unless $res->{'actionstatus'} eq IBEX::AlgMed::CONFIRMED();
      }
      $res->{'data_source'} = ($res->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS() && $res->{'actionstatus'} eq IBEX::AlgMed::UNCONFIRMED()) ? IBEX::AlgMed::EXTERNAL_SOURCE() : IBEX::AlgMed::PULSECHECK_SOURCE();
      push(@ALG_MED_DATA, $res);
    }

    $alg_cache{$cache_key}->{IBEX::AlgMed::ALLERGIES()} = [];
    $alg_cache{$cache_key}->{IBEX::AlgMed::CURRENT_MEDICATIONS()} = [];

    foreach (@ALG_MED_DATA) {
      $_->{'sorting_date'} = $_->{'datechg'} || $_->{'dateadd'} || $_->{'statusdt'};
      $_->{'drug'} = IBEX::AlgMed::FREE_TEXT() if !$_->{'alg_drug_id'} && !$_->{'drug'} && !$_->{'cat'} && !$_->{'class'};

      # Don't change case on actual drug names... But clean up case for freetext and comments
      my $n = ($_->{'drug'} eq IBEX::AlgMed::FREE_TEXT()) ? (ucfirst lc $_->{'name'}) : $_->{'name'};
      my $f = ucfirst lc $_->{'cmt'};

      $_->{'paltxt'} = $n . ($f ? ' - ' . $f : '');

      push(@{$alg_cache{$cache_key}->{$_->{'type'}}}, $_);
    }
  }

  my @return;
  foreach(@TYPE) {
    push(@return, @{$alg_cache{$cache_key}->{$_}});
  }
  if ($confirmed_only) {
    @return = grep { $_->{'actionstatus'} eq IBEX::AlgMed::CONFIRMED() } @return;
  }

  return @return;
}

## Method:  patient_drug_details
##
## Purpose: patient allergies (possibly across visits) or current medications,
##          including all other associated information
##          this routine returns a distinct list of drug name/comments
##
## Params:  0 - ibex number
##          1 - medical record
##          2 - IBEX::AlgMed::ALLERGIES for allergies or
##              IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##          3 - site id
##          4 - flag that, if specified, will keep duplicate named entries in
##              the list.
##
## Returns: list (or comma separated string) of patient allergies (possibly
##          across visits) or current medications
##          this routine returns a distinct list of drug name/comments
sub patient_drug_details {
  my ($ibex, $medrec, $type, $site, $keep_dups) = @_;

  my (@PAL, %seen);
  my @meds = load_alg_med_table(@_);
  foreach my $res (
    sort { lc $b->{'data_source'}  cmp lc $a->{'data_source'}  ||
           lc $a->{'actionstatus'} cmp lc $b->{'actionstatus'} ||
              $b->{'sorting_date'} <=>    $a->{'sorting_date'}
         } @meds) {
    # Duplicates are based parent_name / name combined
    my $check_name = $res->{'parent_name'}.'|'.$res->{'name'};
    # The 'multi' is historic for archived patients where a parent was a separate
    # 'alg' entry and was to be skipped to only load the components of the parent.
    next if $res->{'multi'} eq 'Y' || ($seen{lc $check_name}++ && !$keep_dups);
    push(@PAL, $res);
  }

  my $details;
  if (wantarray()) {
    @PAL = sort { lc $a->{'name'} cmp lc $b->{'name'} } @PAL;
    foreach(@PAL) {
      IBEX::AlgMed::resolve_codes($_, $site);
    }
  } else {
    my %sel;
    for(@PAL) {
      my $key;
      if ($_->{'parent_name'} =~ /\S/) {
        $key = $_->{'parent_name'} . '|' . $_->{'parent_id'};
      } else {
        $key = $_->{'name'} . '|' . $_->{'drug'};
      }
      if ( $_->{'parent_name'} =~ /\S/ ) {
        $sel{$key}{'name'} = $_->{'parent_name'};
        push @{$sel{$key}{'components'}}, $_->{'name'};
        $sel{$key}{'alt_name'} = $_->{'alt_name'};
        $sel{$key}{'actionstatus'} = $_->{'actionstatus'};
      } else {
        $sel{$key}{'name'} = $_->{'name'};
        $sel{$key}{'alt_name'} = $_->{'alt_name'};
        $sel{$key}{'actionstatus'} = $_->{'actionstatus'};
      }
    }
    my @drugs;
    for ( sort { lc $a cmp lc $b } keys %sel ) {
      my ($name) = ($_ =~ /^(.+)\|.*$/);
      my $info = $sel{$_};
      my $extra_info = ( $info->{'alt_name'} =~ /\S/ ? " ($info->{'alt_name'})" : '' );
      if ( exists $info->{'components'} ) {  
        if ( @{$info->{'components'}} > 1 || lc $name ne lc $info->{'components'}->[0] ) {
          $extra_info .= ' ['.join( '/', @{$info->{'components'}} ).']';
        }
      }
      push @drugs, $name . $extra_info . ($info->{'actionstatus'} eq IBEX::AlgMed::UNCONFIRMED() ? ' (Unconfirmed)' : '');
    }
    $details = join ', ', @drugs;
  }

  return wantarray() ? @PAL : $details;
}

## Method: patient_drug_ids
##
## Purpose: used by InSightED Rules package patient allergy (perhaps across visits) or current medication information
##
## Parameters: 0 - ibex number
##             1 - medical record
##             2 - IBEX::AlgMed::ALLERGIES for allergies or
##                 IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##             3 - site id
##             4 - database handle (optional)
##
## Returns: list of hash references - patient allergy (perhaps across visits) or current medication information
sub patient_drug_ids {
  my (%drugs, %algcat, %algclass);
  my $DB = $_[4] ? $_[4] : IBEX::DB->allocate();

  foreach my $res (load_alg_med_table_db($DB, @_[ 0 .. 3 ])) {
    $drugs{ $res->{'drug'} } = $res->{'name'} if $res->{'drug'};
    if ($res->{'type'} eq IBEX::AlgMed::ALLERGIES()) {    #allergy category and class
      $drugs   { $res->{'alg_drug_id'} } = $res->{'name'}        if $res->{'alg_drug_id'};
      $drugs   { $res->{'parent_id'} }   = $res->{'parent_name'} if $res->{'parent_id'};
      $algcat  { $res->{'cat'} }         = $res->{'name'}        if $res->{'cat'};
      $algclass{ $res->{'class'} }       = $res->{'name'}        if $res->{'class'};
    }
  }

  return (\%drugs, \%algcat, \%algclass);
}

## Method: patient_drug_string
##
## Purpose: patient allergies (possibly across visits) or current medications
##          this routine returns a distinct list of drug name/comments
##
## Parameters: 0 - ibex number
##             1 - medical record
##             2 - IBEX::AlgMed::ALLERGIES for allergies or
##                 IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##             3 - site id
##             4 - flag to only show allergies/meds that were confirmed
##
## Returns: list (or comma separated string) of patient allergies (possibly across visits) or current medications
##          this routine returns a distinct list of drug name/comments
sub patient_drug_string {
  my @ret = patient_drug_details(@_);
  return wantarray() ? map { $_->{'paltxt'} } @ret : join(', ', map { $_->{'paltxt'} } @ret);
}

## Method: patient_freetext_entries
##
## Purpose: patient allergies (possibly across visits) or current medications
##          this routine returns a distinct list of free text drug name/comments
##
## Parameters: 0 - ibex number
##             1 - medical record
##             2 - IBEX::AlgMed::ALLERGIES for allergies or
##                 IBEX::AlgMed::CURRENT_MEDICATIONS for medications
##             3 - site id
##
## Returns: list (or comma separated string) of patient allergies (possibly across visits) or current medications
##          this routine returns a distinct list of free text drug name/comments
sub patient_freetext_entries {
  my %PAL;
  my @ft = load_alg_med_table(@_);

  foreach my $res (@ft) {
    if (($res->{'drug'} eq IBEX::AlgMed::FREE_TEXT() || $res->{'drug'} eq 'ftm') && $res->{'nonmed'} ne 'Y') {
      $PAL{ $res->{'paltxt'} } = 1;
    }
  }

  my @ret = sort { lc($a) cmp lc($b) } keys %PAL;    # case insensitive sort of unique drug/allergy - comments

  return wantarray() ? @ret : join('&nbsp;| ', @ret);
}

1;
