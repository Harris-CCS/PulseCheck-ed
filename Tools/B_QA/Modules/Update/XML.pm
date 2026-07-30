#
# Package Update:XML
#
# Parse and Process the CV Entries XML file
#
#
package Update::XML;
use strict;

use XML::Simple;




sub new {
	my ($class, %args) = @_;

  my $self; 
	$self->{'_file'     }   =  $args{'file'} or die "Need filename";
	$self->{'_reader'   }   = XML::Simple->new;
  $self->{'_document' }   = '';

  bless $self, $class;

  $self->_init;

  return $self;
}


# Init function - Open the XML file
sub _init {
	my $self = shift;
  $self->_open_file;

}



# Getters ---------------------------------------------------------------

sub get_file {
  my $self = shift;
  return $self->{'_file'};
}


sub get_reader {
  my $self = shift;
  return $self->{'_reader'};
}


sub get_document {
  my $self = shift;
  return $self->{'_document'};
}


# Setters ---------------------------------------------------------------

sub set_file {
  my ($self, $value) = @_;
  $self->{'_file'} = $value;
}


sub set_reader {
  my ($self, $value) = @_;
  $self->{'_reader'} = $value;
}


sub set_document {
  my ($self, $value) = @_;
  $self->{'_document'} = $value;
}





# Public Functions ------------------------------------------------------


# Parse the XML file into a hash
sub parse_xml {
  my $self = shift;

  my %VERSIONS;

  # Loop through each UPDATE node
  for my $update (@{ $self->get_document()->{'UPDATE'} }) {
    my %version;
    my $current_version;

    # Loop through each element within UPDATE nodes
    for my $element (keys %{ $update }) {
       if( $element eq 'VERSION') {
       	 $current_version = $update->{'VERSION'};
       	 $version{$element} = $update->{$element};
       	 next;
       }

       if($element eq 'AUTHOR'    || $element eq 'DESCRIPTION' || $element eq 'ENTRYDATE'   ||
       	  $element eq 'FINALPROC' || $element eq 'JIRA'        || $element eq 'LAST_EDITOR' ||
       	  $element eq 'LASTSTEP'  || $element eq 'SAFETOFAIL' ) {

          $version{$element} = $update->{$element};
          next;
       }

       if ($element eq 'SCRIPT') {
       	 $version{'SCRIPT'      }  = $update->{'SCRIPT'}->{'content'};
       	 $version{'SCRIPTTARGET'}  = $update->{'SCRIPT'}->{'SCRIPTTARGET'};
       	 $version{'ASYNC'       }  = $update->{'SCRIPT'}->{'ASYNC'};
       	 next;
       }

       if($element eq 'DELETEFILES' || $element eq 'MOVEFILES' || $element eq 'MOVEFOLDER' || $element eq 'SQL') {
         my @actions;
         for my $action (keys %{ $update->{$element} }){

           # Multiple items for this action [SQL, Files, Folders]
           if (ref $update->{$element}->{$action} eq 'ARRAY') {
           	 for my $child (@ {$update->{$element}->{$action} }) {
           	 	  push @actions, $self->_remove_xml_format( $child );
           	 }
           }
           # Single element for this action
           elsif ($update->{$element}->{$action} ) {
             push @actions, $self->_remove_xml_format( $update->{$element}->{$action} )
           }

         }
         $version{$element} = \@actions;
       }

    }

    # Duplicate version, skip this one
    if( exists $VERSIONS{$current_version} ){
    	next;
    } 
    else {
    	$VERSIONS{$current_version} = \%version;
    }
  }

  return %VERSIONS;
}







# Private Functions -----------------------------------------------------


# Open the XML file and store it into object
sub _open_file {
	my $self = shift;

  my $reader = $self->get_reader();
  my $filename   = $self->get_file();

  $self->set_document( $reader->XMLin($filename) );


}



########################################
#	 XML Symbol formats
#		& - &amp;
#		< - &lt;
#		> - &gt;
#		" - &quot;
#		' - &#39;
########################################

sub _remove_xml_format {
	my ($self, $line) = @_;
	if ($line =~ /\&amp/ig) {
		$line =~ s/\&amp\;/\&/ig;
	}
	if ($line =~ /\&lt/ig) {
		$line =~ s/\&lt\;/\</ig;
	}
	if ($line =~ /\&gt\;/ig) {
		$line =~ s/\&gt\;/\>/ig;
	}
	if ($line =~ /\&quot/ig) {
		$line =~ s/\&quot\;/\"/ig;
	}
	if ($line =~ /\&\#39\;/ig) {
		$line =~ s/\&#39\;/\'/ig;
	}
	$line =~ s/\s+$//g;

	return $line;
}

sub _xml_format {
	my ($self, $line) = @_;
	if ($line =~ /\&/g) {
		$line =~ s/\&/\&amp\;/g;
	}
	if ($line =~ /\</g) {
		$line =~ s/\</\&lt\;/g;
	}
	if ($line =~ /\>/g) {
		$line =~ s/\>/\&gt\;/g;
	}
	if ($line =~ /\"/g) {
		$line =~ s/\"/\&quot\;/g;
	}
	if ($line =~ /\'/g) {
		$line =~ s/\'/\&#39\;/g;
	}

	return $line;
}



1;