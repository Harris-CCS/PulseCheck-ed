use strict;

## Package: IBEX::Utils
##
## Purpose: Provide random functions many programs will use
##
## Methods: capture_stdout
##          copy_struct
##          crand
##          create_directory
##          dtfl
##          file_params
##          generate_uuid
##          get_params
##          get_root
##          get_user_data
##          grid_params
##          interface_params
##          multi_part_params
##          numeric_value
##          parse_params
##
## Tests: IBEX_Utils.t
##        IBEX_Utils_crand.t
##        IBEX_Utils_dtfl.t
##        IBEX_Utils_get_params.t
##        IBEX_Utils_get_root.t
package IBEX::Utils;
use IBEX::die_handler;
use IBEX::DB;
use IBEX::Escape;

our $ROOT;

# Valid characters for codes, e.g. service code and formulary codes.  String will be input to a regexp inside a negated class: [^...]
# ...so make sure the hyphen (-), if any, comes _last_ in the list (otherwise it is interpreted as indicating a character range).
# Also note: due to how formulary data is uploaded from files, FORM_SVC_ID_VALID_CHARS and FORM_ALIEN_VALID_CHARS may NOT contain curly braces ("{}").
use constant {
  SVC_CODE_VALID_CHARS    => q{a-zA-Z0-9 /^_.-}, # service code
  FORM_SVC_ID_VALID_CHARS => q{a-zA-Z0-9^_.-}, # formulary service id
  FORM_ALIEN_VALID_CHARS  => q{a-zA-Z0-9^_.%/-}, # formulary alienkey, the Hospital ID
};

# Method:  capture_stdout
# Purpose: Store data printed to STDOUT into a variable
#           - If you don't care about the function's output:
#               my $print = IBEX::Utils::capture_stdout(\&func, @params);
#           - If you need the function's output
#               my $output;
#               my $print = IBEX::Utils::capture_stdout( sub {$output = func(@params);} );
#           - For oo calls
#               my $print = IBEX::Utils::capture_stdout( sub {$obj->func(@params);} );
# Params:  0: function reference
#          1+: parems to pass to function
# Returns: STDOUT printed from function
sub capture_stdout {
    my $function = shift;
    my @params = @_;

    # store the real STDOUT
    open my $realout, ">&STDOUT" or die "Can't store STDOUT handle: $!";
    close STDOUT;

    # redirect STDOUT to a variable
    my $storeout;
    open STDOUT, '>', \$storeout or die "Can't open STDOUT: $!";
    select STDOUT; $| = 1;

    # call the function
    $function->(@params);

    # restore STDOUT
    close STDOUT;
    open STDOUT, '>&', $realout or die "Can't reopen STDOUT: $!";
    select STDOUT;

    return $storeout;
}

## Method: copy_struct
##
## Purpose: Deep copy a structure composed of hash references and/or array references.
##          This should not be used for structures containing a reference to a type
##          other than hash or array.
##
## Parameters: 0 - structure to deep copy
##
## Returns: a new structure which is a copy of the original
sub copy_struct {
    my $struct = shift;
    
    if (not ref $struct){
      return $struct;
    }
    elsif (ref $struct eq ref []) {
      return [map copy_struct($_), @{$struct}];
    }
    elsif (ref $struct eq ref {}){
      return scalar { map { $_ => copy_struct($struct->{$_}) } keys %{$struct} };
    }
    else {
    	 return $struct;
    }
}

## Method: crand
##
## Purpose: Create a random string of 8-bit clean characters
##
## Parameters: 0 - optional number of characters to return or 8
##
## Returns: a random string of characters (8-bit clean)
sub crand {
  my $numchar = $_[0] || 8;

  my $buildChar;
  if ($numchar > 1) {
    for (0 .. ($numchar / 2) - 1) {
      my $tmpNum  = int rand 255;
      my $tmpChar = chr $tmpNum;
      $buildChar .= "$tmpChar";
    }
  }
  return unpack( 'H*', $buildChar );
}

## Method: create_directory
##
## Purpose: Create a directory
##
## Parameters: 0 - The directory that should be made
##
## Returns: A boolean indicating whether or not the directory was created.
##
## Note: An existing directory will return true.
sub create_directory {
  my $dir = shift;

  return 1 if -e $dir;

  require File::Basename;
  return 0 unless create_directory(File::Basename::dirname($dir));

  return mkdir $dir;
}

## Method: dtfl
##
## Purpose: writes a DTFL (data write failure) record to the sitre specific dtfl.txt
##
## Parameters: 0: SQL of statement that failed
##             1: Error text of failure
##             2: $ROOT (will try to be derived if empty)
##             3: $SITE site of failure (defaults to site 1)
##             3: $PARMS array ref to the list of parameters
##
## Returns: None
sub dtfl {
  my ( $SQL, $ERT, $ROOT, $SITE, $PARMS ) = @_;

  $ROOT = IBEX::Utils::get_root() unless $ROOT;

  $SITE ||= 1;
  my $DF = $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'dtfl.txt';
  open my $dfh, '>>', $DF;
  print $dfh "=\n",
    $SQL, "\n";
  if ( $PARMS ) {
    print $dfh "\t", join ( ', ', map { "'$_'" } @{$PARMS} ), "\n";
  }
  print $dfh $ERT, "\n",
    $IBEX::AUTH::GLPAGE, "\t", scalar( localtime() ), "\t", $IBEX::AUTH::USER, "\n",
    IBEX::Utils::stack_trace(), "\n=";
  close $dfh;
  return;
}

## Method: file_params
##
## Purpose: Write parameters to or read parameters from a file
##
## Parameters: 0 - the parameter string
##             1 - the file which will have the parameters
##
## Returns: The parameter string
sub file_params {
  my ( $params, $file ) = @_;
  if ( $params =~ /\S/ ) {
    if (open my $FN, '>', $file) {
      print $FN $params, "\n";
      close $FN;
    }
  }
  else {
    if (open my $FN, $file) {
      $params = <$FN>;
      chomp $params;
      close $FN;
    }
  }
  return $params;
}

## Method: generate_uuid
##
## Purpose: Generate a uuid
##
## Params:  None
##
## Returns: uuid in 36 byte string
sub generate_uuid {
  require Data::UUID;
  my $ug = Data::UUID->new();
  return $ug->create_str();
}

## Method: get_params
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_params {
  my $params       = shift;

  if ($ENV{'REQUEST_METHOD'} eq 'POST') {
    my $content_length = $ENV{'CONTENT_LENGTH'};
    while ( $content_length > 0 ) {
      my $read_buffer;
      $content_length -= read( STDIN, $read_buffer, $content_length );
      $params .= $read_buffer;
    }
    $ENV{'CONTENT_LENGTH'} = 0;
  }
  else { # ALWAYS default to a 'GET' request type when it is not a 'POST' type.
    $params = $ENV{'QUERY_STRING'};
  }
  return wantarray() ? parse_params( $params ) : $params;
}

## Method: get_root
##
## Purpose: Gets the root directory (c:\\ibex\\)
##
## Parameters: None
##
## Returns: $ROOT
sub get_root {
  #worth a try to try and get the global root instead of looking it up,
  #since root doesn't change anyway
  my $global_root = $ROOT || IBEX::Utils::caller_variable( caller(), 'ROOT' );
  if ( $global_root ) {
    $ROOT = $global_root;
  }
  else {
    my $db = IBEX::DB->allocate();
    $ROOT = $db->select_row( 'SELECT root FROM org WHERE site=1' )->{ 'root' };
  }
  return $ROOT;
}

## Method: get_user_data
##
## Purpose: Get the name, initials, and site of the selected $user
##
## Parameters: 0 - the drs.num of the user whose info is wanted
##
## Returns: A hash ref with the user's info
##          undef if user is not passed in or a db connection cannot be made
sub get_user_data {
  my $user = shift;
  my $db   = IBEX::DB->allocate();
  return unless $db and $user;
  return $db->select_row("SELECT site,first,last,init FROM drs WHERE num=$user");
}

## Method: grid_params
##
## Purpose: Remove null grid parameters
##
## Parameters: 0 - a parameter string
##
## Returns: The string with the null grid parameters removed
sub grid_params {
  my $params = shift;
  $params =~ s/ig_\w+=&//g; # This will remove all grid parameters with null values from the query string
  return $params;
}

## Method: interface_params
##
## Purpose: returns parameters passed in from command line
##
## Parameters: 0 - a parameter string
##
## Returns: The string of parameters or the array of hash references of parameters
sub interface_params {
  my $params = shift;
  $params =
    ( $params && $params ne $ENV{ 'QUERY_STRING' } )
    ? $params
    : get_params();
  return wantarray() ? parse_params($params) : $params;
}


## Method: multi_part_params
##
## Purpose: Deal with multi-part data (file uploads)
##
## Parameters: 0 (optional) - the location of the temp file to save to
##
## Returns: the modified
sub multi_part_params {
  my $UPLOADTEMP = shift;
  my $UPLOADFILENAME;
  my $POST;
  if ( $ENV{'REQUEST_METHOD'} eq 'POST' ) {
    binmode STDIN;
    $POST = <STDIN>;
    if ( $POST !~ /\=/ ) {
      my $UPLOAD;
      $POST =~ s/(\015?\012)$//;
      my $boundary = $POST;
      $POST = '';
      my $doheaders = 1;
      my %head;
      my $data;
      while ( <STDIN> ) {
        if ( substr( $_, 0, length( $boundary ) ) eq $boundary ) {
          $doheaders = 1;
          %head      = ();
          my $amp;
          $amp = '&' if $POST;
          $POST .= $amp . $data if $data;
          $data = '';
          next;
        }
        if ( $doheaders ) {
	        if ( $_ eq chr( 13 ) . chr( 10 ) ) {
	          $doheaders = 0;
	          next;
	        }
          my ($key, $val) = split /:/, $_, 2;
          foreach my $asub ( split /;/, $val ) {
            $asub =~ tr/\"//d;
            $asub =~ s/^\s+//g;
            $asub =~ s/\s+$//g;

            my ($subkey, $subval) = split /=/, $asub, 2;
            $subval = defined $subval ? $subval : 1;

            $head{lc $key}{lc $subkey} = $subval;
          }
        } else {
	        if ( $head{ 'content-disposition' }{ 'filename' } =~ /\S/ ) {
	          $UPLOADFILENAME = $head{'content-disposition'}{'filename'};
	          if ( !$UPLOAD ) {
	            open $UPLOAD, '>', $UPLOADTEMP;
	            binmode $UPLOAD;
	          }
	          print $UPLOAD $_;
	        }
	        elsif ( !exists $head{ 'content-disposition' }{ 'filename' } ) {
	          s/(\015?\012)$//;
	          $data = $head{ 'content-disposition' }{ 'name' } . '=' . IBEX::Escape::url_escape($_);
	        }
	      }
      }
      close $UPLOAD if $UPLOAD;
    }
    $ENV{ 'CONTENT_LENGTH' } = 0;    # mark the posted data as read.
  }
  return ( $POST, $UPLOADFILENAME );
}

# Method:  numeric_value
# Purpose: Return the numeric portion of a string, if matched. Otherwise NULL()
# Params:  0: String to pull numeric value from
# Returns: Numeric value found in string
sub numeric_value {
  my $value = shift;
  $value =~ tr/-0-9.//dc;
  if ($value =~ /(\-?\d*(\.\d+)?)/) {
    return $1;
  }
  return;
}

## Method: parse_params
##
## Purpose: Parse posted parameters (either in url or POSTed to a page)
##
## Parameters: 0 - the parameter string
##             1 - allow script tags (optional)
##                   - 1 if all
##                   - arrayref of specific params
##
## Returns: an array of hash references with name/value pairs for the
##          parameters
sub parse_params {
  my $params = shift;
  my $allow_script = shift;
  $params =~ tr/+/ /;

  my %allow;
  if ($allow_script && ref $allow_script eq ref []) {
    %allow = map {$_ => 1} @{$allow_script};
  }
  my @params;
  foreach (split /&/, $params) {
    my %parm;
    @parm{ 'name', 'val' } = split /=/, $_, 2;

    for (values %parm) {
      s/%0D(?=%0A)//gi; # strip carriage returns before line feeds
      s/%([a-fA-F0-9][a-fA-F0-9])/pack("C",hex($1))/eg;
      tr/\cM/\n/;
      s/\s+$//;
      if (!$allow_script && !$allow{$parm{'name'}}) {
        while ($_ =~ /(.*)(<)(\s*\/?\s*script.*?)(>?)(.*)/i) {
          $_ = $1.IBEX::Escape::html_escape($2).$3.IBEX::Escape::html_escape($4).$5;
        }
      }
    }
    push @params, \%parm;
  }

  return @params;
}

## Method: use_package
##
## Purpose: Dynamically require in a package 
##
## Parameters: 0 - a string of the package (such as 'IBEX::Patient')
##
## Returns: the result of requiring the package
sub use_package {
  my $package = shift;
  
  $package =~ s/::/\//g;
  unless ($package =~ /\.pm$/) {
    $package .= '.pm';
  }
  
  return require $package;
}

1;
