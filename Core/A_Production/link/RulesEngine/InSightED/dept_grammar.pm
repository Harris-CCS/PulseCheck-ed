use strict;

package IBEX::DEPT_GRAMMAR::HANDLER;
	require 'InsightED/patients_grammar.pm';
	our @ISA = qw(IBEX::PATIENT_GRAMMAR::HANDLER);

	sub compile {
		my ( $self, $rule, $data ) = @_;
		my %site_info = (
		 'site'       => $self->{'args'}->{'grammar_handler'}->{'site'},
 		 'urgcs_site' => $self->get_code_share_site($self->{'args'}->{'grammar_handler'}->{'site'}, 'urgcs'),
 		 'data'       => $data
		);
		$self->do_compile ( $rule, \%site_info );
	}

	sub make_sub_call {
		my ( $class, $item, $field, $op, $val, $modifier, $group_override, $item_may_not_exist ) = @_;
		if ( $modifier eq 'total' ) {
			$item = 'total';
			$modifier = 0;
		} elsif ( $modifier ) {
			$item = '';
		}
		my $ret = "q[$item],q[$field],q[$op],q[$val]," . ($modifier % 2);
		$ret = "q[$group_override],$ret" if $group_override;
		$ret .= ',1'                     if $item_may_not_exist;
		$ret;
	}

  sub make_sub_call_dividescore {
		my $self = shift;
		my $t = join ( "', '", grep { defined($_) } @_ );
		$t = '$self->rule_compare(~~trend~~,~~scoredivide~~,[~~depts~~],'."'" . $t . "')";
		$t;
	}

	sub make_sub_rule_time {
	  # backslash escape any single quotes in the input so that the eval of the command will pass the quotes
	  # contained in the user text appropriately in the passed parameter.
		return ( '$self->rule_time(~~score~~,' . join ( ',', map { my $x = $_; $x =~ s/'/\\'/g; "'".$x."'"; } grep{ defined($_) } @_ ) . ")" ); #'
	}

	sub get_code_share_site {
		my ( $self, $site, $cs_sel ) = @_;
		my $org = &IBEX::UTILS::sql_hash ( "SELECT $cs_sel FROM org WHERE site=$site" );
		$org->{$cs_sel};
	}

	sub get_department_id_from_description {
		my ( $class, $name, $site ) = @_;
    my $bed = {};
    my $root = &IBEX::UTILS::get_root();
		eval {
      require $root.'root'.$IBEX::DIR.'IBEX'.$IBEX::DIR.'Department.pm';
    };
    if (!$@) {
      my $dept_info = IBEX::Department::get_dept({'site' => $site, 'status' => IBEX::Department::ACTIVE(), 'name' => $name}); 
      if (keys %{$dept_info}) {
        $bed = $dept_info->{(keys %{$dept_info})[0]};   
      }
    } else {
		  $bed = &IBEX::UTILS::sql_hash ("SELECT dept FROM bed WHERE type='D' AND site=$site AND status='A' AND name='$name'");    
    }
    
    return $bed->{'dept'};
	}

  sub get_from_bed_by_description {
		my ( $class, $site, $name, $dept ) = @_;
    my $bed = [];
    my $root = &IBEX::UTILS::get_root();
		eval {
      require $root.'root'.$IBEX::DIR.'IBEX'.$IBEX::DIR.'Ward.pm';
    };
    if (!$@) {
      my $ward_info = IBEX::Ward::get_ward({
        'site'   => $site,
        'type'   => [IBEX::Ward::AREA(), IBEX::Ward::HOLDING_AREA()],
        'status' => [IBEX::Ward::ACTIVE(), IBEX::Ward::DEFAULT()],
        'name'   => $name,
      });
      $bed = [values %{$ward_info}];
      if ($dept) {
        # $dept may come in as a list that looks like "'foo', 'bar'", and
        # we will need to split it apart.
        $dept =~ tr/'//d;
        my %depts = (map { uc($_) => 1 } (split(/\s*,\s*/, $dept)));
        $bed = [(grep { exists $depts{uc($_->{'dept'})} } @{$bed})];
      }
	  } else {
  		my $extra = $dept ? " AND dept IN ($dept)" : '';
		  $bed = &IBEX::UTILS::sql_list ("SELECT ward,type FROM bed WHERE type IN('A','H') AND status<>'I' AND site=$site AND name='$name'$extra");
		}
		
		my @out;
		foreach ( @{$bed} ) {
			push @out, [ $_->{'ward'}, $_->{'type'} ];
		}
		
		return ( scalar @out, ( @out ? @{$out[0]} : ( 0, 0 ) ) );
	}

	# save the timers as upper case to match the rule storage and only do the system ones once.
	our %sys_timers;
	sub get_event_id_from_description {
		my ( $class, $d ) = @_;

		my $root = &IBEX::UTILS::get_root();
		require $root.'root'.$IBEX::DIR.'IBEX'.$IBEX::DIR.'Timers.pm';
		if ( ! %sys_timers ) {
			my $temp_timers = IBEX::Timers::system_timer_service();
			foreach ( keys %{$temp_timers} ) {
				$sys_timers{uc $_} = $temp_timers->{$_};
			}
		}
		my $svc = $sys_timers{$d};
		if ( ! $svc ) {
			my $med_timers = IBEX::Timers::medication_timers($root);
			foreach ( keys %{$med_timers} ) {
				$med_timers->{uc "TIME TO $_"} = $med_timers->{$_};
			}
			$svc = $med_timers->{$d};
		}
		# default non-matches to lowercase version of the description as the id to accomodate order turnaround time events
		return ( $svc || lc($d) );
	}

	sub get_num_by_initials {
		my ( $class, $site, $init ) = @_;
		my $drs = &IBEX::UTILS::sql_hash ( "SELECT num FROM drs WHERE site = $site AND init = '$init'" );
		$drs->{'num'} || 0;
	}

	sub get_urgency_id_by_description {
		my ( $class, $site, $d ) = @_;
		my $idx = &IBEX::UTILS::sql_hash ( "SELECT idx.id FROM idx,org WHERE org.urgcs=idx.site AND org.site = $site AND type='Z' AND idx.name='$d' AND idx.status <> 'I'" );
		$idx->{'id'} || '';
	}
  
1;