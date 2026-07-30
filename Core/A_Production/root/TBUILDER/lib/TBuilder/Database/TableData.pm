use strict;

# Package: TBuilder::Database::TableData
#
# Purpose: Object for accessing database table data.
#
# Methods: new
#          get_table
#          select_row
#          update_rows
#          insert_row
#          delete_rows
#          run
#          fields
#          table
#          where
#          _get_table_fields
#          _add_fields
#          _default_where
#          _fields_wording
#          _where_wording
#          _order_wording
#          _exp_dir
#
# valid keys for $opts
#    'site'   => number
#    'fields' => arrayref
#    'table'  => string
#    'where'  => hashref
#    'order'  => string
#    'data'   => hashref
#    'req'    => boolean
#
# valid return data types
#    'loh'  => list of hash
#    'href' => hash ref
#    'lref' => list ref

package TBuilder::Database::TableData;
use TBuilder::Utils::Config;
use vars qw($DEBUG);
use base qw(TBuilder::Database::Persistent);

use constant {
    LOH  => 'loh',
    HREF => 'href',
    LREF => 'lref',
};

# Method:  new
# Purpose: Create a new TBuilder::Database::TableData
# Params:  0: optional hashref (site,table,where,fields)
# Returns: self
sub new {
    my $class = shift;
    my $opts  = shift;
    my $self  = {};
    bless( $self, $class );
    if ( ref $opts eq ref {} ) {
        if ( exists $opts->{ 'site' } ) {
            $self->{ 'site' } = $opts->{ 'site' };
            $self->_default_where( { 'site' => $opts->{ 'site' } } );
        }
        $self->{ 'table' } = $opts->{ 'table' } if exists $opts->{ 'table' };
        $self->_default_where( $opts->{ 'where' } ) if exists $opts->{ 'where' };
        $self->fields( @{ $opts->{ 'fields' } } ) if exists $opts->{ 'fields' };
    }
    return $self;
}

# Method:  get_table
# Purpose: Get data from table
# Params:  0: optional hashref (table,fields,where,order)
# Returns: Listref of hashrefs
sub get_table {
  my $self = shift;
  my $opts = shift;

  my $sql = "
SELECT " . $self->_fields_wording( $opts ) . "
  FROM "
    . $self->table( $opts )
    . $self->_where_wording( $opts )
    . $self->_order_wording( $opts );

  my $data = $self->run( $sql, LOH() );
  return $data;
}

# Method:  select_row
# Purpose: Gets the first row that matches the options
# Params:  0: optional hashref (fields,table,where,order)
# Returns: data as hashref
sub select_row {
  my $self = shift;
  my $opts = shift;

  my $sql = "
SELECT " . $self->_fields_wording( $opts ) . "
  FROM "
    . $self->table( $opts )
    . $self->_where_wording( $opts )
    . $self->_order_wording( $opts );

  my $data = $self->run( $sql, HREF() );
  return $data;
}

# Method:  update_rows
# Purpose: Executes an update statement
# Params:  0: hashref, only data is required (data,table,where)
# Returns: number of rows updated
sub update_rows {
  my $self = shift;
  my $opts = shift;

  my $sql = "
UPDATE " . $self->table( $opts ) . "
   SET "
    . join( ', ', $self->mk_prs( $opts->{ 'data' } ) )
    . $self->_where_wording( $opts );

  my $data = $self->run( $sql );
  return $data;
}

# Method:  insert_row
# Purpose: Executes an insert statement
# Params:  0: hashref, only data is required (data,table,where)
# Returns: number of rows inserted
sub insert_row {
  my $self = shift;
  my $opts = shift;

  my @cols;
  my @vals;

  foreach my $field (@{$self->fields}) {
      if (exists $opts->{'data'}->{$field}) {
          push @cols, $field;
          push @vals, $opts->{'data'}->{$field};
      }
  }

  my $sql = "
INSERT INTO " . $self->table( $opts ) . " (" . join( ', ', @cols ) . ")
VALUES ('" . join( "', '", @vals ) . "')";

  my $data = $self->run( $sql );
  return $data;
}

# Method:  delete_rows
# Purpose: Executes a delete statement
# Params:  0: hashref (table,where)
# Returns: number of rows deleted
sub delete_rows {
    my $self = shift;
    my $opts = shift;

    my $sql = "DELETE FROM ".$self->table($opts).$self->_where_wording($opts);

    my $data = $self->run($sql);
    return $data;
}

# Method:  run
# Purpose: Executes sql
# Params:  0: sql
#          1: output type (loh,href,lref)
# Returns: data returned from sql
sub run {
    my $self   = shift;
    my $sql    = shift;
    my $output = shift;
    my $data;

    print STDERR 'SQL: ' . $sql . "\n" if ( $DEBUG );

    if ( $output && $sql =~ /SELECT/i ) {
        if ( $output eq LOH() ) {
            $data = [];
            while ( my $hash = $self->db->select_rows($sql) ) {
                push @{ $data }, $hash;
            }
        }
        elsif ( $output eq HREF() ) {
            my $hash = $self->db->select_row($sql);
            $data = $hash if %{$hash};
        }
        elsif ( $output eq LREF() ) {
            $data = [];
            while ( my $hash = $self->db->select_rows($sql) ) {
                my ($key) = keys %{$hash};
                if ( $hash->{$key} ) {
                    push @{ $data }, $hash->{$key};
                }
            }
        }
        else {
            die 'Unknown data structure type:' . $output;
        }
    }
    else {
        $data = $self->db->execute( $sql );
    }
    return $data;
}

# Method:  fields
# Purpose: Store and return default fields
# Params:  n+: (optional) field names or options hashref to lookup from db
# Returns: arrayref of default field names
sub fields {
    my $self = shift;
    while ( my $opts = shift ) {
        if ( !ref $opts ) {
            $self->_add_fields( $opts );
        }
        elsif ( ref $opts eq ref [] ) {
            $self->_add_fields( @{ $opts } );
        }
        elsif ( ref $opts eq ref {} ) {
            $self->_add_fields( @{ $self->_get_table_fields( $opts ) } );
        }
    }
    return ( exists $self->{ 'fields' } ) ? $self->{ 'fields' } : ['*'];
}

# Method:  table
# Purpose: Get a table name from param or default
# Params:  0: optional hashref (table)
# Returns: table name
sub table {
  my $self = shift;
  my $opts = ( ref $_[0] eq ref {} ) ? shift : {};
  return
      ( exists $opts->{ 'table' } ) ? $opts->{ 'table' }
    : ( exists $self->{ 'table' } ) ? $self->{ 'table' }
    :                                 '';
}

# Method:  where
# Purpose: Combines default where hash with inputed where hash
# Params:  0: optional hashref (where)
# Returns: hashref of where clause
sub where {
  my $self = shift;
  my $where = ( ref $_[0] eq ref {} ) ? shift : {};
  my $default = $self->_default_where();
  foreach my $field (keys %{$default}) {
      if (!exists $where->{$field}) {
          $where->{$field} = $default->{$field};
      }
  }
  return $where;
}

# Method:  _get_table_fields
# Purpose: Get field names from sql server for a table
# Params:  0: optional hashref (table,req)
# Returns: arrayref of fields
sub _get_table_fields {
  my $self  = shift;
  my $opts  = shift || {};
  my $table = $self->table( $opts );

  die "Table name not defined!" if ( !$table );

  my $sql = "
SELECT column_name
  FROM information_schema.columns
 WHERE table_name = '$table'";

  if ( $opts->{ 'req' } ) {
    $sql .= "
   AND is_nullable = 'NO'";
  }

  my $data = $self->run( $sql, LREF() );
  return $data;
}

# Method:  _add_fields
# Purpose: Adds fields to the default fields list if it is not already on the list
# Params:  n+: field names
# Returns: none
sub _add_fields {
    my $self = shift;
    while ( my $field = shift ) {
        if ( !grep { /^$field$/i } @{$self->{'fields'}} ) {
            push @{ $self->{ 'fields' } }, $field;
        }
    }
    return;
}

# Method:  _default_where
# Purpose: Stores and returns default where hash
# Params:  0: optional hashref (where)
# Returns: hashref of default where clause
sub _default_where {
    my $self = shift;
    my $where = ( ref $_[0] eq ref {} ) ? shift : {};
    if ( keys %{ $where } ) {
        @{ $self->{ 'where' } }{ keys %{ $where } } = values %{ $where };
    }
    return ( exists $self->{ 'where' } ) ? $self->{ 'where' } : {};
}

# Method:  _fields_wording
# Purpose: Build field list from default fields and param
# Params:  0: optional hashref (fields)
# Returns: fields as a string
sub _fields_wording {
  my $self = shift;
  my $opts = ( ref $_[0] eq ref {} ) ? shift : {};
  my $fields =
    ( exists $opts->{ 'fields' } )
    ? $opts->{ 'fields' }
    : $self->fields;
  return join( ', ', @{ $fields } );
}

# Method:  _where_wording
# Purpose: Build where clause from default where and param
# Params:  0: optional hashref (where)
# Returns: where clause as a string
sub _where_wording {
  my $self  = shift;
  my $opts  = ( ref $_[0] eq ref {} ) ? shift : {};
  my $where = ( exists $opts->{ 'where' } ) ? $opts->{ 'where' } : {};
  my @where = $self->mk_prs( $self->where( $where ) );
  if ( @where ) {
    return "
 WHERE " . join( ' AND ', @where );
  }
  return;
}

# Method:  _order_wording
# Purpose: Build order by clause from param
# Params:  0: optional hashref (order)
# Returns: order by clause as a string
sub _order_wording {
  my $self = shift;
  my $opts = ( ref $_[0] eq ref {} ) ? shift : {};
  if ( exists $opts->{ 'order' } && $opts->{ 'order' } ) {
    return "
 ORDER BY " . $opts->{ 'order' };
  }
  return;
}

# Method:  _exp_dir
# Purpose: Gets export directory for tbuilder
# Params:  none
# Returns: export directory
sub _exp_dir {
  my $self = shift;
  if ( !exists $self->{ 'config' } ) {
    $self->{ 'config' } =
      TBuilder::Utils::Config->new( $self->{ 'site' } );
  }
  return $self->{ 'config' }->get_config( 'exp_dir' );
}

1;
