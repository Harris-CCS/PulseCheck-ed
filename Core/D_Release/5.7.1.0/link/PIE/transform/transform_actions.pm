## This is a PIE component module that will provide
## methods to the Transform.pm module.  All methods 
## in this module are defined by the "rule type=transform"
## <action> tag.  The action tag name=method, example:
##
## <rule type="transform">
## 	<action name="substring">
##
##	OR
##
## <rule type="transform">
## 	<action name="script">
## 	<script name="custom_script"/>

package Transform_Actions;

use strict;


sub new {
	my $class = shift;
	my $self = {};
	bless($self, $class);
	return $self;
}

sub substring {
  my $self   = shift;
  my $fields = shift;
  my $type   = shift;
  my $field  = shift;
  my $rule   = shift;

  my $start = $rule->{'action'}{'start'} ? $rule->{'action'}{'start'} : 0;
  my $length = $rule->{'action'}{'length'};
  return 0 unless $length; # Error if no length is specified
  
  if ( $type =~ /^@(.+)$/ || ( exists $fields->{$type} && ref $fields->{$type} eq 'ARRAY' ) ) {
    my $fldtype_array = ( ( exists $fields->{$type} && ref $fields->{$type} eq 'ARRAY' ) ? $fields->{$type} : $fields->{$1} );
    if ( ref $fldtype_array eq 'ARRAY' ) {
      for(my $i = 0; $i < scalar @{$fldtype_array}; $i++) {
        $fldtype_array->[$i]->{$field} = substr($fldtype_array->[$i]->{$field}, $start, $length);
      }
    }
  } elsif (exists $fields->{$type}) {
      $fields->{$type}->{$field} = substr($fields->{$type}->{$field}, $start, $length);
  }
  return 1;
}

sub concatenate {
	my $self   = shift;
	my $fields = shift;
	my $type   = shift;
	my $field  = shift;
	my $rule   = shift;
	my $heap   = shift;
	
	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});
  
	my $typeadd   = $rule->{'action'}->{'typeadd'};
	my $fieldadd  = $rule->{'action'}->{'fieldadd'};	
	my $separator = $rule->{'action'}->{'separator'} || ' ';
	
	$traceobj->{add}->("ARG Field type: $type $field",
			   "ARG typeadd: $typeadd",
			   "ARG fieldadd: $fieldadd",
			   "ARG separator: $separator") 
	if ($self->{msgtrace}->{trace_on});
		
	if(substr($type,0,1) eq '@') {
		if(substr($typeadd,0,1) eq '@' && $typeadd ne $type){ 
			##### FAILURE!!!! #### CANNOT FUSE MULTIPLE APPLES AND ORANGES !!!! ####
			return 'Error - Cannot concatenate '.$type.'.'.$field.' and '.$typeadd.'.'.$fieldadd;
			########################################################
		} else {	
			my $fldadd;
			$type = substr($type,1);
			my $ix = 0;
			foreach my $instance ( @{ $fields->{$type} } ) {
				if(substr($typeadd,0,1) eq '@'){
					my $typeadd1 = substr($typeadd,1);
	
					if($fields->{$typeadd1}[$ix]{$fieldadd} gt ' '){
						$fields->{$type}[$ix]{$field} .= $separator . $fields->{$typeadd1}[$ix]{$fieldadd}; 
					}

					$traceobj->{add}->("ARG Field type1: $type $field",
									"ARG typeadd rep: $typeadd",
									"ARG fieldadd rep: $fieldadd",
									"ARG fldadd $ix - $fields->{$type}[$ix]{$field}") 
									if ($self->{msgtrace}->{trace_on});
				} else {
					$fldadd = $fields->{$typeadd}{$fieldadd};

					if($fldadd gt ' '){
						$fields->{$type}[$ix]{$field} .= $separator . $fldadd; 
					}
	
					$traceobj->{add}->("ARG Field type1: $type $field",
							   "ARG typeadd nrep: $typeadd",
							   "ARG fieldadd nrep: $fieldadd",
							   "ARG fldadd $ix - $fields->{$type}[$ix]{$field}") 
					if ($self->{msgtrace}->{trace_on});
				}				
				$ix++;			
			}
			
			
		}	
	} else {
		if(substr($typeadd,0,1) eq '@') {	
			$typeadd = substr($typeadd,1);
			my $ix = 0;
			foreach my $instance ( @{ $fields->{$typeadd} } ) {
				if($fields->{$typeadd}[$ix]{$fieldadd} gt ' '){
					$fields->{$type}{$field} .= $separator . $fields->{$typeadd}[$ix]{$fieldadd}; 
				}	
				$ix++;		
			}	
		} else {	
  			if($fields->{$typeadd}{$fieldadd} gt ' '){
  				$fields->{$type}{$field} .= $separator . $fields->{$typeadd}{$fieldadd}; 
  			}	
  		  }	
	}

	return 'Success - concatenated';
}

sub strip {
	my $self = shift;
	my $fields = shift;
	my $type   = shift;
	my $field  = shift;
	my $rule   = shift;

	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});

	my $character = $rule->{'action'}->{'character'};
	$fields->{$type}->{$field} =~ s/\Q$character//g;

	return 1;
}

#=== FUNCTION =============================================
#         NAME: upper_case_first
#  DESCRIPTION: Converts the first letter of each word to
#               capitals and the remainder to lower case
#               with the following exceptions:
#               - initials remain capitalised
#               - surname spelling such as MacNay-Smith,
#                 O'Brien and Van Der Heiden are preserved
#               Code sourced from Lingua-EN-NameParse module
#               that is available in CPAN
#      RETURNS: 1
#   PARAMETERS: $self - reference to class
#               $fields - hash reference to fields
#               $type - field type
#               $field - field name to captialize
#               $rule - rule
#==========================================================
sub upper_case_first {
	my $self = shift;
	my $fields = shift;
	my $type   = shift;
	my $field  = shift;
	my $rule   = shift;
	
	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});
	
	# Get current value of field and make
	# everything lowercase
	my $value = lc($fields->{$type}->{$field});
	
	# Now uppercase first letter of every word. By checking on word boundaries,
	# we will account for apostrophes (D'Angelo) and hyphenated names
	$value =~ s/\b(\w)/\u$1/g;

	# Name case Macs and Mcs
	# Exclude names with 1-2 letters after prefix like Mack, Macky, Mace
	# Exclude names ending in a,c,i,o,z or j, typically Polish or Italian
	if ( $value =~ /\bMac[a-z]{2,}[^a|c|i|o|z|j]\b/i  )
	{
		$value =~ s/\b(Mac)([a-z]+)/$1\u$2/ig;

		# Now correct for "Mac" exceptions
		$value =~ s/MacHin/Machin/;
		$value =~ s/MacHlin/Machlin/;
		$value =~ s/MacHar/Machar/;
		$value =~ s/MacKle/Mackle/;
		$value =~ s/MacKlin/Macklin/;
		$value =~ s/MacKie/Mackie/;

		# Portuguese
		$value =~ s/MacHado/Machado/;

		# Lithuanian
		$value =~ s/MacEvicius/Macevicius/;
		$value =~ s/MacIulis/Maciulis/;
		$value =~ s/MacIas/Macias/;
	 }
	elsif ( $value =~ /\bMc/i )
	{
		$value =~ s/\b(Mc)([a-z]+)/$1\u$2/ig;
	}
	# Exceptions (only 'Mac' name ending in 'o' ?)
	$value =~ s/Macmurdo/MacMurdo/;


	# Correct for roman numerals, excluding single letter cases I,V and X,
	# which will work with the above code
	$value=~ s/\b(I{2,3})\b/\U$1/i;  # 2nd, 3rd
	$value =~ s/\b(IV)\b/\U$1/i;      # 4th
	$value =~ s/\b(VI{1,3})\b/\U$1/i; # 6th, 7th, 8th
	$value =~ s/\b(IX)\b/\U$1/i;      # 9th
	$value =~ s/\b(XI{1,3})\b/\U$1/i; # 11th, 12th, 13th
	
	# Update field
	$fields->{$type}->{$field} = $value;
	
	return 1;
}

sub script{
	my $self      = shift;
	my $heap      = shift;
	my $script    = shift;
	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});
	my $returnval = '';

	eval{	
		require $self->{path}.'scripts\\'.$script.'.ibx';
		$returnval = custom_code($heap);
	};

	for my $key (keys %INC) {
		if ($key =~ /$script\.ibx/i) {
			delete $INC{$key};
		}
	}

	return ($@ ?  'Failure - '.$@ : $returnval);
}

1;

