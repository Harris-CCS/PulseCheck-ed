package HIE::Parser;

use strict;
use HIE::Parser::Document;

my $error;
my $meta_data;
my $singleton;

our $AUTOLOAD;

## Constructor - creates singleton object
##
## Parameters 1
## 	1. class
##
## returns object
##
sub new {
	my $class = shift;
	my $args  = shift;

	unless ( ref $singleton eq 'HIE::Parser' ) {
		$singleton  = {};
		eval {
			bless( $singleton, $class );
		};

		die $@ if $@;

		$singleton->_init();
	}

	return $singleton;
}

## parameters - 1
##	1. object
##
## no return
##
sub _init {
	my $self = shift;

	eval {
		$self->{'doc_parser_object'}   = HIE::Parser::Document->new();
	};

	die $@ if $@;
}

## Parameter
## 	$AUTOLOAD - global
##
## all $args keys are in called subroutine name
## key is split off and then passed to _get_value() method
##
sub AUTOLOAD {
	my ( $self, $args ) = @_;
	
	if ( $AUTOLOAD eq 'HIE::Parser::parse_document' ) {
		return $self->{'doc_parser_object'}->parse($args);
	} elsif ( $AUTOLOAD eq 'HIE::Parser::get_doc_mimetype' ) {
		return $self->{'doc_parser_object'}->_get_mimetype_data();
	} elsif ( $AUTOLOAD eq 'HIE::Parser::error' ) {
		return $error;
	} elsif ( $AUTOLOAD eq 'HIE::Parser::set_error' ) {
		$error = $args;
	} elsif ( $AUTOLOAD eq 'HIE::Parser::set_metadata' ) {
		$meta_data = $args;
	} elsif ( $AUTOLOAD eq 'HIE::Parser::get_metadata' ) {
		return $meta_data;
	} else {
		 die "$AUTOLOAD is undefined";
	  }
}

## Destroys SINGLETON "object"
##
sub DESTROY { 1 };

1;
