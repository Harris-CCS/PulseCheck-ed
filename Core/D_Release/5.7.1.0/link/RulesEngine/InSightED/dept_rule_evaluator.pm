#
# ATTENTION:
#   Care must be used in the 'rule_compare' routine to avoid auto-vivification of values or references on
#   the 'dept_data' object. The items created by auto-vivification in this manner cause memory leaks.
#

use strict;

package IBEX::DEPT_RULE::EVALUATOR;

	use XML::Parser;
	require 'InsightED/utils.pm';

	# provide access to 'new', 'compare' and 'recursive_rule' methods
	our @ISA = ('IBEX::EVALUATOR::COMMON');
	require 'InsightED/evaluator_common.pm';

	# $trend,$add_score,$rdepts,$group,$item,$field,$operator,$value,$any_or_all,$item_ok_not_exist
	sub rule_compare {
		my $self = shift;
		my $trend = shift;
		my $add_score = shift;
		my ( $rdepts, $group, $item, $field, $op, $val, $any_or_all, $item_may_not_exist ) = @_;

		my $stats = $self->{'data_object'};
		die "Data object for 'compare' is not an IBEX::STATS object" if ! $stats->isa('IBEX::STATS');

		my $good = 0;

		my @depts = @{$rdepts};
		@depts = $stats->get_all_depts() if ! @depts;

		my $params = join '|', @_;
		my $v = exists ( $stats->{'parameter_cache'} ) ? $stats->{'parameter_cache'}->{$params} : '';
		my $cache = ( $v eq 'Y' ) ? 1 : ( $v eq 'N' ) ? 0 : -1;
		if ( $cache == -1 ) {

			my $d = $stats->combine(@depts);
			die ( 'Invalid department specification: ' . join(',',@depts) ) if ! $d;
			my $g = $d->{'groups'}->{$group};
			if ( ! $g ) {
				# If data doesn't exist for a group, object creation will fail...
				# Instead of that being fatal for the rule, condition will return false
				$self->{'log'}->debug ( '"' . $group . '" is not a valid group', "groups: '".join( "', '", keys %{$d->{'groups'}} ). "'" );
				return(0);
			}

			if ( $trend && substr($op,0,1) eq '~' ) {
				$val = $val * -1 if substr($op,1,1) eq '>';
			} elsif ( $trend ) {
				$trend = 0;
			}
			$val =~ s/\%$// if ! $trend;
			if ( defined($item) && length($item) ) {
				my $i = $g->get_item($item);
				if ( ! $i ) {
					return ( 0 ) if $item_may_not_exist;
					# If data doesn't exist for an item, object creation will fail...
					# Instead of that being fatal for the rule, condition will return false
					$self->{'log'}->debug ( "'$item' is not a valid item" );
					return ( 0 );
				}
				my $f = $i->get_field($field);
				die ( "'$field' is not a valid field (group: '$group' item: '$item')" ) if ! $f;
				$good = ( $trend )
					? $stats->trend_field ( $trend, $val, \@depts, $group, $item, $field )
					: $f->matches ( $op, $val );
			} else {
				if ( $trend ) {
					$good = ( $any_or_all )
						?	$stats->any_trend_field ( $trend, $val, \@depts, $group, $field )
						: $stats->all_trend_field ( $trend, $val, \@depts, $group, $field );
				} else {
					$good = ( $any_or_all )
						? $g->any_items_match ( $field, $op, $val )
						: $g->all_items_match ( $field, $op, $val );
				}
			}

			$stats->{'parameter_cache'}->{$params} = ( $good ? 'Y' : 'N' ) if exists $stats->{'parameter_cache'};

		} else {
			$good = $cache;
		}
		if ( $add_score && $good ) {
			$self->{'score'} += $add_score;
		}
		($good) ? 1 : 0;	# must return a literal 1 or 0 for binary logic used if scoring is used
	}

1;