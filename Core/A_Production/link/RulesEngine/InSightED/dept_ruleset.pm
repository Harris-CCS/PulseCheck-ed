use strict;

package IBEX::DEPT_RULESET::HANDLER;

	use XML::Parser;


	sub new {
		my ( $class, $args ) = @_;
		my $self = bless { }, $class;
		$self->{'args'} = $args;
		$self->{'log'} = $args->{'log'};
		my $ROOT = &IBEX::UTILS::get_root();
		die("'site' is a required parameter") if ! $args->{'ruleset_handler'}->{'site'};
		my $site = $args->{'ruleset_handler'}->{'site'};
		my $file = $ROOT . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'ibexdeptrules.xml';
		$self->{'log'}->debug ( "Loading ruleset file '$file'" );
		my $rs = new RULE::RULESET ( $file, 0 );
		die ( $RULE::RULESET::ERROR ) if ! $rs;
		$self->{'log'}->print ( ( scalar @{$rs->{'ruleset'}} ) . " rules loaded." );
		$self->{'rules'} = $rs;
		return $self;
	}

	sub get_applicable_ruleset {
		my $self = shift;
		$self->{'rules'};
	}

	sub get_all_rulesets {
		my $self = shift;
		$self->{'rules'};
	}

	sub DESTROY {
		$_[0]->{'log'}->print("An instance of " . ref($_[0]) . " unloaded");
	}

1;
