## verify access to the program and all methods for 
## \ibex\link\pie\modules\HIE\ProvideAndRegister.pm
##
BEGIN {
	use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );

	our ($root,$ibexroot,$modroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ( $key =~ /ibex pie/i ) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			last;
		}
	}

	push @INC,$ibexroot,$modroot;
}

use strict;
use Test::More tests => 15;

use_ok('HIE::ProvideAndRegister');
my $mod;
eval { $mod = new HIE::ProvideAndRegister(_set_args()); };
ok(! $@,"_new() instance created"); 
isa_ok( $mod,'HIE::ProvideAndRegister' );
eval { $mod->init(_set_args()); };
ok(! $@,"init() arguments successfully set");
ok($mod->_check_config(),"_check_config() arguments are set in local \$args hash");

my ($soap_envelope) = $mod->get_meta() =~ /(<soapenv\:Envelope.*soapenv\:Envelope>)/is;
ok($soap_envelope !~ /\x0D|\x0A/,"get_meta() soap envelope new line values hex 0D and hex 0A stripped");
ok($mod->get_docid(),"get_docid() returned document id value");
ok($mod->get_subsetid(),"get_subsetid() returned submission set id value");
ok($mod->get_content_type(),"get_content_type() returned content type header string");
ok($mod->_get_value('personid'),"AUTOLOAD _get_value('personid') person id value returned");

eval{$mod->get_value('personid');};
ok($@,"AUTOLOAD invalid method call captured");

ok(length($mod->_set_uuid()) == 32,"AUTOLOAD _set_uuid() returned UUID value 32 characters long");

my $uuid1 = $mod->_set_uuid();
my $uuid2 = $mod->_set_uuid();
ok($mod->_set_provider_content_type($uuid1,$uuid2) =~ /$uuid1/,"_set_provider_content_type() content type header");

can_ok($mod,'_reset_config');
can_ok($mod,'DESTROY'); 

exit;

sub _set_args {
return {
          'patinfo' => {
                         'ibex' => '20110303110115',
                         'medrec' => 'mrn897003',
                         'withdraw' => 'N',
                         'mname' => '',
                         'fname' => 'Test',
                         'addressinfo' => undef,
                         'dob' => '19700129',
                         'person' => 'e776c7b65e2d410',
                         'lname' => 'Ecd',
                         'acctnum' => 'a897003',
                         'gender' => 'M'
                       },
          'soapelens' => 'wsa',
          'namespace' => undef,
          'language' => undef,
          'multi_pix' => 0,
          'author' => 'PulseCheck Hospital',
          'schema' => 'xmlns:wsa="http://www.w3.org/2005/08/addressing"
xmlns:soapenv="http://www.w3.org/2003/05/soap-envelope"',
          'includetimezone' => '0',
          'soapenvns' => 'soapenv',
          'noderep' => {
                         '' => {
                               'noderepcode' => '2.16.840.1.113883.3.205.300',
                               'idtype' => 'docid',
                               'codingscheme' => {
                                                 'name' => '',
                                                 'val' => '2.16.840.1.113883.3.205'
                                               },
                               'classscheme' => {
                                                  'val' => ''
                                                },
                               'type' => 'noderep',
                               'section' => 'extrinsic',
                               'description' => 'Source System Identification',
                               'display' => {
                                            'val' => 'Picis EMR Source System'
                                          }
                             },
                         'urn:uuid:f0306f51-975f-434e-a61c-c59651d33983' => {
                                                                            'noderepcode' => '34108-1',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => 'LOINC'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:f0306f51-975f-434e-a61c-c59651d33983'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'Outpatient Evaluation And Management'
                                                                                       }
                                                                          },
                         'urn:uuid:f4f85eac-e6cb-4883-b524-f2705394840f' => {
                                                                            'noderepcode' => '1.3.6.1.4.1.21367.2006.7.101',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => 'Confidential',
                                                                                              'val' => 'Connect-a-thon confidentialityCodes'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:f4f85eac-e6cb-4883-b524-f2705394840f'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'Clinical-Staff'
                                                                                       }
                                                                          },
                         'urn:uuid:41a5887f-8865-4c09-adf7-e362475b143a' => {
                                                                            'noderepcode' => 'History and Physical',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => 'Connect-a-thon classCodes'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:41a5887f-8865-4c09-adf7-e362475b143a'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'History and Physical'
                                                                                       }
                                                                          },
                         'urn:uuid:cccf5598-8b07-4b77-a05e-ae952c785ead' => {
                                                                            'noderepcode' => 'General Medicine',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => 'Connect-a-thon practiceSettingCodes'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:cccf5598-8b07-4b77-a05e-ae952c785ead'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'General Medicine'
                                                                                       }
                                                                          },
                         'urn:uuid:f33fb8ac-18af-42cc-ae0e-ed0b0bdb91e1' => {
                                                                            'noderepcode' => 'OF',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => '2.16.840.1.113883.5.11'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:f33fb8ac-18af-42cc-ae0e-ed0b0bdb91e1'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'OF'
                                                                                       }
                                                                          },
                         'urn:uuid:a09d5840-386c-46f2-b5ad-9c3699a4309d' => {
                                                                            'noderepcode' => 'CDAR2/IHE 1.0',
                                                                            'idtype' => 'docid',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => 'Connect-a-thon formatCodes'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:a09d5840-386c-46f2-b5ad-9c3699a4309d'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'extrinsic',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'CDAR2/IHE 1.0'
                                                                                       }
                                                                          },
                         'urn:uuid:aa543740-bdda-424e-8c96-df4873be8500' => {
                                                                            'noderepcode' => 'History and Physical',
                                                                            'idtype' => 'subset',
                                                                            'codingscheme' => {
                                                                                              'name' => '',
                                                                                              'val' => 'Connect-a-thon contentTypeCodes'
                                                                                            },
                                                                            'classscheme' => {
                                                                                               'val' => 'urn:uuid:aa543740-bdda-424e-8c96-df4873be8500'
                                                                                             },
                                                                            'type' => 'noderep',
                                                                            'section' => 'registry',
                                                                            'description' => 'Affinity Domain Codes',
                                                                            'display' => {
                                                                                         'val' => 'History and Physical'
                                                                                       }
                                                                          }
                       },
          'person' => 'e776c7b65e2d410',
          'providerid' => '1.3.6.1.4.1.21367.2009.1.2.1.',
          'idtype' => '1.3.6.1.4.1.21367.2005.3.7',
          'endpoint' => 'http://ihexds.nist.gov:9080/tf6/services/xdsrepositoryb'
        };
}
