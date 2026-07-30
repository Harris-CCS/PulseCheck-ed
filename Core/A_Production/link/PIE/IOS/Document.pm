package IOS::Document;

sub new {
    my ($class, %args) = @_;
    
    my $self = {
        'Title'         => undef,
        'ID'            => undef,        
        'ContentID'     => undef,        
        'MimeType'      => undef,
        'Content'       => undef,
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

sub save {
    my ($self, $path) = @_;
    
    if(open my $fh, '>', $path) {
        binmode $fh;
        syswrite($fh, $self->{'Content'});
        close $fh;
    }
}

1;