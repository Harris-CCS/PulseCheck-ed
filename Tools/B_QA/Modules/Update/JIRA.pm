package Update::JIRA;

use strict;
use LWP::UserAgent;
use JSON;
use Data::Dumper;
use Date::Parse;

use constant PASSWORD_TOKEN => 'dGVzdDokdGVzdDEyMw==';
use constant BASE_API_PATH  => 'http://ross-jira/rest/api/2/';



# Constructor method for JIRA class
sub new {
  my $class = shift;
  my $args = shift;

  my $self = {};

  $self->{'autoDie'} = $args->{'autoDie'} || 0;

  $self->{'ua'} = LWP::UserAgent->new();


  bless $self, $class;


  $self->_init();

  return $self;

}


# Initialization method
# ARGUMENTS  - None
sub _init {
  my ($self) = @_;

  $self->{'ua'}->default_header("Authorization", "Basic " . PASSWORD_TOKEN());
  $self->{'ua'}->default_header("Content-Type", "application/json");
}




# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Get the list of ticket numbers for issues in the service pack
# ARGUMENTS  - Service pack name
#              Return time [Default 0]
sub get_service_pack_tickets {
  my ($self, $service_pack_name, $return_time) = @_;

  unless (defined $return_time) {
    $return_time = 0;
  }

  my $api_path = BASE_API_PATH() . 'search?jql=project=PulseCheck and fixVersion="'
                                    .$service_pack_name . '" and Type = "Bug Fix"';


   
  my $result = $self->_api_call($api_path);   
  my @tickets;

  my $min_time = undef;
  my $time = 0;

  for my $issue (@{ $result->{'issues'} }){
    push @tickets, $issue->{'key'};
    $time = str2time($issue->{'fields'}->{'created'});

    unless (defined $min_time) {
      $min_time = $time;
    }

    if ($time < $min_time) {
      $min_time = $time;
    }

  }                              

  if ($return_time){
      return \@tickets, $min_time;
  }

  return @tickets;


}





# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------

# Always send the authorization token before making the api call
#   Send the api call with all params, check if successful and json decode result
# ARGUMENTS  - api_path  --  Send in the full url with all api params
sub _api_call {
  my ($self, $api_path) = @_;


  my $result = $self->{'ua'}->get($api_path);

  # Make sure the api call returned HTTP status 200 - OK
  unless ($result->{'_rc'} eq '200'){
    if ($self->{'autoDie'}) {
      die "Could not make api call: $api_path. Got HTTP $result->{'_rc'} Error.";
    }
    return undef;
  }


  return JSON::decode_json($result->{'_content'});





}








1;