###########################################################################
## FILE HL7::Vocabulary::MediaType
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::ApplicationMediaType
## OID: 2.16.840.1.113883.11.14832
## abstDomain: V14832 (C-0-D14824-V14832-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::ApplicationMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'application/dicom'  => '',
			'application/msword' => 'MSWORD',
			'application/pdf'    => 'PDF',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::AudioMediaType
## OID: 2.16.840.1.113883.11.14835
## abstDomain: V14835 (C-0-D14824-V14835-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::AudioMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'audio/basic'    => 'Basic Audio',
			'audio/k32adpcm' => 'K32ADPCM Audio',
			'audio/mpeg'     => 'MPEG Audio Layer 3',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::ImageMediaType
## OID: 2.16.840.1.113883.11.14839
## abstDomain: V14839 (C-0-D14824-V14839-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::ImageMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'image/g3fax' => 'G3Fax Image',
			'image/gif'   => 'GIF Image',
			'image/jpeg'  => 'JPEG Image',
			'image/png'   => 'PNG Image',
			'image/tiff'  => 'TIFF Image',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::ModelMediaType
## OID: 2.16.840.1.113883.11.14848
## abstDomain: V14848 (C-0-D14824-V14848-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::ModelMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'model/vrml' => 'VRML Model',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::MultipartMediaType
## OID: 2.16.840.1.113883.11.14850
## abstDomain: V14850 (C-0-D14824-V14850-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::MultipartMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'multipart/x-hl7-cda-level1' => 'CDA Level 1 Multipart',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::TextMediaType
## OID: 2.16.840.1.113883.11.14825
## abstDomain: V14825 (C-0-D14824-V14825-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::TextMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'text/html'     => 'HTML Text',
			'text/plain'    => 'Plain Text',
			'text/rtf'      => 'RTF Text',
			'text/sgml'     => 'SGML Text',
			'text/x-hl7-ft' => 'HL7 Text',
			'text/xml'      => 'XML Text',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType::VideoMediaType
## OID: 2.16.840.1.113883.11.14845
## abstDomain: V14845 (C-0-D14824-V14845-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType::VideoMediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'video/mpeg'  => 'MPEG Video',
			'video/x-avi' => 'X-AVI Video',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::MediaType
## OID: 2.16.840.1.113883.11.14824
## vocSet: D14824 (C-0-D14824-cpt) 
## ************************************************************************
package HL7::Vocabulary::MediaType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::MediaType::ApplicationMediaType',
			'HL7::Vocabulary::MediaType::AudioMediaType',
			'HL7::Vocabulary::MediaType::ImageMediaType',
			'HL7::Vocabulary::MediaType::ModelMediaType',
			'HL7::Vocabulary::MediaType::MultipartMediaType',
			'HL7::Vocabulary::MediaType::TextMediaType',
			'HL7::Vocabulary::MediaType::VideoMediaType',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
