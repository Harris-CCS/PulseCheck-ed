# Package used for common IDX code pull routines in front and backends,
# including custom code drop down generation for templates or hybrid screens.

use strict;
use IBEX::DB;
use IBEX::Permission;

package IBEX::Codes;
use IBEX::Escape;
use base 'IBEX::FormCommons';

# Create constants defining the database column names for anycs[1-8]
use constant {
  ANYSETS  => join( ',', map { "anycs$_" }   ( 1 .. 8 ) ),

  # Text returned when a code does not have a name
  NONE_TEXT => '(none)',
             };

# Constructor.  See IBEX::FormCommons->new()
sub new {
  my $class = shift;
  $class->SUPER::new( @_ );
}

# Gets custom codes in various formats for various purposes.
# 1) Can retrieve a reference to a list of hash refs where each list item
#    contains one custom code entry as a hashref with the following keys:
#    1: custom_name: The name for this custom code
#    2: custom_txt: The description for the custom code (Language Barrier,
#                   Isolation, etc.)
#    3: classname: If this custom code is set to required according to data items,
#                  this will have a value of 'required_field'.  Otherwise it
#                  will be blank.
#    4: cust_break: Boolean for whether or not this custom code's drop down
#                   should be followed by a <br> tag
#    5: cust_loop_in: Reference to a list of hash refs that represent each
#                     option in this custom code's drop down.  Keys are:
#                     1: id: The id for this option (value)
#                     2: name: The name for this option (display)
# 2) Can retrieve the generated HTML code for displaying all of the drop downs
#    if passed a specific flag.  Optionally can bold the names of the custom
#    codes (which is done on the Dispo screen) if passed another flag.
#
# Parameters:
#   0: $self: Can be either the object instance or a hash ref with the
#             following keys:
#             1: data_items: Reference to a data items hash
#             2: org: Reference to the org table information hash for the
#                     current site
#             3: drs: Reference to the drs table information hash for the
#                     current user
#             4: db: (optional) Pointer to an IBEX::DB object
#   1: $as_html: Boolean for whether or not the custom codes should be returned
#                as HTML
#   2: $bold_names: Boolean for whether or not names should be bolded.  Only
#                   applies if $as_html is true, because otherwise the bolding
#                   of names would be left up to the display logic
#
# Returns a pointer to a list of custom codes, or the HTML scalar if $as_html
# is provided.  Optionally (if requesting that an array be returned) also
# returns a pointer to a list of the custom code field names that are required.
sub get_custom_codes {
  my ( $self, $as_html, $bold_names ) = @_;
  if ( ref( $_[0] ) eq __PACKAGE__ ) {
    $self->_check_required( 'get_custom_codes', 'data_items',
                            'org',              'drs' );
  }
  unless ( ref( $self->{ 'db' } ) eq 'IBEX::DB' ) {
    $self->{ 'db' } = IBEX::DB->allocate();
  }

  # Get the custom codes data structure
  my $ret = _build_custom_codes( $self );
  my @required;

  # If requesting that an array be returned, get the list of required custom
  # codes
  if ( wantarray ) {
    @required =
      grep { $_->{ 'classname' } eq 'required_field' } @{ $ret };
  }

  # Start code to create an HTML scalar if requested
  if ( $as_html ) {

    # Get change patient permission and use it to decide whether the codes get
    # rendered as drop downs or text.  (Rendered as text if user does not have
    # change patient permission.)
    my $usr_grid =
      ( ref( $self ) eq __PACKAGE__ )
      ? $self->{ 'usr_grid' }
      : IBEX::Permission->new( $self->{ 'drs' }->{ 'grid' } );
    my $can_change =
         $usr_grid->is_write( IBEX::Permission::CHANGE_PATIENT() );

    my @ret = @{ $ret };
    $ret = join(
      '',
      map {

        # Modify class name if bold custom code names are requested
        if ( $bold_names ) {
          $_->{ 'classname' } .= " " if ( $_->{ 'classname' } =~ /\S/ );
          $_->{ 'classname' } .= "title_info";
        }
        my @selected = grep { $_->{ 'selected' } } @{ $_->{ 'cust_loop_in' } };

        qq(<span id="$_->{'custom_name'}_label" class="$_->{'classname'} label">).IBEX::Escape::html_escape($_->{'custom_txt'}). ":</span>"
          . (
          $can_change
          ? qq(<select name="$_->{'custom_name'}" class="fixed_select">)
            . qq(<option value=""></option>)
            . join(
              '',
              map {
                qq(<option value="$_->{'id'}"$_->{'selected'}>$_->{'name'}</option>)
              } @{ $_->{ 'cust_loop_in' } }
            )
            . '</select>' . ( $_->{ 'cust_break' } ? '' : '<span class="spacer"></span>' ) 
          : qq(<input type="hidden" name="$_->{'custom_name'}" value=")
            . join( '', ( map { $_->{ 'id' } } @selected ) ) . '">'
            . join(
                    '',
                    (
                      @selected ? ( map { $_->{ 'name' } } @selected )
                      : '(blank)'
                    )
                  )
            ) . ( $_->{ 'cust_break' } ? "<br><br>" : '' );
        } @ret
    );
  }

  return
    wantarray
    ? ( $ret, [ map { {'name' => $_->{'custom_name'}, 'description' => $_->{'custom_txt'}} } @required ] )
    : $ret;
}

# Generic routine to return a list (or reference to a list) of hash references
# containing idx code information.  Can be called from an object instance or
# directly given the proper parameters.  Each hash reference in the list
# contains the following keys:
# 1: name: The name for the idx code (from idx.name)
# 2: id: The id for the idx code (from idx.id)
# 3: status: The status of the idx code ('A' for Active, 'D' for Default)
# 4: selected: Boolean for whether or not this should be the selected idx
#              code for the patient.
#
# Parameters:
#   0: $self: Can be either an object instance or a database pointer from
#             IBEX::DB, or start at parameter #1 as if 0 was not provided.
#   1: $val: The value for this type of idx code that is currently selected
#            for the patient.  Used to set a 'selected' attribute when
#            appropriate.
#   2: $type: The type of idx code to pull (based on idx.type column)
#   3: $site: The site to pull idx codes from
#
# Returns: Either a reference to the list, or the list itself depending on
#          how the routine is called
sub get_idx_codes {
  my ( $self, $db );
  if ( ref( $_[0] ) eq __PACKAGE__ ) {
    $self = shift;
    $db   = $self->{ 'db' };
  }
  elsif ( ref( $_[0] ) eq 'IBEX::DB' ) {
    $db = shift;
  }
  else {
    $db = IBEX::DB->allocate();
  }
  my ( $val, $type, $site ) = @_;
  my @array;
  my $sql =
    "SELECT name,id,status FROM idx WHERE type='$type' AND site=$site AND status IN ('A','D') ORDER BY name";
  while ( my $res = $db->select_rows( $sql ) ) {
    $res->{ 'selected' } =
      ( $val eq $res->{ 'id' }
        || ( $val !~ /\S/ && $res->{ 'status' } eq 'D' ) ) ? 1 : 0;
    push @array, $res;
  }
  return ( wantarray ) ? @array : \@array;
}

# Get the name of an custom indicator entry, given the code sharing site, type, and
# id.
#
# Parameters:
#   0: $self: Can be either an object instance or a database pointer from
#             IBEX::DB, or start at parameter #1 as if 0 was not provided.
#   1: $cde_site: The site specifier for the codes.  Remember code sharing!
#   2: $cde_type: custom indicator code type
#   3: $cde_id: The id specifier.  Matches against template code values
#   4: $default: Optional scalar that specifies the default return value for
#                this subroutine when a name cannot be found.  Overrides the
#                typical default return which is the value of the NONE_TEXT
#                constant.
#
# Returns: The name for the custom indicator entry or the value in $default if
#          provided, or the value of the NONE_TEXT constant if the
#          template code value does not contain non-whitespace and $default was not
#          provided.
sub get_code_name {
  my ( $self, $db );
  if ( ref( $_[0] ) eq __PACKAGE__ ) {
    $self = shift;
    $db   = $self->{ 'db' };
  }
  elsif ( ref( $_[0] ) eq 'IBEX::DB' ) {
    $db = shift;
  }
  else {
    $db = IBEX::DB->allocate();
  }
  my ( $cde_site, $cde_type, $cde_id, $default ) = @_;

  require IBEX::CustomIndicators;
  
  my $ci_obj = IBEX::CustomIndicators->new($self->{ 'db' }, $cde_site);
  my $data   = $ci_obj->get_code_data($cde_type,$cde_id);
  my $name   = $data->{'description'};

  return ( $name =~ /\S/ ? $name : $default ? $default : NONE_TEXT );
}

#
# Start of private methods
#

# Private method to build up the data structure used for custom indicator codes.
#
# Parameters:
#   0: $self: Object instance
#
# Returns a reference to a list.  Overall data structure is explained in
# comments for the get_custom_codes() subroutine above
sub _build_custom_codes {
  my $self = shift;

  require IBEX::CustomIndicators;
  require IBEX::PatientIndicators;
  
  my (@cust_array_out, $cnt);
  my $ci_obj = IBEX::CustomIndicators->new($self->{ 'db' }, $self->{'org'}->{'site'});
  my $ci_vals = $ci_obj->get_all_active_ci();
  my $res = IBEX::PatientIndicators::get_customindicators('ibex'=>$self->{'pat'}->{'ibex'},'site'=>$self->{'org'}->{'site'},'db'=>$self->{ 'db' });
  foreach my $ind (sort {$ci_vals->{$a}->{'position'} <=> $ci_vals->{$b}->{'position'}} keys %{$ci_vals}) {
    next if $self->{ 'data_items' }->{'ci_'.$ind} eq 'A';
    my %cust_hash;
    $cust_hash{ 'classname' }   = ( $self->{ 'data_items' }->{'ci_'.$ind} eq 'R' ) ? 'required_field' : '';
    $cust_hash{ 'cust_break' }  = ( ++$cnt % 2 == 0 );
    $cust_hash{ 'custom_txt' }  = IBEX::Escape::html_escape($ci_vals->{$ind}->{'description'});
    $cust_hash{ 'custom_name' } = 'ci_' . $ind;
    my $data = $ci_obj->get_template_data($ind);
    my @opts;
    foreach my $row ( @{$data} ) {
      next if $row->{'status'} ne 'A';
      push @opts,
        {
         'name'     => IBEX::Escape::html_escape($row->{'description'}),
         'id'       => IBEX::Escape::html_escape($row->{'code'}),
         'selected' => ($row->{'code'} eq $res->{$ind}->{'code'} ? ' selected' : '')
        };
      $cust_hash{ 'cust_loop_in' } = \@opts;
    }
    push @cust_array_out, \%cust_hash;
  }
  
  return \@cust_array_out;
}

1;
