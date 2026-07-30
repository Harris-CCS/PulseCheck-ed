use strict;

# Package: TBuilder::Database::CBDData
#
# Purpose: Object for creating CBD charge admin popups.
#
# Methods: new
#          get_status
#          _load_data
#          _check_code
#          _popup_js

package TBuilder::Database::CBDData;
use TBuilder::Database::TableData;
use base qw(TBuilder::Database::TableData);

# Method:  new
# Purpose: Creates a new TBuilder::Database::CBDData object
# Params:  0: site number
# Returns: self
sub new {
  my $class = shift;
  my $site  = shift;
  die 'need a site id' unless ( $site );
  my $self = $class->SUPER::new( { 'site' => $site } );
  $self->{ 'elements' } = [
                         {
                           'src'   => 'rmi/images/adminnocharge.gif',
                           'title' => "No charges yet\nAdd new charges"
                         },
                         {
                           'src'   => 'rmi/images/adminfullcharge.gif',
                           'title' => "Charges entered\nAdd new charges"
                         }
  ];
  bless( $self, $class );
  $self->_load_data();
  return $self;
}

# Method:  get_status
# Purpose: Gets attributes for CBD QX code
# Params:  0: QX code
# Returns: hashref of attributes for QX code
sub get_status {
  my $self   = shift;
  my $charge = shift;
  my $code   = 0;
  if ( $charge =~ /^QX(\d+)$/ ) {
    $code = $1;
  }

  my $info = $self->{ 'elements' }->[ $self->_check_code( $code ) ];
  if ( $code ) {
    $info->{ 'onclick' } = $self->_popup_js( $charge );
  }

  return $info;
}

# Method:  _load_data
# Purpose: Loads cbd data for lookup
# Params:  none
# Returns: CBD data found
sub _load_data {
  my $self = shift;

  my $sql = "
SELECT g.code, c.altcode
  FROM grp g, cde c, org o
 WHERE g.num = c.num
   AND g.site = o.svccs
   AND c.type = 'G'
   AND c.altcode > ' '
   AND c.status = 'A'
   AND o.site = " . $self->{ 'site' };

  my $data = $self->run( $sql, 'loh' );
  foreach my $row ( @{ $data } ) {
    $self->{ 'data' }->{ $row->{ 'altcode' } } = 1
      if ( $row->{ 'code' } );
  }
  return $data;
}

# Method:  _check_code
# Purpose: Checks if the QX code has charges
# Params:  0: QX code number
# Returns: 1 or 0
sub _check_code {
  my $self = shift;
  my $code = shift;

  my $data = 0;
  if ( exists $self->{ 'data' }->{ $code } ) {
    $data = $self->{ 'data' }->{ $code };
  }
  return $data;
}

# Method:  _popup_js
# Purpose: Creates popup javascript
# Params:  0: QX code
# Returns: popup js string
sub _popup_js {
  my $self   = shift;
  my $charge = shift;

  my $text =
      "window.open('ibex1e.ibx?gp=1&w=w&ac=^" 
    . $charge
    . "','new1', 'location=1,status=1,scrollbars=yes,resizable=yes,height=600,width=750,alwaysRaised=yes');";
  return $text;
}

1;

