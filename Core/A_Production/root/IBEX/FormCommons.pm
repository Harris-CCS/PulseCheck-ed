# Class to load various common form items used on Triage/Patient Data/Dispo/
# Greet/Call In/Admission Request.  Handles common items on both the front
# ends (template/HTML content generation, etc.) and back ends (database
# updates, chart writes, file modifications, etc.)

use strict;
use IBEX::DB;
use IBEX::Permission;

package IBEX::FormCommons;

return 1;

# Constructor
#
# Arguments:
#   0: Database handle
#   1: Reference to patient information hash
#   2: Reference to ORG hash containing anyname, anycode, and anycs 1-8
#   3: Reference to data items hash
#   4: Reference to DRS hash
#
#   Of these, only the db handle is necessary for the constructor.
#   The other items can be set later as needed via their appropriate set_xxx
#   routines, and method calls will die if required information is not available.
sub new {
  my ( $class, $db, $pat_ref, $org_ref, $di_ref, $drs_ref ) = @_;
  $db = IBEX::DB->allocate() if ( ref( $db ) ne 'IBEX::DB' );
  my $self = {
      'db'         => $db,
      'pat'        => ( ref($pat_ref) && $pat_ref =~ /HASH/ ? $pat_ref : {} ),
      'org'        => ( ref($org_ref) && $org_ref =~ /HASH/ ? $org_ref : {} ),
      'data_items' => ( ref($di_ref)  && $di_ref  =~ /HASH/ ? $di_ref  : {} ),
      'drs'        => ( ref($drs_ref) && $drs_ref =~ /HASH/ ? $drs_ref : {} ),
  };

  $class = ref( $class ) || $class;

  bless( $self, $class );

# If we're provided a drs hash reference, call _update_usr_grid to create and
# store the appropriate IBEX::Permission object for this user.
  $self->_update_usr_grid() if ( %{ $self->{ 'drs' } } );

  $self;
}

# Sets/clears $self->{'data_items'}.  If provided with a hash ref,
# sets data_items to the provided ref.  Otherwise clears out data_items.
#
# Parameters:
#   0: $self: Object instance
#   1: data_items hash ref.  Expected to contain appropriate keys/values for
#      the screen that the object is being used on.  At this time, data_itmes
#      is only used by the custom codes generation in IBEX::Codes.
# Returns: Nothing
sub set_data_items {
  my $self = shift;
  $self->_set( 'data_items', @_ );
}

# Sets/clears $self->{'org'}.  If provided with a hash ref, sets org to the
# provided ref.  Otherwise clears out org.
#
# Parameters:
#   0: $self: Object instance
#   1: org hash ref.  Expected to contain appropriate keys/values for the
#      screen that the object is being used on.
#
# Returns: Nothing
sub set_org {
  my $self = shift;
  $self->_set( 'org', @_ );
}

# Sets/clears $self->{'drs'}.  If provided with a hash ref, sets drs to the
# provided ref.  Otherwise clears out drs.  Since usr_grid is tied to
# drs->{'grid'}, this routine also updates usr_grid when it is called.
#
# Parameters:
#   0: $self: Object instance
#   1: drs hash ref.  Expected to contain appropriate keys/values for the
#      screen that the object is being used on.
#
# Returns: Nothing
sub set_drs {
  my $self = shift;
  $self->_set( 'drs', @_ );
  $self->_update_usr_grid();
}

# Sets/clears $self->{'pat'}.  If provided with a hash ref, sets pat to the
# provided ref.  Otherwise clears out pat.
#
# Parameters:
#   0: $self: Object instance
#   1: pat hash ref.  Expected to contain appropriate keys/values for the
#      screen that the object is being used on.
#
# Returns: Nothing
sub set_pat {
  my $self = shift;
  $self->_set( 'pat', @_ );
}

#
# Start of private methods
#

# Updates the usr_grid (which is an IBEX::Permission object) based on DRS.grid.
#
# Parameters:
#   0: $self: Object instance
#
# Returns: Nothing
sub _update_usr_grid {
  my $self = shift;
  if ( $self->{ 'drs' }->{ 'grid' } ) {
    $self->{ 'usr_grid' } =
      IBEX::Permission->new( $self->{ 'drs' }->{ 'grid' } );
  }
  else {
    $self->{ 'usr_grid' } = undef;
  }
}

# Sets an attribute of the object to a provided hash/object ref, or an empty
# hash ref
#
# Parameters:
#   0: $self: Object instance
#   1: $refname: Name of the attribute to set
#   2: $refval: Hash ref
#
# Returns: Nothing
sub _set {
  my ( $self, $refname, $refval ) = @_;
  $self->{ $refname } = ref $refval ? $refval : {};
}

# Checks the object instance for a provided list of required attributes which
# must be hash or object references.  This routine is called by multiple child
# class routines before they start doing important stuff, to make sure that the
# routines are using an object instance with all of the required attributes.
#
# If it turns out that the object instance does not have all of the required
# attributes, die is called with some helpful information to let the programmer
# know what is missing
#
# Parameters:
#   0: $self: Object instance
#   1: $method_name: The name of the method that is checking for required
#                    attributes.  Only used for identification within the die
#   2-n: $required_items: List of required items to check for
#
# Returns: Nothing
sub _check_required {
  my $self           = shift;
  my $method_name    = shift;
  my @required_items = @_;
  my @missing_items;

  foreach ( @required_items ) {
    if ($self->{$_} !~ /HASH/) {
      push( @missing_items, $_ );
    }
  }
  if ( @missing_items ) {
    die 'Necessary items ('
      . join( ',', @missing_items )
      . ') have have not been set for '
      . __PACKAGE__ . '::'
      . $method_name . '()';
  }
}
