package HipChat;

use strict;
use LWP::UserAgent;
use URI::Escape;

sub new {
	my $class = shift;
	my %args = @_;

	my $self = bless {}, $class;
	if(%args) {
		foreach my $arg ('token', 'name') {
			$self->{$arg} = $args{$arg};
		}
	}
	return undef unless $self->{'token'};
	$self->{'ua'} = LWP::UserAgent->new();
	return $self;
}

sub send_message {
	my $self = shift;
	my %args = @_;

	return undef unless $args{'room'} && $args{'message'};
	return undef unless $args{'name'} || $self->{'name'};
	my $room = uri_escape($args{'room'});
	my $from = uri_escape($args{'name'} || $self->{'name'});
	my $message = uri_escape($args{'message'});
	my $message_format = $args{'message_format'} || 'text';
	my $color = $args{'color'} || 'yellow';
	my $content = "room_id=$room&from=$from&message=$message&message_format=$message_format&color=$color";
	my $response = $self->{'ua'}->post(
		"https://api.hipchat.com/v1/rooms/message?format=json&auth_token=$self->{'token'}",
		'Content' => $content
	);
	return $response->is_success();
}

1;