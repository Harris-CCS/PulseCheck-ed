#
# ATTENTION:
#   Care must be used in the 'rule_compare' routine to avoid auto-vivification of values or references on
#   the 'patient_data' object. The items created by auto-vivification in this manner cause memory leaks.
#

use strict;

package IBEX::PATIENT_RULE::EVALUATOR;


  require 'InsightED/utils.pm';

  # provide access to 'new', 'compare' and 'recursive_rule' methods
  our @ISA = ('IBEX::EVALUATOR::COMMON');
  require 'InsightED/evaluator_common.pm';

  sub rule_compare {
    my $self = shift;
    my $add_score = shift;
    my $compare = shift;

    die "Data object for 'compare' is not an IBEX::PATIENT object" unless $self->{'data_object'}->isa('IBEX::PATIENT');

    # the data_object contains data for all patients queues for processing
    # Select the approprate data for the current patient based on the 'ibex' number
    my $patient = $self->{'data_object'}->{$self->{'data_object'}->{'ibex'}};

    my $good = 0;
    my $code;
    
    # variables used in $code evaluations needed by the actual eval operation
    my ( $op, $val, $type, $test );
    
    if ( $compare eq 'age' ) {
      ( $op, $val ) = @_;
      $code = $patient->{'age'} .' '. $op .' '. $val if exists $patient->{'age'};

    } elsif ( $compare eq 'chart' ) {
      my ( $search, $type, $nct_list ) = @_;
      if ( $search ) {
        NCT_SEL: foreach my $nct_sel ( ( $nct_list ) ? split ( ',', $nct_list ) : keys %{$patient->{'template'}} ) {
          my @list;

          # Using a chart type, get the list of nct numbers associated with
          # the chart type, and use those as the list of ncts
          if ( exists $patient->{'chart_types'}->{$nct_sel} ) {
            @list = @{$patient->{'chart_types'}->{$nct_sel}};

          # Using something else, get the range of ncts specified
          } else {
            my ( $start_nct, $end_nct ) = split '\.\.', $nct_sel, 2;
            $end_nct = $start_nct if ! $end_nct;
            @list = ( $start_nct .. $end_nct );
          }

          foreach my $nct (@list) {
            $nct = $patient->{'template_nct'}->{$nct} if exists $patient->{'template_nct'}->{$nct}; # the nct that was received is a name
            next unless exists $patient->{'template'}->{$nct};
            my $sel = $patient->{'template'}->{$nct};
            if ( $type ) {
              if ( $sel->{$type} =~ /\Q$search\E/i ) {
                $good = 1;
                last NCT_SEL;
              }
            } else {
              if ( $sel->{'normal_chart_text'} =~ /\Q$search\E/i || $sel->{'abnormal_chart_text'} =~ /\Q$search\E/i ) {
                $good = 1;
                last NCT_SEL;
              }
            }
          }
        }
      }

    } elsif ( $compare eq 'code_list' ) {
      ( $type, my $id, $op, $val ) = @_;
      # type - cpt_list or icd_list or svc_list or svc_query or svc_count or cbd_group ( hash selector )
      # id   - id of the code of the appropriate type
      # op   - used for type = svc_query / svc_count / svc_query(as the query name)
      # val  - used for type = svc_query / svc_count / svc_query

      if ( $type eq 'svc_count'  ) {
        $code = $patient->{$type}->{$id} . " $op " . $val;
      } elsif ( $type eq 'svc_query'  ) {
        $good = 1 if exists $patient->{$type}->{$id}->{$op}->{$val};
      } else {
        $good = 1 if exists $patient->{$type}->{$id};
      }

    } elsif ( $compare eq 'complaint' ) {
      ( $op, $val ) = @_;
      $code = q[$patient->{'complaint'} ] . $op . ( $op eq '=~' ? ' /\\Q$val/' : ' $val' ) if $patient->{'complaint'};

    } elsif ( $compare eq 'diagnosis' ) {
      ( $op, $val ) = @_;
      $code = q[lc $patient->{'fd_text'} ] . $op . q[ lc $val || $patient->{'fd_code'} ] . $op . ' $val' if $patient->{'fd_text'} || $patient->{'fd_code'};

    } elsif ( $compare eq 'drug_list' ) {
      ( $type, my @list ) = @_;
      if ( exists $patient->{$type} ) {
        DRUG_LIST: foreach my $adrug ( @list ) {
          foreach ( @{$patient->{$type}} ) {
            if ( $_ eq $adrug ) {
              $good = 1;
              last DRUG_LIST;
            }
          }
        }
      }

    } elsif ( $compare eq 'gender' ) {
      ( $op, $val ) = @_;
      $type = ( $patient->{'gender'} =~ /[FM]/ ) ? $patient->{'gender'} : undef;
      $code = '$type ' . $op . ' $val' if $type;

    } elsif ( $compare eq 'birthsex' ) {
      ( $op, $val ) = @_;
      $type = ( $patient->{'gender'} =~ /(?:F|M|UNK)/ ) ? $patient->{'gender'} : undef;
      $code = '$type ' . $op . ' $val' if $type;

    } elsif ( $compare eq 'idx' ) {
      ( $type, $op, $val ) = @_;
      $code = q[$patient->{'idx'}->{$type} ] . $op . ' $val';

    } elsif ( $compare eq 'lab_exist' ) {
      my $test = shift;
      $good = 1 if exists $patient->{'lab_results'}->{$test};

    } elsif ( $compare eq 'lab_range' ) {
      ( $test, $op ) = @_;
      if ( exists $patient->{'lab_results'}->{$test} ) {
        $val = $patient->{'lab_results'}->{$test}->{'out_of_range'};
        $code = $val . ' ' . $op . ' || 1 == ' . $val;
      }

    } elsif ( $compare eq 'lab_status' ) {
      ( $test, $op, $val ) = @_;
      if ( exists $patient->{'lab_results'}->{$test} ) {
        $code = q[lc $patient->{'lab_results'}->{$test}->{'flag'} ] . $op . ' lc $val';
      }

    } elsif ( $compare eq 'lab_value' ) {
      ( $test, $op, $val ) = @_;
      if ( exists $patient->{'lab_results'}->{$test} ) {
        $code = q[lc $patient->{'lab_results'}->{$test}->{'value'} ] . $op . ( $op eq '=~' ? ' /\\Q$val/' : ' lc $val' );
      }

    } elsif ( $compare eq 'los' ) {
      ( $op, $val ) = @_;
      $code = "$patient->{'los'} $op $val" if exists $patient->{'los'};

    } elsif ( $compare eq 'risk' ) {
      ( $val, $type ) = @_;
      my @sel = $type ? ( $type ) : ( 'rr', 'rg' );
      if ( exists $patient->{$type} ) {
        foreach ( @{$patient->{$type}} ) {
          if ( $_ eq $val ) {
            $good = 1;
            last;
          }
        }
      }

    } elsif ( $compare eq 'problem' ) {
      my $check = shift;
      my $problem = $patient->{'problem'};
      if ( $check eq 'exists' ) {
        $good = 1 if $problem->{'exists'};
      } elsif ( $check eq 'name_count' ) {
        my ( $name, $op, $val ) = @_;
        my $count = 0;
        for my $tag_name ( _find_tags ( $name, keys %{$problem->{'name_count'}} ) ) {
          $count += $problem->{'name_count'}->{$tag_name};
        }
        $code = "$count $op $val";
      } elsif ( $check eq 'name_status' ) {
        my ( $name, $status ) = @_;
        for my $tag_name ( _find_tags ( $name, keys %{$problem->{'name_status'}} ) ) {
          if ( $problem->{'name_status'}->{$tag_name}->{$status} ) {
            $good = 1;
            last;
          }
        }
      } elsif ( $check eq 'system_code_exists' ) {
        my ( $code_system, $code ) = @_;
        $good = 1 if exists $problem->{'system_code_exists'}->{$code_system}->{$code};
      } elsif ( $check eq 'system_code_status' ) {
        my ( $code_system, $code, $status ) = @_;
        $good = 1 if exists $problem->{'system_code_status'}->{$code_system}->{$code}->{$status};
      }
      
    } elsif ( $compare eq 'snomed' ) {
      if ( exists $patient->{'snomed_list'} ) {
        my @sm = split /\;/, $_[0];
        SNOMED_LIST: foreach my $as ( @{$patient->{'snomed_list'}} ) {
          foreach ( @sm ) {
            if ( uc $as eq  uc $_  ) {
              $good = 1;
              last SNOMED_LIST;
            }
          }
        }
      }
      
    } elsif ( $compare eq 'template' ) {
      my $ncts = shift;
      foreach my $nct_sel ( split ',', $ncts ) {
        my ( $start_nct, $end_nct ) = split '\.\.', $nct_sel;
        $end_nct = $start_nct if ! $end_nct;
        foreach my $nct ( $start_nct .. $end_nct ) {
          if ( exists $patient->{'template'}->{$nct} ) {
            $good = 1;
            last;
          }
        }
      }
      
    } elsif ( $compare eq 'timer' ) {
      my ( $op, $name, $check_time, $check_op ) = @_;
      if ( $op eq 'exists' ) {
        $good = 1 if exists $patient->{'timer'}->{$name};
      } elsif ( $op eq 'not_exists' ) {
        $good = 1 unless exists $patient->{'timer'}->{$name};
      } elsif ( $op eq 'elapsed' ) {
        if ( exists $patient->{'timer_elapsed'}->{$name} ) {
          $code = $patient->{'timer_elapsed'}->{$name} . " $check_op $check_time";
        }
      } elsif ( exists $patient->{'timer'}->{$name} ) {
        # evaluate normal timers and system timers that have triggered
        $code = "$patient->{'timer'}->{$name} $op $check_time";
      } elsif ( exists $patient->{'system_timer'}->{$name} ) {
        # System timers that have not been triggered will use the current LOS
        # since that is the value entered when one is triggered
        $val = $patient->{'system_timer'}->{$name} || $patient->{'los'};
        $code = "$val $op $check_time";
      }
      
    } elsif ( $compare eq 'tracking_board' ) {
      $good = 1 if $patient->{'is_tracking'} == $_[0]; # does the patient tracking board equal what we want
      
    } elsif ( $compare eq 'vs' ) {
      ( my $fld, $op, $val ) = @_;
      if ( exists $patient->{'last_vs_flags'}->{$fld} ) {  # 'vs' flags are loaded only if 'age' was entered
        if ( $patient->{'last_vs_flags'}->{$fld} > -1 ) { # check only if 'vs' values were entered.
          my @v = ($val);
          # if $val is below normal, also check for severely below.
          # if the $val is above normal, also check for severely above normal
          if ( $val == 1 ) {
            push @v, 2;
          } elsif ( $val == 3 ) {
            push @v, 4;
          }
          $fld = $patient->{'last_vs_flags'}->{$fld};
          foreach ( @v ) {
            $_ = '('.$fld.' '.$op.' '.$_.')';
          }
          $code = join ' || ', @v;
        }
      }
      
    } elsif ( $compare eq 'vs_str') {
      ( $type, $op, $val ) = @_;
      if ($patient->{$type}) {
        $code = q[$patient->{$type} ] . $op . ( $op eq '=~' ? ' /\\Q$val/i' : ' $val' ) if $patient->{$type};
      }
      
    } elsif ( $compare eq 'vs_val') {
      ( my $fld, $op, $val ) = @_;
      $test = ( split / /,  $patient->{$fld} )[0];
      $code = '$test ' . $op. ' $val' if $test =~ /^[0-9\.]+$/;
      
    } elsif ( $compare eq 'vs_exists') {
      ( my $fld, $op, $val ) = @_;
      $good = exists $patient->{$fld};
      
    } elsif ( $compare eq 'weight' ) {
      ( $op, $val ) = @_;
      $code = "$patient->{'weight'} $op $val" if $patient->{'weight'} > 0;
      
    } elsif ( $compare eq 'indicators' ) {
      ( $type, $op, $val ) = @_;
      $code = q[$patient->{'indicators'}->{$type}] . $op . ' $val';
    
    } elsif ( $compare eq 'sexual_orientation_code' ) {
      ($op, $val ) = @_;
  
      if ( exists $patient->{'sexual_orientation_code'} ) {        
        my @eval_list;
        foreach my $code ( @{$patient->{'sexual_orientation_code'}} ) {
          push @eval_list, '("' . $code . '" ' . $op . ' "' . $val . '")';
        }
        $code = ($op eq 'eq') ? (join ' || ', @eval_list) : (join ' && ', @eval_list);
      }    
    
    } elsif ( $compare eq 'sexual_orientation_code_list' ) {
      if ( exists $patient->{'sexual_orientation_code'} ) {        
        my @so = split /\;/, $_[0];
        SO_LIST: foreach my $code ( @{$patient->{'sexual_orientation_code'}} ) {
          foreach ( @so ) {
            if ( uc $code eq  uc $_  ) {
              $good = 1;
              last SO_LIST;
            }
          }
        }
      }
    
    } elsif ( $compare eq 'gender_identity_code' ) {
      ($op, $val ) = @_;
    
      if ( exists $patient->{'gender_identity_code'} ) {        
        my @eval_list;
        foreach my $code ( @{$patient->{'gender_identity_code'}} ) {
          push @eval_list, '("' . $code . '" ' . $op . ' "' . $val . '")';
        }
        $code = ($op eq 'eq') ? (join ' || ', @eval_list) : (join ' && ', @eval_list);
      }    
    
    } elsif ( $compare eq 'gender_identity_code_list' ) {
      if ( exists $patient->{'gender_identity_code'} ) {
        my @gi = split /\;/, $_[0];

        GI_LIST: foreach my $code ( @{$patient->{'gender_identity_code'}} ) {
          foreach ( @gi ) {
            if ( uc $code eq uc $_  ) {
              $good = 1;
              last GI_LIST;
            }
          } 
        }
      }

    } else {
      die("Bad rule: Unrecognized comparison '$compare'");
    }
    
    if ( $code ) {
      my $comparison;
      if ( $self->{'log'}->{'debug'} ) {
        $comparison = '$comparison = sprintf "' . $code . '"';
        eval ( $comparison );
      }
      $code = '$good = ( ' . $code . ' );';
      eval ( $code );
      die ("Bad code for evaluation ($compare): '$code'\n\t'$@'" ) if $@;
      $self->{'log'}->debug( "compare: '$compare' - ($good) = '$code'" . ( $add_score && $good ? " - score + $add_score" : '' ) );
      $self->{'log'}->debug( "comparison = '$comparison'" ) if $comparison;
    } else {
      $self->{'log'}->debug( "result  = '$compare' - '$good'" . ( $add_score && $good ? " - score + $add_score" : '' ) );
    }
    $self->{'score'} += $add_score if $good;
    
    return ( $good ? 1 : 0 );  # must return a literal 1 or 0 for binary logic used if scoring is used
  }

  sub _find_tags {
    my $find = shift;
    my @tags;
    for my $tag ( @_ ) {
      my $check = ' '.$tag.' ';
      if ( $check =~ /$find/ ) {
        push @tags, $tag;
      }
    }
    return @tags;
  }

  sub DESTROY {
    $_[0]->{'grammar_object'} = undef;
    $_[0]->{'log'}->debug("An instance of " . ref($_[0]) . " unloaded");
  }

1;
