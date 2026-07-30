use strict;

## Package: IBEX::Demographics
##
## Purpose: Package for defining all demographic functions needed for accessing
##          the demographic data.
##
## Methods: get_all_demographics
##          get_demographics_by_type
##          prep_on_data_change
##          set_demographics_by_type
##
## Tests:   IBEX_Demographics.t

package IBEX::Demographics;

use IBEX::DB;
use IBEX::Patient;

use constant TYPE_MAP => {
  IBEX::Patient::RACE() => IBEX::Patient::RACE_TYPE(),
  IBEX::Patient::ETHNICITY() => IBEX::Patient::ETHNICITY_TYPE(),
  IBEX::Patient::SEXUAL_ORIENTATION() => IBEX::Patient::SEXUAL_ORIENTATION_TYPE(),
  IBEX::Patient::GENDER_IDENTITY() => IBEX::Patient::GENDER_IDENTITY_TYPE(),
};

# Method:  get_all_demographics
#
# Purpose: This function will retrieve all of the demographics table data.
#
# Params:  0 - hash or hash reference of demographic information for retrieving
#              the data:
#              REQUIRED:
#                'ibex'    - ibex/acct number
#                'site'    - site number
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#                'triaged' - triaged patient (defaults to 'Y')
#
# Returns: Hash ref of patient demographic types with their ids/codes
sub get_all_demographics {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  # check the input arguments for validity
  return unless ( $arg{'ibex'} =~ /^.{1,14}$/
               && $arg{'site'} );

  $arg{'triaged'} = 'Y' unless $arg{'triaged'};

  unless ( UNIVERSAL::isa($arg{'db'}, 'IBEX::DB') ) {
    $arg{'db'} = IBEX::DB->allocate();
  }

  my %demos;
  my $sql = 'SELECT type,id,other_text FROM demographics WHERE ibex=? AND site=? AND triaged=?';
  while (my $res = $arg{'db'}->select_rows($sql, @arg{'ibex','site','triaged'})) {
    push @{$demos{$res->{'type'}}}, $res->{'id'} =~ /\S/ ? $res->{'id'} : $res->{'other_text'};
  }

  return \%demos;
}

# Method:  get_demographics_by_type
#
# Purpose: This function will retrieve the demographics table data based upon
#          the given patient data for a specific type.
#
# Params:  0 - hash or hash reference of demographic information for retrieving
#              the data:
#              REQUIRED:
#                'ibex'    - ibex/acct number
#                'site'    - site number
#                'type'    - demographic type
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#                'triaged' - triaged patient (defaults to 'Y')
#
# Returns: Array ref of ids/codes for a patient and a specific demographic type
sub get_demographics_by_type {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  # check the input arguments for validity
  return unless ( IBEX::Patient::DEMOGRAPHICS_MAP()->{$arg{'type'}}
               && $arg{'ibex'} =~ /^.{1,14}$/
               && $arg{'site'} );

  $arg{'triaged'} = 'Y' unless $arg{'triaged'};

  unless ( UNIVERSAL::isa($arg{'db'}, 'IBEX::DB') ) {
    $arg{'db'} = IBEX::DB->allocate();
  }

  my @demos;
  my $sql = 'SELECT id,other_text FROM demographics WHERE ibex=? AND type=? AND site=? AND triaged=?';
  while (my $res = $arg{'db'}->select_rows($sql, @arg{'ibex','type','site','triaged'})) {
    push @demos, $res->{'id'} =~ /\S/ ? $res->{'id'} : $res->{'other_text'};
  }

  return \@demos;
}

# Method:  prep_on_data_change
#
# Purpose: This function will prepare the data for an on_data_change() call for
#          chart writing.
#
# Params:  0 - hash reference of the original (old) patient data
#          1 - hash reference of the changed (new) patient data
#          OPTIONAL:
#          2 - IBEX::Patient object of the original (old) patient
#
# Returns: None
sub prep_on_data_change {
  my $old_data = shift;
  my $new_data = shift;
  my $patient  = shift;

  foreach my $demos ( values %{IBEX::Patient::DEMOGRAPHICS_MAP()} ) {
    if ( ref $new_data->{$demos} eq ref [] && @{$new_data->{$demos}} ) {
      @{$new_data->{$demos}} = sort @{$new_data->{$demos}};
    }

    if ( UNIVERSAL::isa($patient, 'IBEX::Patient') ) {
      my $temp = $patient->get_demo($demos);
      next unless ( keys %{$temp} );
      $old_data->{$demos} = join ',', sort keys %{$temp};
    } elsif ( ref $old_data->{$demos} eq ref [] && @{$old_data->{$demos}} ) {
      $old_data->{$demos} = join ',', sort @{$old_data->{$demos}};
    }
  }

  return;
}

# Method:  set_demographics_by_type
#
# Purpose: This function will maintain the demographics table data based upon
#          the given patient data for a specific type.
#
# Params:  0 - hash reference of demographic information for defining
#              the base values of the data:
#              REQUIRED:
#                'ibex'    - ibex/acct number
#                'site'    - site number
#                'type'    - demographic type
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#                'triaged' - triaged patient (defaults to 'Y')
#
#          1 - hash reference of demographic information for setting
#              the specific values of the data:
#              REQUIRED:
#                None
#
#              OPTIONAL (but one must be provided):
#                'ibex'    - ibex/acct number
#                'id'      - type code(s) (array ref). Instead of 'other'.
#                'triaged' - triaged patient (defaults to 'Y')
#                'delete'  - perform delete operation
#                'other'   - other text (instead of 'id')
#
# Examples:
#           1. insert demographic data for new patient
#              set_demographics_by_type({'ibex'=>'1234567890','site'=>1,'type'=>'R'},{'id'=>['A','C'],'triaged'=>'N'});
#           2. change demographic data for existing patient (ibex/acct_number and triaged flag)
#              set_demographics_by_type({'ibex'=>'1234567890','site'=>1,'type'=>'R','triaged'=>'N'},{'ibex'=>'20130416233440','triaged'=>'Y'});
#           3. delete all demographic data for existing patient
#              set_demographics_by_type({'ibex'=>'20130416233440','site'=>1,'type'=>'R','triaged'=>'Y'},{'delete'=>1});
#
# Returns: undefined (no error) or error number of error
sub set_demographics_by_type {
  my %arg_get = (ref $_[0] eq ref {}) ? %{$_[0]} : ();
  my %arg_set = (ref $_[1] eq ref {}) ? %{$_[1]} : ();

  # Check the input arguments for validity
  return unless ( IBEX::Patient::DEMOGRAPHICS_MAP()->{$arg_get{'type'}}
               && ( ref $arg_set{'id'} eq ref [] || $arg_set{'ibex'} =~ /^.{1,14}$/
                 || $arg_set{'triaged'} || $arg_set{'delete'} || $arg_set{'other'} =~ /\S/ )
               && $arg_get{'ibex'} =~ /^.{1,14}$/
               && $arg_get{'site'}
               && ( ref $arg_set{'id'} ne ref [] || $arg_set{'other'} !~ /\S/ || $arg_get{'type'} eq IBEX::Patient::GENDER_IDENTITY_TYPE() )
                );

  $arg_get{'triaged'} = 'Y' unless $arg_get{'triaged'};
  $arg_set{'triaged'} = 'Y' unless $arg_set{'triaged'};
  $arg_set{'ibex'}    = $arg_get{'ibex'} unless $arg_set{'ibex'};

  unless ( UNIVERSAL::isa($arg_get{'db'}, 'IBEX::DB') ) {
    $arg_get{'db'} = IBEX::DB->allocate();
  }

  # Delete all demographics if delete flag set
  if ( $arg_set{'delete'} ) {
    my $sql = 'DELETE FROM demographics WHERE ibex=? AND type=? AND site=? AND '
            . 'triaged=?';
    $arg_get{'db'}->execute($sql, @arg_get{'ibex','type','site','triaged'});
    my $ret = $arg_get{'db'}->error()->num();
    return $ret ? $ret : undef;
  }

  # Get the original demographic data
  my %demos;
  my $other;
  my $sql = 'SELECT id,other_text FROM demographics WHERE ibex=? AND type=? AND site=? AND triaged=?';
  while (my $res = $arg_get{'db'}->select_rows($sql, @arg_get{'ibex','type','site','triaged'})) {
    $demos{$res->{'id'} =~ /\S/ ? $res->{'id'} : $res->{'other_text'}} = 1;
    $other = $res->{'other_text'} unless $other || $res->{'other_text'} !~ /\S/;
  }

  # Return if nothing is to be changed
  my $ids_match;
  my @ids = ref $arg_set{'id'} eq ref [] ? @{$arg_set{'id'}} : ();
  my @other = $arg_set{'other'} =~ /\S/ ? ($arg_set{'other'}) : ();
  my $id_or_other_count = @ids + @other;
  if ( $id_or_other_count && $id_or_other_count == keys %demos ) {
    my @new_sorted = sort (@ids, @other);
    my @old_sorted = sort keys %demos;
    $ids_match = 1 if @new_sorted ~~ @old_sorted;
  }

  return if ( $arg_get{'triaged'} eq $arg_set{'triaged'}
           && $arg_get{'ibex'} eq $arg_set{'ibex'}
           && $ids_match );

  # Compare the original data to the desired data to determine if an update or
  # insert is needed
  my ($update_demographics, $update_other);
  if ( $id_or_other_count ) {
    foreach my $id ( @ids, @other ) {
      if ( $demos{$id} ) {
        # id already exists so set the update flag
        $update_demographics = 1;
      } elsif ($other && $id eq $arg_set{'other'}) {
        $update_other = 1;
      } else {
        # id does not exist so perform an insert
        $sql = 'INSERT INTO demographics (ibex,type,site,triaged,id,other_text) VALUES '
             . '(?,?,?,?,?,?)';
        $arg_get{'db'}->execute($sql, $arg_set{'ibex'},
                                      $arg_get{'type'},
                                      $arg_get{'site'},
                                      $arg_set{'triaged'},
                                      ($id eq $arg_set{'other'} ? '' : $id),
                                      ($id eq $arg_set{'other'} ? $arg_set{'other'} : undef)
                               );
        return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
      }
    }
  }

  # Set the update flag if not updating the ids
  $update_demographics = 1 unless $id_or_other_count;

  # If the update flag was set, perform the update - no harm in performing if
  # nothing actually changed
  if ( $update_demographics ) {
    $sql = 'UPDATE demographics set ibex=?, triaged=? WHERE ibex=? AND type=? '
         . 'AND site=? AND triaged=?';
    $arg_get{'db'}->execute($sql, @arg_set{'ibex','triaged'},
                                  @arg_get{'ibex','type','site','triaged'});
    return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
  }

  if ( $update_other ) {
    $sql = 'UPDATE demographics set other_text=? WHERE ibex=? AND type=? '
         . 'AND site=? AND triaged=? AND id=?';
    $arg_get{'db'}->execute($sql, @arg_set{'other'},
                                  @arg_get{'ibex','type','site','triaged'}, '');
    return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
  }

  # Determine if any deletes are needed
  if ( keys %demos && !$ids_match ) {
    foreach my $id ( keys %demos ) {
      next if grep {$id eq $_ } @ids, @other;
      my @id_plus_other;
      if ($id eq $other) {
        $sql = 'DELETE FROM demographics WHERE ibex=? AND type=? AND site=? AND '
             . 'triaged=? AND id=? AND other_text=?';
        push @id_plus_other, '', $other;
      } else {
        $sql = 'DELETE FROM demographics WHERE ibex=? AND type=? AND site=? AND '
             . 'triaged=? AND id=? AND other_text IS NULL';
        push @id_plus_other, $id;
      }
      $arg_get{'db'}->execute($sql, @arg_get{'ibex','type','site','triaged'}, @id_plus_other);
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
    }
  }

  return;
}
1;