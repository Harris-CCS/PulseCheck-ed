## This is a common library module used by all 
## PIE core modules
##

package PIE::RESULTLIBS;

BEGIN {
	push @INC,"\\ibex\\root";
}

use strict;
use Config;
use corelib;
use lib41;
use lib56;
use base 'corelib';

sub new {
	my $class  = shift;
	my $self   = {};

	bless($self,$class);

	$self->{__PACKAGE__} = __PACKAGE__;

	ref($self) ? $self: undef;
}

sub autoprint{
	my $self = shift;
	my $config = shift;
	my $chartlns = shift;
	my $line_counter = shift;
	my $levels = new IBEX::Results::Levels({codes => $self->{abnormal_res} });
	my @PCHART;
	
	my $testcounter   = 0; 
	my $resultcounter = -1; 
	my $commentcounter = 0; 
	#my $obxct    = 0;
	my $radtext  = '';
	my $radcomment = '';
	my @labcomment;
	my $radbreak = '';
	if ($config->get_entry('preserve result format')) {
		$radbreak = '<BR>';
	}
	
	if ($config->get_entry('preserve comment format')) {
		$self->{cmtbreak} = '<BR>';
	}

	my ($testtype, $msh_source, $statusdesc);
  my $pchartcountlab = -1;
	foreach my $val1 ( @{$chartlns} ) {
		$line_counter++;
		my @flds = split( /$self->{delim1}/, $val1 );
		my $seg = $flds[0];
		$self->{trace}->{add}->("ARG resfl $seg: $val1") if ($self->{trace}->{trace_on});	
		if($seg eq $self->{resultsegment}){
			$resultcounter++;
			$commentcounter = 0;	
			$testcounter = 0;
			my $resultctrkey = sprintf( '%05d', ($resultcounter + 1) );
			my $resultfields;
			$self->{trace}->{add}->("start enum") if ($self->{trace}->{trace_on});	
			my $enumctr = 0;
			foreach my $res (@{ $self->{'result_fields'}->{$resultctrkey}->{'fields'}->{'results'} }){ 
				foreach my $ky (sort keys %{ $res }){
					 $self->{trace}->{add}->("start enum1 $ky : $res->{$ky}") if ($self->{trace}->{trace_on});
					 $resultfields->{$ky} = $res->{$ky};
				}	 
				$self->{trace}->{add}->("start enum2 $enumctr") if ($self->{trace}->{trace_on});		
			  $enumctr++;
			}  
			
			$statusdesc = $resultfields->{'status description'};# || $self->{fields}->{'results'}->[$resultcounter]->{'status description'};
			#$obxct = 0;		
			$msh_source = $resultfields->{'source'} || $self->{fields}->{'results'}->[0]->{'source'};
			$testtype = $self->{labrads}->{ $msh_source };
			$self->{trace}->{add}->("ARG resvars $msh_source $testtype $self->{deptnames}->{ $msh_source } $statusdesc") if ($self->{trace}->{trace_on});	
			if ($resultcounter > 1){
				if ($testtype eq 'RAD') {
					my $pchartitem = $self->_build_chart_value($resultcounter,$testcounter,$levels,$line_counter,$testtype,$msh_source,$radtext,$config->get_entry('abnormalchart'),$radcomment);
				
					if(($self->{options}->{'autoprint'}->{'val'} eq 'Y') || 
							($self->{options}->{'autoprint'}->{'val'} eq 'C' && $statusdesc =~ /^[F|C]$/)
					){
						push(@PCHART,$pchartitem);
					}	
					$self->{trace}->{add}->("ARG pchart $pchartitem") if ($self->{trace}->{trace_on});
				}
				
				$radtext = '';
				$radcomment = '';
			}	
		}	
		if ($seg eq $self->{testsegment}) {
			$testcounter++;
			$commentcounter = 0;
			my $testctrkey = sprintf( '%05d', ($testcounter) );
			my $resultctrkey = sprintf( '%05d', ($resultcounter + 1) );
			my $testfields;
			$self->{trace}->{add}->("start tnum") if ($self->{trace}->{trace_on});	
			my $enumctr = 0;
			foreach my $res (@{ $self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'fields'}->{'tests'} }){ 
				foreach my $ky (sort keys %{ $res }){
					 $self->{trace}->{add}->("start tnum1 $ky : $res->{$ky}") if ($self->{trace}->{trace_on});
					 $testfields->{$ky} = $res->{$ky};
				}	 
				$self->{trace}->{add}->("start tnum2 $enumctr") if ($self->{trace}->{trace_on});		
			  $enumctr++;
			}  
			
			#$obxct++;
				
			if(
					($testfields->{'result'} =~ /http\:\/\//
						||
		 			 $testfields->{'text'} =~ /http\:\/\//)	 
					&&
		 			$testfields->{'value type'} eq 'RP'
			){
				$testfields->{'text'} = 'IMAGE';
			}
			if($testtype eq 'RAD'){
				$radtext .= $testfields->{'text'}.$radbreak;
				$radtext =~ s/$self->{repetition1}/$radbreak/g;
			}	
			if($testtype eq 'LAB'){
				my $pchartitem = $self->_build_chart_value($resultcounter,$testcounter,$levels,$line_counter,$testtype,$msh_source,$radtext,$config->get_entry('abnormalchart'));
				if(($self->{options}->{'autoprint'}->{'val'} eq 'Y') || 
						($self->{options}->{'autoprint'}->{'val'} eq 'C' && $statusdesc =~ /^[F|C]$/)
				){
					push(@PCHART,$pchartitem);
					$pchartcountlab++;
				}	
				$self->{trace}->{add}->("ARG pchart $pchartitem") if ($self->{trace}->{trace_on});	
				
			}	
		}	
		if ($seg eq $self->{commentsegment}) {
			$commentcounter++;
			my $commentctrkey = sprintf( '%05d', $commentcounter );
			my $testctrkey = sprintf( '%05d', $testcounter );
			my $resultctrkey = sprintf( '%05d', ($resultcounter + 1) );
			my $commentfields;
			
			foreach my $res ( @{ $self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'NTE'}->{$commentctrkey}->{'fields'}->{'tests'} } ){
				foreach my $ky (sort keys %{ $res }){
					$self->{trace}->{add}->("start cnum1 $ky : $res->{$ky}") if ($self->{trace}->{trace_on});
					$commentfields->{$ky} = $res->{$ky};
				}	
			}
			my $comment = $commentfields->{'comment'}.$self->{cmtbreak};
			$comment =~ s/$self->{repetition1}/$self->{cmtbreak}/g;
			if($commentfields->{'comment'} gt ' '){
				if($testtype eq 'RAD'){	$radcomment .= $comment; }
				if($testtype eq 'LAB'){ $labcomment[$pchartcountlab] .= $comment; }
			}	
		}			 
		$self->{trace}->{add}->("ARG count ln $line_counter obr $resultcounter obx $testcounter nte $commentcounter ") if ($self->{trace}->{trace_on});	
				
	}
	if($testtype eq 'RAD'){
		my $pchartitem = $self->_build_chart_value($resultcounter,$testcounter,$levels,$line_counter,$testtype,$msh_source,$radtext,$config->get_entry('abnormalchart'),$radcomment);
		if(($self->{options}->{'autoprint'}->{'val'} eq 'Y') || 
			($self->{options}->{'autoprint'}->{'val'} eq 'C' && $statusdesc =~ /^[F|C]$/)
		){
			push(@PCHART,$pchartitem);
		}	
		$self->{trace}->{add}->("ARG pchart $pchartitem") if ($self->{trace}->{trace_on});	
	}
	if ($testtype eq 'LAB') {			
		my $ctr = 0;
		foreach my $pct (@PCHART){
			my @pcts = split(/\|/, $pct);
			$pcts[8] .= $labcomment[$ctr];
			$PCHART[$ctr] = join('|', @pcts);
			$ctr++;
		}					
	}	
	if (@PCHART > 0) {
		$self->{trace}->{add}->("ARG call pchart! $self->{ibex}") if ($self->{trace}->{trace_on});
		#$IBEX::AUTH::USER = 0;
		$IBEX::AUTH::USER_SITE = $self->{msh_site};
		
		# PC-21777 - Get interface user for site instead of hardcoded "0" user
		my $infce_num;
		my $sql;
	    my $sqlvalues = ();

	   $sql = "SELECT num FROM drs " . "WHERE last = ? AND first = ? AND site = ?";
	   $sqlvalues = ['Interface','Ed',$self->{msh_site}];
	   
	   eval {$infce_num = $self->{'db'}->select_rows($sql,$sqlvalues)->[0]->{num};};
	   my $error .= $@."\r\n" if ($@);
	   print STDERR (caller(0))[3]." - $error" if $error;
	   
	   $IBEX::AUTH::USER = $infce_num ? $infce_num : 0 ;
       # end code for PC-21777
		
		IBEX::RESULTS::pchart($self->{ibex}, @PCHART);
  	}
	
  	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});	
}

sub _build_chart_value {
	my $self = shift;
	my $resultcounter = shift;
	my $testcounter = shift;
	my $levels = shift;
	my $line_counter = shift;
	my $testtype = shift;
	my $msh_source = shift;
	my $radtext = shift;
	my $addabnormal = shift;
	my $comment = shift;
	
	my $resultctrkey = sprintf( '%05d', ($resultcounter + 1) );
	my $resultfields;
	my $enumctr = 0;
	foreach my $res (@{ $self->{'result_fields'}->{$resultctrkey}->{'fields'}->{'results'} }){ 
		foreach my $ky (sort keys %{ $res }){
			#$self->{trace}->{add}->("start enum1 $ky : $res->{$ky}") if ($self->{trace}->{trace_on});
			$resultfields->{$ky} = $res->{$ky};
		}	 
		#$self->{trace}->{add}->("start enum2 $enumctr") if ($self->{trace}->{trace_on});		
		$enumctr++;
	} 
	my $testctrkey = sprintf( '%05d', $testcounter );
	my $testfields;
	$enumctr = 0;
	foreach my $res (@{ $self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'fields'}->{'tests'} }){ 
		foreach my $ky (sort keys %{ $res }){
			#$self->{trace}->{add}->("start tnum1 $ky : $res->{$ky}") if ($self->{trace}->{trace_on});
			$testfields->{$ky} = $res->{$ky};
		}	 
		#$self->{trace}->{add}->("start tnum2 $enumctr") if ($self->{trace}->{trace_on});		
		$enumctr++;
	}  	
	#my $test = $self->{fields}->{tests}->[$testcounter];
  $testfields->{'comment'} =~ s/$self->{repetition1}/$self->{cmtbreak}/g;		
  if($testfields->{'comment'} gt ' '){
  	$testfields->{'comment'} .= $self->{cmtbreak};
  }	
  if($addabnormal eq 'Y'){
  	$testfields->{'result'} .= ' '.$testfields->{'flag'};
  }	
	if(
		($testfields->{'result'} =~ /http\:\/\//
					||
		 $testfields->{'text'} =~ /http\:\/\//)	 
				&&
		 $testfields->{'value type'} eq 'RP'
	){
		$testfields->{'result'} = 'IMAGE';
	}		
	if($testtype eq 'RAD'){
		$testfields->{'result'} = $radtext;
	}

	my $normal = 'D';

	if ($testtype eq 'LAB') {
		my $level = $levels->get_level($testfields);			
    	if ($level) {
			$normal = 'U'; 
		}
	}	
	my $obr_test = $resultfields->{'name'};# || $self->{fields}->{'results'}->[$resultcounter]->{'name'};
	my $obr_inv_no = $resultfields->{'order number'};# || $self->{fields}->{'results'}->[$resultcounter]->{'order number'};
	my $dte = $testfields->{'date'};
	$comment = $testfields->{'comment'} || $comment; 
	if ($dte le ' ') { 
		$dte = $resultfields->{'observation date'};# || $self->{fields}->{'results'}->[$resultcounter]->{'observation date'};
	}

	if(length($dte) >= 12 && $dte !~ /\D/){
		$dte = corelib::date2str($dte);
	} else {
		$dte = '';
	  }			
	
	my $pchartitem = join(
		 '|',
	($testfields->{'name'}, $testfields->{'result'}, $testfields->{'units'}, $testfields->{'range'}, $obr_test, $line_counter, $normal, 
        $dte, $comment, $testtype, $self->{deptnames}->{ $msh_source }, $obr_inv_no, $testfields->{'status'} )
	);

	return $pchartitem;	
}

1;
