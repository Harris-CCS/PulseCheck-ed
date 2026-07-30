use strict;

# Package: TBuilder::Database::NCTData
#
# Purpose: Object for accessing nct table data.
#
# Methods: new
#          find_used_parts
#          get_table
#          import_row
#          load_current
#          remove_current
#          idx
#          remap
#          _next_nct_num

package TBuilder::Database::NCTData;
use TBuilder::Element::Part;
use TBuilder::Database::IDXData;
use base qw(TBuilder::Database::TableData);

# Sequence columns (excluding hnum)
use constant SEQ => [
    'dseq',
    'aseq',
    'nseq',
    'sseq',
    'fseq',
    'iseq',
    'i2seq',
    'i3seq',
    'i4seq',
    'pseq',
    'p2seq',
    'p3seq',
    'p4seq',
    'p5seq',
    'p6seq',
    'p7seq',
    'p8seq',
];

# Columns to include on export
use constant INCLUDE => [
    'nopart',
    'rwx',
    'lynxnote',
    'triageview',
    'custom',
    @{SEQ()},
];

# Columns to exclude on import
use constant EXCLUDE => [
    'id',
    'site',
    'num',
    'custom',
    @{SEQ()},
];

use constant ADDED_0505 => [
  'triageview',
  'p6seq',
  'p7seq',
  'p8seq',
];

# Method:  new
# Purpose: Create a TBuilder::Database::NCTData object
# Params:  0: site number
# Returns: self
sub new {
  my $class = shift;
  my $site  = shift;
  my $version = shift;
  die "Site id is required.\n" if !$site;

  my $self = $class->SUPER::new({
    'site'   => $site,
    'table'  => 'nct',
    'fields' => [ { 'req' => 1 }, INCLUDE() ],
  });
  bless $self, $class;
  $self->{'version'} = $version;
  if ($version lt '0505') {
    my @fields;
    foreach my $field (@{$self->{'fields'}}) {
      if (!grep { /^$field$/i } @{ADDED_0505()}) {
        push @fields, $field;
      }
    }
    $self->{'fields'} = \@fields;
  }
  return $self;
}

# Method:  find_used_parts
# Purpose: lookup parts used in nct
# Params:  none
# Returns: arrayref of hashref of part data
sub find_used_parts {
  my $self = shift;

  my @parts;
  my $rows = $self->get_table();
  my $part = TBuilder::Element::Part->new();
  $part->site($self->{'site'});
  foreach my $nct (@{$rows}) {
    foreach my $field ('fname','lvl') {
      if (my $part_name = $nct->{$field}) {
        if (my $found = $part->find_from_name($part_name)) {
          push @parts, $found;
        }
      }
    }
  }
  return \@parts;
}

# Method:  get_table
# Purpose: Get nct table data
# Params:  0: include inactives
# Returns: Listref of hashrefs
sub get_table {
    my $self = shift;
    my $all = shift;
    my $fields = 'n.' . join ', n.', @{ $self->fields };

    my $sql = "
SELECT $fields
  FROM nct n
 INNER JOIN idx i
    ON n.doctype = i.id
   AND n.site = i.site
 WHERE n.site = " . $self->{ 'site' } . "
   AND n.num != 1 ";
    $sql .= "AND n.status = 'A' " if !$all;
    $sql .= "
   AND i.type = 'Y'
   AND i.status = 'A'
 ORDER BY n.num, n.hname";

    my $data = $self->run( $sql, 'loh' );
    return $data;
}

# Method:  import_row
# Purpose: Imports nct row
#          - Reuses existing row if found
#          - Insert if none match (get new 'num' if it already exists as a different template)
# Params:  0: nct row
#          1: flag to force updates of custom templates
# Returns: Number of rows updated+inserted
sub import_row {
    my $self = shift;
    my $row = shift;
    my $force = shift;
    my $row_count = 1;

    $row->{'num'} = $self->remap($row->{'num'});
    my $data;
    my $i = 0;
    foreach my $old (@{$self->{'current'}}) {
        if ($old->{'hname'} eq $row->{'hname'}) {
            if ($old->{'num'} eq $row->{'num'}) {
                $data = $i;
                last;
            }
            elsif (!$data && $old->{'tname'} eq $row->{'tname'} && $old->{'doctype'} eq $row->{'doctype'}) {
                $data = $i;
            }
        }
        $i++;
    }

    if (defined $data) {
        $row_count++;
        $data = (splice @{$self->{'current'}}, $data, 1)[0];
        return if ($row->{'doctype'} eq 'SYS' && $row->{'tname'} eq 'ADMIN');
        $self->remap($row->{'num'}, $data->{'num'});

        if ($force || $data->{'custom'} ne 'Y') {
            my $update;
            foreach my $key (@{$self->fields}) {
                next if grep {$key eq $_} @{EXCLUDE()};
                if ($data->{$key} ne $row->{$key}) {
                    $update->{$key} = $row->{$key};
                }
            }
            if ($update) {
                $self->update_rows({'data'=>$update,'where'=>{'id'=>$data->{'id'}}});
            }
        }
    }
    else {
        my $num = $row->{'num'};
        $data = $self->select_row({'where'=>{'num'=>$num}});
        my $used = ($data && $data->{'tname'} ne $row->{'tname'});

        if (!$data || $used) {
            if ($row->{'doctype'} eq 'SYS' && $row->{'tname'} eq 'ADMIN') {
                $data = 0;
            }
            else {
                $data = $self->select_row({
                        'where' => {
                            'tname'   => $row->{'tname'},
                            'doctype' => $row->{'doctype'}
                        }});
            }
            if ($data) {
                $num = $data->{'num'};
            }
            else {
                $num = $self->_next_nct_num($row->{'doctype'}) if $used;
                if ($row->{'doctype'} ne 'CORE' && $row->{'doctype'} ne 'SYS') {
                    $data = $self->select_row({'where'=>{'doctype'=>$row->{'doctype'}}});
                }
                $data = $row if !$data;
            }
        }
        $self->remap($row->{'num'}, $num);
        foreach my $key (@{$self->fields}) {
            next if grep {$key eq $_} @{EXCLUDE()};
            $data->{$key} = $row->{$key};
        }
        delete $data->{'id'};
        $data->{'num'} = $num;
        $data->{'site'} = $self->{'site'};
        $data->{'custom'} = $force ? $row->{'custom'} : 'N';
        $self->insert_row({'data'=>$data});
    }
    return $row_count;
}

# Method:  load_current
# Purpose: stores current nct rows
# Params:  none
# Returns: number of rows
sub load_current {
    my $self = shift;
    $self->{'current'} = $self->get_table(1);
    my $count = @{$self->{'current'}};
    return $count;
}

# Method:  remove_current
# Purpose: inactivates rows that remain in the current array
# Params:  0: flag to force inactivate of customized rows
# Returns: number of rows
sub remove_current {
    my $self = shift;
    my $force = shift;
    my $rows = 0;
    my @ids;

    while (my $data = shift @{$self->{'current'}}) {
        $rows++;
        next if ($data->{'doctype'} eq 'SYS' && $data->{'tname'} eq 'ADMIN');
        next if $data->{'status'} eq 'I';
        if ($force || $data->{'custom'} ne 'Y') {
            push @ids, $data->{'id'};
        }
    }
    if (@ids) {
        $self->update_rows({
                'data'  => {'status'=>'I'},
                'where' => {'id'=>\@ids}
            });
    }
    return $rows;
}

# Method:  idx
# Purpose: Get a link to the idx table
# Params:  0: TBuilder::Database::IDXData object (optional)
# Returns: TBuilder::Database::IDXData object
sub idx {
    my $self = shift;
    my $idx = shift;

    if (ref $idx eq 'TBuilder::Database::IDXData') {
        $self->{'idx'} = $idx;
    }
    elsif (!exists $self->{'idx'}) {
        $self->{'idx'} = TBuilder::Database::IDXData->new($self->{'site'}, $self->{'version'});
    }
    return $self->{'idx'};
}

# Method:  remap
# Purpose: Store and Retrieve nct.num remapping
# Params:  0: old nct.num
#          1: new nct.num (optional)
# Returns: new nct.num
sub remap {
    my $self = shift;
    my $remap = shift;
    my $num = shift;

    if (!exists $self->{'remap'}) {
        $self->{'remap'} = {};
    }

    if ($remap && $num && $num != $remap) {
        $self->{'remap'}->{$remap} = $num;
    }
    return exists $self->{'remap'}->{$remap} ? $self->{'remap'}->{$remap} : $remap;
}

# Method:  _next_nct_num
# Purpose: Get the next available nct num for a doctype
# Params:  0: doctype
# Returns: Next available nct num
sub _next_nct_num {
  my $self    = shift;
  my $doctype = shift;
  my ( $first, $end ) = $self->idx->get_range( $doctype );

  while ($self->select_row({ 'fields' => ['num'], 'where' => { 'num' => $first } })) {
    $first++;
  }
  return $first;
}

1;
