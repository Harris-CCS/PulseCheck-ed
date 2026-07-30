use strict;

# Package: TBuilder::Database::IDXData
#
# Purpose: Object for accessing idx table data for doctypes.
#
# Methods: new
#          import_row
#          remove_pertinent
#          get_range
#          nct
#          _remap_nct_num

package TBuilder::Database::IDXData;
use TBuilder::Database::NCTData;
use base qw(TBuilder::Database::TableData);

# Method:  new
# Purpose: Creates a new TBuilder::Database::IDXData object
# Params:  0: site number
# Returns: self
sub new {
  my $class = shift;
  my $site  = shift;
  my $version = shift;

  die 'need a site id' unless ( $site );
  my $self = $class->SUPER::new({
    'site'  => $site,
    'table' => 'idx',
    'where' => { 'type' => ['Y','3'], 'status' => 'A' },
    'fields' => [ { 'req' => 0 } ]
  });
  bless( $self, $class );
  $self->{'version'} = $version;
  return $self;
}

# Method:  import_row
# Purpose: Import new idx row
# Params:  0: zip file
# Returns: 1
sub import_row {
    my $self = shift;
    my $row = shift;

    # for doctypes, skip if it already exists
    return 1 if ($row->{'type'} eq 'Y' && $self->select_row({'where'=>{'type'=>'Y','id'=>$row->{'id'}}}));

    $row->{'site'} = $self->{'site'};

    # for pertinent parts, remap the id
    $row->{'id'} = $self->_remap_nct_num($row->{'id'}) if $row->{'type'} eq '3';
    $self->insert_row({'data'=>$row});
    return 1;
}

# Method:  remove_pertinent
# Purpose: Remove existing pertinent parts
# Params:  none
# Returns: 1
sub remove_pertinent {
    my $self = shift;
    $self->delete_rows({'where'=>{'type'=>'3'}});
    return 1;
}

# Method:  get_range
# Purpose: Get the range of acceptable nct nums for a doctype
# Params:  0: doctype
# Returns: First and last nct nums
sub get_range {
    my $self    = shift;
    my $doctype = shift;
    my $row = $self->select_row( { 'fields' => ['misc2'], 'where' => { 'id' => $doctype } } );
    my ( $first, $last ) = split /\|/, $row->{ 'misc2' };
    return ( $first, $last );
}

# Method:  nct
# Purpose: NCTData object
# Params:  0: NCTData object (optional)
# Returns: NCTData object
sub nct {
  my $self = shift;
  my $nct = shift;

  if (ref $nct eq 'TBuilder::Database::NCTData') {
    $self->{'nct'} = $nct;
  }
  elsif (!exists $self->{'nct'}) {
    $self->{'nct'} = TBuilder::Database::NCTData->new($self->{'site'}, $self->{'version'});
  }
  return $self->{'nct'};
}

# Method:  _remap_nct_num
# Purpose: Find the remapping of imported nct.num
# Params:  0: old nct.num
# Returns: new nct.num
sub _remap_nct_num {
    my $self = shift;
    my $remap = shift;

    return $self->nct->remap($remap);
}

1;
