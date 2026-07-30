use strict;

package IBEX::EVALUATOR::COMMON;

  require 'InsightED/utils.pm';
  
  use IBEX::Time;
  my $timezone_package;
  {
    # site time processing only occurs when the new methods in the package exists
    my $tmpobj = bless( [], 'IBEX::Time' );
    $timezone_package = $tmpobj->can( 'site_time' ) ? 1 : 0;
  }

  # Create the evaluator object (1 will be created for each ruleset)
  sub new {
    my $class = shift;
    my ( $cfg ) = @_;
    my $self = bless{ },$class;

    $self->{'grammar_object'} = $cfg->{'grammar_handler'}->{'object'};
    $self->{'log'} = $cfg->{'log'};
    $self;
  }

  # keep track of rules/conditions processed to avoid recursion
  my %rules_processed;

  # This is the primary entry for any rule that is evaluated for PulseCheck notifications
  #
  # OVERRIDES/EXTENDS and RULE/CONDITION extenstions share the data object attached to the
  # IBEX::EVALUATOR object here
  #
  # compare ( IBEX::STATS, code_string, rule_obj );
  sub compare {
    my ( $self, $data_object, $code, $rule ) = @_;
    
    %rules_processed = ();
    $rules_processed{$rule->{'id'}} = $rule->{'name'}; 

    $self->{'log'}->debug( "RULE '$rule->{'name'}'\n - $code" );
    if ( exists $data_object->{'rule_cache'}->{$rule->{'id'}} ) {
      my $val = $data_object->{'rule_cache'}->{$rule->{'id'}};
      $self->{'log'}->debug( "RULE '$rule->{'name'}' cached value is '$val'" );
      return $val;
    }

    $self->{'data_object'} = $data_object;
    $self->{'score'} = 0;
    my $RULE = -1;        # value calculated in the 'eval'
    eval ( $code );
    die ( $@ ) if $@;
    $data_object->{'rule_cache'}->{$rule->{'id'}} = $RULE;
    $self->{'log'}->debug( "RULE '$rule->{'name'} result is '$RULE'" );
    delete $self->{'data_object'};
    $RULE;
  }


  # method: sub_rule
  #
  # perform extend/override, rule and condition operations if the sub rule has not yet been processed
  #
  # Inputs:
  #   scoring   - the scoring value to apply to the parent rule when appropriate
  #   rule_id   - the ID that selects the rule to process
  #   rule_type - the check type of 'A'ctive or 'I'nactive, 'T'rue or 'F'alse, 'E'xtends or 'O'verrides
  #   calling_rule - the parent rule that invoked the processing of this rule
  #   ruleset_type - 'D'ept or 'P'atient ruls
  #
  # Outputs:
  #   1 or 0 - sub rule evalueated as true or false
  #
  sub sub_rule {
    my ( $self, $scoring, $rule_id, $rule_type, $calling_rule, $ruleset_type ) = @_;
    
    # make sure this rule has not already been processed to 
    # check for the rule being loaded first in case it was made inactive after the calling rule was saved
    my $rule = $calling_rule->{'parent'}->get_rule_by_id($rule_id);
    die ( "- sub-rule ID '$rule_id' not found" ) if ! $rule;
    
    # If the sub-rule was already processed, generate an error for infinite recursion;
    if ( $rules_processed{$rule->{'id'}} ) {
      die ( "Infinite recursion referencing '$rule->{'name'}' from '$calling_rule->{'name'}'" );
    }
    
    unless ( $rule->{'code'} ) {
      eval { $rule->{'code'} = $self->{'grammar_object'}->compile( $rule, $self->{'data_object'} ); };
      die ( "FATAL error on compile of sub-rule '$rule->{'name'}'" ) if $@;
      die ( "No code to evaluate on sub-rule '" . $rule->{'name'} . "'" ) unless $rule->{'code'};
    }
    
    $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}'" );
    # if $rule_type is 'A'ctive or 'I'nactive, we don't execute the rule, its fired state is used
    if ( $rule_type eq 'A' || $rule_type eq 'I' ) {
      # a status of 'I' (inactivated) or never having fired are both treated as not active
      # there can be multiple 'I' entries, but only one 'A', so only look for the 'A' status
      my $rul;
      if ( $ruleset_type eq 'D' ) {
        $rul = &IBEX::UTILS::sql_hash (
          'SELECT status FROM rul WHERE status=? AND type=? AND ruleid=?',
            'A', $ruleset_type, $rule_id
        );
      } else {
        $rul = &IBEX::UTILS::sql_hash (
          'SELECT status FROM rul WHERE status=? AND type=? AND ibex=? AND ruleid=?',
            'A', $ruleset_type, $self->{'data_object'}->{'ibex'}, $rule_id
        );
      }
      # There is no need to check the current state of the rule if it has fired and has not been inactivated
      # otherwise, check the current state
      if ( $rul->{'status'} eq 'A' && $rule_type eq 'A' ) {
        $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}' is Active" );
        $self->{'score'} += $scoring;
        return 1;
      }     
    }
    
    # if the sub rule status value for the current iteration has already been calculated
    # simply return the status
    if ( exists $self->{'data_object'}->{'rule_cache'}->{$rule->{'id'}} ) {
      my $RULE = $self->{'data_object'}->{'rule_cache'}->{$rule->{'id'}};
      if ( $RULE >= 0 && ( $rule_type eq 'F' || $rule_type eq 'I' || $rule_type eq 'O' ) ) {
        $RULE = $RULE ? 0 : 1;
        $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}' negated cached value is $RULE" );
      } else {
        $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}' cached value is $RULE" );
      }
      $self->{'score'} += $scoring if $RULE == 1;
      return $RULE;
    }
    
    # process the rule and return the current status
    my $saved_score = $self->{'score'}; # don't let the score for this rule affect the calling rule
    $self->{'score'} = 0;
    my $RULE = -1;
    $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}'", "Code - ' $rule->{'code'}'" );
    eval ( $rule->{'code'} );
    die ( "Evaluation failure on sub-rule: '$rule->{'name'}'\nExecuting code: '$rule->{'code'}'\n$@" ) if $@;
    $self->{'score'} = $saved_score;
    
    # Cache the real status of the processed rule/condition
    # The parent rule will cache its results using the adjusted value (NOT TRUE/OVERRIDE)
    # and the real value will be adjisted appropriately when the cached value is uused
    $self->{'data_object'}->{'rule_cache'}->{$rule->{'id'}} = $RULE;
    
    # Return the appropriate rule status based on the specific rule type/specification
    # When the Rule is 'O'verride or the Rule/Condition check is for 'F'alse, negate the return value
    $RULE = ( $RULE ? 0 : 1 ) if $RULE >= 0 && ( $rule_type eq 'F' || $rule_type eq 'I' || $rule_type eq 'O' );
    $self->{'log'}->debug( "SUB-RULE '$rule->{'name'}' result is $RULE" );
    $self->{'score'} += $scoring if $RULE == 1;
    return( $RULE );
  }

  #
  # method: rule_time
  #
  # A common method for both Department and Patient rules to evaluate times since rule firings
  #
  # Inputs
  #   scoring   - the scoring value to apply to the parent rule when appropriate
  #   rule_id   - the ID that selects the rule to process
  #   ruleset_type - 'D'ept or 'P'atient ruls
  #   op        - the evaluation operation
  #   val       - the user specified time in minutes
  #
  # Output:
  #   1 or 0 - result of the evaluation
  #
  sub rule_time {
    my ( $self, $scoring, $rule_id, $ruleset_type, $op, $val ) = @_;
    my $rul = &IBEX::UTILS::sql_hash (
      'SELECT site,trxdate FROM rul WHERE status=? AND type=? AND ibex=? AND ruleid=?',
        'A', $ruleset_type, $self->{'data_object'}->{'ibex'}, $rule_id
    );
    unless ( $rul->{'trxdate'} ) {
      $self->{'log'}->debug( "compare = 'rule_time' - Rule is not Active" );
      return 0;
    }
        
    # convert the trxdate to a standard time() in minutes and perform the evaluation
    my $now = IBEX::Time::timestamp( $timezone_package ? IBEX::Time::site_time ( $rul->{'site'} ) : time() );
    my $mins = IBEX::Time::diff_minutes( $rul->{'trxdate'}, $now );
    my $code =  '$good = ( ' . "$mins $op $val" . ' );';
    my $good;
    eval ( $code );
    die ("Bad code for evaluation (rule_time): '$code'\n\t'$@'" ) if $@;
    $self->{'log'}->debug( "compare = 'rule_time' - '$code'" );
    $self->{'score'} += $scoring if $good;
    $good;
  }
  
  
  sub get_last_error {
    my $self = shift;
    $self->{'last_error'};
  }

1;
