#!/perl/bin/perl
package Update::Templater;
use strict;

use HTML::TEMPLATE;
use Update::Config;



sub new {
  my ($class, %args) = @_;

  my %params_ref = {};
  my %loop_data_ref = {};

  my $self = {};

  $self->{'_filename'}          = $args{'filename'} || '';
  $self->{'_non_default_path'}  = $args{'non_default_path'} || 0;
  $self->{'_params'  }          =  \%params_ref;
  $self->{'_loop_data'}          = \%loop_data_ref;


  bless $self, $class;

  $self->_init();


  return $self;

}


sub _init {
	my $self = shift;
  $self->param('WEBROOT', URI_ROOT);
  $self->param('TEMPLATE_ROOT', TEMPLATE_ROOT);

  if (defined $self->{'_filename'}) {
  	# $self->_get_template();
  }

 
}


# Accessors -----------------------

sub get_filename {
  my $self = shift;
  return $self->{'_filename'};
}


sub get_loop_data {
  my $self = shift;
  if (% {$self->{'_loop_data'} }) {
    return % {$self->{'_loop_data'} }
  }
  return undef;
}


sub get_non_default_path {
  my $self = shift;
  return $self->{'_non_default_path'};
}


sub get_params {
  my $self = shift;
  return %{ $self->{'_params'} };
}


sub get_template {
  my $self = shift;
  return $self->{'_template'};
}

# Mutators  -----------------------

sub set_filename {
  my ($self, $value) = @_;
  $self->{'_filename'} = $value;
}


sub set_non_default_path {
  my ($self, $value) = @_;
  $self->{'_non_default_path'} = $value;
}

# Public Functions -----------------------------------------------------------------


sub clear_params {
  my ($self) = @_;

  my %new_params;
  my %new_loop_data;

  $self->{'params'} = \%new_params;
  $self->{'_loop_data'} = \%new_loop_data;
}




sub output {
  my ($self) = @_;

  $self->_open_template();
  $self->_pass_params();
  $self->_pass_loop_data();
  return $self->get_template()->output;


}




# Insert a param for the template
# ARGUMENTS - Key    [Parameter Name]
#             Value  [Parameter Value]
sub param {
	my ($self, $key, $value) = @_;

	$self->{'_params'}->{$key} = $value;

}




# Insert hash {key => ref} for TMPL_LOOP data
# ARGUMENTS  -  Key name
#               Array reference
sub param_loop_data {
  my ($self, $key, $loop_data_ref) = @_;
    #   print ref $loop_data_ref;
    # $loop_data_ref->{'WEBROOT'} = WEBROOT;
    # $loop_data_ref->{'TEMPLATE_ROOT'} = TEMPLATE_ROOT;

  $self->{'_loop_data'}->{$key} = $loop_data_ref;

}





sub set_permissions {
  my ($self, $permissions) = @_;

  $self->param('PERMISSIONS_ADMIN',  $permissions->{'PERMISSIONS_ADMIN'});
  $self->param('PERMISSIONS_DEVELOPER', $permissions->{'PERMISSIONS_DEVELOPER'});
  $self->param('PERMISSIONS_SUPPORT', $permissions->{'PERMISSIONS_SUPPORT'});


}





# Private Functions -----------------------------------------------------------------

# Create the HTML Template object and retrieve it
sub _open_template {
	my ($self) = @_;
	my $filename = $self->get_filename();
	unless($self->get_non_default_path() == 1){
    $filename = WEBROOT."templates/$filename.tmpl";
	}
	$self->{'_template'} = HTML::Template->new('filename'          => $filename,
	                                           'die_on_bad_params' => 0,
                                             'global_vars'       => 1,
	                                          );
}



sub _pass_params {
	my $self = shift;

  my %params = $self->get_params();

	while (my ($key, $value) = each %params) {
		$self->get_template()->param($key, $value);
	}
}




sub _pass_loop_data {
  my $self = shift;

  my %loop_data = $self->get_loop_data();

  if (!%loop_data) {
    return;
  }

  while (my ($key, $value) = each %loop_data) {
    $self->get_template()->param($key => $value);
  }
}



1;