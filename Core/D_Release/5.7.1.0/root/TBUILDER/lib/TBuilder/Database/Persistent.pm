use strict;

# Package: TBuilder::Database::Persistent
#
# Purpose: Parent Class for tbuilder objects. Includes methods for storing and retrieving
#
# Methods: _init
#          db
#          _is_empty
#          get_part
#          begin
#          commit
#          find
#          load
#          store
#          remove
#          _load
#          get_cached
#          _select
#          _update
#          _insert
#          _ins_stmt
#          _upd_stmt
#          _sel_stmt
#          _sql_esc
#          _del_stmt
#          mk_prs
#          __mk_prs
#          _execute
#

package TBuilder::Database::Persistent;
use vars qw($DEBUG);
use base qw(TBuilder::Utils::AutoLoader);

use constant {
    SINGLE   => '1:1',
    MULTIPLE => '1:N',

    TABLE_NAME => '',
    FIELDS     => [],
    META_FIELDS  => [],
    CLASS_COLUMN => '',

    CHILD_INFO => '',
};

# Method:  _init
# Purpose: Sets default values
# Params:  none
# Returns: none
sub _init {
    my $self = shift;
    $self->{ _PK }        = undef;
    $self->{ _PARENT }    = undef;
    $self->{ _LASTCOUNT } = 0;
    $DEBUG                = 0;
    return;
}

# Method:  db
# Purpose: Creates/stores/returns IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub db {
    my $self = shift;
    if (!exists $self->{'_DB'}) {
        $self->{'_DB'} = IBEX::DB->allocate();
    }
    return $self->{'_DB'};
}

# Method:  get_part
# Purpose: Get the part if parent chain exists
# Params:  none
# Return:  Part object if found
sub get_part {
    my $self = shift;
    my $p    = $self;

    while ( ref $p ne 'TBuilder::Element::Part' ) {
        return 0 if ( !$p->{ '_PARENT' } );
        $p = $p->_parent;
    }
    return $p;
}

# Method:  begin
# Purpose: Begin sql transaction
# Params:  none
# returns: none
sub begin {
    my $self = shift;
    $self->db->execute( "BEGIN TRANSACTION" );
    return;
}

# Method:  commit
# Purpose: Commit sql transaction
# Params:  none
# returns: none
sub commit {
    my $self = shift;
    $self->db->execute( "COMMIT TRANSACTION" );
    return;
}

# Method:  find
# Purpose: Search for rows
# Params:  0: Where clause as a hashref
# Returns: arrayref of results
sub find {
    my $self = shift;
    my $where = shift;

    my $sql = $self->_sel_stmt( $self->TABLE_NAME(), $where, $self->order_by );

    print STDERR 'SQL: ' . $sql . "\n" if ( $DEBUG );

    my @data;
    while ( my $data = $self->db->select_rows($sql) ) {
        push @data, $data;
    }

    return \@data;
}

# Method:  load
# Purpose: Load TBuilder object data from DB or data
# Params:  0: id or data as a hashref (optional if primary key is set)
# Returns: none
sub load {
    my $self = shift;
    my $data = ( !ref $_[0] && $_[0] ) ? { 'id' => shift } :
               ( ref $_[0] eq ref {} ) ? shift :
                                         { 'id' => $self->_pk };

    die 'ID needed to load ' . ref( $self ) . ' from database!' unless ( exists $data->{ 'id' } && $data->{ 'id' } =~ /\d/ );

    if ( scalar keys %{ $data } == 1 ) {
        my $rows = $self->get_cached( $self->TABLE_NAME(), $data );
        $data = shift @{ $rows };
    }

    if ( my $identity = $self->CLASS_COLUMN() ) {
      my $widget_class = $data->{ $identity };
      eval "require $widget_class";
      bless( $self, $widget_class );
      $self->_create_tag;
    }

    $self->_pk( $data->{ 'id' } );

    foreach my $field ( @{ $self->FIELDS() }, @{ $self->META_FIELDS()} ) {
        $self->$field( $data->{ $field } );
    }
    if ( my $info = $self->CHILD_INFO() ) {
        my $relation = $info->{'relation'};
        if ( $relation eq SINGLE() || $relation eq MULTIPLE() ) {
            $self->_load( $info->{'children'} );
        }
        else {
            die $relation . ' unsupported relationship';
        }
    }
    return;
}

# Method:  store
# Purpose: Insert or update changes for a TBuilder object
# Params:  0: sequence number (optional)
# Returns: number of rows updated in TBuilder tables
sub store {
    my $self = shift;
    my $seq  = shift;

    my $params = { 'status' => 'A' };
    if ( my $p = $self->_parent ) {
        $params->{ 'seq' }         = $seq || 0;
        $params->{ 'part_id' }     = $self->get_part->_pk;
        $params->{ 'parent_id' }   = $p->_pk;
        $params->{ 'parent_type' } = $p->type;
    }
    my $pk = $self->_pk ? $self->_update( $params ) : $self->_insert( $params );
    my $rows = $self->_lastcount();

    if ( my $info = $self->CHILD_INFO() ) {
        my $children = $info->{'children'};
        my $relation = $info->{'relation'};
        if ( $relation eq SINGLE() ) {
            $rows += $self->$children->store if ref $self->$children;
        }
        elsif ( $relation eq MULTIPLE() ) {
            my $i = 0;
            foreach my $child ( @{ $self->$children } ) {
                $rows += $child->store( $i++ );
            }
        }
        else {
            die $relation . ' unsupported relationship';
        }
    }
    return $rows;
}

# Method:  remove
# Purpose: Mark TBuilder table rows inactive
# Params:  none
# Returns: primary key
sub remove {
    my $self    = shift;

    $self->_execute(
        $self->_upd_stmt(
            $self->TABLE_NAME(),
            { 'status' => 'I' },
            { id       => $self->_pk }
        )
    );

    if ( my $info = $self->CHILD_INFO() ) {
        my $children = $info->{'children'};
        my $relation = $info->{'relation'};
        if ( $relation eq SINGLE() ) {
            next if ( !ref $self->$children );
            $self->$children->remove;
        }
        elsif ( $relation eq MULTIPLE() ) {
            foreach my $child ( @{ $self->$children } ) {
                $child->remove;
            }
        }
        else {
            die $relation . ' unsupported relationship';
        }
    }
    return $self->_pk;
}

#----- Private methods supporting load, store, and remove operations -----
sub _load {
    my $self        = shift;
    my $fld         = shift;
    my $child_class = $self->CHILD_INFO()->{'class'};

    eval "require $child_class";

    # Elements with a part_id (Widget, Group, Markup) should pull children with the same part_id;
    # but elements without (Part itself) should not include it, as then part_id() would throw fatal error.
    eval {$self->part_id;};

    my $rows = $self->get_cached(
        $child_class->TABLE_NAME(),
        {
            'parent_type' => $self->type,
            'parent_id'   => $self->_pk,
            ($@ ? () : ('part_id' => $self->part_id)),
            'status'      => 'A'
        },
        'seq'
    );
    foreach my $row ( @{ $rows } ) {
        my $child = $child_class->new;
        $self->$fld( $child );
        $child->load( $row );
    }
    return;
}

sub get_cached {
    my $self  = shift;
    my $table = shift;
    my $where = shift;
    my $order = shift;

    my $rows;
    if ( my $part = $self->get_part ) {
        @{$rows} = $part->preloader->get_data( $table, $where );
    }
    else {
        $rows = $self->_select( $table, $where, $order );
    }
    return $rows;
}

sub _select {
  my $self  = shift;
  my $table = shift;
  my $where = shift;
  my $order = shift;

  my @rows;
  my $sql = $self->_sel_stmt( $table, $where, $order );
  while ( my $data = $self->db->select_rows($sql) ) {
    push @rows, $data;
  }
  return \@rows;
}

# Method:  _update
# Purpose: Update the existing TBuilder row if changes were made
# Params:  0: new parameters (optional)
# Returns: primary key of row
sub _update {
    my $self = shift;
    my $fks  = shift;
    my $pk   = $self->_pk;
    my $data = {};
    my $curr;

    if ( my $part = $self->get_part ) {
        if ($curr = $part->preloader->get_data( $self->TABLE_NAME(), { 'id' => $pk } )) {
            foreach my $field ( @{ $self->META_FIELDS()} ) {
                $self->$field($curr->{$field});
            }
        }
    }

    foreach my $field ( @{ $self->FIELDS() } ) {
        my $old = $curr                   ? $curr->{ $field } : '';
        my $new = exists $fks->{ $field } ? $fks->{ $field }  : $self->$field;
        $data->{ $field } = $new if ($old || $new) && ($old ne $new);
    }

    $self->{ '_LASTCOUNT' } = 0;
    if ( scalar keys %{ $data } ) {
        $self->_execute(
            $self->_upd_stmt(
                $self->TABLE_NAME(),
                $data,
                { 'id' => $pk }
            )
        );
    }
    return $pk;
}

sub _insert {
    my $self = shift;
    my $fks  = shift;
    my @cols;
    my @vals;

    foreach my $field ( @{ $self->FIELDS() } ) {
        if ( exists $fks->{ $field } ) {
            push @vals, $fks->{ $field };
            push @cols, $field;
        }
        elsif ( defined $self->$field ) {
            push @vals, $self->$field;
            push @cols, $field;
        }
    }

    return '' if !@vals;

    my $pk = $self->_execute(
        $self->_ins_stmt(
            $self->TABLE_NAME(), \@cols, \@vals
        )
    );
    $self->_pk( $pk );
    return $pk;
}

#----- Private methods that return the actual SQL statements -----
sub _ins_stmt {
  my $self = shift;
  my ( $tbl, $cls, $vls ) = @_;

  foreach my $v ( @$vls ) {
    $v = "'" . _sql_esc( $v ) . "'";
  }
  return
      'INSERT INTO ' 
    . $tbl . '('
    . ( join ',', @$cls )
    . ') VALUES('
    . ( join ',', @$vls ) . ')';
}

sub _upd_stmt {
  my $self = shift;
  my ( $tbl, $prs, $whr ) = @_;

  my @fields;
  foreach my $field (keys %{$prs}) {
    push @fields, $field."='"._sql_esc($prs->{$field})."'";
  }
  return 'UPDATE '.$tbl.' SET '.join(',',@fields).' WHERE '.join(' AND ', __mk_prs($whr));
}

sub _sel_stmt {
  my $self = shift;
  my ( $tbl, $whr, $oby ) = @_;

  my $order_by;
  if ( $oby ) {
    $order_by = ' ORDER BY ' . $oby;
  }

  return
      'SELECT * FROM ' 
    . $tbl
    . ' WHERE '
    . ( join ' AND ', __mk_prs( $whr ) )
    . $order_by;
}

sub _sql_esc {
  my $str = shift;

  #$str=~s/\\/\\\\/g;
  $str =~ s/'/''/g;

  #$str=~s/;/\\;/g;
  #$str=~s/"/\\"/g;
  return $str;
}

sub _del_stmt {
  my $self = shift;
  my ( $tbl, $whr ) = @_;
  return
      'DELETE FROM ' 
    . $tbl
    . ' WHERE '
    . ( join ' AND ', __mk_prs( $whr ) );
}

sub mk_prs {
  my $self = shift;
  return __mk_prs( @_ );
}

# Allowed:
# a=>'b'           -> a='b'
# a=>'!b'          -> a!='b'
# a=>'%b%'         -> a LIKE '%b%'
# a=>'(b||c&&d)'   -> a='b' OR a='c' AND a='d'
# a=>['b','c','d'] -> a IN ('a','b','c')
sub __mk_prs {
  my $prs = shift;
  my @p;
  while ( my ( $k, $v ) = each %$prs ) {
    if ( ref $v eq ref [] ) {
      push @p, "$k IN ('" . join( "','", @{ $v } ) . "')";
    }
    elsif ( $v =~ /^%[^%]/ || $v =~ /[^%]%$/ ) {
      push @p, "$k LIKE '" . _sql_esc( $v ) . "'";
    }
    elsif ( $v =~ /^\((.*[&\|].*)\)$/ ) {
      my $str = $1;
      my ( @t, @o );
      push @t, ( $str =~ /([A-Za-z_:]+)/g );
      push @o, ( $str =~ /(&&|\|\|)/g );

      my %map = (
                  '||' => 'OR',
                  '&&' => 'AND'
                );
      my $andor;
      for ( my $i = 0; $i < @t; $i++ ) {
        my $s = "$k='" . $t[$i] . "'";

        if ( $i < @o ) {
          $s .= ' ' . $map{ $o[$i] } . ' ';
        }
        $andor .= $s;
      }

      push @p, '(' . $andor . ')';
    }
    elsif ( $v =~ /^!(.*)$/ ) {
      push @p, "$k!='" . _sql_esc( $1 ) . "'";
    }
    else {
      push @p, "$k='" . _sql_esc( $v ) . "'";
    }
  }
  return @p;
}

#----- Private SQL statement execution method -----
sub _execute {
    my $self = shift;
    my @sql  = @_;

    my $pk;
    foreach my $sql ( @sql ) {
        print STDERR 'SQL: ' . $sql . "\n" if ( $DEBUG );
        if ($sql =~ /^\s*INSERT/i) {
            # this sucks, but this will have to do until a stored procedure is created
            $pk = $self->db->select_row($sql.';SELECT SCOPE_IDENTITY() as pk')->{'pk'};
            $self->_lastcount( 1 ) if $pk;
        }
        else {
            $self->_lastcount($self->db->execute($sql));
        }
        if ( my $error = $self->db->error ) {
            $self->db->execute( 'ROLLBACK TRANSACTION' );
            die 'Rolling back! Database error:' . $sql . $error;
        }
    }
    return $pk;
}

1;
