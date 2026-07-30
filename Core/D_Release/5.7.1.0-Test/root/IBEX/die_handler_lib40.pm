BEGIN
{ #we need to define some subs early so that a compile problem in lib40 itself can be accurately reported by the die handler below
      #all of these routines are in the IBEX::LIB40 package
      # Parameters
      #    0: Type of exception

  sub IBEX::LIB40::wlr {
    $IBEX::AUTH::USER      = 0;
    $IBEX::AUTH::USER_SITE = 0;

    if ( ref( $_[0] ) eq __PACKAGE__ ) { shift; }

    if ( $IBEX::AUTH::GLPAGE eq 'ibex00' ) {
      exit( 1 );
    } #if ibex00 itself throws an exception, we need to exit because that would cause an endless loop otherwise

    my @errs =
      qw(A B C D E F G H I J K L N P T U);  #list of possible exceptions
    eval( 'use File::Basename;' );
    my $ref = basename( $0 );

    my $error_type =
      ( grep { $_[0] eq $_ } @errs and @_ == 1 )
      ? $_[0]
      : IBEX::LIB40::caller_variable( caller(), 'LOC' );
    my $loc = 'ibex00.ibx?r=' . $ref . '&t=' . $error_type;

    if ( $IBEX::SDK::ret_xml )
    { #we have to handle XML error here sometimes, because the SDK can not follow redirections
      $ENV{ 'QUERY_STRING' } = 't=' . $error_type . '&sdk=1&r=' . $ref;
      do 'ibex00.ibx';
      xml( $loc );
      exit( 1 );
    }
    elsif ( $IBEX::AUTH::MasterPage->called )
    { #if the header has already been printed, it's too late to HTTP Location redirect, try Javascript redirect instead (it is possible that this will not work because the HTML page may be in a state that refuses to execute Javascript)
      print "\n\n",
        '<SCRIPT LANGUAGE="Javascript">document.location = "/', $loc,
        '";</SCRIPT>';
      exit( 1 );
    }
    else {    #HTTP redirect
      IBEX::LIB40::loc( $loc, 1 );
    }
  }

  # Parameters
  #0: Location
  #1: optional exit status
  sub IBEX::LIB40::loc {
    if ( ref( $_[0] ) eq __PACKAGE__ ) { shift; }
    my $loc = $_[0] || IBEX::LIB40::caller_variable( caller(), 'LOC' );
    if ( index( $ENV{ 'SERVER_SOFTWARE' }, 'Apache' ) == -1 ) {
      print 'Status: 302 Moved Temporarily', "\n";
      print 'Content-type: text/html',       "\n";
    }
    print 'Location: ', $loc, "\n\n";
    exit( $_[1] || 0 );
  }

  ## returns the stack back to the original caller
  sub IBEX::LIB40::stack_trace {
    my $error = join '', @_;

    my $caller = sub {
      my $call_back = $_[0] || 0;
      my %call_info;
      @call_info{ qw(package_name file line subname) } =
        caller( $call_back );

      return $call_info{ 'package_name' } ? \%call_info : '';
    };
    my $start = $caller->( 2 )
      ; ##starting with 2 will skip the two calls in lib40, which are this line number and the line number in the BEGIN block that call this routine.  This will make it easier to read.
    my $message = "$error  $start->{'file'}, line $start->{'line'}\n"
      ;    ##This will show the file and line where the error occured

    my $countback = 0;
    while ( my $callref = $caller->( ++$countback ) ) {
      next
        if $callref->{ 'subname' } eq 'IBEX::LIB40::stack_trace'
      ;    ##don't care about reporting the call to this function
      $message .=
        "  $callref->{'subname'} called at $callref->{'file'}, line $callref->{'line'}\n";
    }

    return $message;
  }

  #get a global variable in the caller's package of the given name
  #0: always pass in caller() or scalar(caller()) or a package name
  #1: variable name (without $)
  sub IBEX::LIB40::caller_variable {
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
          if ( $caller_sub =~ /$eval_sub/ ) {
            $looks_like_eval = 1;
            last;
          }    #found an eval before ModPerl, mark and quit early
        }
      }
      else {

    #string evals do not set $^S yet do throw __DIE__ handler (strange).
    #actually, this MAY have been a bug in an earlier Perl
        my @caller = caller();
        $looks_like_eval = $^S || ( ( $caller[1] =~ /$eval_sub/ ) );
      }

      if ( !$looks_like_eval ) {
        my $single_err = join( '', @_ );
        my $fatal_file;
        open( $fatal_file, '>>fatal.log' )
          or die
          "Can not open fatal.log for appending while writing error: "
          . $single_err;
        chomp( $single_err );
        print $fatal_file scalar( localtime() ), ' ',
          join( ';', caller() ), ' ', $0, ' ', $single_err, "\n",
          IBEX::LIB40::stack_trace(), "\n";
        close( $fatal_file );

        #throw PulseCheck exception if running in web browser
        if ( $ENV{ 'REQUEST_METHOD' } ) { IBEX::LIB40::wlr( 'E' ); }
      }
    };    #end sub{}
  }
}

1;
