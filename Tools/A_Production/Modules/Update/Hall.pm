package Update::Hall;

use strict;
use warnings;
use LWP::UserAgent;
use URI::Escape;

# Post messages directly to Hall


sub new {
  my $class = shift;
  my %args = @_;


  my $self = {};

  $self->{ 'apiKey'  } = $args{'apiKey'}  || die "Need Room API Key to post messages to";
  $self->{ 'message' } = $args{'message'} || die "Need message to post";
  $self->{ 'title'   } = $args{'title'}   || "CV Entries";

  $self->{'ua'} = LWP::UserAgent->new();

  bless $self, $class;

  return $self;

}




# Send a message to Hall via POST
# ARGUMENTS  - None
sub send_message {
  my ($self) = @_;

  my $data = {};
  $data->{'title'} = $self->{'title'};
  $data->{'message'} = $self->{'message'};
  #$data->{'picture'} = "";

  $self->{'ua'}->post(
    "https://hall.com/api/1/services/generic/" . $self->{'apiKey'},
    $data
  );


}




1;