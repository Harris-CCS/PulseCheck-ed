## NAME
##     HTML::Template::Expr - HTML::Template extension adding expression
##     support
## 
## DESCRIPTION
##     This module provides an extension to HTML::Template which allows
##     expressions in the template syntax. This is purely an addition - all the
##     normal HTML::Template options, syntax and behaviors will still work. See
##     HTML::Template for details.
## 
##------------------------------------------------##
##
## HTML::Template::Expr Module Test Program cvperlmods_HTML_Template_Expr.t
##
##  Written by: Brad Harum
##
##  There are only 2 tests being run on this module.  It is dependant 
##  upon a template file to test full fuctionality.  The 2 tests are the
##  USE statement and a Version test of the Expr.pm.
##
##
##
use Test::Simple tests => 1;
use HTML::Template::Expr;

ok($HTML::Template::Expr::VERSION == 0.07,'HTML::Template::Expr VERSION = 0.07');

