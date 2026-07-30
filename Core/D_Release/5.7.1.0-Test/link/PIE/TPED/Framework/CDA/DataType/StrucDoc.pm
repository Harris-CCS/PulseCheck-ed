#############################################################################
## NAMESPACE CDA::DataType::StrucDoc
#############################################################################
use HL7::DataType;

use strict;

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Br
#############################################################################
package CDA::DataType::StrucDoc::Br;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Caption
#############################################################################
package CDA::DataType::StrucDoc::Caption;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectLinkHtml', 0, -1],
		],
		_choices => {
			'_selectLinkHtml' => [
				['CDA::DataType::StrucDoc::LinkHtml', 'linkHtml', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Footnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Footnote
#############################################################################
package CDA::DataType::StrucDoc::Footnote;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::Content', 'content', , 0],
				['CDA::DataType::StrucDoc::LinkHtml', 'linkHtml', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::RenderMultiMedia', 'renderMultiMedia', , 0],
				['CDA::DataType::StrucDoc::Paragraph', 'paragraph', , 0],
				['CDA::DataType::StrucDoc::List', 'list', , 0],
				['CDA::DataType::StrucDoc::Table', 'table', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::FootnoteRef
#############################################################################
package CDA::DataType::StrucDoc::FootnoteRef;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::IDREF', 'IDREF', 1, undef, undef, undef, 0],
		],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Item
#############################################################################
package CDA::DataType::StrucDoc::Item;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['CDA::DataType::StrucDoc::Caption', 'caption', 0, 1],
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::Content', 'content', , 0],
				['CDA::DataType::StrucDoc::LinkHtml', 'linkHtml', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::Footnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
				['CDA::DataType::StrucDoc::RenderMultiMedia', 'renderMultiMedia', , 0],
				['CDA::DataType::StrucDoc::Paragraph', 'paragraph', , 0],
				['CDA::DataType::StrucDoc::List', 'list', , 0],
				['CDA::DataType::StrucDoc::Table', 'table', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::LinkHtml
#############################################################################
package CDA::DataType::StrucDoc::LinkHtml;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::String', 'name', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'href', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'rel', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'rev', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'title', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectFootnote', 0, -1],
		],
		_choices => {
			'_selectFootnote' => [
				['CDA::DataType::StrucDoc::Footnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Paragraph
#############################################################################
package CDA::DataType::StrucDoc::Paragraph;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['CDA::DataType::StrucDoc::Caption', 'caption', 0, 1],
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::Content', 'content', , 0],
				['CDA::DataType::StrucDoc::LinkHtml', 'linkHtml', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::Footnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
				['CDA::DataType::StrucDoc::RenderMultiMedia', 'renderMultiMedia', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::RenderMultiMedia
#############################################################################
package CDA::DataType::StrucDoc::RenderMultiMedia;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::IDREFS', 'referencedObject', 1, undef, undef, undef, 0],
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['CDA::DataType::StrucDoc::Caption', 'caption', 0, 1],
		],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Sub
#############################################################################
package CDA::DataType::StrucDoc::Sub;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
		],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Sup
#############################################################################
package CDA::DataType::StrucDoc::Sup;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
		],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Text
#############################################################################
package CDA::DataType::StrucDoc::Text;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'mediaType', 0, 'text/x-hl7-text+xml', undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::Content', 'content', , 0],
				['CDA::DataType::StrucDoc::LinkHtml', 'linkHtml', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::Footnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
				['CDA::DataType::StrucDoc::RenderMultiMedia', 'renderMultiMedia', , 0],
				['CDA::DataType::StrucDoc::Paragraph', 'paragraph', , 0],
				['CDA::DataType::StrucDoc::List', 'list', , 0],
				['CDA::DataType::StrucDoc::Table', 'table', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::Title
#############################################################################
package CDA::DataType::StrucDoc::Title;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::String', 'mediaType', 0, 'text/x-hl7-title+xml', undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::TitleContent', 'content', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::TitleFootnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::TitleContent
#############################################################################
package CDA::DataType::StrucDoc::TitleContent;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::TitleContent', 'content', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
				['CDA::DataType::StrucDoc::TitleFootnote', 'footnote', , 0],
				['CDA::DataType::StrucDoc::FootnoteRef', 'footnoteRef', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE CDA::DataType::StrucDoc::TitleFootnote
#############################################################################
package CDA::DataType::StrucDoc::TitleFootnote;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['W3C::XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKEN', 'language', 0, undef, undef, undef, 0],
			['W3C::XMLSchema::NMTOKENS', 'styleCode', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectContent', 0, -1],
		],
		_choices => {
			'_selectContent' => [
				['CDA::DataType::StrucDoc::TitleContent', 'content', , 0],
				['CDA::DataType::StrucDoc::Sub', 'sub', , 0],
				['CDA::DataType::StrucDoc::Sup', 'sup', , 0],
				['CDA::DataType::StrucDoc::Br', 'br', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

1;