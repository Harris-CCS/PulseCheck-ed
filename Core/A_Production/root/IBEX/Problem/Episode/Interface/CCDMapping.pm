use strict;

package IBEX::Problem::Episode::Interface::CCDMapping;

## identify which idx columns are needed for the CCD status data
use constant CCD_STATUS_MAPPING_COLS => {
  'code'             => 'id',
  'code_system'      => 'misc',
  'code_system_name' => 'misc2',
  'name'             => 'name',
};

use constant SNOMED_OID => '2.16.840.1.113883.6.96';
use constant SNOMED_NAMES => [
  'SNOMED',
  'SNOMED CT',
];

## Method: new
##
## Purpose: Create a new IBEX::Problem::Episode::Interface::CCDMapping for finding 
##          mapped problem list statuse
##
## Parameters: 0 - an IBEX::DB OBJECT
##             1 - the current site
##
## Returns: A new IBEX::Problem::Episode::Interface::CCDMapping object
sub new {
  my $class = shift;
  my $db    = shift;
  my $site  = shift;
  
  my $self = bless {'db' => $db, 'site' => $site}, $class;
  
  return $self; 
}

## Method: check_if_snomed
##
## Purpose: Determine if a given system is SNOMED
##
## Parameters: 0 - the code system
##
## Returns: A boolean indicating the whether the code system is 
##          SNOMED or not
sub check_if_snomed {
  shift if ref $_[0] eq __PACKAGE__;
  my $code_system = shift;
  return $code_system eq SNOMED_OID || grep { lc $code_system eq lc $_ } @{SNOMED_NAMES()};
}

## Method: get_ccd_status_code
##
## Purpose: Get the mapped code of the status for the CCD
##
## Parameters: 0 - the status code 
##
## Returns: The code the status was mapped to
sub get_ccd_status_code {
  my $self = shift;
  my $code = shift;
  
  return $self->_get_ccd_status_info($code, 'code');
}

## Method: get_ccd_status_code_system
##
## Purpose: Get the mapped code of the status for the CCD
##
## Parameters: 0 - the status code 
##
## Returns: The code system the status was mapped to
sub get_ccd_status_code_system {
  my $self = shift;
  my $code = shift;
  
  return $self->_get_ccd_status_info($code, 'code_system');
}

## Method: get_ccd_status_code_system_name
##
## Purpose: Get the mapped code of the status for the CCD
##
## Parameters: 0 - the status code 
##
## Returns: The code system's name the status was mapped to
sub get_ccd_status_code_system_name {
  my $self = shift;
  my $code = shift;
  
  return $self->_get_ccd_status_info($code, 'code_system_name');
}

## Method: get_ccd_status_name
##
## Purpose: Get the name of the status for the CCD
##
## Parameters: 0 - the status code 
##
## Returns: The name the status was mapped to
sub get_ccd_status_name {
  my $self = shift;
  my $code = shift;
  
  return $self->_get_ccd_status_info($code, 'name');
}

## Method: _get_ccd_status_info
##
## Purpose: Get the mapped status code's info for the CCD
##
## Parameters: 0 - the status code 
##             1 - the specific info wanted (code, name, etc.)
##
## Returns: The specific info for the code the status was mapped to
sub _get_ccd_status_info {
  my $self = shift;
  my $status_code = shift;
  my $unmapped_col = shift;
  
  unless (exists $self->{'ccd_status_mapping'}) {
    my %ccd_mapping_info;
    my $sql = 'select a.*, b.id as status_code '
            . 'from idx a left join org on a.site = org.problemlistcs inner join idx b on b.misc = a.id '
            . 'where a.type = ? and org.site = ? and a.status = ? and b.type = ?';
    while (my $res = $self->{'db'}->select_rows($sql, 'CS', $self->{'site'}, 'A', 'PL')) {
      $ccd_mapping_info{$res->{'status_code'}} = $res;
    }
    $self->{'ccd_status_mapping'} = \%ccd_mapping_info;
  }
  
  if (exists CCD_STATUS_MAPPING_COLS->{$unmapped_col}) {
    return $self->{'ccd_status_mapping'}->{$status_code}->{ CCD_STATUS_MAPPING_COLS->{$unmapped_col} };
  }
  
  return;
}

1;