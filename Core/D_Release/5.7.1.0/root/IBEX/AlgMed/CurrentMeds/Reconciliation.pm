use strict;

## Package: IBEX::AlgMed::CurrentMeds::Reconciliation
##
## Purpose: Perform various functions relating to Medication Reconciliation
##
## Methods: new
##          alg_hist
##          curr_med_serv
##          curr_rx
##          get_med_rec_print
##          hie_confirmation
##          _med_info
##          _set_reconciliation_notes
##          _title_font
##
## Tests:  IBEX_AlgMed_CurrentMeds_Reconciliation.t

package IBEX::AlgMed::CurrentMeds::Reconciliation;
use parent 'IBEX::AlgMed::CurrentMeds';
use IBEX::AlgMed;
use IBEX::DB;
use IBEX::Drug;
use IBEX::Drug::Display;
use IBEX::Drug::Rx;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::Escape;
use IBEX::Patient::Meds::MedSvc;
use IBEX::Time;

use constant {
  # Font constants
  ESC    => chr(27), # Escape character
  BOLD => '(s1B',
  NORM => '(s0B',

  # Reconciliation Title
  MEDICATION_RECONCILIATION => 'MEDICATION RECONCILIATION',

  # Printer Types
  _PS  => 'PS',
  _PCL => 'PCL',
};

## Method:  new
##
## Purpose: Constructor
##
## Params:  0 - Arguments hash.  See IBEX::AlgMed::new
##
## Returns: New object
sub new {
  my $class = shift;
  my $args  = shift;
  $args->{'target'} = IBEX::AlgMed::ALLERGIES_MEDICATIONS_GIVEN();

  return $class->SUPER::new($args);
}

sub alg_hist {
  return IBEX::Drug::Display::alg_hist($_[0]);
}

sub curr_med_serv {
  return IBEX::Drug::Display::curr_med_serv($_[0]);
}

sub curr_rx {
  return IBEX::Drug::Display::curr_rx($_[0]);
}

## Method:  get_med_rec_print
##
## Purpose: create the printout for a patient's medication reconciliation
##
## Params:  0 - The patient's site
##          1 - the patient's ibex number
##          2 - a reference to the org hash, with medunitcs, medroutecs, and tidcs set
##          3 - a reference to the drs row for the current user
##          4 - a reference to an array of the chart
##
## Returns: A reference to an array with the print out for the medication reconciliation
sub get_med_rec_print {
  my ($SITE, $patient, $org, $drs, $chart_lines) = @_;
  my $IDB = IBEX::DB->create();

  # TODO: Make calls to this use the IBEX::AlgMed constructor, which
  # has this information in it already.

  # Get the list of the defined 'Reconciliation Status' states
  my %RECSTAT;
  my $sql = 'SELECT type,id,name,misc FROM idx WHERE type=? AND site=?';
  while (my $res = $IDB->select_rows($sql, 'RS', $SITE)) {
    $RECSTAT{ $res->{'id'} } = $res->{'name'};
  }

  my (%stat_info, %stat_sel, @stat_blank, @ibex_list, @MEDREC_REPORT);

  # Gather the info for Medication being reconciled by 'recstat'
  my @meds = IBEX::Drug::patient_drug_details(@{$patient}{'ibex','medrec'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), $SITE, 1);
  foreach my $res (@meds) {
    if ($res->{'recstat'} =~ /\S/) {
      push @{ $stat_info{ $res->{'recstat'} } }, $res;
    } else {
      push @stat_blank, $res;    # this will catch meds with no status assigned
    }
  }

  # Generate the Medication Reconciliation report output
  if (open my $TX, $org->{'root'} . 'INC' . $IBEX::DIR . $SITE . $IBEX::DIR . 'medrectop.txt') {
    push @MEDREC_REPORT, <$TX>;
    close $TX;
  }

  push @MEDREC_REPORT, '', 'You were seen in the Emergency Department on: ' . IBEX::Time::date2str(substr($patient->{'ibex'}, 0, 8));

  # Gather the Known Allergy info
  my @known_allergies = IBEX::Drug::known_allergies_printout($patient->{'ibex'}, $patient->{'medrec'}, $SITE, 1);
  if (@known_allergies) {
    push @MEDREC_REPORT, '', _title_font('KNOWN ALLERGIES'), @known_allergies;
  }

  my @given_med_array;
  my $med_data = IBEX::Patient::Meds::MedSvc->new($IDB, $patient->{'ibex'}, $SITE, $drs->{'num'});
  foreach my $sel_med_data ($med_data->get_orders()) {
    if ($sel_med_data->is_given()) {
      my $med_full_name;
      if ($sel_med_data->is_freetext()) {
        $med_full_name = join " : ", $sel_med_data->get_name(), $sel_med_data->get_med_notes(), $sel_med_data->get_route_description();
      } else {
        $med_full_name = $sel_med_data->get_printed_name();
      }
      push @given_med_array, $med_full_name;
    }
  }

  if (@given_med_array) {
    push @MEDREC_REPORT, '', _title_font('MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT');
    foreach (@given_med_array) {
      $_ =~ s!<[bu]>!!ig;
      $_ =~ s!</[bu]>!!ig;
      push @MEDREC_REPORT, $_;
    }
  }

  if (@stat_blank || keys %stat_info) {
    push @MEDREC_REPORT, '', _title_font('HOME MEDICATIONS '), '';
  }

  if (@stat_blank) {
    _med_info($org, \@MEDREC_REPORT, '', @stat_blank);
  }

  foreach (sort keys %stat_info) {
    push @MEDREC_REPORT, '', '  ' . _title_font(uc $RECSTAT{$_});
    _med_info($org, \@MEDREC_REPORT, $RECSTAT{$_}, @{$stat_info{$_}});
  }

  # Gather the Medication Reconciliation common notes
  my @medrec_notes;
  foreach my $line (@{$chart_lines}) {
    next if $line->{'nct'} ne IBEX::EMR::NCT_MED_REC() || $line->{'status'} eq IBEX::EMR::INACTIVE() || $line->{'table_xref'} =~ /\S/;
    my $parsed_line = IBEX::EMR::Line->new($line);
    foreach my $data_segment (@{$parsed_line->data()}) {
      my $note = $data_segment->value();
      $note =~ s/\.+$/\./;
      push @medrec_notes, $note if $note =~ /\S/;
    }
  }

  if (@medrec_notes) {
    push @MEDREC_REPORT, '', _title_font('Notes from the emergency department');
    foreach (@medrec_notes) {
      push @MEDREC_REPORT, '  ' . $_;
    }
  }

  # Gather the Prescription info
  my $rx = IBEX::Drug::Rx->new({'db' => $IDB, 'site' => $SITE, 'ibex' => $patient->{'ibex'}, 'org' => $org});
  my @rx_print = @{ $rx->get_rx_print_out() };
  if (@rx_print) {
    push @MEDREC_REPORT, '', _title_font('PRESCRIPTIONS (' . $rx->get_count() . ')'), '', @rx_print;
  }

  if (open my $TX, $org->{'root'} . 'INC' . $IBEX::DIR . $SITE . $IBEX::DIR . 'medrecend.txt') {
    my @end_text = <$TX>;
    push @MEDREC_REPORT, '', ESC . '(f' . scalar @end_text, @end_text;
    close $TX;
  }

  return \@MEDREC_REPORT;
}

sub hie_confirmation {
  return IBEX::Drug::Display::hie_confirmation($_[0]);
}

## Method:  _med_info
##
## Purpose: return the print out information for the medication a patient is taking
##
## Params:  0 - a reference to a print out array
##          1 - the reconciliation status
##          2 - an array of the medications
##
## Returns: nothing, operates on the first parameter
sub _med_info {
  my ($org, $medrec_report, $recstat, @medinfo) = @_;
  my $med_cnt = 0;

  require IBEX::OrgOptions;
  # create the org->opts object only once
  my $org_opts = IBEX::OrgOptions->new($org->{'opts'});

  foreach my $med (@medinfo) {
  	$med_cnt++;
    my @REPORT_INFO;

    if ( $med->{'drug'} eq IBEX::AlgMed::FREE_TEXT() ) {
      # FT entries have their name in alg.name, not alg.med_name.
      $med->{'med_name'} = $med->{'name'};
    }
    # attach the org->opts for Current Meds doseform / strength print control option
    $med->{'org_opts'} = $org_opts;

    push @REPORT_INFO, '  ' . IBEX::AlgMed::get_printed_drug_name($med) . ( $med->{'alt_name'} =~ /\S/ ? " ($med->{'alt_name'})" : '' );
    push @REPORT_INFO, '    ' . $recstat if $recstat =~ /\S/;
    foreach my $line (split('<LF>', $med->{'recnotes'})) {
    	$line =~ s/\.+$/\./;
      push @REPORT_INFO, "    " . _title_font($line);
    }
    my $info = join(' ', $med->{'dose'}, map { IBEX::Escape::html_unescape($_) } @{$med}{'unit_text', 'route_text', 'sched_text'});
    $info =~ s/^\s*|\s*$//g;
    $info .= '.' if $info =~ /\S/;
    $info =~ s/\.\.$/./;
    $info = $info =~ /\S/ ? $info : $med->{'drug'} eq IBEX::AlgMed::FREE_TEXT() ? '' : 'Dose unknown';

    $info = "Patient had been taking: " . $info if $info =~ /\S/;
    push @REPORT_INFO, '    ' . $info if $info =~ /\S/;
    $info = '';
    $info = "Last Taken: $med->{taken}." if $med->{'taken'} =~ /\S/;
    $info =~ s/\.+$/\./;
    $info .= ' ' if ($med->{'taken'} =~ /\S/ && $med->{'cmt'}  =~ /\S/);
    $info .= "Comment: $med->{cmt}." if $med->{'cmt'} =~ /\S/;
    $info =~ s/\.+$/\./;

    push @REPORT_INFO, "    $info" if $info =~ /\S/;
    push @REPORT_INFO, '' if ($med_cnt < scalar @medinfo);

    # Force this info to fit on the current page
    push @{$medrec_report}, ESC . '(f' . scalar @REPORT_INFO;
    push @{$medrec_report}, @REPORT_INFO;
  }
}

sub _set_reconciliation_notes {
  my $self = shift;

  my (%RECNOTE_CB, $FT_NOTE);
  my $EMR = IBEX::EMR->new($self->get_site(), $self->get_ibex());

  # TODO: WTF?  Does this only need to grab the last entry?
  foreach (@{ $EMR->get_active_emr_lines(IBEX::EMR::NCT_MED_REC()) }) {
    next if $_->{'table_xref'};
    $self->{'recnote'} = '';

    # Meta flag determines whether this is a note/checkbox common entry.
    foreach my $data_segment (@{IBEX::EMR::Line->new($_)->data()}) {
      my $flag = substr($data_segment->chart_writer(), 0, 1);
      my $note = $data_segment->value();
      $RECNOTE_CB{ $note } = 1 if $flag eq IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX();
      $FT_NOTE = $note if $flag eq IBEX::EMR::Line::DataSegment::TYPE_TEXT();
    }
  }

  # Mark the checked boxes appropriate
  foreach (@{$self->get_free_text_options}) {
    if ($RECNOTE_CB{ $_->{'name'} }) {
      $_->{'checked'} = 1;

      # Remove from the list of checked items
      delete $RECNOTE_CB{ $_->{'name'} };
    }
  }

  # If the previously checked item is historical, make it part of the note
  foreach (keys %RECNOTE_CB) {
    $FT_NOTE .= (($FT_NOTE =~ /\S/) ? "\n" : '') . $_;
  }

  $self->{'free_text_note'} = $FT_NOTE;

  return;
}

## Method:  _title_font
##
## Purpose: converts a string to have font appropriate for a title
##
## Params:  0 - the string which needs to be converted to display in the title
##
## Returns: The string with the apropriate font modifications
sub _title_font {

  # Make it bold, then make it normal for the title
  return ESC . BOLD . $_[0] . ESC . NORM;
}

1;
