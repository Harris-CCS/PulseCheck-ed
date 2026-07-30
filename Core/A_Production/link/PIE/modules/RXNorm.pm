package RXNorm;

## Used for converting allergy and drug codes to multum and fdb 
##
use strict;
use TPED::DB;

use constant {
	'FDBCODE'    => 'NDDF',
	'MULTUMCODE' => 'MMSL',
	'RXNORMCODE' => 'RXNORM'
};

my $error;

## one argument "optional"
##
## TPED::DB object 
##
sub new {
	my $class   = shift;
	my $tped_db = shift;
	my $self = {};
	bless($self,$class);

	ref $self ? $self->_init($tped_db) : undef;
}

## Setup DB connection and verify connection to RXNORM DB
##
## arguments - none
## return 1 for success, undef for failure
##
sub _init {
	my $self = shift;
	my $dbh  = shift;

	$self->{'db'} = (defined $dbh ? $dbh : TPED::DB->new());

	unless ( ref $self->{'db'} eq 'TPED::DB' ) {
		RXNorm::_set_error("_init() Failed to connect to RXNORM database");
		return undef;
	}

	return $self;
}

## METHODS
##	new()
##	  - new method will create constructor and verify a rxnorm DB is available
##
##	convert()
##	  - used for converting inbound rxnorm to fdb or multum
##
##                    one argument - HASH REF that contains four key/value pairs
##			from  - this is the database type source rxnorm 
##			to    - this is the database type destination fdb or multum
##			code  - this is the value associated for conversion (rxnorm code)
##
##	Inbound caller example - "translating from rxnorm code"
##
##		my $rx_object = RXNorm->new();
##
##		my $results = $rx_object->convert({from  => 'rxnorm',
##						   to    => 'fdb',
##						   code  => 238584 ## rxnorm code
##		});
##
##		Example: Success returns hash for allergy and medication category and class:
##			$HASH=>{multum#|gcn seq#} = (dnum|rhicl);
##		
##		Example: Failure returns $HASH = undef 
##
##	Outbound caller example - "translating to rxnorm code"
##
##		my $results = $rx_object->convert({from   => 'multum',
##						   to     => 'rxnorm',
##						   code   => 238584 ## (multum # or GCN sequeunce #),
##		});
##
##	    Return hash examples
##	    NOTE: rxcui and code are same value in rxnorm
##
##		Success
##		$HASH->{'multum_column_value'} = multum column value
##		$HASH->{'drug_column_value'}   = drugid value
##
##		Failure
##		$HASH->{'multum_column_value'} = undef
##		$HASH->{'drug_column_value'}   = undef
##
sub convert {
	my $self = shift;
	my $args = shift;

	## Check Argument hash
	##
	unless(ref $args eq 'HASH') {
		RXNorm::_set_error("convert() Argument is not a hash ref");
		return undef;
	}

	## Check required fields
	##
	for my $key (qw(from to code)) {
		unless (exists $args->{$key} && $args->{$key}) {
			RXNorm::_set_error("convert() Missing $key hash key value setting from argument");
			return undef;
		}
	}

	$self->{'args'} = $args;

	## Outbound ("multum|fdb" to rxnorm)
	##
	if ($args->{'to'} =~ /rxnorm/i) {
		## Translate to RxNorm Code from multum or fdb
		##
		return $self->_translate_to_rxnorm();
	}

	## inbound (rxnorm to ("multum|fdb"))
	##
	my $results = {};

	## First check new FDB conversion table if converting to FDB
	##
	if ( exists $args->{'source'} && $args->{'source'} eq 'ALLERGY' && $args->{'to'} =~ /fdb/i) {
		$results = $self->_check_fdb_conversion_table($args->{'code'});
		if ( defined $results 			    && 
		     exists $results->{'drug_column_value'} &&
		     $results->{'drug_column_value'} =~ /\S/ ) {
			return $results;
		}
	}

	## Translate (rxnorm to (fdb or multum))
	##
	## Get mulutm column value
	## gets the gcn seq# or multum#
	## $args->{ 'code' } is the rxcui value in rxnconso table from rxnorm DB
	##
	my $multum_column_val = $self->_get_multum_column_id( $args->{ 'to' }, $args->{ 'code' } );

	unless(defined $multum_column_val) {
		$results->{'multum_column_value'} = undef;
		$results->{'drug_column_value'}   = undef;
		return $results;
	}

	## Get drug id value for gcn seq# or multum#
	##
	my $drugid_val = $self->_get_drug_id($multum_column_val);

	$results->{'multum_column_value'} = (defined $multum_column_val ? $multum_column_val : undef);
	$results->{'drug_column_value'}   = (defined $drugid_val ? $drugid_val : undef);

	return $results;	
}

## For inbound allergy conversions
## and for FDB only
##
## Translate rxnorm code the "rxcui" to the hicl
##
## parameters 2
##	1. object
##	2. rxnorm code
##
## returns null or HICL code
##
sub _check_fdb_conversion_table	{
	my ( $self, $code ) = @_;

	my $hicl;
	my $results = {};

	## Using TOP 1 because the table has duplicate rows
	##
	eval { $hicl = $self->{'db'}->exec_sql(
			"SELECT TOP 1 hicl FROM ".
			"fdb_conv_rxnorm WHERE rxcui = '$code'",'touchpoint')->[0]->{'hicl'};
	};

	if ( $@ || $hicl !~ /\S/ ) {
		print STDERR __PACKAGE__."::_check_fdb_conversion_table() eval error: [$@] HICL value: $hicl\r\n";
		return undef;
	}

	if ( length($hicl) < 6 ) {
		$results->{'drug_column_value'} = 'L'.('0' x ( 6 - length($hicl) )).$hicl;
	} elsif ( length($hicl) > 6 ) {
		$results->{'drug_column_value'} = 'L'.substr($hicl,-6);
	} else {
		$results->{'drug_column_value'} = 'L'.$hicl;
	  }

	return $results;
}

## rxnorm to multum - medications
## 2 arguments
## type (multum or fdb)
## rxcui (rxnorm rxcui value)
##
## return is multum_column value either
##	multum number
##	gcn sequence value
##
sub _get_multum_column_id {
	my $self  = shift;
	my $type  = shift;
	my $rxcui = shift; ## RxNorm rxcui
	my $multum_column_id;

	my $sab = ($type =~ /multum/i ? MULTUMCODE : FDBCODE);

	## Multum or FDB difference
	##
	my $tty = ($type =~ /multum/i ? 'CD' : 'CDA');

	eval { $multum_column_id = $self->{'db'}->exec_sql(
				"SELECT code FROM rxnconso WHERE rxcui = '$rxcui' ".
				"AND sab = '$sab' AND tty = '$tty' AND suppress = 'N'",'rxnorm');
	};
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
		return undef;
	}

	unless(scalar(@{$multum_column_id})) {
		## FDB can be matched on two types use CDA as primary and if fails use CDC
		##
		if ($tty =~ /cda/i) {
			$tty = 'CDC';
			eval {$multum_column_id = $self->{'db'}->exec_sql(
					"select code from rxnconso where rxcui = '$rxcui' ".
					"AND sab = '$sab' AND tty = '$tty' AND suppress = 'N'",'rxnorm');
			};
			if ($@) {
				print STDERR (caller(0))[3]." - $@\r\n";
				return undef;
			}
		}
	}

	unless(scalar(@{$multum_column_id}) == 1) {
		RXNorm::_set_error("_get_multum_column_id() undef returned multiple codes returned from rxconso for MMSL rxcui: $rxcui ");
		return undef;
	}

	return ($multum_column_id->[0]->{'code'} =~ /\S/ ? $multum_column_id->[0]->{'code'} : undef);
}

## Get the drug id from multum_denorm
## one argument
## multum column value
##
## Success
## returns drug column value match
##
## Failure
## returns undef
##
sub _get_drug_id {
	my $self = shift;
	my $drug_id;

	## This can be GCN or Multum Number
	##
	my $multum_column = shift;

	eval {$drug_id = $self->{'db'}->exec_sql(
			"select distinct drug from multum_denorm ".
			"where multum = '$multum_column'",'multum')->[0]->{ 'drug' };
	};
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
		return undef;
	}

	unless($drug_id =~ /\S/) {
		RXNorm::_set_error("_get_drug_id() undef returned no distinct drugcat from multum_denorm for multum: $multum_column");
		return undef;
	}

	return $drug_id;
}

## This will take an existing fdb or mulutm and transform it back to rxnorm code
##
## to   - (rxnorm)
## from - (fdb or multum)
## code - (multum number or fdb GCN Sequence Number)
##
## return will be hasref with rxnorm code and value
##	{'rxnormcode'} = value - sucess
##	{'rxnormcode'} = undef - failure or no code
##
sub _translate_to_rxnorm {
	my $self = shift;

	my $code   = $self->{'args'}->{'code'};
	my $from   = $self->{'args'}->{'from'};

	## Validate arguments
	##
	unless($from =~ /(multum|fdb)/i && $code =~ /\S/) {
		RXNorm::_set_error(__PACKAGE__.'_translate_to_rxnorm() invalid arguments check type, from and code');
		return undef;
	}

	my $results;

	## Currently supporting FDB to rxnorm
	##
	if ( $from =~ /fdb/i ) {
		my $hicl = $code;

		## convert rhicl to hicl
		## only codes that start with R or L
		##
		if ($code =~ /^r/i) {
			my $sql = "SELECT drug FROM multum_dname WHERE drug LIKE 'L%' AND ". 
				  "brand = (SELECT TOP 1 brand FROM multum_dname WHERE drug = '$code')";
			eval { $hicl = $self->{'db'}->exec_sql($sql,'multum')->[0]->{'drug'}; };
			if ($@) {
				RXNorm::_set_error(__PACKAGE__.'_translate_to_rxnorm()'.$@);
				return undef; 
			}
		}

		## Check to see if code is HICL and remove L from beginning of code
		##
		return undef unless ( $hicl =~ /^l/i && $hicl =~ s/^l//i );

		## If the code is longer than 6 characters strip off leading characters
		##
		$hicl = substr($hicl,-6) unless ( length($hicl) < 7 );

		eval { $results = $self->{'db'}->exec_sql(
				"SELECT rxcui AS code, rxcui_description AS description FROM ".
				"fdb_conv_rxnorm WHERE hicl = '$hicl'",'touchpoint')->[0];
		};

		if ($@) {
			RXNorm::_set_error(__PACKAGE__.'_translate_to_rxnorm()'.$@);
			return undef; 
		}
	}

	return ( scalar(keys %{$results}) ? $results : undef );
}

sub lasterror {
	return $error;
}

sub _set_error {
	$error .= shift(@_).(exists $ENV{'REQUEST_METHOD'} ? '<br>' : "\n");
}

1;
