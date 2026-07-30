# use strict;

package IBEX::PATIENT_GRAMMAR::HANDLER;
  #inherit the new method from default handler
  our @ISA = ( 'RULE::DEFAULT::GRAMMAR_HANDLER' );

  use Memoize;
	use JSON;
  use IBEX::DrugDB;
  
  my %site_drugdb;

  sub new {
    my $class = shift;
    push @INC, IBEX::UTILS::get_root() . 'root';
    map { memoize($_) } qw(drug_lookup alg_cat_lookup alg_class_lookup drug_class_lookup drug_subclass_lookup);
    $class->SUPER::new(@_);
  }

  sub compile {
    my ( $self, $rule, $patient ) = @_;
    my %site_info = ( 'site' => $patient->{'site'} );
    $self->do_compile ( $rule, \%site_info );
  }

  # Compile a rule.
  #  $rule is a rule object, not the rule text.
  sub do_compile {
    my ( $self, $rule, $site_info ) = @_;
    if ( ! $rule ) {
      $self->{'log'}->debug ( 'no rule provided to compile' );
      return ( undef );
    }
    unless ( $self->{'mversion'} ) {
      $self->{'mversion'} = IBEX::UTILS::sql_hash (
        "SELECT mversion FROM ibex..org WHERE site=1"
      )->{'mversion'};
    }
    $self->{'site_org'} = IBEX::UTILS::sql_hash (
      "SELECT admitcs,dtrancs,exitcs,problemlistcs,svccs,ttrancs,urgcs FROM ibex..org WHERE site=$site_info->{'site'}"
    );
    my $parser = $self->{'RD_parser'};
    my $code;
    $parser->{'local'}->{'this_rule'} = $rule;
    $parser->{'local'}->{'nest_level'} = 0;
    map { $parser->{'local'}->{$_} = $site_info->{$_} } keys %{$site_info};
    $parser->{'local'}->{'fatal'}   = '';
    $parser->{'local'}->{'warning'} = '';
    $parser->{'errors'} = [];
    $parser->{'local'}->{'mversion'} = $self->{'mversion'};
    map { $parser->{'local'}->{$_} = $self->{'site_org'}->{$_} } keys %{$self->{'site_org'}};

    $code = $parser->ibex_rule( $rule->{'rule'} );

    my $error;
    if ( $parser->{'local'}->{'fatal'} ) {
      $error = $parser->{'local'}->{'fatal'};
    } elsif ( scalar @{$parser->{'errors'}} > 0 ) {
      $error = @{$parser->{'errors'}}[0]->[0];
    } elsif ( $parser->{'local'}->{'nest_level'} ) {
      $error = 'Parenthesis mismatch on rule: ' . $rule->{'name'};
    } elsif ( ! $code ) {
      $error = 'Compile failed on rule: '. $rule->{'name'};
    }
    $self->{'error'} = $error;
    $self->{'warning'} = $parser->{'local'}->{'warning'};
    $self->{'ruleset_info'} = 'site = ' . $site_info->{'site'} if $site_info->{'site'};
    return( $code );
  }

  sub make_sub_call_dividescore {
    return ( '$self->rule_compare(~~scoredivide~~,' . "'" . join ( "','", grep{ defined($_) } @_ ) . "')" );
  }

  sub make_sub_call {
    # backslash escape any single quotes in the input so that the eval of the command will pass the quotes
    # contained in the user text appropriately in the passed parameter.
    return ( '$self->rule_compare(~~score~~,' . join ( ',', map { my $x = $_; $x =~ s/'/\\'/g; "'".$x."'"; } grep{ defined($_) } @_ ) . ")" );
  }

  sub make_sub_rule_time {
    # backslash escape any single quotes in the input so that the eval of the command will pass the quotes
    # contained in the user text appropriately in the passed parameter.
    return ( '$self->rule_time(~~score~~,' . join ( ',', map { my $x = $_; $x =~ s/'/\\'/g; "'".$x."'"; } grep{ defined($_) } @_ ) . ")" );
  }

  ###START LOOKUP FUNCTIONS###

  sub code_check {
    my ( $table, $type, $site, @codes ) = @_;
    my %valid_code;
    my $sql;

    my $code_query = join ( ',', map { '?' } @codes );

    if      ( $table eq 'idx' ) {
      $sql = "SELECT id as code,status FROM ibex..idx WHERE type='$type' AND site=$site AND id IN ($code_query)";
    } elsif ( $table eq 'icd' ) {
      $sql = "SELECT code, status FROM ibex..icd WHERE code IN ($code_query)";
    } elsif ( $table eq 'cpt' ) {
      $sql = "SELECT code FROM ibex..cpt WHERE code IN ($code_query)";
    } elsif ( $table eq 'svc' ) {
      $sql = "SELECT code, status FROM ibex..svc WHERE site=$site AND code IN ($code_query)";
    } elsif ( $table eq 'cde' ) {
      $sql = "SELECT altcode AS code FROM ibex..cde WHERE site=$site AND altcode IN ($code_query)";
    }

    my $info = IBEX::UTILS::sql_list ( $sql, @codes );
    for my $sel ( @{$info} ) {
      # set status as active if there is no status field in the table
      $valid_code{$sel->{'code'}} = $sel->{'status'} || 'A';
    }

    my @undefined_ids;
    my @inactive_ids;
    for my $sel ( @codes ) {
      if ( exists $valid_code{$sel} ) {
        next if $valid_code{$sel} eq 'A';
        push @inactive_ids, $sel;
      } else {
        push @undefined_ids, $sel;
      }
    }
    if ( @undefined_ids || @inactive_ids ) {
      my $undefined_list = ' Undefined -  ' . join ( ', ', map { "'$_'" } @undefined_ids ) . "\n" if @undefined_ids;
      my $inactive_list  = ' Inactive -   ' . join ( ', ', map { "'$_'" } @inactive_ids ) . "\n"  if @inactive_ids;
      return " CODE(s)\n" . $undefined_list . $inactive_list;
    }
    return undef;
  }


  sub custom_code_lookup {
    my ( $site, $custom_code_name ) = @_;
    my %any_map = ( 'anyname1' =>'AD', 'anyname2' => 'AE', 'anyname3' => 'AF', 'anyname4' => 'AG', 'anyname5'=>'AR', 'anyname6' => 'AS', 'anyname7'=>'AT', 'anyname8'=>'AU' );
    my $flds = join ',', keys %any_map;
    my $org = IBEX::UTILS::sql_hash ( "SELECT $flds FROM ibex..org WHERE site = $site" );
    foreach ( keys %{$org} ) {
      return ( $any_map{lc($_)} ) if uc $org->{$_} eq uc $custom_code_name;
    }
    '';
  }

  sub custom_indicator_lookup {
    my ( $site, $custom_indicator_name ) = @_;
		
    my $org = IBEX::UTILS::sql_hash ( "
		  SELECT ci.code, ci.template
			FROM current_custom_indicators cci
			left JOIN custom_indicators ci on ci.id = cci.custom_indicator_id 
			WHERE cci.site = $site AND description = '$custom_indicator_name'"
		);
		my $template = from_json($org->{'template'});
		my %values;
		for ( @{$template->{'list'}} ) {
		  next if $_->{'status'} ne 'A';
			$values{uc $_->{'description'}} = uc $_->{'code'};
		}
    return $org->{'code'}, \%values;
  }


  sub valid_timer {
    my $timer = uc shift;
    my $site = shift;
    return 1 if $timer eq 'RN TIMER' || $timer eq 'DISPO TIMER';
    foreach ( keys %{IBEX::Timers::system_timer_service()} ) {
      return 1 if uc $_ eq $timer;
    }
    my $org = IBEX::UTILS::sql_hash ( "SELECT root FROM ibex..org WHERE site=1" );
    foreach ( keys %{IBEX::Timers::medication_timers($org->{'root'})} ) {
      return 1 if uc $_ eq $timer;
    }
    my $cde_info = IBEX::UTILS::sql_list ( "SELECT name FROM ibex..cde WHERE type='W' and site=$site" );
    foreach ( @{$cde_info} ) {
      return 1 if uc $_->{'name'} eq $timer;
    }
    return 0;
  }


  sub snomed_lookup {
    my $name = shift;
    $name =~ s/%/[%]/g;
    $name = '%'.$name.'%';
    my @list;
    my $data = IBEX::UTILS::sql_list ( "SELECT DISTINCT conceptid FROM ibex..sct_concepts WHERE fullyspecifiedname LIKE ?", $name );
    foreach ( @{$data} ) {
      push @list, $_->{'conceptid'};
    }
    @list;
  }


  sub allergy_lookup {
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    my @drugs;
    return ( $drugdb->get_allergy_drug_id_by_name( $name ) );
  }


  sub drug_lookup {
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    my @drugs;
    return ( $drugdb->get_drug_id_by_name( $name ) );
  }


  sub alg_cat_lookup {
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    return $drugdb->get_allergy_category_by_name( $name );
  }


  sub alg_class_lookup{
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    return $drugdb->get_allergy_class_by_name( $name );
  }


  sub drug_class_lookup{
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    return $drugdb->get_drug_class_by_name( $name );
  }


  sub drug_subclass_lookup{
    my $site = shift;
    my $name = shift;
    my $drugdb = _get_drugdb( $site );
    return $drugdb->get_drug_category_by_name( $name );
  }


  sub problem_code_system {
    my $name = shift;
    my $data = IBEX::UTILS::sql_list ( "SELECT * FROM ibex..code_systems WHERE name=? OR display=? OR oid=?", $name, $name, $name );
    my @oid_list;
    foreach ( @{$data} ) {
      push @oid_list, $_->{'oid'};
    }
    @oid_list;
  }


  sub problem_status_code {
    my $site = shift;
    my $name = shift;
    my $data = IBEX::UTILS::sql_hash ( "SELECT id FROM ibex..idx WHERE site=? AND type='PL' AND (name=? OR id=?)", $site, $name, $name );
    $data->{'id'};
  }


  sub reset_drugdb {
    %site_drugdb = ();
  }
  

  sub _get_drugdb {
    my $site = shift;
    $site_drugdb{$site} =  IBEX::DrugDB->new ( $site, $self->{'db'} ) unless $site_drugdb{$site};
    return  $site_drugdb{$site};
  }

###END LOOKUP FUNCTIONS###

1;
