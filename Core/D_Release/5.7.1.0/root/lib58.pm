# Class to work with the presenting LYNX problem list

package IBEX::LYNX::PROBLEM;

use strict;
use Data::Dumper;
use JSON;
use IBEX::DB;
use IBEX::AUTH;
use IBEX::HTML::TEMPLATE;
use IBEX::Patient;
use IBEX::OrgOptions;

our %description_cache = ();

1;

# Gender (birth sex etc) may be confusing in how it is handled here.
# Note that $self->{gender} contains the PulseCheck gender code
# (as loaded from idx table via IBEX::Patient), which is sent
# by the get_picker method to ibex2q (which matches the code against
# the value in the pat/hst table).
# The options passed to get_tree however must contain the LYNX gender
# code.

# New instance
#
# Parameters:
#   1: Database handle (will be recreated if not from IBEX::DB)
#   2: Optional hash reference of arguments
#      'gender':    Patient's gender      (used for filtering)
#      'days_old':  Patient's age in days (used for filtering)
#      'ibex':      Patient's ibex number
sub new {
  my ($class, $db, $args) = @_;

  $db = IBEX::DB->create() if (ref($db) ne 'IBEX::DB');
  my $self = {
    db           => ($db or return undef),
    leaf_cache   => {},
    problem_hash => {},
    lost         => []
  };
  $class = ref($class) || $class;

  bless($self, $class);

  $self->{'gender'} = $args->{'gender'} if ($args->{'gender'} =~ /\S/);
  if ($args->{'days_old'} > 0) {
    $self->{'days_old'} = int($args->{'days_old'}) || 1;
  }
  $self->{'ibex'} = $args->{'ibex'} if ($args->{'ibex'} !~ /\D/);
  $self->{'override_gender'} = $db->select_row("SELECT substring(opts,94,1) AS gender_map FROM org WHERE site=?", $IBEX::AUTH::USER_SITE)->{'gender_map'};

  $self;
}

# Generate the presenting problems tree/list data structure
#
# Parameters:
#   1: Optional hash reference of arguments
#      'filter':   Used to filter out presenting problems with descriptions
#                  that do not match this text
#      'gender':   Used to filter out presenting problems with gender
#                  requirements that do not match this gender.  Not
#                  required if 'gender' was specified at instantiation
#      'days_old': Used to filter out presenting problems where the patient's
#                  age (in days) does not fall within the range specified by
#                  min_days and max_days values pulled from lynx_problem table
sub get_tree {
  my ($self, $opts_ref) = @_;
  my (@criteria, $filter_criteria, $cur_sel_criteria);
  $self->{'problem_hash'} = {};

  # Reset filter in case a filter was not specified
  $self->{'filter'} = '';
  if ($opts_ref->{'filter'} =~ /\S/) {
    my $filter_text = $opts_ref->{'filter'};
    $self->{'filter'} = qr/\Q$filter_text/i;
  }

  # Set gender criteria
  # Override unknown/other gender with male/female based on Lynx gender mapping
  # site setting
  if ($self->{'gender'} =~ /\S/) {
    if (IBEX::Patient::is_other($self->{'gender'}) || IBEX::Patient::is_unknown($self->{'gender'})) {
      $opts_ref->{'gender'} = $self->{'override_gender'};
    } elsif (IBEX::Patient::is_female($self->{'gender'})) {
      $opts_ref->{'gender'} = IBEX::OrgOptions::LYNX_FEMALE;
    } elsif (IBEX::Patient::is_male($self->{'gender'})) {
      $opts_ref->{'gender'} = IBEX::OrgOptions::LYNX_MALE;
    }
  }

  if ($opts_ref->{'gender'} eq IBEX::OrgOptions::LYNX_MALE()) {
    push(@criteria, "(male = -1)");
  } elsif ($opts_ref->{'gender'} eq IBEX::OrgOptions::LYNX_FEMALE()) {
    push(@criteria, "(female = -1)");
  }

  # Set days old age criteria
  if ($opts_ref->{'days_old'} =~ /\S/) {
    $opts_ref->{'days_old'} = int($opts_ref->{'days_old'}) || 1;
  } elsif ($self->{'days_old'} =~ /\S/) {
    $opts_ref->{'days_old'} = $self->{'days_old'};
  }

  if ($opts_ref->{'days_old'} =~ /\S/ &&
      $opts_ref->{'days_old'} !~ /\D/) {
    push(@criteria, "(" . $opts_ref->{'days_old'} . " >= min_days AND " . $opts_ref->{'days_old'} . " <= max_days)");
  }

  if (@criteria) {
    $filter_criteria = "AND (" . join(" AND ", @criteria) . ")"
  }

  # When provided with an ibex number (Patient Data, E/Point screen), we have
  # to allow this query to return inactive presenting problems if the patient
  # already has an inactive presenting problem chosen for them.  Users are
  # prevented from adding inactive presenting problems to new patients.
  if ($self->{'ibex'}) {
    $cur_sel_criteria = " OR problem_id IN (" . $self->get_selected() . ")";
  }

  # Build the tree
  my $sql = "SELECT problem_id,parent_id,status,clinical_suggestion,
    levelone_id,title,description,vl_maximum FROM lynx_problem WHERE
      (status='A'$cur_sel_criteria)
      $filter_criteria ORDER BY parent_id";
  while (my $row = $self->{'db'}->select_rows($sql)) {
    $self->_process_row($row);
  }

  # Attach any lost children to the list
  my $stop = @{ $self->{'lost'} };
  for my $alost (0 .. $stop - 1) {
    my $row = shift(@{ $self->{'lost'} });
    $row->{'lost'} = 1;
    $self->_process_row($row, 1);
  }

  $self->{'problem_hash'}->{'0'}->{'filter'} = $opts_ref->{'filter'} || '';
  return $self->_sort_presenting_problems();
}

# Sort the presenting problem list by category name
#
# Parameters: None
#
# Returns: sorted problem list hash
sub _sort_presenting_problems {
  my $self = shift;
  my @sorted;

  # Need to keep a copy of the filter b/c this is an invalid entry for sorting
  my $unsorted = $self->{'problem_hash'};
  my $filter = $unsorted->{'0'}; 
  delete $unsorted->{'0'};


  # Sort the presenting problems by category name (key: _t)
  for my $problem (sort {$a->{'_t'} cmp $b->{'_t'}} values %{$unsorted}) {
    push (@sorted, $problem);
  }

  push(@sorted, $filter);

  return \@sorted;

}

# Get a dump of the tree
#
# Parameters:
#   1: Optional hash reference of arguments.  Same keys as those specified for
#      get_tree subroutine, with the addition of:
#      'json': Include to dump tree in JSON form, instead of standard
#              Data::Dumper form.
sub get_tree_dump {

  my ($self, $opts_ref) = @_;

  if ($opts_ref->{'json'}) {
    my $json = new JSON;
    return $json->encode($self->get_tree($opts_ref));
  } else {
    return Dumper($self->get_tree($opts_ref));
  }
}

# "Internal" subroutines to build the desired tree
sub _process_row {
  my ($self, $row, $recurse) = @_;

  if ($row->{'problem_id'} != $row->{'levelone_id'}) {
    my $check = $self->_find_branch($row->{'levelone_id'}, $self->{'problem_hash'}, $recurse);
    if ($check) {

      # Skip this row if the user is filtering and their filter does not
      # match, OR if the row does not have a maximum visit level value
      # (which means it's a category row)
      if (($self->{'filter'} =~ /\S/ && $row->{'description'} !~ $self->{'filter'}) ||
          int($row->{'vl_maximum'}) < 1) {
        return;
      }
      $check->{ $row->{'problem_id'} } = $self->_make_child($row);
    } else {
      push(@{ $self->{'lost'} }, $row);
    }
  } else {
    $self->{'problem_hash'}->{ $row->{'problem_id'} } = $self->_make_child($row);
  }
}

sub _find_branch {
  my ($self, $id, $branch, $recurse) = @_;

  my $cache_lookup = $self->{'leaf_cache'}->{$id};
  if ($cache_lookup) {
    return $recurse ? $cache_lookup : $cache_lookup->{'c'};
  }

  my @k = keys(%$branch);
  if (grep { $_ == $id } @k) {
    return $recurse ? $branch->{$id} : $branch->{$id}->{'c'};
  }
  foreach my $level (@k) {
    my $check = $self->_find_branch($id, $branch->{$level}->{'c'}, ++$recurse);
    return $check->{'c'} if ($check);
  }
  return undef;
}

# Key meanings:
#    p: Problem id
#   _t: Title/Description
#    c: Child nodes
#    s: Status (active/inactive)
sub _make_child {
  my ($self, $row) = @_;
  my $ref = {
    'p'  => $row->{'problem_id'},
    '_t' => $row->{'description'} !~ /\S/ ? $row->{'title'} : $row->{'description'},
    'c' => {},
    's' => $row->{'status'},
    't' => $row->{'clinical_suggestion'},
  };
  $self->{'leaf_cache'}->{ $row->{'problem_id'} } = $ref;
  $ref;
}

# Returns a list of the selected problems for a patient.  If requesting an
# array, a 5-element array of hashes is returned, with each element having
# an 'id' key that contains the problem_id, and a 'description' key that
# contains the description.  If requesting a string, a comma-delimited list
# of quoted ids is returned.
#
# This _always_ returns 5 elements.
#
# Parameters:
#   0: Patient ibex number
sub get_selected {
  my ($self, $ibex) = @_;
  $ibex = $self->{'ibex'} unless $ibex;
  my $table = $self->_get_table();
  my $res = $self->{'db'}->select_row(
    "SELECT ibex,present_prob_1,
            present_prob_2,present_prob_3,
            present_prob_4,present_prob_5
     FROM $table
     WHERE site=? AND ibex=?", $IBEX::AUTH::USER_SITE, $self->{'ibex'});

  my @selected = map { 'id' => ($_ || '') }, @{$res}{'present_prob_1','present_prob_2','present_prob_3','present_prob_4','present_prob_5'};

  # Only take the time to look up descriptions if they're desired
  if (wantarray) {
    map { $_->{'description'} = $self->_get_description($_->{'id'}) } @selected;
    return @selected;
  } else {
    return join(",", map { "'$_->{id}'" } @selected);
  }
}

# "Internal" subroutine to return the description for a problem_id.
# Caches lookups.
#
# Parameters:
#   0: problem_id (int)
sub _get_description {
  my ($self, $problem_id) = @_;
  return unless $problem_id;
  unless ($description_cache{$problem_id}) {
    my $description = $self->{'db'}->select_row(
      "SELECT description FROM
      lynx_problem WHERE problem_id=?", $problem_id
    )->{'description'};
    $description_cache{$problem_id} = $description;
  }
  return $description_cache{$problem_id};
}

# Updates pat/hst table presenting problem entries, and writes changes to the
# patient's chart.
#
# Parameters:
#   1: Hash reference of arguments.
#      'write_to_chart': Include to make save action write an entry into the
#                        Presenting Problems section of the chart.  If not
#                        included, changes write to Admin as an "Administrative
#                        change to Presenting Problem."  Yes, I realize that
#                        this option is misleading because it writes to the
#                        chart either way, but originally it was not supposed
#                        to the chart, and create a trx entry instead
#      'problems': Pointer to an array ref containing the list of presenting
#                  problems to save
sub save_problems {
  my $self     = shift;
  my $opts_ref = shift;
  if (ref($opts_ref->{'problems'}) ne ref []) {
    die("Bad params for " . __PACKAGE__ . "::save_problems");
  }
  my @problem_ids = @{ $opts_ref->{'problems'} }[ 0 .. 4 ];
  my $table       = $self->_get_table();
  @problem_ids = grep { /\S/ && $_ > 0 } @problem_ids;

  # Do not do anything unless the list of presenting problems has changed.
  # Changes in order do not count as a change that will write to the chart.
  # Only additions to/removals from the list count.
  my @current_problems =
    grep { $_->{'id'} =~ /\S/ && $_->{'id'} > 0 } $self->get_selected();

  # Obviously if lists are different sizes, presenting problems have changed
  my $problems_changed = (scalar(@current_problems) != scalar(@problem_ids));

  # Even if the lists are the same size, we still need to verify that their
  # content matches.  Create temporary sorted versions of the lists and make
  # sure that each position's content matches across lists.
  unless ($problems_changed) {
    my @temp_current_problems = sort { $a->{'id'} <=> $b->{'id'} } @current_problems;
    my @temp_problem_ids = sort { $a <=> $b } @problem_ids;
    for (0 .. @temp_current_problems) {
      if ($temp_current_problems[$_]->{'id'} != $temp_problem_ids[$_]) {
        $problems_changed = 1;
        last;
      }
    }
  }

  # Update the chart and presenting problem DB entries if necessary
  if ($problems_changed) {
    require IBEX::EMR;
    require IBEX::EMR::Line;
    require IBEX::EMR::Line::DataSegment;
    require IBEX::Time;
    require 'lib34.ibx';
    
    my $EMR = IBEX::EMR->new($IBEX::AUTH::USER_SITE, $self->{'ibex'});
    my $nct = '221';

    # Inactivate old entry - only for "Presenting Problem" section writes
    my @inactive;
    if ($opts_ref->{'write_to_chart'}) {
      foreach(@{$EMR->get_active_emr_lines($nct)}) {
        push(@inactive, $_->{'line_number'});
      }
    }

    my $description_string;

    # Write to "Presenting Problem" section
    if ($opts_ref->{'write_to_chart'}) {
      $description_string = 'Presenting problems: '
        . (
         @problem_ids ?
           join(", ", map { $self->_get_description($_) } @problem_ids) :
           'None'
        );

    # Write to Admin->Administrative Change section
    } else {
      my (@added, @removed);
      foreach my $current_prob (@current_problems) {
        if (!grep { $_ eq $current_prob->{'id'} } @problem_ids) {
          push(@removed, $current_prob->{'id'});
        }
      }
      @removed =
        grep { $self->_get_description($_) =~ /\S/ } @removed;

      foreach my $new_id (@problem_ids) {
        if (!grep { $_->{'id'} eq $new_id } @current_problems) {
          push(@added, $new_id);
        }
      }
      @added = grep { $self->_get_description($_) =~ /\S/ } @added;

      my @string_parts;
      if (@added) {
        push(@string_parts, 'Presenting problem' . ((@added > 1 ? 's' : '') . ' added: ' . join(", ", map { $self->_get_description($_) } @added)));
      }
      if (@removed) {
        push(@string_parts, 'Presenting problem' . ((@removed > 1 ? 's' : '') . ' removed: ' . join(", ", map { $self->_get_description($_) } @removed)));
      }
      $description_string = join('. ', @string_parts);
    }

    my $timestamp = IBEX::Time::timestamp();
    my $data = IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
      'value' => $description_string,
    });
    my $new_entry = IBEX::EMR::Line->new({
      'sys_time'  => $timestamp,
      'user'      => $IBEX::AUTH::USER,
      'user_time' => $timestamp,
      'nct'       => $nct,
      'section'   => 'PRESENTING PROBLEM',
      'data'      => $data,
    });
    unless ($opts_ref->{'write_to_chart'}) {
      $new_entry->nct('222');
      $new_entry->section('ADMIN');
      $new_entry->part('ADMINISTRATIVE CHANGE');
    }
   
    my $org = $IBEX::AUTH::MasterPage->org()->get_all_fields();
    IBEX::CHART::on_chart_write($self->{'db'}, $self->{'ibex'}, $IBEX::AUTH::USER, $IBEX::AUTH::USER_SITE, $org);
    
    $EMR->write_lines(@inactive, $new_entry);

    # Store the new presenting problems
    my @cols = qw(present_prob_1 present_prob_2 present_prob_3 present_prob_4 present_prob_5);
    $problem_ids[$_] ||= 0 foreach(0..4);
    my $sql = "UPDATE $table SET " . join(',', map { "$_=?" } @cols) . ' WHERE site=? AND ibex=?';
    $self->{'db'}->execute($sql, @problem_ids, $IBEX::AUTH::USER_SITE, $self->{'ibex'});
  }
}

# "Internal" subroutine that returns the table name that should be updated for
# the given ibex number, pat or hst.
#
# Parameters:
#   0: Patient ibex number
sub _get_table {
  my ($self, $ibex) = @_;
  $ibex = $self->{'ibex'} unless $ibex;
  return ($self->{'db'}->select_row("SELECT ibex FROM pat WHERE site=$IBEX::AUTH::USER_SITE AND ibex='$ibex'")->{'ibex'} =~ /\S/) ? 'pat' : 'hst';
}

# Returns the rendered content for a Problemator for a patient.
#
# Parameters:
#   1: Popup mode: true if this Problemator is opening in its own popup.
#      False if being loaded inline in another screen.
sub get_picker {
  my $self         = shift;
  my $popup_mode   = shift;
  my $no_refocus   = shift;
  my @selected_ids = @_;

  my $tmpl = IBEX::HTML::TEMPLATE::create('ibex2q.tmpl');
  my $selected_pps =
    (@selected_ids) ?
    join(",", map { "'$_'" } @selected_ids) :
    $self->get_selected();

  $tmpl->param({
      'clear_text'  => 'Clear',
      'add_text'    => 'Add',
      'remove_text' => 'Remove',

      # These are used for filtering
      'pat_gender' => $self->{'gender'},
      'pat_age'    => $self->{'days_old'},

      # Currently selected problem_ids, to repopulate right side list
      'selected_pps' => $selected_pps,

      'ibex'        => $self->{'ibex'},
      'no_results'  => 'NO RESULTS',
      'popup'       => $popup_mode,
      'no_refocus'  => $no_refocus,
      'save_text'   => 'Save',
      'max_message' => 'Maximum presenting problem selections',
      'up_value'    => 'Move&nbsp;Up',
      'down_value'  => 'Move&nbsp;Down',
      'cancel_text' => 'Cancel'
    }
  );
  return $tmpl->output;
}
