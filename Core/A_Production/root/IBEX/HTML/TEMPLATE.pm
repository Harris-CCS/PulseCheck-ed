use strict;

# Package: IBEX::HTML::TEMPLATE
#
# Purpose: Wrapper around HTML::Template for common PulseCheck use
#
# Methods: create
#
# Tests: lib14_basicfunctions.t
package IBEX::HTML::TEMPLATE;
use HTML::Template;

return 1;

# Method:  create
#
# Purpose: Create a new HTML::Template object with options set
#
# Params:  0: Template file name
#          1: Default escape type for interpolated variables (html, js, or url)
#
# Returns: A new HTML::Template object
sub create {
  my ( $filename, $default_escape ) = @_;
  my %tmpl_opts = (
                    'filename'          => $filename,
                    'die_on_bad_params' => 0,
                    'loop_context_vars' => 1,
                    'cache'             => $ENV{ 'MOD_PERL' } ? 1 : 0
                  );
  if ( $default_escape ) {
    $default_escape = lc( $default_escape );
    if ( $default_escape =~ /^(?:html|js|url)$/ ) {
      $tmpl_opts{ 'default_escape' } = $default_escape;
    }
  }
  return HTML::Template->new( %tmpl_opts );
}
