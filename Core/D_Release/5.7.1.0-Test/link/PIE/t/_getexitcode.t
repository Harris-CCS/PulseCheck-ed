#!perl

use strict; 
use warnings;
use Test::More tests => 75;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";			
			last;
		}
	}
;

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;
	
require_ok('libcore02.pm');

my $self = PIE::OUTBOUND->new();
isa_ok($self,'PIE::OUTBOUND');
can_ok($self, '_get_exitcode');

$self->{'data'}->{'fields'}->{'patient'} = {
              'medrec' => '62302',
              'exitdate' => '200806240735',
              'exitcode' => 'GRT',
              'ibex' => '20080623162710',
              'site' => '1',
              'acctnum' => '78080623'
              };
$self->{'data'} = {
         'altdispocodes' => {
                               '1' => {
                                       'HOME' => '410',
                                       'LWBS' => 'ecc2001',
                                       'CCU' => '',
                                       'GRT' => '',
                                       'CATH' => '',
                                       'ADM' => '',
                                       'OR' => ''
                                     },
                              '3' => {
                                       'HOME' => '510',
                                       'SELF' => '',
                                      },
#                              '2' => {
#                                       'HOME' => undef,
#                                       'TRAN' => undef,
#                                       'AMA' => undef,
#                                       'ADM' => undef
#                                     }
                            }
                    };
 
# multiple tests 
#  OPTION alloweddispo:  '', ':v:', ':GRT:', ':LAMA:LWOT:LWBS:ADMT:NOSIG:NOBLL:PRIVMD:' 
#  PATIENT exitcode   : 'GRT', 'HOME', 'LWBS'
#  PATIENT site       :  1,2,3
 
my @dispo_arr = ();
push (@dispo_arr,'');
push (@dispo_arr,':v:'); # ask Dmitriy what :v: means again
push (@dispo_arr,':GRT:');
push (@dispo_arr,':LAMA:LWOT:LWBS:ADMT:NOSIG:NOBLL:PRIVMD:');

my $exp_exitcode;
my $exp_dispocode;

foreach my $site ( '1', '2','3') {
  $self->{'data'}->{'fields'}->{'patient'}->{'site'} = $site;
  foreach my $dispo ( @dispo_arr ) {
    $self->{'options'}->{'alloweddispo'}->{'val'} = $dispo;
    foreach my $code ('GRT', 'HOME', 'LWBS') {
      $self->{'data'}->{'fields'}->{'patient'}->{'exitcode'} = $code;
      if ( $dispo =~ m/:GRT:/) {
        $exp_exitcode ='NONE'; 
      }elsif ( $dispo =~ m/:v:/) {
      	if ($self->{'data'}{'altdispocodes'}{$site}{$code}) {
          $exp_exitcode  = $self->{'data'}{'altdispocodes'}{$site}{$code};  
        } else {
        	$exp_exitcode  = $code; 
        }
      }elsif ( $dispo eq '')  {
      	if ($self->{'data'}{'altdispocodes'}{$site}{$code}) {
          $exp_exitcode  = $self->{'data'}{'altdispocodes'}{$site}{$code};  
        } else {
        	$exp_exitcode  = $code; 
        }     
      }else {
        $exp_exitcode  ='NONE';                          
      }    
    
      if ( $code eq 'GRT') {
        $exp_dispocode = 'GRT';      
      }elsif ( $code eq 'HOME')  {
      	if ($site eq '1') {
      		$exp_dispocode  = '410';  
      	} elsif ($site eq '3') {
      		$exp_dispocode  = '510';        		
      	}else {
      		$exp_dispocode  = 'HOME';
      	}
      }elsif ( $code eq 'LWBS')  {
       	if ($site eq '1') {
      		$exp_dispocode  = 'ecc2001';     		
      	}else {
      		$exp_dispocode  = 'LWBS';
      	}                
      }   
      
      my $exitcode = $self->_get_exitcode();
      my $dispcode = $self->{'data'}->{'fields'}->{'patient'}->{'exitcode'};    
      is($exitcode,$exp_exitcode,"verify exitcode is $exp_exitcode");
      is($dispcode,$exp_dispocode,"verify patient dispocode is $exp_dispocode");
    }
  }
}
