package IOS::Exception;

use strict;

sub new {
    my ($class, $error_code, $error_message, $error_details, $stacktrace) = @_;
    return bless ({'ErrorCode' => $error_code,
                   'ErrorMessage' => $error_message,
                   'ErrorDetails' => $error_details,
                   'StackTrace' => $stacktrace } => $class);
}

sub error_code {
    my ($self) = @_;
    return $self->{'ErrorCode'};
}

sub error_message {
    my ($self) = @_;
    return $self->{'ErrorMessage'};
}

sub error_details {
    my ($self) = @_;
    return $self->{'ErrorDetails'};
}

sub stacktrace {
    my ($self) = @_;
    return $self->{'StackTrace'};
}

sub set_error_code {
    my ($self, $code) = @_;
    $self->{'ErrorCode'} = $code;    
}

sub set_error_message {
    my ($self, $message) = @_;
    $self->{'ErrorMessage'} = $message;    
}

sub set_error_details {
    my ($self, $details) = @_;
    $self->{'ErrorDetails'} = $details;
}

sub set_stacktrace {
    my ($self, $trace) = @_;
    $self->{'StackTrace'} = $trace;
}

sub stringify {
    my ($self) = @_;
    return sprintf ("%d: %s\n", $self->{'ErrorCode'}, $self->{'ErrorMessage'}, $self->{'ErrorDetails'});    
}

use overload '""' => \&stringify;

1;