#this package is a customized "pragma" that effects what language the IBEX::STRING_LOCALE::gettext
#function actually uses. Usually that class uses the language defined by the init_language() function or
#the evaluation of the HTTP_ACCEPT env variable on the first call to gettext.
#
#This pragma lexically overrides that behavior to use the server default language within a block(s) or file
#Of course, if you want the ENTIRE program to just use the server default language, you could call init_language().
#This is really for those instances where you need PART of the program to behave differently, yet return to the
#browser language when done with the server language.

package default_language;
use 5.8.7;    #need a recent Perl
use strict;
our $VERSION = 1; #this is really here only so that the IBEX::STRING_LOCALE class can see if this module has been loaded

#the magic here is accomplished by the $^H special variable
#this is almost the exact same way that the builtin pragma (use strict, warnings, locale, etc) work.

#here's the tricky part.
#as of Perl 5.8, Perl only provides a single string for determining what lexical hints are enabled
#If we aren't careful, we could step on the builtin pragmas. I couldn't really find documentation
#on the acceptable values here. All lexical pragmas have to share the same string.
#This all gets easier in Perl 5.10 because the %^H will be available via caller(),
#but until then, this should work.... or will we be accidently turning on other pragmas?
#
#see test use_default_language.t for a test to make sure that we are not interfering with other pragma

my $hint_bits = 0x00000010;

#enabled lexically with 'use default_language'

my $perl_has_hint_hash =
  ( $^V ge v5.10 ); #efficiency so we don't have to revaluate every time

sub import {
  $^H |= $hint_bits;
  $^H{ __PACKAGE__ } =
    1;    #too bad this doesn't anything much short of Perl 5.10
}

#disabled lexically with 'no default_language'
sub unimport {
  $^H &= ~$hint_bits;
  delete
    $^H{ __PACKAGE__ }; #too bad this doesn't anything much short of Perl 5.10
}

#this is called by IBEX::STRING_LOCALE::gettext to determine at runtime IF this pragma is on for
#the block or not
sub is_on {
  if ( $perl_has_hint_hash ) {

#look back one stack frame (gettext() - 1), get the hints hash, see if our hint is in the hash
    my $hint_hash = ( ( caller( 1 ) )[10] || ( caller( 0 ) )[10] );
    return ( $hint_hash->{ __PACKAGE__ } );
  }
  else {

#look back one stack frame (gettext() - 1), get the hints, see if our hint is in the bitmask
    return (
            ( ( caller( 1 ) )[8] || ( caller( 0 ) )[8] ) & $hint_bits );
  }
}
1;
