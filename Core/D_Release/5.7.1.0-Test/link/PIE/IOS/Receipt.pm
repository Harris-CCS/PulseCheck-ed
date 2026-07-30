package IOS::Receipt;

sub new {
    my ($class, $document_id, $set_id) = @_;
    return bless({'DocumentID' => $document_id, 'SetID' => $set_id} => $class);
}

sub get {
    my ($self, $name) = @_;
    return $self->{$name};
}

sub set {
    my ($self, $name, $value) = @_;
    if (exists $self->{$name}) {
        $self->{$name} = $value;
    }
}

1;