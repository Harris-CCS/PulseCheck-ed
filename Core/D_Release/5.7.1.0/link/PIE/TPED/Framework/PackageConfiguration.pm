############################################################################
## CLASS PackageConfiguration
############################################################################
package PackageConfiguration;

use strict;

use vars ('$AUTOLOAD');
use Digest::MD5;
use Fcntl qw(:flock LOCK_EX);
use File::stat;
use XML::Simple;
use Win32;

$XML::Simple::PREFERRED_PARSER = "XML::Parser";

############################################################################
## CONSTANTS
############################################################################

############################################################################
## GLOBAL VARIABLES
############################################################################
our $CONFIGURATION_HOME = ".";

############################################################################
## CONSTRUCTOR
############################################################################
sub new {
    my ($class, %args) = @_;
	## valid keys of %args: 'path', 'file'
    defined ($args{'package'}) ||
		die "undefined package name";
	my $location = $args{'path'} || $CONFIGURATION_HOME;
	my $filename = $args{'file'} || 'PackageConfiguration.xml';
	my $path = -f $location? $location : $location."\\".$filename;
	$path = Win32::GetFullPathName($path);
    -f $path ||	die "can't locate the configuration file ($path)";

	my $self = bless ({
		'_value' 	=> {},
		'_object'	=> $args{'package'},
		'_path'		=> $path,
		'_digest'	=> new Digest::MD5()
	} => $class);

    $self->init();
	
    return $self;
}

############################################################################
## METHODS
############################################################################
##--------------------------------------------------------------------------
## init
##--------------------------------------------------------------------------
sub init {
    my ($self) = @_;
	my $object = $self->{'_object'};
    my $xml = XMLin($self->{'_path'},
					'KeyAttr' => {'face'=>'name', 'set'=>'name' },
					'ForceArray' => ['face'], SuppressEmpty=>'');
	defined($xml->{'options'}->{$object}) ||
		die "can't find configuration values for $object";
    foreach my $key (sort keys %{$xml->{'options'}->{$object}->{'set'}}){
        $key =~ /^(\d+_)?(.+)$/;
		my $name = $2;
		my $value = $xml->{'options'}->{$object}->{'set'}->{$key}->{'val'};
		$value =~ s/^\s+|\s+$//g;
        $self->set($name, $value);
    }
}

##--------------------------------------------------------------------------
## check
##--------------------------------------------------------------------------
sub check {
	my ($self) = @_;

	open INPUT, $self->{'_path'};
	binmode INPUT;
	$self->{'_digest'}->addfile(\*INPUT);
	close INPUT;
	my $checksum = $self->{'_digest'}->hexdigest;
	if ($checksum ne $self->{'_checksum'}) {
		$self->init();
		return ($self->{'_checksum'} = $checksum);
	}
	
	return 0;
}

##--------------------------------------------------------------------------
## name
##--------------------------------------------------------------------------
sub name {
    my ($self) = @_;	
	return $self->{'_name'};
}

##--------------------------------------------------------------------------
## get
##--------------------------------------------------------------------------
sub get {
    my ($self, $name) = @_;	
	return $self->{'_value'}->{$name};
}

##--------------------------------------------------------------------------
## set
##--------------------------------------------------------------------------
sub set {
    my ($self, $name, $value) = @_;	
	$self->{'_value'}->{$name} = $value;
}

1;

__END__