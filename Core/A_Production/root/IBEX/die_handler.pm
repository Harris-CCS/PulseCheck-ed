BEGIN {
  # We need to define some subs early so that a compile problem in IBEX::AUTH
  # itself can be accurately reported by the die handler below
  # All of these routines are in the IBEX::Utils package

  # Set up the two variables that plenty of files use
  $IBEX::DIR = chr(92).chr(92);
  $IBEX::DBKEYCOLLIDE = '2601';

  # Parameters
  # 0: Type of exception
  sub IBEX::Utils::wlr {
    $IBEX::AUTH::USER      = 0;
    $IBEX::AUTH::USER_SITE = 0;

    # If ibex00 itself throws an exception, we need to exit because that would
    # cause an endless loop otherwise
    if ( $IBEX::AUTH::GLPAGE eq 'ibex00' ) {
      exit( 1 );
    }

    # List of possible exceptions
    my @errs = qw(A B C D E F G H I J K L N P T U);

    eval( 'use File::Basename;' );
    my $ref = basename( $0 );

    my $error_type =
      ( grep { $_[0] eq $_ } @errs and @_ == 1 )
      ? $_[0]
      : IBEX::Utils::caller_variable( caller(), 'LOC' );

    # Take the line number from caller initially, but if this is actually being
    # triggered by a call elsewhere, go through the stack trace and find the 
    # matching line number in the program specified in $ref.
    my $lnum = (caller())[2];
    my @trace = split(/\n/, IBEX::Utils::stack_trace());
    foreach(reverse(@trace)) {
      if (/\Q$ref\E.*, line (\d+)$/) {
        $lnum = $1; 
        last;
      }
    }
  
    my $loc = 'ibex00.ibx?r=' . $ref . '&t=' . $error_type . '&l=' . $lnum;

    # We have to handle XML error here sometimes, because the SDK cannot
    # follow redirections
    if ( $IBEX::SDK::ret_xml ) {
      $ENV{ 'QUERY_STRING' } = 't=' . $error_type . '&sdk=1&r=' . $ref . '&l=' . $lnum;

      # REQUEST_METHOD must be set to 'GET' in order for ibex00's parameter
      # handling to properly parse $ENV{'QUERY_STRING'}.
      $ENV{ 'REQUEST_METHOD' } = 'GET';

      do 'ibex00.ibx';
      xml( $loc );
      exit( 1 );

    # If the header has already been printed, it's too late to HTTP Location
    # redirect, try Javascript redirect instead (it is possible that this will
    # not work because the HTML page may be in a state that refuses to execute
    # Javascript)
    } elsif ( $IBEX::AUTH::MasterPage->called ) {
      print "\n\n",
        '<script type="text/javascript">document.location = "/', $loc, '";</script>';
      exit( 1 );

    # HTTP redirect
    } else {
      IBEX::Utils::loc( $loc, 1 );
    }
  }

  # Parameters
  #0: Location
  #1: optional exit status
  sub IBEX::Utils::loc {
    my $loc = $_[0] || IBEX::Utils::caller_variable( caller(), 'LOC' );
    if ( index( $ENV{ 'SERVER_SOFTWARE' }, 'Apache' ) == -1 ) {
      print 'Status: 302 Moved Temporarily', "\n";
      print 'Content-type: text/html',       "\n";
    }
    print 'Location: ', $loc, "\n\n";
    exit( $_[1] || 0 );
  }

  ## Method :  _get_arg_display
  ## Purpose: Dump the argument passed to it
  ## Params : 0 - the argument you want dumped
  ## Returns: The value single-quoted or, if it's an array or a hash, the "dump" of it
  ## Note   : I wanted to avoid doing a use of Data::Dumper so it wasn't pulled in every time and so we can choose the
  ##          way to display the values if it's a hash or an array.  This should only be used by stack_trace.
  sub IBEX::Utils::_get_arg_display {
    my $arg = shift;
    if ( defined $arg ) {
      if ( ref $arg eq ref {} ) {
        my $argdump = join ', ', map {
          "$_ => " . IBEX::Utils::_get_arg_display( $arg->{ $_ } )
        } keys %{ $arg };
        return '{' . $argdump . '}';
      }
      elsif ( ref $arg eq ref [] ) {
        my $argdump = join ', ',
          map { IBEX::Utils::_get_arg_display( $_ ) } @{ $arg };
        return '[' . $argdump . ']';
      }
      else {
        return "'$arg'";
      }
    }
    else {
      return 'undef';
    }
  }

  ## returns the stack back to the original caller
  sub IBEX::Utils::stack_trace {
    my $error = join '', @_;

    ## "In a fit of even deeper magic, caller also sets the array @DB::args to the
    ## arguments passed in the given stack frame--but only when called from with the DB
    ## package." --O'Reilly Programming Perl book on the definition of caller
    package DB;

    my $caller = sub {
      my $call_back = $_[0] || 0;
      my %call_info;
      @call_info{ qw(package_name file line subname has_args) } =
        caller( $call_back );

      ##if we have arguments, we should also print those out.  I'll quote the args to make it easier to follow them.
      if (    $call_info{ 'has_args' }
           && $call_info{ 'subname' } !~ /__ANON__$/ )
      { ##@DB::args in __ANON__ seems to reprint the error, so we don't need to do that
        $call_info{ 'subname' } .= '('
          . join( ', ',
                  map { IBEX::Utils::_get_arg_display( $_ ) }
                    @DB::args )
          . ')';
      }

      return $call_info{ 'package_name' } ? \%call_info : '';
    };

    my $start = $caller->( 2 )
      ; ##starting with 2 will skip the two calls in die_handler, which are this line number and the line number in the BEGIN block that call this routine.  This will make it easier to read.
    my $message = "$error  $start->{'file'}, line $start->{'line'}\n"
      ;    ##This will show the file and line where the error occured

    my $countback = 0;
    while ( my $callref = $caller->( ++$countback ) ) {
      next
        if $callref->{ 'subname' } =~ /^IBEX::Utils::stack_trace/
      ;    ##don't care about reporting the call to this function
      $message .=
        "  $callref->{'subname'} called at $callref->{'file'}, line $callref->{'line'}\n";
    }

    return $message;
  }

  #get a global variable in the caller's package of the given name
  #0: always pass in caller() or scalar(caller()) or a package name
  #1: variable name (without $)
  sub IBEX::Utils::caller_variable {
    my $package_from_caller_func = shift;
    no strict 'refs';
    ${ $package_from_caller_func . '::' . $_[-1] };
  }
}    #end first BEGIN block

BEGIN {    #die handler started early
  if ( $^V gt v5.8 ) {

#only ActiveState Perl 5.8 and above handle $SIG{__DIE__} properly
#log unhandled exceptions (the causes of server 500 errors)
#this will not work if the calling program fatally errors at compile time prior to pulling in this module (when the calling program itself fails to compile)
#you can not do very much while you are dying. Luckily all we need is to log the state so the cause can be determined later.

    $SIG{ __DIE__ } = sub {

#failed block eval's throw a die handler.
#Normally you would check whether you are in an eval by checking $^S.
#This can not be done under modperl, because it executes the script in an eval.
      my $looks_like_eval = 0;
      my $eval_sub        = qr/^\(eval/o;
      if ( $ENV{ 'MOD_PERL' } ) {
        my $stack = 1;
        my $caller_sub;

#so we deal with modperl like this: if we find an eval anywhere between my caller and ModPerl, we in in an eval
        while ( ( $caller_sub = ( caller( $stack++ ) )[3] )
                && $caller_sub !~ /ModPerl/o )
        {

         #don't name one of our modules with ModPerl in the package name
          if ( $caller_sub =~ /$eval_sub/ )
          {    #found an eval before ModPerl, mark and quit early
            $looks_like_eval = 1;
            last;
          }
        }
      }
      else {

    #string evals do not set $^S yet do throw __DIE__ handler (strange).
    #actually, this MAY have been a bug in an earlier Perl
        my @caller = caller(0);
        # look for eval in $^S (currently not used) or in the returned caller array
        #   caller[1] can be filename or '(eval dd)' - where dd represents an integer
        #   caller[3] can be subroutine or '(eval)'
        $looks_like_eval = $^S || ( $caller[1] =~ /$eval_sub/ ) || ( $caller[3] =~ /$eval_sub/ );
      }

      unless ( $looks_like_eval ) {
        my $single_err = join '', @_;

        open my $fatal_file, '>>fatal.log'
          or die
          "Can not open fatal.log for appending while writing error: "
          . $single_err;
        chomp $single_err;
        print $fatal_file scalar( localtime() ), ' ',
          join( ';', caller() ), ' ', $0, ' ', $single_err, "\n",
          IBEX::Utils::stack_trace();
        print $fatal_file 'by user ', $IBEX::AUTH::USER, "\n"
          if $IBEX::AUTH::USER;
        print $fatal_file "\n";
        close $fatal_file;

        #throw PulseCheck exception if running in web browser
        IBEX::Utils::wlr( 'E' ) if $ENV{ 'REQUEST_METHOD' };
      }
    };    #end sub{}
  }
}

1;
