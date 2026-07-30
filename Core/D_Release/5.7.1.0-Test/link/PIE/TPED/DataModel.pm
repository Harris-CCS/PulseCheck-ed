############################################################################
## CLASS DataModel
############################################################################
package DataModel;

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
sub get {
    my ($self, $name) = @_;
    if (not exists $self->{'_objects'}->{$name}) {
        die __PACKAGE__."::get: object '$name' does not exist";
    }
    return $self->{'_objects'}->{$name};
}

sub set {
    my ($self, $name, $object) = @_;

    return $self->{'_objects'}->{$name} = $object;
}

1;