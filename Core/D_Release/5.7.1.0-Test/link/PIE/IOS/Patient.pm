package IOS::Patient;

sub new {
    my ($class, %args) = @_;
    
    my $self = {
        'ID'            => undef,
        'FirstName'     => undef,
        'LastName'      => undef,
        'MiddleName'    => undef,
        'Gender'        => undef,
        'DateOfBirth'   => undef,
    };
    if (%args) {
        foreach my $property (keys %args) {
            if (exists $self->{$property}) {
                $self->{$property} = $args{$property};
            };
        }     
    }
    return bless ($self => $class);
}

sub get {
    my ($self, $property) = @_;
    if (not exists $self->{$property}) {
        die __PACKAGE__." does not have the property '$property'\n";
    }
    return $self->{$property};
}

sub set {
    my ($self, $property, $value) = @_;
    if (not exists $self->{$property}) {
        die __PACKAGE__." does not have the property '$property'\n";
    }
    $self->{$property} = $value;
}

1;