## Parse::RecDescent - Generate Recursive-Descent Parsers
##
## DESCRIPTION
##     Parse::RecDescent incrementally generates top-down recursive-descent
##     text parsers from simple *yacc*-like grammar specifications. It
##     provides:
##
## cvperlmods_recdescent.t
##	Written by: Brad Harum
## Tests the Constructor New();
##---------------------------------##
use Test::Simple tests => 1;
use Parse::RecDescent;

# Generate a parser from the specification in $grammar:
ok($parser = new Parse::RecDescent ($grammar),'Parse::RecDescent NEW()');

