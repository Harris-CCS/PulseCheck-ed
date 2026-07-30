package HIEParser;

## abstract class for parsing HIE XML data
## configuration
##	- hiemap.xml
##		- configuration entries for table/columns which elements map
##		- configuration entries drugdb being used based on site
##		- rules used for mapping xml path values
##

use strict;
use XML::XPath;
use XML::Simple;

use constant {
  'FAIL'    => undef,
  'SUCCESS' => 1
};

our $AUTOLOAD;

## One argument
## ROOT - ibex root i.e. d:\\ibex
## Example: HIEParser->new($ROOT);
##
## Returns object for success
## Returns undef for failure
##
sub new {
	my $class = shift;
	my $root  = shift;

	unless(-d "$root") {
		HIEParser::_seterror("new() invalid argument $!");
		return undef;
	}

	my $self = {};
	bless $self,$class;

	if (ref $self) {
		$self->{'args'}->{'root'} = $root;
		return (defined $self->_init_rules() ? $self : undef);
	} else {
		return undef;
	  }
}

## parse_xmldata()
##
## SUCCESS - returns a hash
##	$hash->{medications}->[n]->{effectivetime}->{low}        = value
##	$hash->{allergies}->[n]->{statuscode}->{code} 	         = value
##	$hash->{advanceddirective}->[n]->{effectiveTime}->{high} = value
##
## 	Below is a nested path appearing multiple times under the entry section
##		- $hash->{advanceddirective}->[n]->{effectiveTime}->[0..n]->{high} = value
##
## FAILURE - returns undef  
##  
##	ARGUMENT IS A HASH REF
##	All key value pairs are listed below
##	
## 	'type'     => ccd or ccr or cda, - required
## 	'site'     => 1,        	 - required
## 	'acctnum'  => acct1234, 	 - required
## 	'personid' => 56789, 		 - required
##	'sections' => ['medications','allergies'] - required (either empty array ref or filtered)
##
## 	'xmldata'  => xml data string usually used with touchpoint - required
##				OR
## 	'filename' => can be a full file path or filename  - required
##			  NOTE: If you pass in just a filename then the file location
##			        is built dynamically. 
##				Example: dynamic build: $ROOT\\link\\ccd\\1\\2009\\personid123\\acctnum123\\filename
##
##			  NOTE: To override the dynamic build you can pass in a fully qualified file path
##				Example: d:\\ibex\\temp\\testccd.xml
##
## 	'sections' => ['medications','allergies','advanceddirectives']
##			OR
## 	'sections' => [] - blank will return an array of all configured sections in hiemap.xml
##		Examples:
##			'sections' => [] - return hash of all defined sections
##			'sections' => ['medications'] - only array of medication values
##			'sections' => ['medications','allergies'] - array of medication and allergy values
##
## Example Request:
##
##	my $object = HIEParser->new($root);
##
sub parse_xmldata {
	my $self = shift;
	my $args = shift;

	## Assign root to args hash ref
	##
	$args->{'root'} = $self->{'args'}->{'root'};

	## Check required arguments
	##
	unless( ref $args eq 'HASH' &&
		$args->{'type'} =~ /\S/  &&
		$args->{'site'} =~ /\d+/ && $args->{'acctnum'} =~ /\S/ &&
		$args->{'personid'} =~ /\S/   && 
		( (exists $args->{'xmldata'}  && $args->{'xmldata'}) ||
		  (exists $args->{'filename'} && $args->{'filename'})) ) {
			HIEParser::_seterror("parse_xmldata() invalid argument");
			return undef;
	}

	## Assign args to object key args
	##
	$self->{'args'} = $args;

	## String or file for xml parse
	##	filepath - ibex\link\ccd\site#\year\personid#\accoutnum#
	##
	if ( exists $args->{'filename'} && $args->{'filename'} ) {
		## Also allows a full path to be passed in, good for testing
		##
		if (! -e "$args->{'filename'}" && $args->{'filename'} !~ /(\\|\/)/) {
			$self->{'filepath'} = $self->{'args'}->{'root'}."\\link\\$args->{'type'}\\$args->{'site'}\\$args->{'personid'}\\$args->{'acctnum'}\\$args->{'filename'}";
		} else {
			## Also allows a full path to be passed in, good for testing
			## Example:
			##   $args->{'filename'} = "c:\\ibex\\link\\SampleCCDDocument.xml";
			##
			$self->{'filepath'} = $args->{'filename'};
		  }
	}

	## Parse xml results
	## 
	$self->_parse_xml();

	return undef unless(defined $self->{'xpath_obj'});

	## At this point map rules loaded and xml data is parsed
	##
	return $self->_map_data_values();
}

## This will use the mapping rules and parsed
## xml data to create the return hash to the caller
## no arguments except $self-{'args'}
## 
## returns hash ref
##
sub _map_data_values {
	my $self = shift;

	## All default mapping values are assigned from 'args' key
	##
	my $type = $self->{'args'}->{'type'};

	## Filter check for sections wanted back
	##
	my $filter_sections = [];

	if ( exists $self->{'args'}->{'sections'}     &&
	     ref $self->{'args'}->{'sections'} eq 'ARRAY' &&
	     scalar(@{$self->{'args'}->{'sections'}}) ) {
		$filter_sections = $self->{'args'}->{'sections'};
	} else {
		## List of defined sections from the hiemap.xml
		## $section is title i.e. ('medications','allergies',...);
		##
		for my $section (keys %{$self->{'maprules'}->{$type}}) {
			push(@{$filter_sections},$section);
		}
	}

	## Begin building results return hash
	##
	my $results = {}; ## return hash ref

	for my $filter (@{$filter_sections}) {
		my $templateid         = $self->{'maprules'}->{$type}->{$filter}->{'templateid'};
		my $templateid_rootval = $self->{'maprules'}->{$type}->{$filter}->{'templateidxmlpath'};
		$results->{$filter}    = [];

		## 'root' code will always be first with sort
		##
		my $rootflag   = 0;
		my $totalroots = scalar(keys %{$self->{'rootpaths'}->{$type}->{$filter}});

		for my $root (sort keys %{$self->{'rootpaths'}->{$type}->{$filter}}) {
			my $rootpath = $self->{'rootpaths'}->{$type}->{$filter}->{$root};
			for my $section ($self->{'xpath_obj'}->find($rootpath)->get_nodelist) {
				my $sectionidval = $section->find($templateid_rootval)->string_value;

				## build xml doc single path vaules also known as 'root' path
				## header example: /ClinicalDocument/author/time/value
				## 	- root tag          - path would be /ClinicalDocument
				## 	- nodepath tag	    -  would be author/time
				## 	- attribute xmlpath -  would be author/time/value
				##
				if ($root eq 'root') {
					## If the request is for the header section
					## then all key/value pairs are off the 0 'entry' 
					## Example: $hash->{'MEDICATIONS'}->[0]->{key1}->{key2} = value;
					##
					if ($filter =~ /header/i) {
						$results->{$filter}->[0] = {};
					}

					for my $rule (@{$self->{'maprules'}->{$type}->{$filter}->{'map'}}) {
						next unless($rule->{'type'} eq 'map' && exists $rule->{'code'} && $rule->{'code'} eq 'root' );
						my ($key1,$key2) = split(/\./,$rule->{'tofield'},2);
						my $value = $section->find($rule->{'xmlpath'});
						$results->{$filter}->[0]->{$key1}->{$key2} = $value->string_value;
					}

					last;
				}

				## Match configured section template id against value in document
				##
				next unless( "$sectionidval" eq "$templateid");

				## array counter for 'entry' or top level tag
				##
				my $entrycounter  = 0;

				## root (0..n) can have nested repeating paths or single paths
				##
				if ($root =~ /[0-9]+/) {
					my $nodespath  = $self->{'maprules'}->{$type}->{$filter}->{'nodepath'}->{$root};
					my $nestrepeat = (split/\//,$nodespath)[0];

					## nested tag level root(0..n) repeat paths
					## this is the 'entry' loop start
					##
					for my $entry_section ($section->find($nestrepeat)->get_nodelist) {
						## entry counter set i.e. $results->{'problems'}->[0] = HASH ref
						## topy level counter
						##
						unless (ref $results->{$filter}->[$entrycounter] eq 'HASH') {
							$results->{$filter}->[$entrycounter] = {};
						}

						## Add nested array values as hash refs
						##
						for my $rule (@{$self->{'maprules'}->{$type}->{$filter}->{'map'}}) {
							next unless($rule->{'type'} eq 'map' &&
								    $rule->{'code'} eq $root);
							my $rulectr   = 0;
							my $multiflag = 0;
							my ($key1,$key2) = split/\./,$rule->{'tofield'},2;

							if ($rule->{'tofield'} =~ /^@/) {
								## Multiple entries
								##
								$key1 =~ s/^\@//;
								$multiflag = 1;
								unless (ref $results->{$filter}->[$entrycounter]->{$key1}->[$rulectr] eq 'HASH') {
									$results->{$filter}->[$entrycounter]->{$key1}->[$rulectr] = {};
								}
							} else {
								unless (ref $results->{$filter}->[$entrycounter]->{$key1} eq 'HASH') {
									$results->{$filter}->[$entrycounter]->{$key1} = {};
									$results->{$filter}->[$entrycounter]->{$key1}->{$key2} = '';
								}

							  }

							## Build Full Path to data source
							##
							$nodespath =~ s/^$nestrepeat//;
							$nodespath =~ s/^\///;
							my $fullpath = "$nodespath/$rule->{'xmlpath'}";

							if ($multiflag) {
								## Find node path objects
								##
								for my $nodepath_section ($entry_section->find($nodespath)->get_nodelist) {
									my $value = $nodepath_section->find($rule->{'xmlpath'})->string_value;
									next if ($results->{$filter}->[$entrycounter]->{$key1}->[$rulectr]->{$key2} =~ /\S/);
									if ($value =~ /\S/) {
										$results->{$filter}->[$entrycounter]->{$key1}->[$rulectr]->{$key2} = $value;
									} else {
										$results->{$filter}->[$entrycounter]->{$key1}->[$rulectr]->{$key2} = '';
									  }
									$rulectr++;
								}
							} else {
								my $value = $entry_section->find("$fullpath")->string_value;
								if ($value =~ /\S/) {
									unless($results->{$filter}->[$entrycounter]->{$key1}->{$key2} =~ /\S/) {
										$results->{$filter}->[$entrycounter]->{$key1}->{$key2} = $value;
									}
								}
							  }
						}
						$entrycounter++;
					}
					next;
				}
			}
		}
	}

        $self->_set( 'parsed_document' => $results );

	return SUCCESS;
}

## filename or xmldata content
##
## filename - path to xml file
## xmldata  - would be raw xml data
## 
## no return value
## 
sub _parse_xml {
	my $self = shift;

	$self->{'xpath_obj'} = undef;

	if (exists $self->{'filepath'} && -e "$self->{'filepath'}") {
		eval{
			unless(open(FH,"$self->{'filepath'}")) {
				HIEParser::_seterror("_parse_xml() failed to open $self->{'filepath'} $!");
				return;
			}
			while(<FH>) {
				$self->{'xmldata'} .= $_;
			}
			close FH;
		};
	} else {
		$self->{'xmldata'} = $self->{'args'}->{'xmldata'};
	  }

	$self->{'xmldata'} = $self->_strip_comments();

	if (exists $self->{'xmldata'} && $self->{'xmldata'} ) {
		eval{
			$self->{'xpath_obj'} = XML::XPath->new(xml => $self->{'xmldata'});
		};
	}

	if ($@) {
		HIEParser::_seterror("_parse_xml() failed to parse xml data $@");
	}
}

## Need to strip comments from XML for XPath module
##
## $self->{'args'}->{'xmldata'} -- set from _parse_xml()
##
sub _strip_comments {
	my $self = shift;

	my $data = do{ local $/;
		       $self->{'xmldata'}
	};

	$data =~ s/<!--(.|\s)*?-->//g;

	return $data;	
}

## Called from constructor
## Returns undef if failure occurs
## Returns true 1 if all mappings were successful
##
sub _init_rules {
	my $self = shift;
	my $root = $self->{'args'}->{'root'}; ## ibex root i.e. "d:\\ibex\\"

	## Configuration file for mapping xpaths
	## and all other data returned in results
	##
	my $hiexmlfile = $root."\\link\\pie\\config\\hiemap.xml";

	unless(-e "$hiexmlfile") {
		HIEParser::_seterror("_init_rules() missing hiemap\.xml config file");
		return undef;
	}

	$self->{'xml_parser'} = $self->_set_xml_parser();

	unless(defined $self->{'xml_parser'}) {
		HIEParser::_seterror("_init_rules() xml_parser not defined from XML::Simple");
		return undef;
	}

	my $xml = $self->{'xml_parser'}->XMLin($hiexmlfile);

	return undef unless(exists $xml->{'instance'}->{'path'});

	## map rules map data values from xml to table entries
	## default rules map data values from arguments 
	## sectionid rules map the section type like medications,
	## allergies to the templateid and associated rules
	
	my $mapping   = {};
	my $tabcols   = {};
	my $rootpaths = {};

	for my $type (keys %{$xml->{'instance'}->{'path'}}) {
		for my $sectitle (keys %{$xml->{'instance'}->{'path'}->{$type}}) {
			for my $sectidrule (@{$xml->{'instance'}->{'path'}->{$type}->{$sectitle}->{'rule'}}) {
				next unless($sectidrule->{'type'} eq 'sectionid');
				## Create array list of all xml root paths
				##
				for my $templateid (@{$sectidrule->{'templateid'}}) {
					my $tablename   = $templateid->{'tablename'};
					my $sectionname = $templateid->{'name'};
					$tabcols->{$type}->{$sectionname} 		         = {};
					$mapping->{$type}->{$sectionname}->{'map'}               = [];
					$mapping->{$type}->{$sectionname}->{'default'}           = [];
					$mapping->{$type}->{$sectionname}->{'templateid'}        = $templateid->{'value'};
					$mapping->{$type}->{$sectionname}->{'nodepath'}          = {};
					$mapping->{$type}->{$sectionname}->{'templateidxmlpath'} = $templateid->{'idxmlpath'};

					## Build root paths and repeat fields for parsing xml
					##
					for my $root (@{$sectidrule->{'root'}}) {
						$rootpaths->{$type}->{$sectionname}->{$root->{'code'}} = $root->{'value'};
						$mapping->{$type}->{$sectionname}->{'nodepath'}->{$root->{'code'}} = $root->{'nodepath'};
					}

					for my $rule (@{$xml->{'instance'}->{'path'}->{$type}->{$sectitle}->{'rule'}}) {
						my %tmprule = %{$rule};
						if ($rule->{'type'} eq 'map') {
							push(@{$mapping->{$type}->{$sectionname}->{'map'}},\%tmprule);
						}
	
						if ($rule->{'type'} eq 'default') {
							push(@{$mapping->{$type}->{$sectionname}->{'default'}},\%tmprule);
						}

						if ($tablename) {
							my ($key1,$key2) = split(/\./,$tmprule{'tofield'},2);
							$key1 =~ s/^\@//;
							$tabcols->{$type}->{$sectionname}->{$tablename}->{$key1}->{$key2} = $tmprule{'tablecol'};
						}
					}

				}
			}
		}
	}

	## All these mappings are set off the constructor for 
	## use by the calling program for processing
	##
	if (scalar(keys %{$mapping})) {
		$self->{'maprules'}    = $mapping;
		$self->{'rootpaths'}   = $rootpaths;
		$self->{'tablemaps'}   = $tabcols;
		return 1;
	} else {
		return undef;
	  }
}

## No arguments
## creates the code ref for XML::Simple
## along with the forcearray xml tags
## and then assigns it to the constructor
##
sub _set_xml_parser {
	my $self = shift;

	my $parser;

	eval{
		$parser  = new XML::Simple(
			'KeyAttr'	=> '',
			'KeepRoot'      => 1,
			'ForceArray' => ['rule','root','templateid','drugdb'],
			'SuppressEmpty' => 1

		) || undef;
	};

	if ($@) {
		HIEParser::_seterror("_set_xml_parser() failed to set xml parse object $@");
	}

	return $parser;
}

## Assign error to package variable
##
## Example:
## HIEParser::_seterror("Error message goes here");
##
sub _seterror {
	${HIEParser::error} .= shift(@_).(exists $ENV{'REQUEST_METHOD'} ? '<br>' : "\n");
}

## Return error value
## Example:
## print HIEParser::lasterror,"\n";
##
sub lasterror {
	return ${HIEParser::error};
}



## parse_section() - return hash ref for parsed CCD section
##
## parameters
##   1. object ( HIEParser object )
##   2. hash ( HIEParser object )
##     key: section value: ccd section, derived from hiemap.xml
##
## return
##   hash ref
##
sub parse_section {
  my ( $self, %args ) = @_;

  if ( exists $args{ 'section'} ) {
    my $tmp = [];
    my $parsed_document = $self->get_parsed_document();
    for my $section ( keys % { $parsed_document } ) {
      if ( $section =~ /^$args{ 'section' }/i ) {
        push( @ { $tmp }, grep { $_; } @ { $parsed_document->{ $section } } );
      }
    }
    return $tmp;
  }
}


## AUTOLOAD() - 2 methods ( get, _set ) 
##
## parameters
##   1. object ( HIEParser object )
##   2. hash ( HIEParser object )
##     key: object property name
##     value: object property name value
##
## return undef if property value not defined
##
sub AUTOLOAD {
  my ( $self, %args ) = @_;

  if ( my ( $property ) = $AUTOLOAD =~ /HIEParser\:+get_(.*)/i ) {
    return ( $self->{ $property } =~ /\S/ ? $self->{ $property } : undef );
  } elsif ( $AUTOLOAD =~ /HIEParser\:+_set/i ) {
      map { $self->{ $_ } = $args{ $_ }; } keys %args;
  } else {
      return undef;
    }
}

1;

