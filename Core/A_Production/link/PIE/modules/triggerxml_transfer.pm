use strict;

## Package: triggerxml_transfer
##
## Purpose: POE component to monitor trigger XML directory and submit
##          and XML trigger files to Ensemble using RESTful calls
##
## Methods: create_hsf_session_link
##          create_hsf_session_url
##          get_files
##          get_message_id
##          process_file
##          queue
##          sort_files
##
## Test: TransferTool_triggerxml_transfer.t

package triggerxml_transfer;

use POE;
use LWP::UserAgent;
use HTTP::Request::Common;

use TransferTool::Util qw(slurp);

use TransferTool::Constants qw(:all);
use TransferTool::HSF::StatusXML;

use base 'TransferTool::POE::Queue';

# Error messages
use constant { ERROR_UNABLE_DELETE_FILE => 'Unable to delete file %s: %s', };

# These options are required.  If they are not defined,
# the triggerxml_transfer::validate command will fail
use constant REQUIRED_INTERFACE_OPTIONS => [
  @{ __PACKAGE__->SUPER::REQUIRED_INTERFACE_OPTIONS() },
  'ensemble_url', 'ssl_client_key', 'ssl_client_certificate', 'ssl_version',
  'http_timeout',
];

## Method:  create_hsf_session_link
## Purpose: Returns string containing href link to sesion id
##
## Params:  0: TransferTool::HSF::StatusXML
##
## Returns: string
sub create_hsf_session_link {
  my ( $self, $status_xml ) = @_;
   
  return sprintf ("Session <a href='%s' target='_blank'>%d</a>",
    $self->create_hsf_session_url($status_xml), $status_xml->session_id());
}

## Method:  create_hsf_session_url
## Purpose: Returns HSF url to view a session id
##
## Params:  0: TransferTool::HSF::StatusXML
##
## Returns: string
sub create_hsf_session_url {
  my ( $self, $status_xml ) = @_;

  return sprintf(
    "%s://%s:%d//csp/healthshare/%s/EnsPortal.VisualTrace.zen?SESSIONID=%d",
    $self->configuration()->option('hsf_web_server_ssl') eq YES()
    ? "https"
    : "http",
    $self->configuration()->option('hsf_web_server_hostname'),
    $self->configuration()->option('hsf_web_server_port'),
    $self->configuration()->option('hsf_namespace'),
    $status_xml->session_id()
  );
}


## Method:  get_files
## Purpose: Search directory for files that match
##          file regular expression.  The matches
##          are sorted before they are returned.
##
## Params:  0: directory path
##
## Returns: Matching files (arrayref)
sub get_files {
  my ( $self, $directory ) = @_;

  my @files;
  opendir( my $dh, $directory )
      || die "can't opendir " . $directory . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..
    next unless $filename =~ /(\d+)\.xml$/;

    my $full_path = sprintf( '%s\%s', $directory, $filename );
    next unless -f $full_path;
    push @files, $full_path;
  }
  closedir($dh);

  return $self->sort_files( \@files );
}

## Method:  get_message_id
## Purpose: Retrieves the mesage id from the filename.  This
##          is used for logging purposes.
## Params:  filename
## Returns: message_id
sub get_message_id {
  my ( $self, $filename ) = @_;

  if ( $filename =~ /(\d+)\.xml$/ ) {

    # Remove message id without leading zeros
    return $1 + 0;
  }

  return;
}

## Method:  process_file
## Purpose: Process PulseCheck trigger file
##
## Parameters: 0: POE Heap (hashref)
##             1: PulseCheck trigger file
##
## Returns:    Nothing
sub process_file {
  my ( $self, $kernel, $heap, $session, $file ) = @_[ OBJECT, KERNEL, HEAP, SESSION, ARG0 ];

  # Log message
  $self->log( sprintf( "Submitting trigger xml (%s) to Ensemble", $file ) );

  # Get message_id
  my $message_id = $self->get_message_id($file);

  # Reset errors
  my @errors;

  # Create and configure UserAgent to POST trigger XML
  my $userAgent = LWP::UserAgent->new;
  $userAgent->default_header( 'Accept' => 'application/xml' );
  $userAgent->timeout( $self->configuration()->option('http_timeout') );

  # Configure SSL certificate
  if ( $self->configuration()->option('use_ssl') ) {
    $ENV{ HTTPS_CERT_FILE } =
        $self->configuration()->option('ssl_client_certificate');
    $ENV{ HTTPS_KEY_FILE } = $self->configuration()->option('ssl_client_key');
  }

  # POST trigger XML
  my $response = $userAgent->request(
    POST $self->configuration()->option('ensemble_url'),
    Accept  => 'text/xml',
    Content => slurp($file)
  );

  # Verify response
  if ( $response->code() != 201 ) {
    $self->error(
      $message_id,
      { message =>
            sprintf(
          'Unable to submit trigger XML to ensemble (HTTP CODE: %s)',
          $response->code() )
      }
    );
    $self->log(
      "#### HTML RESPONSE FROM ENSEMBLE ####\n" . $response->content() );
    
    # If return code is 500 error code, shutdown session.
    if ( $response->code() == 500 ) {
      # Output message
      $self->error(
        $self->_create_message_id(),
        { message => "Shutting down session.  Please check HSF/Ensemble instance and verify it's status." }
      );
      $kernel->call( $session, 'shutdown' );
      return;
      
    } else {
      # Move trigger file to errors directory
      $self->error( $message_id, 'Moving file to errors directory.  See error log for futher details.' );
      unless ( $self->move_to_errors_directory( $file, $message_id ) ) {
        $self->error( $message_id,
          'Unable to move file from staging folder.  This file has to be removed manually before trigger processing can continue.'
        );  
      }
    }
  }
  else {
    
    # Parse Status XML
    my $status_xml = TransferTool::HSF::StatusXML->new();
    my $result     = $status_xml->parse( $response->content() );
    if ( $result == TransferTool::HSF::StatusXML::SUCCESS() ) {
      
      # Remove successfully submitted trigger file
      unless ( unlink($file) ) {
        $self->error( $message_id, sprintf( ERROR_UNABLE_DELETE_FILE(), $file, $! ) );
      }
      
    } else {
      
      # Log error messages
      $self->error( $message_id, 'Moving file to errors directory.  Unable to process status XML. See error log for futher details.' );
      $self->log( $message_id, "HSF Response: \n" . $response->content() );
      foreach my $error (@{ $status_xml->errors() }) {
        $self->log( $message_id, $error);
      }
      
      # Move trigger file to errors directory
      unless ( $self->move_to_errors_directory( $file, $message_id ) ) {
        $self->error( $message_id,
          'Unable to move file from staging folder.  This file has to be removed manually before trigger processing can continue.'
        );  
      }
    }
  }

  # Process remaining files.  If no files remain, schedule next check_queue
  if ( defined $heap->{ files } && scalar @{ $heap->{ files } } ) {
    $kernel->yield( 'process_file', shift @{ $heap->{ files } } );
  }
  else {
    $kernel->delay(
      check_queue => $self->configuration()->option('interval') );
  }

}

## Method:  queue
## Purpose: The directory that will be searched when
##          TransferTool::POE::Queue::check_queue is called
##
## Parameters: none
## Returns:    The configuration option 'directory'
sub queue {
  my $self = shift;

  return $self->trigger_directory();

}

## Method:  sort_files
## Purpose: Sorts a list of files by last
##          modified date.
##
## Params:  0: array of file paths
##
## Returns: Sorted list of files
sub sort_files {
  my ( $self, $files ) = @_;

  my @sorted = sort { -M $b <=> -M $a } @{ $files };
  return \@sorted;
}

1;
