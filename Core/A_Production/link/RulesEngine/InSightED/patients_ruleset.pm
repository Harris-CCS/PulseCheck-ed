use strict;

# Maintenance constants for operational settinge
#
# A = Finance, B = Dept & Patient, C = Dept & Finance, P = Patient
#
my $VALID_PATIENT_RULESETTING = 'ABCP';

package IBEX::PATIENT_RULESET::HANDLER;

	require 'InsightED/utils.pm';

	sub new {
		my ( $class, $args ) = @_;

		my $self = bless {}, $class;
		$self->{'args'} = $args;
		$self->{'log'} = $args->{'log'};
		my $ROOT = &IBEX::UTILS::get_root();
		my %RULES;
		my %rule_xml;

		my $org = &IBEX::UTILS::sql_list ( "SELECT site,opts FROM org WHERE status='A'" );
		foreach ( @{$org} ) {
			my $site_setting = substr($_->{'opts'},214,1);
			next if $site_setting !~ /[$VALID_PATIENT_RULESETTING]/;
		  my $site = $_->{'site'};
			my $file = $ROOT . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'ibexrules.xml';
			if ( open my $RR, $file ) {
				local $/ = undef;
				$rule_xml{$site} = <$RR>;
				close $RR;
			} else {
				$self->{'log'}->print ( "Failed to load site $site rule file '$file'", 'Building dummy input for use.' );
				$rule_xml{$site} = '<ibex_rules version="1" />';
    			if ( open my $RR, '>',$file ) {
    				print $RR "$rule_xml{$site}\n";
    				close $RR;
    			} else {
				    $self->{'log'}->print ( "Failed to create new site $site rule file '$file'" );
				}
			}
			my $rs = new RULE::RULESET ( $rule_xml{$site}, 0 );
			if ( $rs ) {
				$RULES{$site} = $rs;
    		$self->{'log'}->print ( "Site $site - " . scalar ( @{$rs->{'ruleset'}} ) . ' rules loaded' );
			} else {
				$self->{'log'}->print (  "XML parse failed on site $site rules" );
			}
		}

		%{$self->{'rules'}} = %RULES;
		return $self;
	}

	sub get_applicable_ruleset {
		my $self = shift;
		my $patient = shift;
		die ( "get_applicable_ruleset reference is not an IBEX::PATIENT object" ) if ! $patient->isa('IBEX::PATIENT');
		$self->{'log'}->debug ( "patient is from site " . $patient->{'site'} );
		return( $self->{'rules'}{$patient->{'site'}} );
	}

	sub get_all_rulesets {
		my $self = shift;
		values %{$self->{'rules'}};
	}

	sub DESTROY {
		$_[0]->{'log'}->debug("An instance of " . ref($_[0]) . " unloaded");
	}

1;
