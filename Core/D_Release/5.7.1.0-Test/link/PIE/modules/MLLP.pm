package MLLP;

use strict;
use base 'POE::Filter';

use File::Path qw(mkpath);
use Time::HiRes qw(gettimeofday);

use constant {
  'NO_MATCH'        => [],
  'EMPTY_BUFFER'    => q{},
  'INCLUDE'         => 1,
  'DONT_INCLUDE'    => 0,
  'VALID_MESSAGE'   => 1,
  'INVALID_MESSAGE' => 0,
};

use constant DEFAULT_ARGUMENTS => {
  'buffer'          => EMPTY_BUFFER(),
  'include_blocks'  => DONT_INCLUDE(),
  'trace'           => 0,
  'trace_prefix'    => '',
  'trace_directory' => undef,
  'maximum_size'    => 1048576 * 10, # 10 Meg
};

my @MESSAGE_REGEX;
$MESSAGE_REGEX[ INCLUDE() ]      = qr/(.*?)(\x0B[^\x0B]*?\x1C\x0D)/ms;
$MESSAGE_REGEX[ DONT_INCLUDE() ] = qr/(.*?)\x0B([^\x0B]*?)\x1C\x0D/ms;

## Method: new
##
## Purpose: Constructor for MLLPFilter
## Parameters: 0 - A boolean to include start and end blocks when a message is returned.
sub new {
  my $class = shift;
  
  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init( @_ );

  return $self;

}

## Method:  get_one
##
## Purpose: Parses filter's internal buffer for complete MLLP message (start and end block)
##          In the event of a match, it will remove the message text from the buffer
##          and return it.
##          http://search.cpan.org/~rcaputo/POE-1.354/lib/POE/Filter.pm#get_one
##
## Params:  None.
##
## Returns: An ARRAYREF
sub get_one {
  my $self = shift;
  
  # Check buffer for MLLP message
  if ( $self->{ 'buffer' } =~ s/$MESSAGE_REGEX[ $self->include_blocks() ]// )
  {
    
    # $1 - Any text before the message.  This will be discarded 
    #      and not returned as part of the match.
    # $2 - MLLP message
    my $ignore  = $1;
    my $message = $2;
    
    # Log message if tracing is enabled
    if ( $self->trace() ) {
      
      # Log $ignore if it contains characters other
      # than whitespace
      if ( $ignore =~ /\S/ ) {
        $self->_trace_message($ignore, INVALID_MESSAGE() );
      }   
      $self->_trace_message($message, VALID_MESSAGE());
    }

    # Return MLLP message
    return [ $message ];
    
  }

  # Return empty
  return NO_MATCH();

}

## Method:  get_one_start
##
## Purpose: Adds data to internal buffer.
##          http://search.cpan.org/~rcaputo/POE-1.354/lib/POE/Filter.pm#get_one_start_ARRAYREF
##
## Params:  0 - array reference containing unprocessed stream chunks
##
## Returns: An ARRAYREF
sub get_one_start {
  my ( $self, $stream ) = @_;
  
  $self->{ 'buffer' } .= join '', @$stream;
  
  # Check buffer size
  if ( length( $self->{ 'buffer' } ) >= $self->maximum_size() ) {
    my $error = sprintf 'Buffer size (%s) is greater than maximum size (%s).',
        length( $self->{ 'buffer' } ), $self->maximum_size();
    die "Unable to filter message. $error";
  }
}

## Method: include_blocks
##
## Purpose: Getter and Setter for include_blocks.
##          If enabled, the message returned from the filter on
##          a match will include the start and end blocks. Older
##          parts of pie require the start and end blocks to
##          process correctly.
##        
## Parameters: 0 - boolean (optional) 
## Returns: boolean 
sub include_blocks {
  my ( $self, $include ) = @_;

  $self->{ 'include_blocks' } = $include if defined $include;

  return $self->{ 'include_blocks' } ? INCLUDE() : DONT_INCLUDE();
}

## Method: maximum_size
##
## Purpose: Getter and Setter for maximum_size.  This is
##          the maximum size the buffer can reach.  The filter
##          will throw an exception if the buffer is larger than
##          the maximum size
##        
## Parameters: 0 - scalar (optional) 
## Returns: scalar - maximum size
sub maximum_size {
  my ( $self, $size ) = @_;

  $self->{ 'maximum_size' } = $size if defined $size;

  return $self->{ 'maximum_size' };
}

## Method:  put
##
## Purpose: put() serializes items into a stream of octets that may be written to a file or sent across a socket.
##          http://search.cpan.org/~rcaputo/POE-1.354/lib/POE/Filter.pm#put_ARRAYREF
##
## Params:  0 - array reference containing unprocessed stream chunks
##
## Returns: An ARRAYREF
sub put {
  my ( $self, $blocks ) = @_;

  return [ join '', @$blocks ];

}

## Method: trace
##
## Purpose: Getter and Setter for trace.  Trace can be a boolean or
##          a CODEREF that when executed should return a boolean.
##        
## Parameters: 0 - boolean or CODEREF
## Returns: boolean - tracing on or off.
sub trace {
  my ( $self, $trace ) = @_;

  $self->{ 'trace' } = $trace if defined $trace;
  
  if ( ref($self->{ 'trace' }) eq 'CODE' ) {
    return $self->{ 'trace' }->();
  }

  return $self->{ 'trace' };
}

## Method: trace_directory
##
## Purpose: Getter and Setter for trace directory.  If tracing
##          is enabled, messages will be saved to this directory
##        
## Parameters: 0 - scalar (optional) 
## Returns: scalar - directory path
sub trace_directory {
  my ( $self, $directory ) = @_;

  $self->{ 'trace_directory' } = $directory if defined $directory;

  return $self->{ 'trace_directory' };
}

## Method: trace_prefix
##
## Purpose: Getter and Setter for trace_prefix
##          If defined, the prefix will be added to
##          to the all trace files.
##        
## Parameters: 0 - prefix (optional) 
## Returns: string 
sub trace_prefix {
  my ( $self, $prefix ) = @_;

  $self->{ 'trace_prefix' } = $prefix if defined $prefix;

  return $self->{ 'trace_prefix' };
}

## Method: _init
##
## Purpose: Intialize Object
## Parameters: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq ref {} ? shift : {@_};
    
  # Unpack optional arguments and set defaults...
  %{ $self } = ( %{ DEFAULT_ARGUMENTS() }, %{ $args_ref } );

  # If tracing is enabled, verify trace directory exists
  if ( $self->trace() ) {

    my $error;
    if ( !defined $self->trace_directory() ) {
      $error = 'Trace directory is not defined.';
    }
    elsif ( !-d $self->trace_directory() && ! mkpath $self->trace_directory() ) {
      $error = sprintf( 'Unable to create directory (%s): %s',
        $self->trace_directory(), $! );
    }

    # If error occured, die and report message
    if ($error) {
      die "Unable to initialize filter. $error";
    }

  }

  return;
}

## Method: _timestamp
##
## Purpose: Returns a timestamp including the microseconds
## Parameters: none
## Returns: A scalar
sub _timestamp {

  my @now          = localtime;
  my $microseconds = ( gettimeofday() )[1];

  return sprintf(
    '%04d%02d%02d%02d%02d%02d%06d',
    $now[5] + 1900,
    $now[4] + 1,
    $now[3], $now[2], $now[1], $now[0], $microseconds 
  );
}

## Method: _trace_message
##
## Purpose: Saves message to a trace file. 
## Parameters: 0 - MLLP message
##             1 - Valid message boolean
## Returns: nothing
sub _trace_message {
  my ( $self, $message, $valid ) = @_;
  
  # Create filename which will be the timestamp of message.  
  # If the message is invalid, append '-invalid'
  my $filename = sprintf '%s\%s%s%s-message.txt', $self->trace_directory(),
    $self->trace_prefix(), _timestamp(),  $valid ? '' : '-invalid';

  # Open filehandler
  my $fh;
  if ( !open( $fh, '>', $filename ) ) {
    print STDERR "Unable to trace message to $filename: $!";
    return;
  }

  # Print message to logfile
  print { $fh } $message;

  # Close filehandler
  close($fh);

  return;
}

1;

