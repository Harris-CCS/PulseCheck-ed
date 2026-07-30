use strict;

## Package: IBEX::FDF::Rx
##
## Purpose: Construct prescription FDF documents
##
## Methods: new
##          _drs
##          _init
##
## Tests: IBEX_FDF_Rx.t
package IBEX::FDF::Rx;

use base qw( IBEX::FDF );
use IBEX::DB;
use IBEX::Drs;
use IBEX::FDF;

use constant ZERO_REFILLS => 'No Refills';

## Method: new
##
## Purpose: Create a new IBEX::FDF::Rx object
##
## Parameters: 0 - Optional IBEX::DB database handle
##             1 - Patient's ibex number
##             2 - User's site number
##             3 - User number
##             4 - Root directory location
##             5 - Reference to a hash of prescription information
##
## Returns: An IBEX::FDF::Rx object if successful, undef otherwise
sub new {
  my ($class, $DB, $IBEX, $SITE, $USER, $ROOT, $RXL) = @_;
  $DB = IBEX::DB->allocate($DB);

  my ($pat, $org) = IBEX::FDF::_get_pat_and_org($DB, $IBEX, $SITE);

  return undef unless $pat and $org;

  my $self = bless {}, $class;
  $self->SUPER::_init($DB, $USER, $pat, $org);
  $self->_init($DB, $SITE, $pat, $org, $ROOT, $RXL);

  return $self;
}

## Method: _drs
##
## Purpose: Internal routine to add user-related fields to the FDF.
##          Local because custom RXs had access to all fields in DRS table.
##
## Parameters: 0 - IBEX::DB database handle
##             1 - Field name prefix (doc_, nur_, drs_)
##             2 - User number for doctor
##
## Returns: 1 if doctor information is found. Dies from IBEX::Drs constructor
##          otherwise.
sub _drs {
  my $self = shift;
  my ($DB, $field, $user_num) = @_;

  my $drsres = IBEX::Drs->new($user_num)->get_all_fields();

  for (keys %{$drsres}) {
    $self->add_fdf($field . $_, $drsres->{$_});
  }

  $self->add_fdf($field . 'name_lf',        $drsres->{'last'} . ' ' . $drsres->{'first'});
  $self->add_fdf($field . 'name_fl',        $drsres->{'first'} . ' ' . $drsres->{'last'});
  $self->add_fdf($field . 'city_state_zip', $drsres->{'city'} . ', ' . $drsres->{'state'} . ' ' . $drsres->{'zip'});
  $self->add_fdf($field . 'hospid_2',       $drsres->{'hospid2'});

  return 1;
}


## Method: _init
##
## Purpose: Internal routine to initialize the FDF
##
## Parameters: 0 - IBEX::DB database handle
##             1 - Site number
##             2 - IBEX::Patient object with patient information
##             3 - IBEX::Org object with site information
##             4 - Root directory
##             5 - Reference to a hash of prescription information
##
## Note: Do not change the input parameter names, lest you break Rx templates!
##
## Returns: None
sub _init {
  my $self = shift;
  my ($db, $site, $patient, $org, $root, $rxl) = @_;

  require 'lib47.ibx';

  # Have to convert this to a hash reference here because Rx templates may be
  # expecting a hash ref.
  my $pat = $patient->get_all_fields();

  if ($pat->{'medrec'} =~ /\S/) {
    my $sql = 'SELECT addr1, addr2, city, state, zip, county, h_phone, w_phone FROM adr WHERE medrec=? AND site=?';
    my $adr = $db->select_row($sql, $pat->{'medrec'}, $site);
    @{$pat}{ keys %{$adr} } = values %{$adr};
    for (keys %{$adr}) {
      $self->add_fdf("adr_$_", $adr->{$_});
    }
    $self->add_fdf('adr_city_state_zip', $adr->{'city'} . ', ' . $adr->{'state'} . ' ' . $adr->{'zip'});
  }
  for (keys %{$rxl}) {
    ## 0 refills needs to be handled differently
    my $val = $_ eq 'refills' && !$rxl->{$_} ? ZERO_REFILLS : $rxl->{$_};
    $self->add_fdf('rxl_' . $_, $val);
  }
  $self->add_fdf('rxl_rxcustomid',        $org->{'rxcustomid'});                                                        # From ORG
  $self->add_fdf('rxl_dispense_fullnum',  
    $rxl->{'dispense'} . ' (' . words_from_numbers($rxl->{'dispense'}) . ')' 
    . ($rxl->{'dispense_unit'} =~ /\S/ ? " Unit: $rxl->{'dispense_unit'}" : ''));
  $self->add_fdf('rxl_qty_fraud',         '***' . $rxl->{'qty'} . '***');
  $self->add_fdf('rxl_qty_fraud_fullnum', '***' . $rxl->{'qty'} . '*** (' . words_from_numbers($rxl->{'qty'}) . ')');
  $self->add_fdf('rxl_qty_fullnum',       $rxl->{'qty'} . ' (' . words_from_numbers($rxl->{'qty'}) . ')');
  $self->add_fdf('rxl_refills_fraud',     '***' . $rxl->{'refills'} . '***');
  $self->add_fdf('rxl_refills_fraud_fullnum', '***' . $rxl->{'refills'} . '*** (' . ($rxl->{'refills'} ? words_from_numbers($rxl->{'refills'}) : ZERO_REFILLS) . ')');
  
  # Retrieve information from the config file for custom fields in the rxtemplate.pdf.
  # The config file is a tab delimited file containing the field name and the value to be
  # displayed in the field.
  # The value will be used in the eval function and each piece of code must set the
  # scalar $value as it's last executable code.
  my $rxtemplatecfg = $root . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'rxtemplate.cfg';
  if (-e $rxtemplatecfg) {
    open my $cfg_handle, '<', $rxtemplatecfg;
    my @rx_config = <$cfg_handle>;
    close $cfg_handle;
    foreach (@rx_config) {
      my ($name, $value) = split /\t/, $_;
      eval $value;

      $self->add_fdf($name, $value);
    }
  }
}

1;
