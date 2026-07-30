use strict;

## Package: IBEX::Drug::Display
##
## Purpose:
##
## Methods: new
##          alg_hist
##          curr_drug
##          curr_med_serv
##          curr_rx
##          free_text_alerts
##          get_allergy_list
##          hie_confirmation
##          no_medrec
##
## Tests:
package IBEX::Drug::Display;
use parent 'IBEX::AlgMed';

use IBEX::Drug;
use IBEX::DB;
use IBEX::Escape;
use IBEX::Permission;

use constant {
  NO_MEDS_ORDERED => 'No Medication Services orders',
  NO_MEDS_GIVEN   => 'No Medication Services given',
  MEDS_ORDERED    => 'Medication Services orders',
  MEDS_GIVEN      => 'Medication Services given',
};

## Method: new
##
## Purpose: Create a new IBEX::Drug::Display object
##
## Parameters: 0 or 0+ - a hash ref or hash with the following parameters
##               checklist - medications to check for interactions/allergies
##               drs - a hash ref with user data
##               ibex - the patient's ibex number
##               medrec - the patient's medrec number
##               org - a hash ref with org data
##               pat - a hash ref with patient data
##               site - the patient's site
##               style - 'table' or 'row', to see if the display should have its own table or be in a row
##               table_width - width of the table
##               template - an HTML::Template object
##
## Returns: a new IBEX::Drug::Display object
sub new {
  my $class = shift;
  my %args  = ref $_[0] eq ref {} ? %{ $_[0] } : @_;

  my $self  = bless {}, ref $class || $class;

  my @list =
    ($args{'medrec_check_only'}) ? ('template', 'org') :
                                   ('template', 'org', 'drs', 'pat', 'ibex', 'site', 'style', 'table_width', 'medrec', 'checklist', 
                                    'checklist_requested', 'checklist_requested_drugs', 'checklist_changed', 'checklist_changed_drugs');
  foreach (@list) {
    if ($args{$_}) {
      $self->{$_} = $args{$_};
    }
  }

  $self->{'errors'} = [];

  return $self if $args{'medrec_check_only'} || $args{'hie_check_only'};

  foreach ('table_width', 'medrec') {
    $self->{$_} = $args{$_};
  }

  my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );
  $self->{'roflag'} = $grid->is_read( $grid->MEDICATION_SVC );

  $args{'db'} = IBEX::DB->allocate() unless exists $args{'db'};

  $self = $class->SUPER::new(%args);

  $self->{'data_row'} = 0; # the grid style selector for the first row to allow alternating backgrounds
  return $self;
}

## Method: alg_hist
##
## Purpose: Print out known allergies for the patient
##
## Parameters: None
##
## Returns: a <tr> with the allergies for the patient
##
## Notes: This prints an entire table row (<TR>...</TR>).  It is assumed that this
##        subroutine will be called between the printing of <TABLE> and </TABLE> tags.
sub alg_hist {
  my $self = shift;

  return if ($self->{'org'}->{'gotmeds'} ne 'Y' && $self->{'org'}->{'gotrx'} ne 'Y');

  my $tmpl = $self->{'template'};

  my (@alg_hist_rows, @alg_hist_most_recent_rows, $alg_hist_link, $alg_hist_most_recent_link, $allergies_perm);

  my $most_recent_visit = $self->{'ibex'};
  if ($self->{'medrec'} =~ /\S/) {
    $most_recent_visit = IBEX::AlgMed::most_recent_visit($self->{'db'}, $self->{'site'}, $self->{'medrec'});
  }

  my %param_hash = (
    'no_documented_allergies_label' => 'No recorded allergies',
    'ibex'                          => $self->{'ibex'},
    'table_width'                   => $self->{'table_width'},
    'most_recent_ibex'              => $most_recent_visit,
    'warning_message'               => 'These entries do not trigger interaction warnings',
    'tbody_id'                      => 'algList',
    'tbody_rec_id'                  => 'algRecList',
  );

  my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );

  my $can_write_allergies = $grid->is_write( $grid->ALLERGIES );
  my $allergies_perm = $grid->is_at_least_read( $grid->ALLERGIES );

  $param_hash{'allergies_perm'} = $allergies_perm;
  $param_hash{'can_write_allergies'} = $can_write_allergies;

  my %alg_group;
  foreach (IBEX::Drug::patient_drug_details($self->{'ibex'}, $self->{'medrec'}, IBEX::AlgMed::ALLERGIES(), $self->{'site'})) {
    my $key;
    if ($_->{'parent_name'} =~ /\S/) {
      $key = $_->{'parent_name'} . '|' . $_->{'parent_id'};
    } else {
      $key = $_->{'name'} . '|' . $_->{'drug'};
    }
    push @{$alg_group{$key}}, $_;
  }

  foreach my $k (sort { lc $a cmp lc $b } keys %alg_group) {
    my ($name, $drug) = split /\|/, $k;
    my @components = sort { lc $a->{'name'} cmp lc $b->{'name'} } @{$alg_group{$k}};
    foreach ( @components ) {
      my ( $dname, $cmt ) = ( split / -- /, $_->{'cmt'}, 2 ); # only split into 2 part
      my $entered_cmt;
      unless (  $dname =~ /^Entered (?:brand|class|category):.+$/ ) {
        if ( $_->{'entered_parent_name'} =~ /\S/ ) {
           $entered_cmt  .= "\n" . '- Entered brand: ' . $_->{'entered_parent_name'};
        }
        if ( $_->{'entered_name'} && $_->{'entered_name'} ne $_->{'name'} ) {
          my $brand_or_comp = $_->{'parent_id'} ? 'component' : 'brand';
          $entered_cmt .= "\n" . '- Entered ';
          $entered_cmt .= $_->{'alg_drug_id'} ? $brand_or_comp : $_->{'cat'} ? 'category' : 'class';
          $entered_cmt .= ': ' .$_->{'entered_name'};
        }
      }
      $entered_cmt = IBEX::Escape::html_escape($entered_cmt);

      $_->{'title'} = '  ' . $_->{'name'}
        . ( $->{'alt_name'} =~ /\S/ ? " ($_->{'alt_name'})" : '' )
        . (($_->{'parent_name'} =~ /\S/ && lc $_->{'parent_name'} ne lc $_->{'name'}) ? " (From: $_->{'parent_name'})" : '' );
      $_->{'title'} .= ' (Unconfirmed)' if ($_->{'actionstatus'} ne IBEX::AlgMed::CONFIRMED());
      $_->{'title'} = IBEX::Escape::html_escape($_->{'title'});
      if ($_->{'reaction_text'} =~ /\S/ || $_->{'severity_text'} =~ /\S/ || $_->{'source_text'} =~ /\S/ || $_->{'cmt'} =~ /\S/) {
        # These *_text values are already HTML-escaped. Do not escape them again.
        $_->{'title'} .= "\n- Reaction: $_->{'reaction_text'}" if ($_->{'reaction_text'} =~ /\S/);
        $_->{'title'} .= "\n- Severity: $_->{'severity_text'}" if ($_->{'severity_text'} =~ /\S/);
        $_->{'title'} .= "\n- Source: $_->{'source_text'}" if ($_->{'source_text'} =~ /\S/);
        $_->{'title'} .= $entered_cmt if $entered_cmt;
        $_->{'title'} .= "\n- " . IBEX::Escape::html_escape($_->{'cmt'}) if $_->{'cmt'} =~ /\S/;
        $_->{'class'} = 'moderate_info2';
      } else {
        $_->{'title'} .= $entered_cmt if $entered_cmt;
        $_->{'class'} = 'norm_info';
      }
    }

    my $p;
    if ( @components > 1 || lc $name ne lc $components[0]->{'name'} ) {
      $p->{'components'} = ' [&nbsp;' . join ( '&nbsp;/ ', map { qq[<span class="$_->{'class'}" title="$_->{'title'}">$_->{'name'}</span>] } @components ) . '&nbsp;]';

    } else {
      $p = $components[0];
    }
    $p->{'name'}       = IBEX::Escape::html_escape($name);
    $p->{'name_extra'} = IBEX::Escape::html_escape(" ($components[0]->{'alt_name'})") if $components[0]->{'alt_name'} =~ /\S/;
    $p->{'free_text'}  = $drug eq IBEX::AlgMed::FREE_TEXT();
    $p->{'tr_class'}   = "data_row0";
    $p->{'td_class'}   = "grid";

    push @alg_hist_rows, $p;
  }

  %alg_group = ();

  if ($most_recent_visit ne $self->{'ibex'}) {
    foreach (IBEX::Drug::patient_drug_details($most_recent_visit, $self->{'medrec'}, IBEX::AlgMed::ALLERGIES(), $self->{'site'})) {
      my $key;
      if ($_->{'parent_name'} =~ /\S/) {
        $key = $_->{'parent_name'} . '|' . $_->{'parent_id'};
      } else {
        $key = $_->{'name'} . '|' . $_->{'drug'};
      }
      push @{$alg_group{$key}}, $_;
    }
    foreach my $k (sort { lc $a cmp lc $b } keys %alg_group) {
      my ($name) = ($k =~ /^(.+)\|.*$/);
      my $alt_name = $alg_group{$k}->[0]->{'alt_name'};
      my @components = sort { lc $a->{'name'} cmp lc $b->{'name'} } @{$alg_group{$k}};
      my $component_list;
      if ( @components > 1 || lc $name ne lc $components[0]->{'name'} ) {
        $component_list = ' [' . join ( '/', map { $_->{'name'} } @components ) . ']';
      }

      my $h = {
        'name' => IBEX::Escape::html_escape($name),
        'name_extra' => ( $alt_name =~ /\S/ ? IBEX::Escape::html_escape(" ($alt_name)") : '' ) . $component_list,
        'tr_class'   => "data_row0",
        'td_class'   => "grid",
        'more_recent' => 1,
      };
      if ($self->{'style'} eq 'table') {
        $h->{'tr_class'} = "data_row0";
        $h->{'td_class'} = "grid";
      }
      push(@alg_hist_most_recent_rows, $h);
    }
  }

  if (@alg_hist_rows) {
    $param_hash{'alg_hist_data_row'} = $self->{'data_row'};
    $self->{'data_row'} = ($self->{'data_row'}) ? 0 : 1;
  }
  if (@alg_hist_most_recent_rows) {
    $param_hash{'alg_hist_most_recent_data_row'} = $self->{'data_row'};
    $self->{'data_row'} = ($self->{'data_row'}) ? 0 : 1;
  }

  $param_hash{'known_allergies_label'} = 'Known Allergies (' . @alg_hist_rows . ')';
  $param_hash{'most_recent_label'} = 'Most Recent Known Allergies (' . @alg_hist_most_recent_rows . ')';

  if ($self->{'style'} eq 'row' && !@alg_hist_rows) {
    push @alg_hist_rows, {'name' => $param_hash{'no_documented_allergies_label'}};
  }

  $self->{'alg_hist_rows'} = \@alg_hist_rows;
  $self->{'alg_hist_most_recent_rows'} = \@alg_hist_most_recent_rows;

  if ($allergies_perm) {
    $alg_hist_link .= '<a href="ibex1s.ibx?p=' . $self->{'ibex'} . '&aorm=A" target="_top">' . $param_hash{'known_allergies_label'} . '</a>';
    $alg_hist_most_recent_link .= '<a href="ibex1s.ibx?p=' . $param_hash{'most_recent_ibex'} . '&aorm=A" target="_top">' . $param_hash{'most_recent_label'} . '</a>';
  } else {
    $alg_hist_link = $param_hash{'known_allergies_label'};
    $alg_hist_most_recent_link = $param_hash{'most_recent_label'};
  }

  if ($self->{'template'}) {
    $tmpl->param(%param_hash);
    $tmpl->param(
      'alg_table_style'           => ($self->{'style'} eq 'table'),
      'alg_hist_rows'             => \@alg_hist_rows,
      'alg_hist_most_recent_rows' => \@alg_hist_most_recent_rows,
    );
  } else {
    my $alg_hist_output;
    if ($self->{'style'} eq 'table') {
      $alg_hist_output .= '<td valign="top"><table class="grid" style="width:100%">';
      if (@alg_hist_rows) {
        $alg_hist_output .= '<tr class="grid_header"><th colspan="2">' . $alg_hist_link . '</th></tr>'
                         . qq[<tbody id="$param_hash{'tbody_id'}">];
        foreach (@alg_hist_rows) {
          $alg_hist_output .=
            '<tr class="' . $_->{'tr_class'} . '">' .
            '<td class="' . $_->{'td_class'} . '" title="' . $_->{'title'} . '">' .
            '<span class="' . $_->{'class'} . '"><i>' . $_->{'name'} . '</i></span>'  . $_->{'name_extra'} . $_->{'components'} . "</td></tr>\n";
        }
        $alg_hist_output .= '</tbody>';
      } else {
        if ($can_write_allergies) {
          $alg_hist_output .=
            '<tr class="grid"><td class="grid"><a href="ibex1s.ibx?p=' . $param_hash{'ibex'} . '&aorm=A" target="_top">' . $param_hash{'no_documented_allergies_label'} . '</a></td></tr>';
        } else {
          $alg_hist_output .= '<tr class="grid"><td class="grid">' . $param_hash{'no_documented_allergies_label'} . '</td></tr>';
        }
      }
      if (@alg_hist_most_recent_rows) {
        $alg_hist_output .= '<tr class="grid_header"><th colspan="2">' . $alg_hist_most_recent_link . '</th></tr>'
                         . '<tr><td style="background-color:#FF6666;font-weight:bold">' . $param_hash{'warning_message'} . '</td></tr>'
                         . qq[<tbody id="$param_hash{'tbody_rec_id'}">];

        foreach (@alg_hist_most_recent_rows) {
          $alg_hist_output .=
            '<tr class="' . $_->{'tr_class'} . '">' .
            '<td class="' . $_->{'td_class'} . '" title="' . $_->{'title'} . '">' .
            '<span class="' . $_->{'class'} . '"><i>' . $_->{'name'} . '</i></span>' . $_->{'name_extra'} . "\n</td></tr>\n";
        }
        $alg_hist_output .= '</tbody>';
      }
      $alg_hist_output .= '</table></td>';

    } elsif (@alg_hist_rows || @alg_hist_most_recent_rows) {
      $alg_hist_output .= '<tbody id="algList">';
      my @sections = (
        {'rows' => \@alg_hist_rows,             'link' => $alg_hist_link, 'data_row' => $param_hash{'alg_hist_data_row'}},
        {'rows' => \@alg_hist_most_recent_rows, 'link' => $alg_hist_most_recent_link, 'warning' => 1, 'data_row' => $param_hash{'alg_hist_most_recent_data_row'}},
      );
      foreach my $section (@sections) {
        if (@{$section->{'rows'}}) {
          $alg_hist_output .=
            '<tr class="data_row' . $section->{'data_row'} . '"><td class="rowlabel"' . ($param_hash{'table_width'} ? ' width="' . $param_hash{'table_width'} . '"' : '') . '>' . "\n" . $section->{'link'} . "\n" . '</td>' . "\n" .
            '<td class="grid">';
          if ($section->{'warning'}) {
            $alg_hist_output .= '<span style="background-color:#FF6666;font-weight:bold;width:100%">' . $param_hash{'warning_message'} . '</span>';
          }
          $alg_hist_output .= join('&nbsp;| ', map {
            '<span class="' . $_->{'class'} . '" title="' . $_->{'title'} . '"><i>' . $_->{'name'} . '</i></span>' . $_->{'name_extra'} . $_->{'components'}
          } @{$section->{'rows'}});
          $alg_hist_output .= '</td></tr>';
        }
      }
      $alg_hist_output .= '</tbody>';
    }
    return $alg_hist_output;
  }
  return;
}

## Method: curr_drug
##
## Purpose: Print out current medications for the patient
##
## Parameters: None
##
## Returns: a <tr> with the current medications for the patient
##
## Notes: This prints an entire table row (<TR>...</TR>).  It is assumed that this
##        subroutine will be called between the printing of <TABLE> and </TABLE> tags.
##        If the object has a template, it will set parameters.
sub curr_drug {
  my $self = shift;
  return if ($self->{'org'}->{'gotmeds'} ne 'Y');
  my $tmpl = $self->{'template'};
  my @info;

	my %name_count;
	my @curr_meds;
  foreach my $FLDS (IBEX::Drug::patient_drug_details($self->{'ibex'}, $self->{'medrec'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), $self->{'site'}, 1)) {
    $FLDS->{'use_name'} = $FLDS->{'med_name'} || $FLDS->{'name'};
		$name_count{$FLDS->{'use_name'}}++;
		push @curr_meds, $FLDS;
	}
	foreach my $FLDS ( @curr_meds ) {
    my $h = {
      'ibex' => $self->{'ibex'},
      'name' => IBEX::Escape::html_escape(
			  $FLDS->{'use_name'} .
				( $name_count{$FLDS->{'use_name'}} > 1 ? $FLDS->{'doseform'} : '' ) .
				( $FLDS->{'alt_name'} =~ /\S/ ? " ($FLDS->{'alt_name'})" : '' ) ),
    };

    if ($self->{'style'} eq 'table') {
      $h->{'tr_class'} = "data_row0";
      $h->{'td_class'} = "grid";
      $h->{'name2'} = IBEX::Escape::html_escape($FLDS->{'dose'}) . ' ' . $FLDS->{'unit_text'};
      $h->{'name3'} = $FLDS->{'route_text'} . ' ' . $FLDS->{'sched_text'};
    } else {
      $h->{'class'} = 'grid';
    }

    my ( $entered_cmt, $cmt );
    if ( $FLDS->{'entered_name'} && $FLDS->{'entered_name'} ne $FLDS->{'name'} ) {
      $entered_cmt  =
          'Entered '
        . ( $FLDS->{'alg_drug_id'} ? 'brand' : $FLDS->{'cat'} ? 'category' : 'class' )
        . ': ' . $FLDS->{'entered_name'} . "\n";
      $cmt = $FLDS->{'cmt'};
    } else {
      ( $entered_cmt, $cmt ) = ( split / -- /, $FLDS->{'cmt'}, 2 ); # only split into 2 part
      $cmt = $FLDS->{'cmt'} unless ( $entered_cmt );
    }

    my ( $DOSE, $TITLE );
    if ($self->{'style'} eq 'row') {
      # table display has the dose/route/schedule in the table
      # do not duplicate them in the mouse-over
      $TITLE = IBEX::Escape::html_escape($FLDS->{'med_name'});
      if ( $FLDS->{'dose'} =~ /\S/ || $FLDS->{'unit'} =~ /\S/ ) {
        $TITLE .= "\n- Dose: " . IBEX::Escape::html_escape($FLDS->{'dose'} . ' ' . $FLDS->{'unit_text'});
      } else {
        # If no dose was entered, other items must be specified
        # to cause the drug name to be bolded.
        $DOSE = "\n- Dose: Unknown";
      }
      $TITLE .= "\n" . '- Route: ' . $FLDS->{'route_text'} if ($FLDS->{'route'} =~ /\S/);
      $TITLE .= "\n" . '- Schedule: ' . $FLDS->{'sched_text'} if ($FLDS->{'sched'} =~ /\S/);
    }
    $TITLE .= "\n" . '- Last Taken: ' . IBEX::Escape::html_escape($FLDS->{'taken'}) if ($FLDS->{'taken'} =~ /\S/);
    $TITLE .= "\n" . '- Comment: ' . IBEX::Escape::html_escape($cmt) if $cmt =~ /\S/;
    $TITLE .= "\n" . '- ' . IBEX::Escape::html_escape($entered_cmt) if $entered_cmt;
    if ($FLDS->{'drug'} eq IBEX::AlgMed::FREE_TEXT() && $FLDS->{'nonmed'} eq 'Y') {
      $TITLE .= "\n" . IBEX::AlgMed::NONMED_TEXT();
    }
    if ( $DOSE || $TITLE ) {
      $h->{'class'} = 'moderate_info2' if $TITLE =~ /\S/;
      $h->{'title'} =
          '  '
        . IBEX::Escape::html_escape($->{'use_name'} . ( $FLDS->{'alt_name'} =~ /\S/ ? " ($FLDS->{'alt_name'})" : '' ) )
        . $DOSE . $TITLE;
    }
    push @info, $h;
  }

  my $no_documented_meds_label = 'No recorded medications';
  my $meds_label = 'Current Medications (' . @info . ')';
  my $link_text;
  if ($self->{'style'} eq 'row') {
    $link_text = $meds_label;
    unless (@info) {
      push @info, {'name' => $no_documented_meds_label};
    }
  } else {
    $link_text = @info ? $meds_label : $no_documented_meds_label;
  }

  my ($curr_drug_link, $change_patient_perm);
  my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );
  if ( $grid->is_at_least_read( $grid->CHANGE_PATIENT ) ) {
    $change_patient_perm = 'Y';
    $curr_drug_link .= '<a href="ibex1s.ibx?p=' . $self->{ibex} . '&aorm=M" target="_top">' . $link_text . '</a>' . "\n";
  } else {
    $curr_drug_link = $link_text;
  }

  my %param_hash = (
    'current_meds_label'       => $meds_label,
    'no_documented_meds_label' => $no_documented_meds_label,
    'ibex'                     => $self->{'ibex'},
    'table_width'              => $self->{'table_width'},
    'change_patient'           => $change_patient_perm,
    'tbody_id'                 => 'currMedsList',
  );

  if (@info) {
    $param_hash{'curr_drug_data_row'} = $self->{'data_row'};
    $self->{'data_row'} = ($self->{'data_row'}) ? 0 : 1;
  }
  $param_hash{'curr_drug_table_style'} = 1 if ($self->{'style'} eq 'table');
  $param_hash{'curr_drug_info_rows'} = \@info;

  if ($self->{'template'}) {
    $tmpl->param(%param_hash);
  } else {
    my $curr_drug_output = '';

    if ($param_hash{curr_drug_table_style}) {
      $curr_drug_output .= '<td valign="top"><table class="grid" style="width:100%">';
      if (scalar(@{ $param_hash{curr_drug_info_rows} }) > 0) {
        $curr_drug_output .= '<tr class="grid_header">' . "\n" . '<th colspan="4">' . "\n" . $curr_drug_link . '</th>' . "\n" . '</tr>' . "\n";
      } else {
        $curr_drug_output .= '<tr class="grid">' . "\n" . '<td class="grid">' . "\n" . $curr_drug_link . "\n" . '</td>' . "\n" . '</tr>' . "\n";
      }

      $curr_drug_output .= qq[<tbody id="$param_hash{'tbody_id'}">];
      foreach my $row (@{$param_hash{'curr_drug_info_rows'}}) {
        my $td = '<td class="' . $row->{'td_class'} . '"';
        $curr_drug_output .=
          '<tr class="' . $row->{'tr_class'} . '">' . "\n" .
          $td . ' title="' . $row->{'title'} . '">' . "\n" .
          '<span class="' . $row->{'class'} . '">' . $row->{'name'} . '</span></td>' . "\n";
        foreach my $name ('name2', 'name3') {
          next unless $row->{$name};
          $curr_drug_output .= $td . '>' . $row->{$name} . '</td>' . "\n";
        }
        $curr_drug_output .= '</tr>' . "\n";
      }
      $curr_drug_output .= '</table>' . "\n" . '</td>' . "\n";
    } else {
      if (scalar(@{ $param_hash{'curr_drug_info_rows'} }) > 0) {
        $curr_drug_output .=
          '<tr class="data_row' . $param_hash{'curr_drug_data_row'} . '">' . "\n" .
          '<td class="rowlabel"'. ( ($param_hash{'table_width'}) ? ' width="' . $param_hash{'table_width'} . '"' : '' ) . '>' . "\n" .
          $curr_drug_link . '</td>' . "\n" . '<td class="grid">' . "\n";

        my $cnt = 0;
        foreach (@{$param_hash{'curr_drug_info_rows'} }) {
          $curr_drug_output .= '<span class="' . $_->{'class'} . '" title="' . $_->{'title'} . '">' . "\n";
          if ($_->{'href'}) {
            $curr_drug_output .= '<a href="' . $_->{'href'} . '">' . $_->{'name'} . '</a>';
          } else {
            $curr_drug_output .= $_->{'name'};
          }
          $cnt++;
          $curr_drug_output .= '&nbsp;|' . "\n" if ($cnt < scalar(@{$param_hash{'curr_drug_info_rows'}}));
          $curr_drug_output .= '</span>' . "\n";
        }
        $curr_drug_output .= '</td>' . "\n" . '</tr>' . "\n";
      }
    }
    return $curr_drug_output;
  }
}

## Method: curr_med_serv
##
## Purpose: Print out current medication services orders for the patient
##
## Parameters: None
##
## Returns: a <tr> with the current Med Svcs for the patient
##
## Notes: This prints an entire table row (<TR>...</TR>) when no .  It is assumed that this
##        subroutine will be called between the printing of <TABLE> and </TABLE> tags.
##        If the object has a template, it will set parameters.
sub curr_med_serv {
  my $self = shift;
  return if ($self->{'org'}->{'gotmeds'} ne 'Y');
  my $tmpl = $self->{'template'};

  my @info;
  for my $FLDS (sort { lc $a->{'name'} cmp lc $b->{'name'} } @{ $self->{'med_svc_info'} }) {
    my $h;
    my ($COMPONENTS, $TITLE);
    $_ = $1 if /^([^|]*)\|/;
    my $drug  = IBEX::Escape::html_escape($FLDS->{'name'});
    $h->{'name'} = $drug;
    my $dose  = ($FLDS->{'dosage'} !~ /\S/) ? '*' : $FLDS->{'dosage'};
    $h->{'dose'} = $dose;
    my $unit  = $FLDS->{'unit'};
    $h->{'unit'} = $unit;
    my $route = $FLDS->{'route'};
    my $given = $FLDS->{'given'};

    # TODO: Fully remove route_name, unit_name, etc., attributes from IBEX::AlgMed
    if ($self->{'style'} eq 'table') {
      $TITLE = "\nGiven: $given" if ($given =~ /\S/);
      $h->{'td1_label'} = $drug;
      $h->{'td2_label'} = $dose . ' ' . ($self->{'unit_name'}->{$unit} || $unit);
      $h->{'td3_label'} = $route;
    } else {
      if ($unit =~ /\S/) {
        $TITLE .= "\n" . '- Dose: ' . $dose . ' ' . ($self->{'unit_name'}->{$unit} || $unit);
      }
      $TITLE .= "\n" . '- Route: ' . $route if ($route =~ /\S/);
      if ($given =~ /\S/) {
        $h->{'given'} = 1;
        $TITLE .= "\n" . '- Given: ' . $given;
      }
      $h->{'label'} = $drug;
    }

		if ($FLDS->{'type'} eq 'I') {
      $h->{'not_bold'} = $drug if ($TITLE !~ /\S/);
			$h->{'type'} = $FLDS->{'type'};
			foreach (@{ $FLDS->{'components'} }) {
				$COMPONENTS .= "\n-- $_->{'name'} [$_->{'dose'} $_->{'unit'}]";
				if ( $_->{'type'} eq 'B') {
					$h->{'base_name'} = $_->{'name'};
					$h->{'base_dose'} = $_->{'dose'} . ' ' . $_->{'unit'};
				}
				else {
					push @{ $h->{'components_name'} }, $_->{'name'};
					push @{ $h->{'components_dose'} }, $_->{'dose'} . ' ' . $_->{'unit'};
				}
			}
			push @{ $h->{'components_dose'} }, '';
			$TITLE = "  $drug$COMPONENTS$TITLE" if ($TITLE =~ /\S/ || $COMPONENTS =~ /\S/);
		}
    elsif ($FLDS->{'components'} && scalar @{ $FLDS->{'components'} } > 1) { # combo medication - Add the component info to the title
      $h->{'not_bold'} = $drug if ($TITLE !~ /\S/);
			$h->{'type'} = $FLDS->{'type'};
			foreach (@{ $FLDS->{'components'} }) {
				$COMPONENTS .= "\n-- $_->{'name'} [$_->{'dose'} $_->{'unit'}]";
			}
			$TITLE = "  $drug$COMPONENTS$TITLE" if ($TITLE =~ /\S/ || $COMPONENTS =~ /\S/);
		}
		$h->{'title'} = $TITLE;
    push(@info, $h);
  }

  my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );
  my %param_hash = (
    'ibex'           => $self->{'ibex'},
    'can_order'      => $grid->is_write( $grid->MEDICATION_SVC ),
    'med_serv_label' => 'Medication Services',
  );
  if (@{ $self->{'med_svc_info'} }) {
    $param_hash{'curr_med_serv_data_row'} = $self->{'data_row'};
    $self->{'data_row'} = (($self->{'data_row'}) ? 0 : 1);
    $param_hash{'curr_med_serv_msg'} = ($self->{'show_given'} ? MEDS_GIVEN : MEDS_ORDERED) . ' (' . @info . ')';
  } else {
    $param_hash{'curr_med_serv_msg'} = $self->{'show_given'} ? NO_MEDS_GIVEN : NO_MEDS_ORDERED;
  }
  $param_hash{'curr_med_serv_table_style'} = 1  if ($self->{'style'} eq 'table');

  if ($self->{'style'} eq 'row') {
    $param_hash{'med_serv_label'} = ($self->{'show_given'} ? MEDS_GIVEN : MEDS_ORDERED) . ' (' . @info . ')';
    push @info, {'label' => $self->{'show_given'} ? NO_MEDS_GIVEN : NO_MEDS_ORDERED} unless @info;
  }

  $param_hash{'curr_med_serv_info_rows'} = \@info;
  $param_hash{'tbody_id'} = 'medSvcList';

  if ($self->{'template'}) {
    $tmpl->param(%param_hash);
  } else {
    my $curr_med_serv_output = '';

    if ($param_hash{'curr_med_serv_table_style'}) {
      $curr_med_serv_output .= '<td valign="top"><table class="grid" style="width:100%">';
      my $link_text = $param_hash{'curr_med_serv_msg'};
      if ($param_hash{'can_order'}) {
        $link_text = '<a href="ibex4p.ibx?p=' . $param_hash{'ibex'} . '&aorm=A" target="_top">' . $link_text . '</a>';
      }
      if (scalar(@{ $param_hash{'curr_med_serv_info_rows'} }) > 0) {
        $curr_med_serv_output .= '<tr class="grid_header"><th colspan="3">'
                              .  $link_text . "</th></tr>\n"
                              .  qq[<tbody id="$param_hash{'tbody_id'}">];

				my $row = 0;
        foreach (@{ $param_hash{'curr_med_serv_info_rows'} }) {
          $curr_med_serv_output .= '<tr class="data_row' . $row . '"><td class="grid" title="' . $_->{'title'} . '">';
					$row = $row ? 0 : 1;
          my $label = $_->{'td1_label'};
					if ( $_->{'type'} eq 'I') {
					  $label = ( $_->{'title'} ? '<span class="moderate_info2">' . $label . '</span>' : '<i>' . $label . '</i>' ) . '<br>&nbsp;&nbsp;';
						if ($_->{'components_name'} && @{ $_->{'components_name'} }) { # if additive(s)
							$label .= join('<br/>&nbsp;&nbsp;and ', reverse @{ $_->{'components_name'} }); # Handle multiple additives (not yet implemented)
							$label .= '<br>&nbsp;&nbsp;- in - ';
						}
						$label .= $_->{'base_name'};
						$_->{'td2_label'} = join('<br/>' , reverse(@{ $_->{'components_dose'} }), $_->{'dose'} . ' ' . $_->{'unit'} );
					}
          elsif ($_->{'title'}) {
            unless($_->{'not_bold'}) {
              $label = '<span class="moderate_info2">' . $label . '</span>';
            }
          }
          $curr_med_serv_output .= $label;
          $curr_med_serv_output .= '</td><td class="grid">' . $_->{'td2_label'} . '</td><td class="grid">' . $_->{'td3_label'} . '</td></tr>';
        }
        $curr_med_serv_output .= '</tbody>';
      } else {
        $curr_med_serv_output .= '<tr class="grid"><td class="grid">';
        $curr_med_serv_output .= $link_text . "</td></tr>\n";
      }
      $curr_med_serv_output .= '</table></td>';
    } else {
      if (scalar(@{ $param_hash{'curr_med_serv_info_rows'} }) > 0) {
        $curr_med_serv_output .= '<tr class="data_row' . $param_hash{'curr_med_serv_data_row'} . '">' . "\n" . '<td class="rowlabel" width="130">' . "\n";
        my $link_text = $param_hash{'med_serv_label'};
        if ($param_hash{'can_order'}) {
          $link_text = '<a href="ibex4p.ibx?p=' . $param_hash{'ibex'} . '&aorm=A" target="_top">' . $link_text . '</a>';
        }
        $curr_med_serv_output .= $link_text . '</td>' . "\n" . '<td class="grid">' . "\n";
        my $cnt = 0;
        foreach (@{ $param_hash{'curr_med_serv_info_rows'} }) {
          $curr_med_serv_output .= '<span class="' . (($_->{'given'}) ? 'moderate_info2' : 'grid') . ' title="' . $_->{'title'} . '">' . $_->{'label'} . '</span>' . "\n";
          $cnt++;
          $curr_med_serv_output .= '&nbsp;| ' . "\n"
            if ($cnt < scalar(@{ $param_hash{'curr_med_serv_info_rows'} }));
        }
        $curr_med_serv_output .= '</td>' . "\n" . '</tr>' . "\n";
      }
    }
    return $curr_med_serv_output;
  }
  return;
}

## Method: curr_rx
##
## Purpose: Print out current prescriptions for the patient
##
## Parameters: None
##
## Returns: a <tr> with the current prescriptions for the patient
##
## Notes: This prints an entire table row (<TR>...</TR>) when no .  It is assumed that this
##        subroutine will be called between the printing of <TABLE> and </TABLE> tags.
##        If the object has a template, it will set parameters.
sub curr_rx {
  my $self = shift;
  return if ($self->{'org'}->{'gotrx'} ne 'Y');
  my $tmpl = $self->{'template'};
  my (@info, @CURRRX);

  my $sql = "SELECT name,dose,unit,schedule FROM rx WHERE ibex='$self->{ibex}' AND site=$self->{site} AND status='A' ORDER BY name";
  while (my $rx = $self->{'db'}->select_rows($sql)) {
    my $h;
    my @sa = split(' : ', $rx->{'name'});
    my $cnt = ($rx->{'dose'} !~ /\S/) ? '*' : $rx->{'dose'};
    if ($self->{'style'} eq 'table') {
      $h = { 'td1_label' => $sa[0],
             'td2_label' => $cnt . ' x ' . ($self->{'unit_name'}->{ $rx->{'unit'} } || $sa[2]),
             'td3_label' => ($self->{'route_name'}->{ $sa[3] } || $sa[3]) . ' ' . ($self->{'sched_name'}->{ $rx->{'schedule'} } || $rx->{'schedule'})
      };
    } else {
      my @TITLE;
      push @TITLE, '- Dose: ' . $cnt . ' x ' . ($self->{'unit_name'}->{ $rx->{'unit'} } || $sa[2]);
      push @TITLE, '- Route: ' . ($self->{'route_name'}->{ $sa[3] } || $sa[3])
        if ($sa[3] =~ /\S/);
      push @TITLE, '- Schedule: ' . ($self->{'sched_name'}->{ $rx->{'schedule'} } || $rx->{'schedule'})
        if ($rx->{'schedule'} =~ /\S/);
      if (@TITLE) {
        unshift @TITLE, '  ' . $sa[0];
        $h->{'title'} = join("\n", @TITLE);
      }
      $h->{'label'} = $sa[0];
    }
    push(@info, $h);
  }

  my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );
  my %param_hash = (
    'prescriptions' => $grid->is_write( $grid->PRESCRIPTIONS ),
    'ibex' => $self->{'ibex'},
    'no_documented_rx_label' => 'No recorded prescriptions',
    'pulsecheck_rx_label'    => 'PulseCheck Rx (' . @info . ')',
    'tbody_id'               => 'rxList',
  );
  if ($self->{'style'} eq 'row') {
    push @info, {'label' => $param_hash{'no_documented_rx_label'}} unless @info;
  }

  $param_hash{'curr_rx_table_style'} = 1  if ($self->{'style'} eq 'table');
  $param_hash{'curr_rx_data_row'} = $self->{'data_row'};
  $self->{'data_row'} = (($self->{'data_row'}) ? 0 : 1)  if (@CURRRX);
  $param_hash{'curr_rx_info_rows'} = \@info;
  if ($self->{'template'}) {
    $tmpl->param(%param_hash);
  } else {
    my $curr_rx_output = '';

    if ($param_hash{curr_rx_table_style}) {
      $curr_rx_output .= '<td valign="top">' . "\n" . '<table class="grid">' . "\n";
      if (scalar(@{ $param_hash{curr_rx_info_rows} }) > 0) {
        $curr_rx_output .= '<tr class="grid_header">' . "\n" . '<th colspan="3">' . "\n";
        my $link_text = $param_hash{'pulsecheck_rx_label'};
        if ($param_hash{'prescriptions'}) {
          $link_text = '<a href="ibex07.ibx?p=' . $param_hash{'ibex'} . '" target="_top">' . $link_text . '</a>';
        }
        $curr_rx_output .= $link_text . "</th></tr>\n";
        $curr_rx_output .= qq[<tbody id="$param_hash{'tbody_id'}">];
        foreach (@{ $param_hash{curr_rx_info_rows} }) {
          $curr_rx_output .=
            '<tr class="data_row0">' . "\n" . '<td class="grid">' . $_->{td1_label} . '</td>' . "\n" . '<td class="grid">' . $_->{td2_label} . '</td>' . "\n" . '<td class="grid">' . $_->{td3_label} . '</td>' . "\n" . '</tr>' . "\n";
        }
        $curr_rx_output .= '</tbody>';
      } else {
        $curr_rx_output .= '<tr class="grid">' . "\n" . '<td class="grid">' . "\n";
        my $link_text = $param_hash{'no_documented_rx_label'};
        if ($param_hash{'prescriptions'}) {
          $link_text = '<a href="ibex07.ibx?p=' . $param_hash{'ibex'} . '" target="_top">' . $link_text . '</a>';
        }
        $curr_rx_output .= $link_text . "</td></tr>\n";
      }
      $curr_rx_output .= "</table></td>\n";
    } else {
      if (scalar(@{ $param_hash{curr_rx_info_rows} }) > 0) {
        $curr_rx_output .= '<tr class="data_row' . $param_hash{curr_rx_data_row} . '">' . "\n" . '<td class="rowlabel" width="130">' . "\n";
        my $link_text = $param_hash{'pulsecheck_rx_label'};
        if ($param_hash{'prescriptions'}) {
          $link_text = '<a href="ibex07.ibx?p=' . $param_hash{'ibex'} . '" target="_top">' . $link_text . '</a>';
        }
        $curr_rx_output .= $link_text . '</td>' . "\n" . '<td class="grid">' . "\n";
        my $cnt = 0;
        foreach (@{ $param_hash{curr_rx_info_rows} }) {
          if ($_->{title}) {
            $curr_rx_output .= '<span class="moderate_info2" title="' . $_->{title} . '">' . $_->{label} . '</span>';
          } else {
            $curr_rx_output .= $_->{label};
          }
          $cnt++;
          $curr_rx_output .= '&nbsp;|' . "\n"
            if ($cnt < scalar(@{ $param_hash{curr_rx_info_rows} }));
        }
        $curr_rx_output .= '</td>' . "\n" . '</tr>' . "\n";
      }
    }
    return $curr_rx_output;
  }
  return;
}

## Method: free_text_alerts
##
## Purpose: Output the warning to the user to check the Free Text Allergies/Meds that have been entered
##
## Parameters: 0 - a hash ref with colspan
##
## Returns: a <tr> with the free text alerts for the patient
##
## Notes: This prints an entire table row (<TR>...</TR>).  It is assumed that this
##        subroutine will be called between the printing of <TABLE> and </TABLE> tags.
##        If the object has a template, it will set parameters.
sub free_text_alerts {
  my $self  = shift;
  my $parms = shift;

  return if ($self->{'org'}->{'gotmeds'} ne 'Y' && $self->{'org'}->{'gotrx'} ne 'Y');

  my $tmpl   = $self->{'template'};
  my @ft_algs = IBEX::Drug::patient_freetext_entries($self->{'ibex'}, $self->{'medrec'}, IBEX::AlgMed::ALLERGIES(), $self->{'site'});
  my @ft_meds = IBEX::Drug::patient_freetext_entries($self->{'ibex'}, $self->{'medrec'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), $self->{'site'});
  return '' unless (@ft_algs || @ft_meds);

  my %param_hash = ('free_text_review' => 'Please Review');
  if (@ft_algs) {
    $param_hash{'ft_algs_label'} = 'This patient has the following free text Allergy entries';
    foreach(@ft_algs) {
      $_ = IBEX::Escape::html_escape($_);
    }
    $param_hash{'ft_algs'} = join('&nbsp;| ', @ft_algs);
  }
  if (@ft_meds) {
    $param_hash{'ft_meds_label'} = 'This patient has the following free text Medication entries';
    foreach(@ft_meds) {
      $_ = IBEX::Escape::html_escape($_);
    }
    $param_hash{'ft_meds'} = join('&nbsp;| ', @ft_meds);
  }
  if ($tmpl) {
    $tmpl->param(%param_hash);
  } else {
    my $free_text_alerts = '<tr class="grid">' . "\n" . '<td colspan=' . (($parms->{colspan}) ? $parms->{colspan} : 2) . ' style="background-color: #FF6666;">' . "\n";
    foreach my $type ('algs', 'meds') {
      next unless $param_hash{'ft_' . $type};
      $free_text_alerts .= '<b>' . $param_hash{'ft_' . $type . '_label'} . '</b>:<BR>' . "\n" . '<div style="padding-left:14px">' . $param_hash{'ft_' . $type} . '</div>' . "\n";
    }
    $free_text_alerts .= '<b>' . $param_hash{'free_text_review'} . '</b>' . "\n" . '</td>' . "\n" . '</tr>' . "\n";
    return $free_text_alerts;
  }
  return;
}

## Method: get_allergy_list
##
## Purpose: Get the list of patient allergies
##
## Parameters: None
##
## Returns: an array ref of patient allergies
sub get_allergy_list {
  my $self = shift;

  unless ($self->{'alg_hist_rows'} || $self->{'alg_hist_most_recent_rows'}) {
    $self->alg_hist();
  }

  return [@{$self->{'alg_hist_rows'}}, @{$self->{'alg_hist_most_recent_rows'}}];
}

## Method: hie_confirmation
##
## Purpose: Inform the user if there is unconfirmed hie/ccd information
##
## Parameters: None
##
## Returns: a <tr> string to inform the user of any unconfirmed hie info
sub hie_confirmation {
  my $self = shift;
  my $hie_output;

  if ($self->{'org'}->{'gothie'} eq 'Y' && $self->{'pat'}->{'ccd_confirmation'}) {
    require IBEX::Patient;
    my @all_links = (
      {'flag' => IBEX::Patient::CCD_ALLERGY(),
       'href' => qq[<a target="_top" href="ibex1s.ibx?p=$self->{'ibex'}&aorm=A">],
       'title' => 'Allergy Data Not Confirmed',
       'perm' => IBEX::Permission::ALLERGIES(),
      },
      {'flag' => IBEX::Patient::CCD_MEDICATION(),
       'href' => qq[<a target="_top" href="ibex1s.ibx?p=$self->{'ibex'}&aorm=M">],
       'title' => 'Current Medication Data Not Confirmed',
       'perm' => IBEX::Permission::CHANGE_PATIENT(),
      },
      {'flag' => IBEX::Patient::CCD_PROBLEM_LIST(),
       'href' => qq[<a target="_top" href="ibex7e.ibx?p=$self->{'ibex'}">],
       'title' => 'Problem List Data Not Viewed',
       'perm' => IBEX::Permission::PROBLEM_LIST(),
      },
      {'flag' => IBEX::Patient::CCD_EXTERNAL(),
       'href' => qq[<a target="_top" href="ibex7u.ibx?p=$self->{'ibex'}">],
       'title' => 'External Data Not Viewed',
       'perm' => IBEX::Permission::ORDERS(),
      },
    );
    my @links;
    my $grid = IBEX::Permission->new( $self->{'drs'}->{'grid'} );
    foreach(@all_links) {
      if ($self->{'pat'}->{'ccd_confirmation'} =~ /$_->{'flag'}/) {
        if ( $grid->is_at_least_read( $_->{'perm'} ) ) {
          push(@links, $_->{'href'} . $_->{'title'} . '</a>');
        } else {
          push(@links, $_->{'title'});
        }
      }
    }
    if (@links) {
      my $link_info = '&nbsp;<IMG SRC="rmi/images/ext_info.gif" class="icon">&nbsp;</TD><TD>' . join('<BR>', @links) . '&nbsp;';
      if ($self->{'style'} eq 'table') {
        $hie_output = '<tr class="grid">' . qq[<td colspan="$self->{'table_width'}" align="center">] . '<table class="grid"><tr class="grid"><td class"datarow0">' . $link_info . '</td></tr></table></td></tr>';
      }
      else {
        $hie_output = '<tr class="grid"><td colspan=2 class="datarow0" align=right><TABLE align=center><TR><TD>' . $link_info . '</TD></TR></TABLE></td></tr>';
      }
    }
  }
  return $hie_output;
}

## Method: no_medrec
##
## Purpose: Generate and return the message stating that a patient does not have a
##          medical record number, and thus the user may not be viewing all of the
##          entered allergies and medications for this patient.
##
## Parameters: None
##
## Returns: If the object is not using a template, a <table> string about the patient not having a medrec
##
## Notes: Sets template parameters if the object has one
sub no_medrec {
  my $self = shift;
  return if $self->{'org'}->{'gotmeds'} ne 'Y' && $self->{'org'}->{'gotrx'} ne 'Y';

  my $tmpl = $self->{'template'};
  my %param_hash = (
    'no_medrec'            => 1,
    'no_medrec_note_label' => 'NOTE',
    'medrec_label'         => 'Medical Record Number',
    'no_medrec_msg_start'  => 'You may not be viewing all entered allergies and medications for this patient because no',
    'no_medrec_msg_end'    => 'is assigned. The patient needs a Medical Record Number before you can view all allergy and medication entries.'
  );
  if ($tmpl) {
    $tmpl->param(%param_hash);
  } else {
    return '<table width="90%">' . "\n" . '<tr>' . "\n" . '<td>' . "\n" . '<span class="required_field">' . "\n" . '<span class="larger">' . $param_hash{'no_medrec_note_label'} . ': </span>' . "\n" . $param_hash{'no_medrec_msg_start'} .
      "\n" . '<span class="strong_info">' . $param_hash{'medrec_label'} . '</span>' . "\n" . $param_hash{'no_medrec_msg_end'} . "\n" . '</span>' . "\n" . '</td>' . "\n" . '</tr>' . "\n" . '</table>' . "\n";
  }
  return;
}

1;
