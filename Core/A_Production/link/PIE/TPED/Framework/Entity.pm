############################################################################
## CLASS Entity
############################################################################
package Entity;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our $AUTOLOAD;

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $properties) = @_;
    if(not defined($properties)) {
        $properties = {};
    }
    return bless({ '_properties' => $properties } => $class);
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHODS AUTOLOAD get/set_<property>
##--------------------------------------------------------------------------
sub AUTOLOAD {
    my ($self, $value) = @_;
    if($AUTOLOAD =~ /::(set|get)_(.+)$/) {
        my ($method, $property) = ($1, $2);
        if ($method eq 'get') {
            return $self->get($property);
        }
        $self->set($property, $value);
    }
}

##--------------------------------------------------------------------------
## METHOD has
##--------------------------------------------------------------------------
sub has {
    my ($self, $property) = @_;
    return exists $self->{'_properties'}->{$property};    
}

##--------------------------------------------------------------------------
## METHOD get
##--------------------------------------------------------------------------
sub get {
    my ($self, $property) = @_;
    if (not exists $self->{'_properties'}->{$property}) {
        die __PACKAGE__."::get: property '$property' does not exist";
    }
    return $self->{'_properties'}->{$property};
}

##--------------------------------------------------------------------------
## METHOD init
##--------------------------------------------------------------------------
sub init {
    my ($self, $values) = @_;
    
    if (ref $values ne 'HASH') {
        die __PACKAGE__."::init argument must be a hash reference";
    }
    foreach my $property (keys %$values) {
        my $value = $values->{$property};
        if (UNIVERSAL::can($self->{'_properties'}->{$property}, 'init')) {
            $self->{'_properties'}->{$property}->init($value);
            next;
        }
        $self->{'_properties'}->{$property} = $value;
    }
}

##--------------------------------------------------------------------------
## METHOD not_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    foreach my $value (values %{$self->{'_properties'}}) {
        return 1 if defined($value);
    }
    return 0;
}

##--------------------------------------------------------------------------
## METHOD set
##--------------------------------------------------------------------------
sub set {
    my ($self, $property, $value) = @_;
    if (not exists $self->{'_properties'}->{$property}) {
        die __PACKAGE__."::set: property '$property' does not exist";
    }
    if (UNIVERSAL::isa($self->{'_properties'}->{$property}, 'Entity')) {
        return $self->{'_properties'}->{$property}->init($value);
    }
    $self->{'_properties'}->{$property} = $value;
}

1;