###########################################################################
## FILE HL7::Vocabulary::URLScheme
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::URLScheme
## OID: 2.16.840.1.113883.11.14866
## vocSet: D14866 (C-0-D14866-cpt) 
## ************************************************************************
package HL7::Vocabulary::URLScheme;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'fax'    => 'Fax',
			'file'   => 'File',
			'ftp'    => 'FTP',
			'http'   => 'HTTP',
			'mailto' => 'Mailto',
			'mllp'   => '',
			'modem'  => 'Modem',
			'nfs'    => 'NFS',
			'tel'    => 'Telephone',
			'telnet' => 'Telnet',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
