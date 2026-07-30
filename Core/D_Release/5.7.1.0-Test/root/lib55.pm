################################################################################
#                                                                              #
#  This library contains routines for retrieving and displaying Countries and  #
#  their States or Provinces.                                                  #
#                                                                              #
################################################################################
package IBEX::address;

use strict;

use IBEX::DB;
################################################################################
#                                                                              #
#   This routine reads the idx table retrieving all states with an active      #
#   status. The get_countries module is called to get the country sequence.    #
#                                                                              #
################################################################################
sub get_states {
  my $DB = IBEX::DB->allocate( shift );
  my %states_hash;
  my @states_array;
  my $country_array_ref = IBEX::address::get_countries( $DB );
  my @countries =
    @$country_array_ref; ###   De-reference just to make it easier   ###

  my $sql_stmt = "SELECT id, name, misc from idx where type='BH' 
                            and status='A' 
                            and site='1'
                            order by misc, id";

  while ( my $state_rec = $DB->select_rows( $sql_stmt ) ) {
    my $country_code = $state_rec->{ 'misc' };
    my $state_code   = $state_rec->{ 'id' };
    my $state_name   = $state_rec->{ 'name' };
    $states_hash{ $country_code }{ $state_code } = $state_name;
  }

  push @states_array, { num => ' ', nam => ' ' };
  foreach my $country_rec ( @countries ) {
    foreach my $state_country ( sort keys %states_hash ) {
      if ( $state_country eq $country_rec->{ 'country_code' } ) {
        foreach my $state_code ( sort keys %{ $states_hash{ $state_country } } )
        {
          my $state_name = $states_hash{ $state_country }{ $state_code };
          push @states_array, { 'id' => $state_code, 'nam' => $state_name, 'country' => $state_country };
        }
      }
    }
  }
  return \@states_array;
}

################################################################################
#                                                                              #
#   This routine reads the idx table retrieving all countries with an active   #
#   status.                                                                    #
#                                                                              #
################################################################################
sub get_countries {
  my $DB = IBEX::DB->allocate( shift );
  my @country_array;
  my $sql_stmt = "SELECT id, name, misc from idx where type='BG' 
                            and status='A' 
                            and site='1'
                            order by misc, id";

  push @country_array, { country_code => ' ', country_name => ' ' };
  while ( my $country_rec = $DB->select_rows( $sql_stmt ) ) {
    push @country_array,
      {
        country_code => $country_rec->{ 'id' },
        country_name => $country_rec->{ 'name' }
      };
  }

  return \@country_array;
}

1;
