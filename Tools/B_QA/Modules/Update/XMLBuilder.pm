#
#
# Builds the CV Entry XML - Could not import a proper XML Generator,
#   so needed to create a basic one. Functionality pretty limitted
package Update::XMLBuilder;

use strict;
use warnings;



sub new {
	my ($class, %args) = @_;

	my $self = {};


	$self->{'_root'}  =   $args{'root'};
  $self->{'_xml'}   =   '';

	bless $self, $class;

	return $self
}


# --------------------------------------------------
# Getter Functions ---------------------------------
# --------------------------------------------------


sub get_root {
  my $self = shift;
  return $self->{'_root'};
}


sub get_xml {
  my $self = shift;
  return $self->{'_xml'};
}



# --------------------------------------------------
# Setter Functions ---------------------------------
# --------------------------------------------------


sub set_root {
  my ($self, $value) = @_;
  $self->{'_root'} = $value;
}


# Appends to the running xml build
sub set_xml {
  my ($self, $value) = @_;
  $self->{'_xml'} .= $value;
}






# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Create the root element with optional attributes
# ARGUMENTS  - * root       [root tag name]
#                attributes [hashref, attr=>val]
sub create_root {
	my ($self, $root, $attributes) = @_;

  my $xml = "<$root";

  if (defined $attributes) {
     while (my ($attribute, $value) = each %{ $attributes }) {
       $xml .= " $attribute=\"$value\"";
     }
  }

  $xml .= '>';

  $self->set_xml( $xml );
  
  print Dumper $xml;
}











# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------



1;