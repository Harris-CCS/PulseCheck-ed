no strict;
use strict qw(vars subs);

## Package: IBEX::PatientSummary
##
## Purpose: Construct the patient summary document
##
## Methods: patient_summary
##          patient_summary_header
##          _fmt
##          _len
##          _new_page
##          _ps_header
##          _psprint_pst
##
## Tests: IBEX_PatientSummary.t
package IBEX::PatientSummary;

use constant {
  PSSTART => 450,
};

use IBEX::AUTH;
use IBEX::AlgMed;
use IBEX::DB;
use IBEX::Drug;
use IBEX::Patient::Meds::MedSvc;
use IBEX::Print;
use IBEX::SitePreferences;
use IBEX::Time;
use IBEX::OrgOptions;

## Method: patient_summary
##
## Purpose: Generate a patient summary
##
## Parameters: 0 - Reference to a hash of patient information
##             1 - Reference to a hash of site information
##             2 - Name of user generating the summary
##             3 - Output file
##             4 - Printout type (P or C)
##
## Returns: None
sub patient_summary {
  require 'lib47.ibx';
  require IBEX::CodeSystem::Searcher;
  require IBEX::EMR;
  require IBEX::EMR::Line;
  require IBEX::localeconv;

  my $IDB        = IBEX::DB->allocate();
  my $localeconv = IBEX::localeconv->new();
  $IBEX::AUTH::GLPAGE = 'lib18';
  my ($rPAT, $rORG, $username, $file, $ptype) = @_;

  if ($ptype eq 'P') {
    require IBEX::PostScript::Grid;
  }

  my $EMR = IBEX::EMR->new($rORG->{'site'}, $rPAT->{'ibex'});

  ## Loop thru the chart to get all of the vitals and attributes entered for a patient,
  ## keeping the attributes in their own array that we want to have when we reach the
  ## vitals entry
  my (@vitals, @vitals_attributes, $have_vitals);
  if ($EMR) {
    my @CHART = @{$EMR->get_active_emr_lines(IBEX::EMR::NCT_FLOWSHEET())};
    foreach my $line (reverse @CHART) {
      ## Vital sign attributes are written after vital signs, so if we reverse
      ## the order, we'll come across the attributes and can store both the
      ## vitals and their attributes in @vitals when we hit the vitals entry in
      ## the chart.  Parallel arrays will be used here.
      if ($line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET()) {
        my @temp_vitals = @{IBEX::EMR::Line->new($line)->data()};
        for my $i (0 .. $#temp_vitals) {

          next
            if $vitals[$i] =~ /\S/ ||                      # Don't overwrite existing entries
            !($temp_vitals[$i] || $vitals_attributes[$i]); # Make sure we have vitals to enter

          # Add dashes around the vitals and attributes which aren't from
          # the most-recent set of vitals
          $vitals[$i] = $have_vitals ? "-$temp_vitals[$i] $vitals_attributes[$i]-" :
                                       "$temp_vitals[$i] $vitals_attributes[$i]";
        }
      } elsif ($line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET_ATTRIB()) {
        @vitals_attributes = @{IBEX::EMR::Line->new($line)->data()};
      }

      $have_vitals = @vitals; # Indicate we found the most-recent vitals

      # If we don't have any vitals with empty values, we're done
      last if @vitals && !grep { $_ !~ /\S/ } @vitals;
    }
  }
  my $sitename = $rORG->{'name'};
  my $bar      = '-' x 80;
  my $SITE     = $rPAT->{'site'};
  my $ROOT     = $rORG->{'root'};
  my $FIRSTNCT = $rORG->{'firstnct'};
  my $IBEX     = $rPAT->{'ibex'};
  my $PSUMORD  = substr($rORG->{'opts'}, 163, 1);
  my $ESC      = chr(27);
  my $BOLD     = $ESC . '(s1B';
  my $NORM     = $ESC . '(s0B';
  my $TDATE    = IBEX::Time::date2str($rPAT->{'ibex'});
  my $DOB      = IBEX::Time::date2str($rPAT->{'dob'}, 1);
  my $WEIGHT   = ($rPAT->{'weight'} == 0.0) ? ' ' :
                   $localeconv->float_value(abs $rPAT->{'weight'});
  $WEIGHT .= ' (est.)' if ($rPAT->{'weight'} < 0.0);

  $rPAT->{'exitcode'} = $IDB->select_row('SELECT name FROM idx WHERE id=? AND site=? AND type=? ORDER BY name',$rPAT->{'exitcode'},$rORG->{'exitcs'},'E')->{'name'};

  my $diag = $IDB->select_row('SELECT name FROM trx WHERE ibex=? AND site=? AND status=? AND type=? AND service=?',$rPAT->{'ibex'},$SITE,'A','Q',201)->{'name'};

  my $PGCNT = 1;    # PostScript page count

  use constant PCL_LINE_LIMIT => 59;
  my $LNCNT = PCL_LINE_LIMIT + 1;    # PCL linecount set to force a new page on first output
  my $PAGES = 0;                     # PCL pagecount set to allow the first page be 1

  open my $psum_fh, '>', $file;

  my $ttl     = 'Patient Summary';
  my $center1 = (80 - length($sitename)) / 2;
  my $center2 = (80 - length($ttl)) / 2;
  my @header = ('' . ' ' x $center1 . $BOLD . $sitename . $NORM,
                '' . ' ' x $center2 . $BOLD . $ttl . $NORM,
                '', '     Prepared: ' . IBEX::Time::date2str(IBEX::Time::timestamp(), 0, 1) . ' by ' . $username,
                '', patient_summary_header($rPAT, $rORG), $bar
  );

  my %SUMTEMPLATE;
  if ($ptype eq 'P') {
    require IBEX::Patient;
    my $patient = IBEX::Patient->new({ 'ibex' => $rPAT, 'site' => $rORG });
    my $gender_system_label = $rORG->{'gender_system'} || IBEX::SitePreferences::HISTORICAL_GENDER_SYSTEM;

    $SUMTEMPLATE{'_fontsize'} = '10';
    $SUMTEMPLATE{'_width'}    = '21.7';
    $SUMTEMPLATE{'_left'}     = '0.7';
    $SUMTEMPLATE{'_hard1'}    = '9.7#2.0##' . $sitename;
    $SUMTEMPLATE{'_hard2'}    = '9.7#2.4##' . $ttl;
    $SUMTEMPLATE{'_hard3'}    = '2.1#3.2##Prepared : ' . IBEX::Time::date2str(IBEX::Time::timestamp(), 0, 1);
    $SUMTEMPLATE{'_hard4'}    = '8.8#3.2##by ' . $username;
    $SUMTEMPLATE{'_hard5'}    = '2.5#4.1##Patient : ' . $patient->get_name({ 'truncate' => 1 });
    $SUMTEMPLATE{'_hard6'}    = '2.9#4.5##Ibex : ' . $rPAT->{'ibex'};
    $SUMTEMPLATE{'_hard7'}    = '2.2#4.9##Med Rec : ' . IBEX::Print::mask_medrec($rPAT->{'medrec'});
    $SUMTEMPLATE{'_hard8'}    = '2.9#5.3##Acct : ' . $rPAT->{'acctnum'};
    $SUMTEMPLATE{'_hard9'}    = '2.8#5.7##DOB : ' . $DOB;
    $SUMTEMPLATE{'_hard10'}   = '2.0#6.9##' . $rORG->{'admdoc'} . ' : ' . $rPAT->{'admdoc'};
    $SUMTEMPLATE{'_hard11'}   = '2.0#7.3##' . $rORG->{'attdoc'} . ' : ' . $rPAT->{'attdoc'};
    $SUMTEMPLATE{'_hard12'}   = '2.0#7.7##' . $rORG->{'refdoc'} . ' : ' . $rPAT->{'refdoc'};
    $SUMTEMPLATE{'_hard13'}   = '2.5#6.1##Doctor : ' . $rPAT->{'doctor'};
    $SUMTEMPLATE{'_hard14'}   = '2.0#8.1##Complaint : ' . $rPAT->{'complaint'};
    $SUMTEMPLATE{'_hard15'}   = '14.9#4.1##Age : ' . $rPAT->{'age'} . $rPAT->{'ageunits'};
    $SUMTEMPLATE{'_hard16'}   = '13.7#4.5##Triage Date : ' . $TDATE;
    $SUMTEMPLATE{'_hard17'}   = '14.9#4.9##Bed : ' . $rPAT->{'ward'} . ' ' . $rPAT->{'bed'};
    $SUMTEMPLATE{'_hard18'}   = '13.8#5.3##Disposition : ' . $rPAT->{'exitcode'};
    $SUMTEMPLATE{'_hard19'}   = '14.5#5.7##Phone : ' . $rPAT->{'phone'};
    $SUMTEMPLATE{'_hard20'}   = "14.4#6.1##$gender_system_label : " . $patient->get_gender();
    $SUMTEMPLATE{'_hard21'}   = '14.6#6.5##Acuity : ' . $rPAT->{'acuity'};
    $SUMTEMPLATE{'_hard22'}   = '13.8#6.9##Admit Area : ' . $rPAT->{'admitarea'} . ' ' . $rPAT->{'admitroom'};
    $SUMTEMPLATE{'_hard23'}   = '13.8#7.3##KG Weight : ' . $WEIGHT;
    $SUMTEMPLATE{'_line1'}    = '0.8#8.9#20.0';
    $SUMTEMPLATE{'_hard24'}   = '0.8#11.1#10B#Vitals : ';
    $SUMTEMPLATE{'_hard25'}   = '2.2#11.1#10B#BP : ';
    $SUMTEMPLATE{'_hard26'}   = '3.2#11.1##' . $vitals[0];
    $SUMTEMPLATE{'_hard29'}   = '8.0#11.1#10B#Resp : ';
    $SUMTEMPLATE{'_hard30'}   = '9.2#11.1##' . $vitals[2];
    $SUMTEMPLATE{'_hard35'}   = '14.5#11.1#10B#O2 : ';
    $SUMTEMPLATE{'_hard36'}   = '15.5#11.1##' . $vitals[5];
    $SUMTEMPLATE{'_hard27'}   = '2.2#11.5#10B#Pulse : ';
    $SUMTEMPLATE{'_hard28'}   = '3.5#11.5##' . $vitals[1];
    $SUMTEMPLATE{'_hard31'}   = '8.0#11.5#10B#Temp : ';
    $SUMTEMPLATE{'_hard32'}   = '9.3#11.5##' . $vitals[3];
    $SUMTEMPLATE{'_hard33'}   = '14.5#11.5#10B#Pain : ';
    $SUMTEMPLATE{'_hard34'}   = '15.7#11.5##' . $vitals[4];
    $SUMTEMPLATE{'_line2'}    = '0.8#11.7#20.0';
    $SUMTEMPLATE{'_hard37'}   = '0.8#9.5#10B#Diagnosis : ';
    $SUMTEMPLATE{'_hard38'}   = '0.8#9.9##' . $diag;
    $SUMTEMPLATE{'_line3'}    = '0.8#10.5#20.0';
  }

  if ($ptype ne 'P') {
    if ($diag =~ /\S/) {
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2, $bar);
      print $psum_fh $BOLD . 'Diagnosis:' . $NORM, "\n";
      $LNCNT++;
      print $psum_fh $diag, "\n";
      $LNCNT++;
    }

    _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2, $bar);
    print $psum_fh _fmt($BOLD . 'Vitals: BP: ' . $NORM . '@<<<<<<<<<<<<<<<<<< ' . $BOLD . 'Resp: ' . $NORM . '@<<<<<<<<<<<<<<< ' . $BOLD . 'O2: ' . $NORM . '@<<<<<<<<<<<<<<<', $vitals[0], $vitals[2], $vitals[5]), "\n";
    $LNCNT++;
    print $psum_fh _fmt('        ' . $BOLD . 'Pulse: ' . $NORM . '@<<<<<<<<<<<<<<< ' . $BOLD . 'Temp: ' . $NORM . '@<<<<<<<<<<<<<<< ' . $BOLD . 'Pain: ' . $NORM . '@<<<<<<<<<<<<<<<', $vitals[1], $vitals[3], $vitals[4]), "\n";
    $LNCNT++;
  }

  my ($PSENDING, $PST);
  my @alg = IBEX::Drug::known_allergies_printout($rPAT->{'ibex'}, $rPAT->{'medrec'}, $SITE, 1);
  if ($ptype eq 'P') {
    _ps_header($rPAT, \%SUMTEMPLATE, $PGCNT, $psum_fh);
    $PST = new IBEX::PostScript::Grid('vertical'   => PSSTART,
                                      'horizontal' => 23,
                                      'colwidths'  => [ 30, 30 ],
                                      'fontsize'   => 9.0,
                                      'debug'      => 1
    );
    if (@alg) {
      $PST->add_row([ 'Medication Allergies :', '' ], 1);
    }
  } else {
    if (@alg) {
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2, $bar);
      print $psum_fh $BOLD, 'Medication Allergies: ', $NORM, "\n";
      $LNCNT++;
    }
  }

  if (@alg) {
    foreach (@alg) {
      if ($ptype eq 'P') {
        $PST->add_row([$_], 0);
      } else {
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 1);
        print $psum_fh $_, "\n";
        $LNCNT++;
      }
    }
  }

  if ($ptype eq 'P') {
    $PSENDING = _psprint_pst($PST, 1, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
  }

  # Medication Service entries in the 'trx' store as follows;
  #  'apc' - contains the Route Code
  #  'riskgreen' - is a '|' separated list storing the following;
  #   [0] = Repeat value
  #   [1] = Dosage
  #   [2] = Time value
  #   [3] = Status
  #   [4] = Unit Code

  my (@pres, @ord, @medservice, @currmeds);
  my $TOTCOST = 0.00;

  my $meds = IBEX::Patient::Meds::MedSvc->new($IDB, $IBEX, $SITE, 1);
  my $DB = IBEX::DB->create();
  foreach my $sel ($meds->get_orders()) {
    next unless $sel->is_active();

    my $Stat;
    if ($sel->is_on_hold) {
      $Stat = 'Held';
    } elsif ($sel->is_acknowledged) {
      $Stat = 'Acknowledged';
    } elsif ($sel->is_given) {
      $Stat = 'Given';
	} elsif ($sel->is_on_discontinue) {
	  $Stat = 'Discontinue';
    } else {
      $Stat = 'Ordered';
    }

    my $Dose = $sel->get_dose_unit_description()
      unless $sel->is_freetext();
    my $Route = $sel->get_route_description();
    my @Dosage;
    push @Dosage, $Dose  if ($Dose  =~ /\S/);
    push @Dosage, $Route if ($Route =~ /\S/);

    my @medsvcinfo = (($sel->is_drug() ? ($sel->get_components())[0]->get_name() : $sel->get_name()), $Stat, join(', ', @Dosage), ($sel->get_med_time_description() || $sel->get_med_time()), $sel->get_med_repeat());
    push @medservice, \@medsvcinfo;

    if ($sel->is_combo()) {
      foreach my $comp ($sel->get_components()) {
        my @medsvcinfo = ('-  ' . $comp->get_brand_name() . ' [' . $comp->get_dose_unit_description() . ']', '', '', '', '');
        push @medservice, \@medsvcinfo;
      }
    }
  }

  my $sql = 'SELECT * FROM rx WHERE ibex=? AND site=? AND status<>?';
  while (my $res = $IDB->select_rows($sql,$IBEX,$SITE,'I')) {
    my $dispense_num   = $res->{'dispense'};
    $dispense_num      =~ tr/A-Za-z%//d;
    my $dispense_words = words_from_numbers($dispense_num);
    my $qty_num        = $res->{'dose'};
    $qty_num           =~ tr/A-Za-z%//d;
    my $qty_words      = words_from_numbers($qty_num);
    my $name           = (split /:/, $res->{'name'})[0];    # Only keep drug name

    my @presinfo = (
      $name,
      IBEX::AlgMed::get_medication_unit_print($res->{'unit'}, $SITE, $DB),
      $res->{'dispense'} . ($dispense_words ? ' (' . $dispense_words . ')' : ''),
      $res->{'dose'} . ($qty_words ? ' (' . $qty_words . ')' : ''),
      $res->{'schedule'}
    );

    push @pres, \@presinfo;
  }

  $sql = 'SELECT name,qty,apc,tid,dispense,service,alienkey,type,cr,amt,riskgreen,thrudate '
       . 'FROM trx '
       . 'WHERE ibex=? AND type=? AND status<>? AND site=?';
  my %type = ('210' => 'SVC','220' => 'CPT','230' => 'Nurse',);
  my $searcher = IBEX::CodeSystem::Searcher->new();
  while (my $res = $IDB->select_rows($sql,$IBEX,'Q','I',$SITE)) {
    if ($PSUMORD eq 'C') {
      if ($res->{'service'} eq '210' && $res->{'amt'} != 0) {
        my $NAME = substr($res->{'name'}, 0, 49);
        my $TOT = $res->{'qty'} * $res->{'amt'};
        if ($res->{'cr'} eq 'Y') {
          $NAME = substr($NAME, 0, 40) . ' *CREDIT*';
          $TOTCOST -= $TOT;
        } else {
          $TOTCOST += $TOT;
        }
        push @ord, join('|', $NAME, $type{ $res->{'service'} }, $res->{'qty'}, $localeconv->currency_from_value($res->{'amt'}), $localeconv->currency_from_value(($res->{'cr'} eq 'Y') ? -$TOT : $TOT));
      }
    } else {
      my $NAME = substr($res->{'name'}, 0, 59);
      if ($res->{'cr'} eq 'Y') {
        $NAME = substr($NAME, 0, 50) . ' *CREDIT*';
      }
      my $display;
      if ($res->{'service'} =~ /^(?:200|201|203|300|301)$/) {
        my $code_system = $searcher->find_by_diagnosis({'code_system' => $res->{'riskgreen'}, 'code' => $res->{'alienkey'}, 'description' => $res->{'name'}});
        $display = $code_system->get_display() || 'ICD';
        if ($res->{'service'} == 300 || $res->{'service'} == 301) {
          $display = 'Pro ' . $display;
        }
      }
      else {
        $display = $type{$res->{'service'}};
      }
      push @ord, join('|', $NAME, $display, $res->{'qty'}, $res->{'alienkey'});
    }
  }

  # get the site settings for Current Meds doseform / strength print control
  my $org_opts = IBEX::OrgOptions->new($rORG->{'opts'});
  my $show_doseform = $org_opts->is_YES(IBEX::OrgOptions::CURR_MEDS_DOSE());
  my $show_strength = $org_opts->is_YES(IBEX::OrgOptions::CURR_MEDS_STRENGTH());

  my @meds = IBEX::Drug::patient_drug_details(@{$rPAT}{'ibex','medrec'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), $SITE, 1);
  foreach my $res (@meds) {
    my @dosage;
    push @dosage, $res->{'dose'} . ' ' . IBEX::AlgMed::get_medication_unit_print($res->{'unit'}, $SITE, $DB);

    if ($res->{'route'} =~ /\S/) {
      push @dosage, IBEX::AlgMed::get_medication_route_name($res->{'route'}, $SITE, $DB);
    }

    if ($res->{'sched'} =~ /\S/) {
      push @dosage, IBEX::AlgMed::get_prescription_schedule_name($res->{'sched'}, $SITE, $DB);
    }

    # Use site settings for charting doseform/packaging and strength
    if ($res->{'doseform'}) {
      # The @pkg_route only has route if there is only 1 element
      my ($blank, $doseform, $strength, @pkg_route) = split(/:/, $res->{'doseform'});
      my @drug_info;
      push @drug_info, $doseform if $show_doseform;
      push @drug_info, "Strength - " . $strength if $strength =~ /\S/ && $show_strength;
      if ( @pkg_route == 1 ) {
        # the single entry is the route - only show if both settings are Y
        push @drug_info, $pkg_route[0] if $show_strength && $show_doseform;
      } else {
        # the first entry is the packaging - it is displayed either setting is Y.
        push @drug_info, $pkg_route[0] if $show_strength || $show_doseform;
        # the second entry is the route - only show if both settings are Y
        push @drug_info, $pkg_route[1] if $show_strength && $show_doseform;
      }
      $res->{'doseform'} = join(' : ', '', @drug_info);
    }
    my $name = $res->{'name'} . $res->{'doseform'};

    if ($res->{'alt_name'} =~ /\S/) {
      $name .= " ($res->{'alt_name'})";
    }

    my @info = ($name, join(', ', @dosage), $res->{'taken'}, $res->{'cmt'});
    if ($res->{'recstat'} =~ /\S/) {
      push @info, IBEX::AlgMed::get_reconciliation_name($res->{'recstat'}, $SITE, $DB);
    }
    push @currmeds, \@info;
  }

  if (@currmeds) {
    if ($ptype eq 'P') {
      $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                        'horizontal' => 23,
                                        'fontsize'   => 8,
                                        'debug'      => 1
      );
      $PST->add_row([ 'Current Medications:', 'Dosage', 'Last Taken', 'Comment', 'Status' ], 1);
    } else {

      # make sure there is room for the bar, the bolded title and 3 lines for the first medication
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 5, $bar);
      print $psum_fh $BOLD, 'Current Medications: ', $NORM, "\n";
      $LNCNT++;
    }

    my $row;
    foreach my $flds (@currmeds) {
      if ($ptype eq 'P') {
        $PST->add_row([' ']) if $row++;
        $PST->add_row($flds);
      } else {
        my ( $drug, $dosage, $last_taken, $comment, $status ) = @{$flds};
        my @med_info;

        if ( length $drug < 78 ) {
          push @med_info, _fmt('@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $drug ) . "\n";
        } else {
          my ( $name, $formulation ) = split ' : ', $drug, 2;
          push @med_info, _fmt('@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $name ) . "\n";
          $formulation = ' : ' . $formulation;
          while ( length $formulation > 72 ) {
            my $cut = rindex substr ( $formulation, 0, 68 ), ' : ';
            my $part = substr $formulation, 0, $cut;
            $formulation = substr $formulation, $cut;
            push @med_info, _fmt('    @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $part ) . "\n";
          }
          push @med_info, _fmt('    @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $formulation ) . "\n";
        }
        push @med_info, _fmt('  Dosage: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $dosage ) . "\n";
        push @med_info, _fmt('  Last Taken: @<<<<<<<<<<<<<<<<<<<< Status: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $last_taken, $status ) . "\n";
        push @med_info, _fmt('  Cmt: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $comment ) . "\n";

        # make sure that the lines for each drug can fit on the page
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, scalar @med_info);
        print $psum_fh @med_info;
        $LNCNT += scalar @med_info;
      }
    }
    if ($ptype eq 'P') {
      $PSENDING = _psprint_pst($PST, 1, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
    }
  }

  if (@medservice) {
    if ($ptype eq 'P') {
      $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                        'horizontal' => 23,
                                        'fontsize'   => 8,
                                        'debug'      => 1
      );
      $PST->add_row([ 'Department/Medication Service Medications: ', 'Status', 'Dosage', 'Schedule', 'Repeat' ], 1);
    } else {

      # make sure there is room for the bar, the bolded title and 3 lines for the first medication
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 5, $bar);
      print $psum_fh $BOLD, 'Department/Medication Service Medications: ', $NORM, "\n";
      $LNCNT++;
    }
    my $row = 0;
    foreach my $ap (@medservice) {
      if ($ptype eq 'P') {
        $PST->add_row([' ']) if $row++;
        $PST->add_row($ap, 0);
      } else {

        # make sure that the lines for each drug can fit on the page
        my @lines = IBEX::Print::wrap('C', $ap->[0], 78, 0);
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2 + @lines);
        print $psum_fh @lines;
        print $psum_fh '', _fmt('  Dosage:@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< Status:@<<<<<<<<<<<<<<<', @{$ap}[ 2, 1 ]), "\n";
        print $psum_fh '', _fmt('  Schedule:@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< Repeat:@<<<<<<<<<<<<<<<', @{$ap}[ 3, 4 ]), "\n";
        $LNCNT += 2 + @lines;
      }
    }
    if ($ptype eq 'P') {
      $PSENDING = _psprint_pst($PST, 1, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
    }
  }

  if (@pres) {
    if ($ptype eq 'P') {
      $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                        'horizontal' => 23,
                                        'fontsize'   => 8,
                                        'debug'      => 1
      );
      $PST->add_row([ 'Prescriptions:', 'Unit', 'Dispense', 'Quantity', 'Schedule' ], 1);
    } else {

      # make sure there is room for the bar, the bolded title and 3 lines for the first medication
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 5, $bar);
      print $psum_fh $BOLD, 'Prescriptions: ', $NORM, "\n";
      $LNCNT++;
    }

    my $row = 0;
    foreach my $ap (@pres) {
      $ap->[4] = IBEX::AlgMed::get_prescription_schedule_name($ap->[4], $SITE, $DB);
      if ($ptype eq 'P') {
        $PST->add_row([' ']) if $row++;
        $PST->add_row($ap, 0);
      } else {
        # make sure that the lines for each drug can fit on the page
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 3);
        print $psum_fh $ap->[0], "\n";
        $LNCNT++;
        print $psum_fh '', _fmt('  Qty: @<<<<<<<<<<<< Unit: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< Disp: @<<<<<<<<<<<<', @{$ap}[ 3, 1, 2 ]), "\n";
        $LNCNT++;
        print $psum_fh '', _fmt('  Schedule: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', @{$ap}[ 4 ]), "\n";
        $LNCNT++;
      }
    }
    if ($ptype eq 'P') {
      $PSENDING = _psprint_pst($PST, 1, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
    }
  }

  my ($LFMT, $TCH, $TCF);
  if (@ord) {
    if ($ptype eq 'P') {
      if ($PSUMORD eq 'C') {
        $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                          'horizontal' => 23,
                                          'colwidths'  => [ 36, 8, 10, 15 ],
                                          'fontsize'   => 7.5,
                                          'debug'      => 1
        );
        $PST->add_row([ 'Order Name', 'Type', 'Qty/Unit Cost', 'Cost' ], 1);
        $PSENDING = _psprint_pst($PST, 0, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
        $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                          'horizontal' => 23,
                                          'colwidths'  => [ 36, 8, 3, 6, 8 ],
                                          'fontsize'   => 7.5,
                                          'debug'      => 1
        );
      } else {
        $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                          'horizontal' => 23,
                                          'colwidths'  => [ 36, 8, 3, 10 ],
                                          'fontsize'   => 7.5,
                                          'debug'      => 1
        );
        $PST->add_row([ 'Orders:', 'Type', 'Qty', 'Code' ], 1);
      }
    } else {
      my ($HEAD);
      if ($PSUMORD eq 'C') {
        $HEAD = 'Orders:                                           Type Qty/Unit Cost        Cost';
        $LFMT = '@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< @<<< @>> @<<<<<<<< @>>>>>>>>>>';
        $TCH  = '                                                                    ------------';
        $TCF  = '                                                            Total: @>>>>>>>>>>>>';
      } else {
        $HEAD = 'Order:                                             Type      Qty Code';
        $LFMT = '@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<  @<<<<<<<< @<< @<<<<<<<<<<<<<<';
      }

      # make sure that there is room for the bar, title and an order
      _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 3, $bar);
      print $psum_fh $BOLD, $HEAD, $NORM, "\n";
      $LNCNT++;
    }
    foreach my $ap (@ord) {
      my @flds = split /\|/, $ap;
      if ($ptype eq 'P') {
        $PST->add_row(\@flds, 0);
      } else {

        # make sure that there is room for an order
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 1);
        print $psum_fh '', _fmt($LFMT, @flds), "\n";
        $LNCNT++;
      }
    }

    my $FMT;
    if ($TOTCOST < 0.00) {
      $FMT = ' -$%0.2f';
      $TOTCOST *= -1;
    } else {
      $FMT = ' $%0.2f';
    }
    my $tot = sprintf($FMT, $TOTCOST);
    if ($ptype eq 'P') {
      if ($PSUMORD eq 'C') {
        $PSENDING = _psprint_pst($PST, 0, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
        $PST = new IBEX::PostScript::Grid('vertical'   => $PSENDING,
                                          'horizontal' => 23,
                                          'colwidths'  => [ 67, 8, 15 ],
                                          'fontsize'   => 7.5,
                                          'debug'      => 1
        );
        $PST->add_row([ '', '',       ' ------------' ], 1);
        $PST->add_row([ '', 'Total:', $tot ],            1);
      }
      $PSENDING = _psprint_pst($PST, 1, 40, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
    } else {
      if ($PSUMORD eq 'C') {
        _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2);
        print $psum_fh $TCH, "\n";
        $LNCNT++;
        print $psum_fh '', _fmt($TCF, $tot), "\n";
        $LNCNT++;
      }
    }
  }

  if ($ptype eq 'P') {
    $PST = IBEX::PostScript::Grid->new('vertical'   => $PSENDING,
                                       'horizontal' => 23,
                                       'fontsize'   => 8,
                                       'debug'      => 1,
    );
    $PST->add_row(['End of summary']);
    $PSENDING = _psprint_pst($PST, 0, 30, $psum_fh, \$PGCNT, $rPAT, \%SUMTEMPLATE);
    print $psum_fh "\nshowpage\n";
  } else {

    # make sure there is room to place the bar and the eos line
    _new_page(\$LNCNT, \$PAGES, \@header, $psum_fh, 2, $bar);
    print $psum_fh $BOLD, 'End of summary', $NORM, "\n";
  }

  if ($EMR) {
    $EMR->write_lines(IBEX::EMR::Line->new({
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $IBEX::AUTH::USER,
      'nct'      => '22',
      'section'  => IBEX::EMR::SECT_ADMIN(),
      'part'     => 'SUMMARY PRINT/FAX',
    }));
  }
}

## Method: patient_summary_header
##
## Purpose: Generate the header for the patient summary document
##
## Parameters: 0 - Reference to a hash of patient information
##             1 - Reference to a hash of site information
##
## Returns: An array consisting of the header lines
sub patient_summary_header {
  my ($psPAT, $psORG) = @_;

  require IBEX::localeconv;
  require IBEX::Patient;

  my $localeconv = IBEX::localeconv->new();

  my @months = IBEX::Time::abbrev_months();
  my $TDATE = $months[ substr($psPAT->{'ibex'}, 4, 2) - 1 ] . ' ' . substr($psPAT->{'ibex'}, 6, 2) . ' ' . substr($psPAT->{'ibex'}, 0, 4);
  my $DOB =
    ($psPAT->{'dob'} =~ /\S/) ? IBEX::Time::date2str($psPAT->{'dob'}, 1) :
                                '';
  my $WEIGHT =
    ($psPAT->{'weight'} == 0.0) ? " " :
                                  $localeconv->float_value(abs $psPAT->{'weight'});
  if ($psPAT->{'weight'} < 0.0) { $WEIGHT .= ' (est.)' }

  my $IDB = IBEX::DB->allocate();
  my $drs = $IDB->select_row('SELECT first,last FROM drs WHERE num=? AND site=?',$psPAT->{'doctor'},$psPAT->{'site'});
  $psPAT->{'doctor'} = $drs->{'first'} . ' ' . $drs->{'last'};

  my $patient = IBEX::Patient->new({ 'ibex' => $psPAT, 'site' => $psORG });
  my $gender_system_label = $psORG->{'gender_system'} || IBEX::SitePreferences::HISTORICAL_GENDER_SYSTEM;

  my @out = (
    _fmt('      Patient: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<         Age: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $patient->get_name({ 'truncate' => 1 }), $psPAT->{'age'} . $psPAT->{'ageunits'}),
    _fmt('         Ibex: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< Triage Date: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $psPAT->{'ibex'}, $TDATE),
    _fmt('      Med Rec: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<         Bed: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', IBEX::Print::mask_medrec($psPAT->{'medrec'}), $psPAT->{'ward'} . ' ' . $psPAT->{'bed'}),
    _fmt('         Acct: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<       Phone: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $psPAT->{'acctnum'}, $psPAT->{'phone'}),
    _fmt('          DOB: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<      ' . $gender_system_label . ': @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $DOB, $patient->get_gender()),
    _fmt('@>>>>>>>>>>>>: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<      Acuity: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $psORG->{'admdoc'}, $psPAT->{'admdoc'}, $psPAT->{'acuity'}),
    _fmt('@>>>>>>>>>>>>: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<  Admit Area: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $psORG->{'attdoc'}, $psPAT->{'attdoc'}, $psPAT->{'admitarea'} . ' ' . $psPAT->{'admitroom'}),
    _fmt('@>>>>>>>>>>>>: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<   KG Weight: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<', $psORG->{'refdoc'}, $psPAT->{'refdoc'}, $WEIGHT),
    _fmt('       Doctor: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<',             $psPAT->{'doctor'}),
    _fmt('    Complaint: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<',                     $psPAT->{'complaint'}),
    _fmt('  Disposition: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<',                     $psPAT->{'exitcode'}),
  );

  return @out;
}

## Method: _fmt
##
## Purpose: Given a formatting string and data, place the data into the
##          formatting string. Somehow this must be different from just
##          using 'format' or 'sprintf'.
##
## Parameters:  0 - Formatting string
##             1+ - Data to put into formatting string
##
## Returns: Scalar for data placed into the formatting string
sub _fmt {
  my $format = shift;
  my @data   = @_;

  my $i         = -1;
  my $al        = -1;
  my $datacount = 0;
  my @format = split //, $format;
  while (++$al < @format) {
    my $or;
    if ($format[$al] eq '@') {
      $or = ($format[ $al + 1 ] eq '>') ? 0 : 1;
      my $width = _len($format, $al);
      my $tdata = $data[$datacount] || ' ';
      if ($or && length($tdata) > $width) {
        $tdata = substr($tdata, 0, $width);
      }
      if ($or) {
        $tdata .= (' ' x ($width - length($tdata)));
      } else {
        $tdata = (' ' x ($width - length($tdata))) . $tdata;
      }
      foreach (split //, $tdata) {
        $format[$al] = $_;
        $al++;
      }
      $datacount++;
    }
  }

  return join '', @format;
}

## Method: _len
##
## Purpose: Determine the length of the fillable section of a formatting
##          string.
##
## Parameters: 0 - Formatting string
##             1 - Starting offset, used in case a formatting string has
##                 multiple formats in it
##
## Returns: Fillable area length
sub _len {
  my ($format, $start) = @_;

  my $i      = $start + 1;
  my $j      = 0;
  my $char   = substr($format, $i, 1);
  my @format = split //, $format;
  while ($format[$i] eq $char) {
    $i++;
    $j++;
  }

  return ++$j;
}

## Method: _new_page
##
## Purpose: Finish a page of the summary document
##
## Parameters: 0 - Reference to the count of lines in the document
##             1 - Reference to the count of pages in the document
##             2 - Reference to the document header
##             3 - The file handle where the document is being printed
##             4 - Grouping count
##             5 - The 'bar' content, which is used to generate a horizontal
##                 line across the document
##
## Returns: None
sub _new_page {
  my ($rline_count, $rpage_count, $rheader, $fh, $grouping, $bar) = @_;

  if ((${$rline_count} + $grouping) > PCL_LINE_LIMIT) {

    # Output the header. The $bar can be ignored since the header always ends with a $bar
    print $fh chr(12) if ${$rpage_count};
    ${$rpage_count}++;
    ${$rline_count} = 1;
    print $fh _fmt('PAGE: @<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<', ${$rpage_count}), "\n";
    ${$rline_count}++;
    foreach (@{$rheader}) {
      ${$rline_count}++;
      print $fh $_, "\n";
    }
  } elsif ($bar) {

    # Print out the bar since there is room to place the grouping of lines
    ${$rline_count}++;
    print $fh $bar, "\n";
  }
}

## Method: _ps_header
##
## Purpose: Start the header as postscript
##
## Parameters: 0 - Reference to a hash of patient information
##             1 - Reference to the summary template hash
##             2 - The page count
##             3 - The file handle where the document is being printed
##
## Returns: None
sub _ps_header {
  my ($rPAT, $rSUMTEMPLATE, $PGCNT, $psum_fh) = @_;

  require IBEX::PostScript;
  require IBEX::PostScript::Template;

  my $ps_obj   = IBEX::PostScript->new();
  my $line     = IBEX::PostScript::Template::pstemplate(undef, undef, $rSUMTEMPLATE, $rPAT);
  my $pagetemp = '20 746.664 moveto' . "\n" . $ps_obj->ps_font(10) . '(PAGE:' . $PGCNT . ') show' . "\n";
  $line .= $pagetemp;
  print $psum_fh $ps_obj->ps_start();
  print $psum_fh $line, "\n";
}

## Method: _psprint_pst
##
## Purpose: Generate the ending for the patient summary document
##
## Parameters: 0 - IBEX::PostScript::Grid object
##             1 - Move line flag
##             2 - Vertical offset
##             3 - The file handle where the document is being printed
##             4 - Reference to the count of pages in the document
##             5 - Reference to a hash of patient information
##             6 - Reference to the summary template hash
##
## Returns: The ending content
sub _psprint_pst {
  my ($PST, $move_line, $vertical, $psum_fh, $rPGCNT, $rPAT, $rSUMTEMPLATE) = @_;

  my $cnt = 0;
  while ($PST->render_next()) {
    $cnt++;
    print $psum_fh $PST->get_row();
    if ($PST->get_vertical() < $vertical) {
      print $psum_fh "showpage\n";
      ${$rPGCNT}++;
      _ps_header($rPAT, $rSUMTEMPLATE, ${$rPGCNT}, $psum_fh);
      $PST->set_vertical(PSSTART);
    }
  }

  my $PSENDING = $PST->get_vertical();
  if ($cnt && $move_line) {
    print $psum_fh "23 $PSENDING moveto 566.7 0 rlineto stroke 1 setlinewidth\n";
    $PSENDING -= 10;
  }

  $PSENDING = PSSTART if $PSENDING < 0;

  return $PSENDING;
}


1;
