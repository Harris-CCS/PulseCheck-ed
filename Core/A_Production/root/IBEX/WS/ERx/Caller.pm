use strict;

## Package: IBEX::WS::ERx::Caller
##
## Purpose: Used the make the Caller tag that is need for all DrFirst calls
##
## Methods: _get_version
##          _init
##          _set_vendor_info
##
## Tests:
package IBEX::WS::ERx::Caller;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Caller',
  
  DATA_MAPPING => {
    'VendorName' => {'field' => 'vendor_name'}, 
    'VendorPassword' => {'field' => 'vendor_code'},
    'Application' => {'field' => 'vendor_app'},
    'Version' => {'function' => \&_get_version},
    'RcopiaPracticeName' => {'map' => {'org' => 'erx_practicename'}},
    'Station' => {'map' => {'org' => 'erx_station'}},
  },
  
  ## These are the required fields for org
  ORG_PARAMS => [
    'version',
    'mversion',
    'erx_practicename',
    'erx_station',
  ],
};

use constant PARAMS => [
  @{__PACKAGE__->SUPER::PARAMS()},
];

## Method: _get_version
##
## Purpose: get the version of PulseCheck
##
## Parameters: none
##
## Returns: A version number similar to 5.3.1600c or 5.7.1.0
sub _get_version {
  my $self = shift;
  
  my $mversion = $self->data('mversion');
  my $version  = $self->data('version');
  # If using old style of versioning (e.g., mversion = '0507')
  if (substr($mversion, 0, 1) eq '0') {
    return int( substr( $mversion, 0, 2 ) ) . '.' . int( substr( $mversion, 2, 2 ) ) . '.' . $version;
  } else {
    # Using new style of versioning (e.g., mversion = '571')
    my ($first, $second, $third) = split( //, $mversion );
    $version =~ /_(\d+)$/;
    my $patch_version = (ord($1) >= ord('0')) ? $1 : $version; # take care in handling '0'
    return $first . '.' . $second . '.' . $third . '.' . $patch_version;
  }
  
  return;
}

## Method: _init
##
## Purpose: Initialize the object and set the vendor info
##
## Parameters: 0: parameters for the object (see PARAMS)
##
## Returns: None
sub _init {
  my $self = shift;
  my $options = shift;
    
  $self->SUPER::_init($options);
  $self->_set_vendor_info();

  ## in case we didn't get all of the values we need from org, look them up 
  foreach my $org_param (@{ORG_PARAMS()}) {
    unless ($self->data('org')->get_field($org_param)) {
      my $sql = 'select ' . join(',', @{ORG_PARAMS()}) . ' from org where site = ?';
      $self->dataset($self->{'db'}->select_row($sql, $self->data('org')->get_field('site')));
      return;
    }
    
    ## set the org values in data() for easy lookup
    $self->data($org_param, $self->data('org')->get_field($org_param));
  }
  
  return;
}

## Method: _set_vendor_info
##
## Purpose: Set the PulseCheck-specific vendor info
##
## Parameters: None
##
## Returns: None
##
## Note: The rcopia table should have vendor_name, vendor_app, and vendor_code
sub _set_vendor_info {
  my $self = shift;
  
  $self->dataset($self->{'db'}->select_row('select * from rcopia'));
  
  return; 
}

1;
