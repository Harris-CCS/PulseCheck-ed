# Administrative class for the Engine
# It implements various diagnostic features via a command syntax
#
# The Engine makes an attempt to allow time for this to process as often as possible.
#
# This class needs to both read from and set variables in the Engine proper
package RULE::ADMIN;

  use 5.8.4;    # this becomes a requirement for the entire Engine

  # Needed for realiable threading support
  # But, it is strongly recommended to use a Perl version 5.8.7 or above
  # because threading becomes more stable and faster

  use Parse::RecDescent;
  use IO::Socket;
  use strict;
  use Data::Dumper;

  sub new {
    my ( $class, $engine, $config ) = @_;
    my $self = bless {}, $class;

    my $log = $engine->{'settings'}->{'log'};

    # Parse::RecDescent Grammer used for the admin command syntax
    my $g = q{
      admin:
        'QUERY' <commit> query_type {
          $item[3];
        } |
        'SET' <commit> set_type {
          $item[3];
        } |
        'RELOAD' <commit> reload_type {
          '$self->{config}->{$self->{context}->{cfg}->{name}}->'.$item[3].'; $OUT = "OK";';
        } |
        'RESET'  {
          '$self->reset_context(); $OUT = "OK"';
        } |
        'SHUTDOWN' {
          '$log->print ("Shutdown requested"); $self->{engine}->shutdown(); $OUT = "OK";';
        } |
        'MONITOR'{
          'MONITOR';
        } |
        { 
          '$OUT = "FAIL: Unrecognized directive. Expecting query or action ('.$item[1].')";';
        }
        
      query_type:
        'CONFIG'  {
          '$CONTEXT=1; $OUT=$self->cfg_query($self->{context}->{cfg})."\nOK"';
        } |
        'RULESET' {
          '$CONTEXT=1; $OUT=$self->{context}->{rs}->query_detail()."OK"';
        } |
        'RULE'    {
          '$CONTEXT=1; $OUT=$self->{context}->{r}->query()."\nOK"';
        } |
        'APPLICABLE RULE' <commit> name name name {
          '$OUT=$self->get_applicable_rule("'.$item[3].'","'.$item[4].'","'.$item[5].'")';
        } |
        'DATA'    {
          '$CONTEXT=1; $OUT=$self->get_data()';
        } |
        'LIST'     {
          '$OUT=$self->get_config_list()';
        } |
        'ALL'     {
          '$OUT=$self->get_config_list()';
        } |
        <error>

      set_type:
        'DEBUG' <commit> name /-?\d/ {
          '$OUT=$self->set_debug("'.$item[3].'",'.$item[4].')';
        } |
        'TRACE' <commit> name name name {
          '$OUT=$self->set_trace("'.$item[3].'","'.$item[4].'","'.$item[5].'")';
        } |
        'RULESET' <commit> /\d+/ {
          '$CONTEXT=1; $OUT=$self->get_ruleset_by_idx('.($item[3]).');';
        } |
        'RULE'  <commit> name {
          '$CONTEXT=1; $OUT=$self->get_rule_by_name("'.$item[3].'")';
        } |
        'CONFIG' <commit> name {
          '$CONTEXT=1; $OUT=$self->set_config("'.$item[3].'");';
        } |
        <error>
        
      reload_type:
        'RULESET' {
          '{ruleset}->{status} = "reload"';
        } |
        'CONFIG'  {
          '{reload} = 1';
        } |
        <error>
        
      name:
        "'" /[^\']*/ "'" {
          $item[2];
        } |
        <error>
    };

    $self->{'log'}          = RULE::LOGGING->new ( { 'log_id' => $log->{'log_id'}, 'config_set' => $class } );
    $self->{'admin_port'}   = $engine->{'settings'}->{'admin_port'} or $engine->engine_die ( "No valid Administration port" );

    # The socket is configured to allow up to 10 connections before a connection will be refused.

    $self->{'engine'}       = $engine;
    $self->{'context'}      = {};
    $self->{'parser'}       = new Parse::RecDescent($g) or $engine->engine_die ( "Invalid Administration grammar" );
    map { $self->{'config'}->{$_->{'name'}} = $_; } @{$config};
    $self;
  }

  #return serveral statistics about this configuration set.
  sub cfg_query {
    my ( $self, $cfg ) = @_;
    my @handlers = ( 'ruleset_handler', 'data_handler', 'rule_evaluator', 'action_handler', 'grammar_handler', 'interval_handler' );
    my @ports = ( 'testport', 'dataport' );
    if ( $cfg->{'load'} ) {
      my @rulesets = $cfg->{'ruleset_handler'}->{'object'}->get_all_rulesets();
      my $rsc = 0;
      return (
        join ( "\n",
          "name: $cfg->{'name'}",
          "load: $cfg->{'load'}",
          "last process: " . localtime($cfg->{'last_process'}) ,
          "process type: $cfg->{'process'}->{'type'}",
          "interval: $cfg->{'process'}->{'interval'}",
          ( map { "$_: $cfg->{$_}->{'class'}" } @handlers ),
          ( map { "$_: $cfg->{'process'}->{$_}"; } @ports ),
          "ruleset status: $cfg->{'ruleset'}->{'status'}",
          ( join ( "\n", map { 'ruleset: ' . $rsc++ . "\nnum of rules:" . $_->query() } @rulesets ) )
        )
      );
    } else {
      return (
        join ( "\n",
          "name: $cfg->{'name'}",
          "load: $cfg->{'load'}"
        )
      );
    }
  }

  sub get_config_list {
    my $self = shift;
    return 'FAIL: No configurations loaded' unless keys %{$self->{'config'}};
    my $out;
    for my $cfg ( keys %{$self->{'config'}} ) {
      $out .= "configset: '" . $cfg . "'\n";
    }
    return $out . "\nOK";
  }

  sub get_data {
    my $self = shift;
    return join ", ", keys %{$self->{'context'}};
  }

  sub get_ruleset_by_idx {
    my $self = shift;
    return ( 'FAIL: Config must be set' ) if ! $self->{'context'}->{'cfg'};
    my @rh = $self->{context}->{'cfg'}->{'ruleset_handler'}->{'object'}->get_all_rulesets();
    return ( 'FAIL: Invalid ruleset request ' . $_[0] ) if $_[0] < 0 || ! $rh[$_[0]];
    $self->{'context'}->{'rs'}     = $rh[$_[0]];
    $self->{'context'}->{'rs_idx'} = $_[0];
    'OK';
  }

  sub get_rule_by_name {
    my $self = shift;
    return ('FAIL: Ruleset must be set') if ! $self->{'context'}->{'rs'};
    my $r = $self->{'context'}->{'rs'}->get_rule_by_name( $_[0] );
    if ( ! $r ) {
      $r = $self->{'context'}->{'rs'}->get_rule_by_id( $_[0] );
      if ( !$r ) { return ('FAIL: Rule not found'); }
    }
    $self->{'context'}->{'r'} = $r;
    'OK';
  }
  
  sub get_applicable_rule {
    my ( $self, $sel_name, $ruleset, $rule_sel ) = @_;
    return ( "FAIL: 'configset' not found" ) unless exists $self->{config}->{$sel_name};
    my @rulesets = $self->{config}->{$sel_name}->{'ruleset_handler'}->{'object'}->get_all_rulesets();
    my $msg = ( scalar @rulesets ) . " rulesets\n";
    if ( $ruleset ne '' ) {
      my $data = $self->{config}->{$sel_name}->{'data_handler'}->{'object'};
      $data->{'site'} = $ruleset;
      my $rules = $self->{config}->{$sel_name}->{'ruleset_handler'}->{'object'}->get_applicable_ruleset($data);
      if ( $rules ) {
        for my $rule ( $rules->get_all_rules() ) {
          $msg .= $rule->get_status() . ' {' . $rule->{'id'} . ') - ' . $rule->get_name() . "\n";
        }
        if ( $rule_sel ) {
          my $rule;
          eval { $rule = $rules->get_rule_by_name( $rule_sel ); };
          eval { $rule = $rules->get_rule_by_id( $rule_sel ) } unless $rule;
          $msg .= "------------------\n";
          if ( $rule ) {
            $msg .= $rule->query();
          } else {
            $msg .= 'Rule not found';
          }
        }
      } else {
        $msg .= "No ruleset for selector\n";
      }
    }
    $msg
  }
  
  sub set_debug {
    my ( $self, $sel_name, $debug ) = @_;
    my $msg;
    if ( $debug == -1 ) {
      $msg = "$sel_name = ". ( $sel_name eq 'ADMIN' ? $self->{'engine'}->{'log'}{'debug'} : $self->{'config'}->{$sel_name}->{'log'}->{'debug'} ) ."\n";
    } elsif ( $sel_name eq 'ADMIN' ) {
      $self->{'engine'}->{'log'}{'debug'} = $debug;
    } elsif ( exists $self->{'config'}->{$sel_name} ) {
      $self->{'config'}->{$sel_name}->{'log'}->{'debug'} = $debug;
    } else {
      return "FAIL: configset '$sel_name' does not exist";
    }
    $msg.'OK';
  }
  
  sub set_trace {
    my ( $self, $sel_name, $id, $trace ) = @_;
    if ( exists $self->{'config'}->{$sel_name} ) {
      if ( $trace ) {
        $self->{'config'}->{$sel_name}->{'trace'}->{$id} = $trace;
      } else {
        delete $self->{'config'}->{$sel_name}->{'trace'}->{$id};
      }
    } else {
      return "FAIL: configset '$id' does not exist";
    }
    my $msg = "Trace match conditions:\n";
    for ( sort keys %{$self->{'config'}->{$sel_name}->{'trace'}} ) {
      $msg .= "$_ = '$self->{'config'}->{$sel_name}->{'trace'}->{$_}'\n";
    }
    $msg.'OK';
  }

  sub set_config {
    my ( $self, $sel_name ) = @_;
    my $c = $self->{config}->{$sel_name};
    if ( $c ) {
      $self->{context}->{cfg} = $c;
      return $self->cfg_query($c) . "\nOK";
    }
    return "FAIL: No such config";
  }

  sub current_context {
    my $self = shift;
    my $out  = 'runtime:' . $self->{'engine'}->runtime() . "\n";
    $out .= "logfile:" . $self->{'engine'}->{'settings'}->{'log'}->{'logfile'} . "\n";
    $out .= "current cfg:";
    my %con = %{ $self->{'context'} };
    my $cfg = ref( $con{'cfg'} ) ? $con{'cfg'}->{'name'} : 'none';
    $out .= $cfg . "\n";
    my $rs = ref( $con{'rs'} ) ? $con{'rs'}->query() : 'none';
    chomp($rs);
    $out .= "current ruleset:" . $self->{'context'}->{'rs_idx'} . "\n";
    if ( !$rs ) { chomp($out); }
    $out .= $rs . "\n";
    my $r = ref( $con{'r'} ) ? $con{'r'}->{'name'} : 'none';
    chomp($r);
    $out .= "current rule:" . $r . "\n";
    $out;
  }

  sub reset_context {
    my $self = shift;
    foreach ( values %{ $self->{'context'} } ) { $_ = undef; }
  }

  sub shutdown {
    my $self = shift;
    $self->reset_context();
    $self->{'engine'} = undef;
  }

  # this method performs the processing on the administrative queue by taking the admin message,
  # parsing it, and performing actions
  # this is called on an interval by the core Engine
  #  0: reference to configuration set objects of the running Engine
  #  1: currently observed confgiuration set object
  #  2: [seems to be unused]
  sub process_admin {
    my ( $self, $msg ) = @_;

    my $log = $self->{'log'};
    $log->debug ( "Received message: $msg" );

    my $code = $self->{'parser'}->admin ( $msg ); # The parser returns a perl command to be used
    my $run_code; # This variable may contain data set by one of the 'eval' commands.
    my $OUT;      # This variable is the returned information/status of the command - set by eval
    my $CONTEXT;  # show the current context first - set by 'eval'

    $log->debug( "running code: {'$code'}" );
    eval ( $code );
    if ( $@ ) {
      $OUT = $@;
      $log->print ( "ADMIN ERROR: $OUT" );
    } else {
      if ( $CONTEXT && substr($OUT,0,5) ne 'FAIL:' ) {
        $OUT = $self->current_context() . $OUT;
      }
      $log->debug ( "RESPONSE: $OUT" );
    }
    &$run_code() if ( ref($run_code) eq 'CODE' );
    $OUT;
  }

  sub DESTROY {
    my $self = shift;
    $self->{'log'}->debug("$_[0] Unloaded");
  }

1;
