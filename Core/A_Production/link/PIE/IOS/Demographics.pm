package IOS::Demographics;

sub new {
    my ($class, %args) = @_;
 
    my $self = {
        'ID'                    => undef,
        'AccountNumber'         => undef,
        'AddressLine'           => undef,
        'AddressLine2'          => undef,
        'AssigningAuthority'    => undef,
        'BusinessPhone'         => undef,
        'City'                  => undef,
        'Country'               => undef,
        'DateOfBirth'           => undef,
        'EthnicGroup'           => undef,
        'FirstName'             => undef,
        'Gender'                => undef,
        'HomePhone'             => undef,
        'Language'              => undef,
        'LastName'              => undef,
        'MaritalStatus'         => undef,
        'MiddleName'            => undef,
        'MothersMaidenName'     => undef,
        'MedicalRecordNumber'   => undef,
        'PostalCode'            => undef,
        'Race'                  => undef,
        'Religion'              => undef,
        'SocialSecurityNumber'  => undef,
        'Street'                => undef,
        'State'                 => undef,
        'Suffix'                => undef,   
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

sub get_property_names {
    my ($self) = @_;
    return keys %{$self};
}

sub get_defined_fields {
    my ($self) = @_;
    my @defined_fields;
    foreach my $property (keys %{$self}) {
        if ($self->{$property}) {
            push @defined_fields, $property;
        };
    }
    return @defined_fields;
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