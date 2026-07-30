## XML::XPath Module Test Program
##
##  Written by: Brad Harum
##
##
use Test::Simple tests => 12;
use XML::XPath::Number;
use XML::XPath;
use XML::XPath::Root;
use XML::XPath::Expr;
use XML::XPath::Literal;
use XML::XPath::LocationPath;
use XML::XPath::NodeSet;
use XML::XPath::XMLParser;
use XML::XPath::Boolean;
use XML::XPath::Step;
use XML::XPath::Variable;
use XML::XPath::Builder;
use XML::XPath::Function;
#use XML::XPath::PerlSAX;
use XML::XPath::Node;


## XML::XPath->NEW() test
ok(XML::XPath->new(),'XML::XPath->new()');

## XML::XPath Version test
ok($XML::XPath::VERSION == 1.13,'XML::XPath VERSION = 1.13');

## XML::XPath::Builder NEW() test
ok(XML::XPath::Builder->new(),'XML::XPath::Builder->new()');

## XML::XPath::Literal NEW() test
ok(XML::XPath::Literal::new(),'XML::XPath::Literal->new()');

## XML::XPath::Root NEW() test
ok(XML::XPath::Root->new(),'XML::XPath::Root->new()');

## XML::XPath::Number NEW() test
ok(XML::XPath::Number::new(),'XML::XPath::Number->new()');

## XML::XPath::Node use test

## XML::XPath::LocationPath NEW() test
ok(XML::XPath::LocationPath->new(),'XML::XPath::LocationPath->new()');

## XML::XPath::Variable NEW() test
ok(XML::XPath::Variable->new(),'XML::XPath::Variable->new()');

## XML::XPath::Step NEW() test
ok(XML::XPath::Step->new(),'XML::XPath::Step->new()');

## XML::XPath::Parser NEW() test
ok(XML::XPath::Parser->new(),'XML::XPath::Parser->new()');

## XML::XPath::XMLParser NEW() test
ok(XML::XPath::XMLParser->new(),'XML::XPath::XMLParser->new()');

## XML::XPath::Function NEW() test
ok(XML::XPath::Function->new(),'XML::XPath::Function->new()');


