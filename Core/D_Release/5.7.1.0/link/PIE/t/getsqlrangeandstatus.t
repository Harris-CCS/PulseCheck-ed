#!perl

use strict; 
use warnings;
use Test::More tests => 400;
use Win32::ODBC;
use Win32::File qw/SetAttributes/;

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

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;

require_ok('corelib.pm');
require_ok('libcore02.pm');

my %heap = ();
my $heap = \%heap;
my $ibexdb = 1;

my $dbh = new Win32::ODBC('ibex') || '';
unless(ref($dbh)) {
	$ibexdb = 0;
	$dbh = new Win32::ODBC('touchpoint');
	unless($dbh){
			print STDERR "Cannot start Touchpoint without either ED Pulsecheck (ibex) or Touchpoint database ODBC connection";
	}
}
$heap->{dbh}           = $dbh;
$heap->{paths} ={
                       'modules' => 'C:\\Ibex\\link\\\\pie\\\\modules\\\\',
                       'transform' => 'C:\\Ibex\\link\\\\pie\\\\transform\\\\',
                       'config' => 'C:\\Ibex\\link\\\\pie\\\\config\\\\',
                       'root' => 'C:\\Ibex\\',
                       'output' => 'C:\\Ibex\\link\\\\pie\\\\output\\\\',
                       'logs' => 'C:\\Ibex\\link\\\\pie\\\\logs\\\\',
                       'validate' => 'C:\\Ibex\\link\\\\pie\\\\validate\\\\'
                 };

my $self = PIE::OUTBOUND->new();
isa_ok($self,'PIE::OUTBOUND');
can_ok($self, '_get_sqlrange');

$self->{'db'}                             = $heap->{'dbh'};
$self->{'root'}                           = $heap->{'paths'}->{'root'};	

# need multiple tests: 
#   a)test defined logdate - 12 test
#     logdate is defined and delaymins is not used
#     logdate = 20080901 for all tests 
#     OPTION billstatus = Y or N 
#     OPTION batchselectdate = '', ibex or exitdate
#   b) test defined delaymins  - 360 tests
#     logdate is defined - delaymins is available
#     logdate = current date
#     OPTION billstatus = Y or N 
#     OPTION batchselectdate = '', ibex or exitdate
#     DATA delaymins = 0..30 
#   c) test delaymins with multi values - 12 test
#     logdate is defined - delaymins is available
#     logdate = current date
#     OPTION billstatus = Y or N 
#     OPTION batchselectdate = '', ibex or exitdate
#     DATA delaymins =  2-4-10

$self->{'sysdate'} = '20080901';
$self->{'data'}->{'logdate'} = '20080901';

my $begdate;
my $enddate;
my $exp_date;

foreach my $status ('Y','N') {
  $self->{'options'}->{'billstatus'}->{'val'} = $status; 
  foreach my $datetype ('','ibex','exitdate'){
    $self->{'options'}->{'batchselectdate'}->{'val'} = $datetype;
    $exp_date = substr( $self->{'data'}->{'logdate'}, 0, 8 );
    $begdate = $exp_date.'000000';
    $enddate = $exp_date.'999999';
    $self->_get_sqlrange();
    if ($datetype eq '') {
    	is($self->{'billdatesql'},"(ibex between '$begdate' and '$enddate')","a. verified billdatesql when batchselectdate:$datetype"); 
    } else {
      is($self->{'billdatesql'},"($datetype between '$begdate' and '$enddate')","a. verified billdatesql when batchselectdate:$datetype"); 
    }
    if ($status eq 'Y'){
      is($self->{'bilstatsql'},"AND (bilstatus <>'Y')","a. verified bilstatsql when billstatus:$status"); 
    } else {
    	is($self->{'bilstatsql'},'',"a. verified bilstatsql when billstatus:$status"); 
    }
  }
}
      
my $mins;

foreach my $status ('Y','N') {
  $self->{'options'}->{'billstatus'}->{'val'} = $status; 
  foreach my $datetype ('','ibex','exitdate'){
    $self->{'options'}->{'batchselectdate'}->{'val'} = $datetype;
    for (0..30){
      $mins = $_ * 1440;
      $self->{'data'}->{'delaymins'} = [$mins];
      $exp_date = substr( corelib::subtract_minutes($self->{'data'}->{'delaymins'}[0]), 0, 8 );
      $begdate = $exp_date.'000000';
      $enddate = $exp_date.'999999';
      $self->_get_sqlrange();
      if ($datetype eq '') {
      	is($self->{'billdatesql'},"(ibex between '$begdate' and '$enddate')","b. verified billdatesql when batchselectdate:$datetype and mins:$mins"); 
      } else {
        is($self->{'billdatesql'},"($datetype between '$begdate' and '$enddate')","b. verified billdatesql when batchselectdate:$datetype and mins:$mins"); 
      }
      if ($status eq 'Y'){
        is($self->{'bilstatsql'},"AND (bilstatus <>'Y')","b. verified bilstatsql when billstatus:$status"); 
      } else {
      	is($self->{'bilstatsql'},'',"b. verified bilstatsql when billstatus:$status"); 
      }
    }
  }    
}

my @multidelay = ('2880','5760','14400'); 
foreach my $status ('Y','N') {
  $self->{'options'}->{'billstatus'}->{'val'} = $status; 
  foreach my $datetype ('','ibex','exitdate'){
    $self->{'options'}->{'batchselectdate'}->{'val'} = $datetype;
    $self->{'data'}->{'delaymins'} = \@multidelay;
    my $exp_date1 = substr( corelib::subtract_minutes('2880'), 0, 8 );
    my $exp_date2 = substr( corelib::subtract_minutes('5760'), 0, 8 );
    my $exp_date3 = substr( corelib::subtract_minutes('14400'), 0, 8 );   
    my $begdate1 = $exp_date1.'000000';    
    my $begdate2= $exp_date2.'000000'; 
    my $begdate3= $exp_date3.'000000'; 
    my $enddate1 = $exp_date1.'999999';         
    my $enddate2 = $exp_date2.'999999'; 
    my $enddate3 = $exp_date3.'999999';          
    $self->_get_sqlrange();
    if ($datetype eq '') {
     	is($self->{'billdatesql'},"(ibex between '$begdate1' and '$enddate1') OR (ibex between '$begdate2' and '$enddate2') OR (ibex between '$begdate3' and '$enddate3')","c. verified billdatesql when batchselectdate:$datetype"); 
    } else {
      is($self->{'billdatesql'},"($datetype between '$begdate1' and '$enddate1') OR ($datetype between '$begdate2' and '$enddate2') OR ($datetype between '$begdate3' and '$enddate3')","c. verified billdatesql when batchselectdate:$datetype"); 
    }
    if ($status eq 'Y'){
      is($self->{'bilstatsql'},"AND (bilstatus <>'Y')","c. verified bilstatsql when billstatus:$status"); 
    } else {
    	is($self->{'bilstatsql'},'',"c. verified bilstatsql when billstatus:$status"); 
    }
  }
}
