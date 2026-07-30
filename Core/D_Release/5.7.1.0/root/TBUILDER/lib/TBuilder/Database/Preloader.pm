use strict;

# Package: TBuilder::Database::Preloader
#
# Purpose: Object for preloading tbuilder data.
#
# Methods: new
#          load
#          load_table
#          get_data
#          get_ids
#          remove_parts
#          remove_delta
#          _table_data

package TBuilder::Database::Preloader;
use TBuilder::Database::TableData;
use TBuilder::Element::Part;
use TBuilder::Element::Group;
use TBuilder::Widget;
use TBuilder::Meta::Markup;

use constant {
               PART   => 'TBuilder::Element::Part',
               GROUP  => 'TBuilder::Element::Group',
               WIDGET => 'TBuilder::Widget',
               MARKUP => 'TBuilder::Meta::Markup',
             };

use constant PACKAGE_NAME => [ PART(), GROUP(), WIDGET(), MARKUP(), ];

use constant COLUMN_NAME => {
                              PART()   => 'id',
                              GROUP()  => 'part_id',
                              WIDGET() => 'part_id',
                              MARKUP() => 'part_id'
                            };

use constant ORDER_BY => {
                           PART()   => '',
                           GROUP()  => 'seq',
                           WIDGET() => 'seq',
                           MARKUP() => 'seq'
                         };

# Method:  new
# Purpose: Creates a new TBuilder::Database::Preloader object
# Params:  0: part_id (optional)
# Returns: self
sub new {
  my $class   = shift;
  my $part_id = shift;
  my $self    = {};
  bless( $self, $class );
  $self->load( $part_id );
  return $self;
}

# Method:  load
# Purpose: Preloads table data for a part id
# Params:  0: part hashref or part id (optional, creates empty arrays if not given)
# Returns: none
sub load {
    my $self = shift;
    my $data = shift;

    foreach my $package ( @{ PACKAGE_NAME() } ) {
        my $table = $package->TABLE_NAME();
        $self->{ $table } = [];
        if ( $data && !ref $data ) {
            $self->load_table({
                    'table' => $table,
                    'where' => { COLUMN_NAME->{ $package } => $data },
                    'order' => ORDER_BY->{ $package }
                });
        }
        elsif ( ref $data eq ref {} ) {
            push @{$self->{$table}}, $data;
            $data = $data->{'id'};
        }
    }
    return;
}

# Method:  load_table
# Purpose: Preloads data for a specific table
# Params:  0: options hashref
#             keys: table => table name (required)
#                   where => where clause hashref (optional)
#                   order => order by (optional)
# Returns: none
sub load_table {
  my $self  = shift;
  my $opts  = shift;
  my $table = $opts->{ 'table' };

  $self->{ $table } = $self->_table_data( $table )->get_table( $opts );
  return;
}

# Method:  get_data
# Purpose: Find and returns preloaded rows matching the given criteria
# Params:  0: Table name
#          1: Match criteria hashref
# Returns: list of matching rows in array context, first matching row in scalar context
sub get_data {
    my $self  = shift;
    my $table = shift;
    my $match = shift;
    my $wantarray = wantarray;

    my @data;
    ROW: for ( my $i = 0; $i < @{ $self->{ $table } }; $i++ ) {
        foreach my $key ( keys %{ $match } ) {
            next ROW if ( $self->{ $table }->[$i]->{ $key } ne $match->{ $key } );
        }
        push @data, splice( @{ $self->{ $table } }, $i--, 1 );
        return $data[0] if !$wantarray;
    }

    return ($wantarray) ? @data : undef;
}

# Method:  get_ids
# Purpose: Gets the ids of the remaining preloaded rows for the table
# Params:  0: Table name
# Returns: List of ids
sub get_ids {
  my $self  = shift;
  my $table = shift;
  my @ids;
  foreach my $row ( @{ $self->{ $table } } ) {
    push @ids, $row->{ 'id' };
  }
  return @ids;
}

# Method:  remove_parts
# Purpose: Removes leftover parts
# Params:  none
# Returns: Number of rows updated
sub remove_parts {
    my $self = shift;
    my @ids = $self->get_ids( TBuilder::Element::Part->TABLE_NAME() );
    my $rows = 0;
    my $where = {'id' => \@ids};
    foreach my $package ( @{ PACKAGE_NAME() } ) {
        my $table_name = $package->TABLE_NAME();
        $rows += $self->_table_data( $table_name )->update_rows(
            {
                'table' => $table_name,
                'data'  => { 'status' => 'I' },
                'where' => $where
            }
        );
        if ($package eq PART) {
            $where = {'part_id' => \@ids};
        }
    }
    return $rows;
}
        

# Method:  remove_delta
# Purpose: Inactivates the remaining preloaded rows
# Params:  none
# Returns: Number of rows updated
sub remove_delta {
  my $self = shift;
  my $rows = 0;
  foreach my $package ( @{ PACKAGE_NAME() } ) {
    my $table_name = $package->TABLE_NAME();
    my @ids        = $self->get_ids( $table_name );
    if ( @ids ) {
      $rows += $self->_table_data( $table_name )->update_rows(
                                        {
                                          'table' => $table_name,
                                          'data' => { 'status' => 'I' },
                                          'where' => { 'id' => \@ids }
                                        }
      );
    }
  }
  return $rows;
}

# Method:  _table_data
# Purpose: Returns a TableData object for the table given
# Params:  0: table name
# Returns: TableData object
sub _table_data {
  my $self  = shift;
  my $table = shift;

  if ( !exists $self->{ 'table_data' }->{ $table } ) {
    $self->{ 'table_data' }->{ $table } =
      TBuilder::Database::TableData->new(
                                        {
                                          'table' => $table,
                                          'where' => { 'status' => 'A' }
                                        }
      );
  }
  return $self->{ 'table_data' }->{ $table };
}

1;
