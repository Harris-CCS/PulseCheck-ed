package DBUpdates;

use strict;
use CGI;
use RXNorm;
use corelib;
use HIEParser;
use outbound::BillStatus;
use TPED::Drug::Medication;
use TPED::Drug::Allergy;
use Scalar::Util 'blessed';
use constant {
  'FAILURE'             => 0,
  'SUCCESS'             => 1,
  'ERROR_CODE'          => 'PE',
  'MESSAGE_CODE'        => 'PM',
  'MESSAGE_LIST'        => 'PL',
  'ADMIN'               => 5,
  'HIE_AUDIT_ENTRY'     => 'HIE DOCUMENTS RECEIVED',
  'CDA_AUDIT_ENTRY'     => 'CDA received',
  'INTERFACE_USER'      => 1,
};

sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );

  (ref $self) ? $self : undef;
}

## Updates all files
## Individual methods are below
##
sub process_dbupdates {
  my $self = shift;  
  my $heap = shift;
  my $file = shift;

  $self->{trace}   = $heap->{msgtrace};
  $self->{options} = $heap->{options};

  if (exists $heap->{'files'}->{$file}) {
    my $return_value = 1;
    for my $ibex (keys %{ $heap->{'files'}->{$file} }) {
      ## Adds ack info to db logs
      ##
      if (ref($heap->{files}->{$file}->{$ibex}) ne 'HASH') {
        $self->_add_logger_info($file,$ibex,$heap);
        next if ($ibex eq 'ack');
      }

      ## billing update of trx
      ## 
      if ($ibex =~ /\d+/ && ref($heap->{'files'}->{$file}->{$ibex}->{'losecs'}) eq 'ARRAY' && 
         ($heap->{'files'}->{$file}->{'ack'} !~ /error/i ||
          $heap->{'files'}->{$file}->{'ack'} !~ /\|AE\|/i  )) {
        $self->_update_trx_billing($heap->{'dbh'},$ibex,$heap->{'files'}->{$file}->{$ibex}->{'losecs'});
      }
         
      ## ecode Lynx only
      ## 
      if (exists $heap->{'options'}->{'lynx'}) {
          if ($heap->{'siteconf'}->{'gotecode'} ne 'N' ) {
            if ($ibex =~ /\d+/ &&
              $heap->{'files'}->{$file}->{$ibex}->{'site'}    =~ /\S/ &&  
              $heap->{'files'}->{$file}->{$ibex}->{'acctnum'} =~ /\S/ ) { 
            $self->_update_lynx_billing($heap,$ibex,$file);
            }
          }
        }
     
      ## Adds ACK updates for log viewer
      ## 
      $self->_update_ack_info($heap,$ibex,$file);
    }

    delete $heap->{'files'}->{$file};
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return;
}

## This is used when routing can't be completed and
## remaining non-routed data needs to be re-queued
## for next scheduled run
##
sub update_all {
  my $self   = shift;
  my $heap   = shift;

  for my $file (keys %{$heap->{'files'}}) {
    for my $ibex (keys %{$heap->{'files'}->{$file}}) {
      next unless($ibex =~ /\d+/);
      $self->requeue_patient($heap,$ibex);
      $self->process_dbupdates($heap,$file);
    }
  }
}

sub _add_logger_info {
  my $self = shift;
  my $file = shift;
  my $ibex = shift;
  my $heap = shift;

  if ($heap->{close_message_id} !~ /\d+/) {
    $heap->{close_message_id} = $heap->{logger}->add_hl7('',$heap->{'path'}, {'lname' => 'BILLING', 'fname' => 'REPORTS'} );   
    $heap->{logger}->update_hl7($heap->{close_message_id}, $heap->{'path'}, {'message_event' => "ROUTER ($heap->{options}->{protocol}->{val})",'site' => 0} );    
  } else {
    $heap->{logger}->update_hl7($heap->{close_message_id}, $heap->{'path'}, {'site' => 0} );    
    }

  if ($ibex eq 'ack') {
    unless(exists $heap->{'rtr_title_added'}) {
      $heap->{logger}->add_info($heap->{close_message_id},MESSAGE_CODE.'_39');
      $heap->{'rtr_title_added'} = 1;
    }

    ## Socket ACKs are recorded on the ack page
    ## linked from validation page
    ##
    unless($heap->{'options'}->{'protocol'}->{'val'} eq 'SOCKET') {
      my ($message,$extra) = split (/\^/,$heap->{'files'}->{$file}->{'ack'});
      $heap->{logger}->add_info($heap->{close_message_id},"$message","$extra - $file");
    }
  }
}

## Add Audit Entry to Chart 
## Parameters 1: ibex number
## 
sub _add_audit_entry {

    my ( $heap, $ibex ) = @_;

    my $path  = $heap->{paths};

    eval{ 
        require "$path->{ 'local_root' }root\\lib39.ibx"; 
        ibex_stub::post_to_chart( $ibex, ADMIN(), HIE_AUDIT_ENTRY(), CDA_AUDIT_ENTRY(), '', INTERFACE_USER() );
    };

}

sub _update_ack_info {
  my $self    = shift;
  my $heap    = shift;
  my $ibex    = shift;
  my $file    = shift;

  my $options = $heap->{'options'};

  my $ubs_obj = BillStatus->new($heap);

  ## add ack message to message id for each patient
  ##
  my $message_id = $heap->{'files'}->{$file}->{$ibex}->{'message_id'};

  if ($options->{'protocol'}->{'val'} eq 'SOCKET') {
    my $encoded_ack = CGI::escape($heap->{'files'}->{$file}->{'ack'});

    $heap->{logger}->update_hl7($message_id, $heap->{'path'}, {'ack_message' => $encoded_ack} );
    my $message = ( $heap->{'files'}->{$file}->{'ack'} =~ /\|AE\|/i ? ERROR_CODE.'_63' : '' );
    if ( $message =~ /\S/ ) {
      $heap->{logger}->add_info( $message_id, "$message", $file );
    }
  } else {
      my ($message,$extra) = split ( /\^/, $heap->{'files'}->{$file}->{'ack'} );
      if ( $message =~ /\S/ ) {
        $heap->{logger}->add_info( $message_id, "$message", "$extra" );
      }
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("Message: $message_id = $heap->{'files'}->{$file}->{'ack'}");
    $self->{trace}->{write}->((caller(0))[1..3]);
  }
}

## special for ecode Lynx only
## 
sub _update_lynx_billing {
  my $self   = shift;
  my $heap   = shift;
  my $ibex   = shift;
  my $file   = shift;

  my $ubs_obj = BillStatus->new($heap);

  my $site       = $heap->{'files'}->{$file}->{$ibex}->{'site'};   
  my $acctnum    = $heap->{'files'}->{$file}->{$ibex}->{'acctnum'};
  my $billtocode = $heap->{'files'}->{$file}->{$ibex}->{'siteconf'}->{'gotecode'}; 

  $ubs_obj->{'siteconfall'}->{$site} = $ubs_obj->{'siteconf'} = (
          $heap->{'files'}->{$file}->{$ibex}->{'siteconf'} ?
          $heap->{'files'}->{$file}->{$ibex}->{'siteconf'} : $heap->{siteconf}
  );

  if ($heap->{'files'}->{$file}->{'ack'} =~ /error/i ||             
      $heap->{'files'}->{$file}->{$ibex}->{'ack'} =~ /\|AE\|/i  ) {
    $heap->{'logger'}->add_info($heap->{'message_id'},ERROR_CODE.'_63');                                        
    $ubs_obj->update_billstatus($heap,'OTH',$ibex,$site,$billtocode,$acctnum);    
  } else {
      $ubs_obj->update_billstatus($heap,'PRO',$ibex,$site,$billtocode,$acctnum);
  }
}

## billing update of trx
## 
sub _update_trx_billing {
  my $self   = shift;
        my $dbh    = shift;
        my $ibex   = shift;
        my $losecs = shift;

  ## billing update of trx
  ## 
  foreach my $los (@{$losecs}) {
    eval {my $results = $dbh->exec_sql(
        "UPDATE trx ".
        "SET status = 'S' ".
        "WHERE ibex = '$ibex' ".
        "AND losecs = '$los'");
    };
    if ($@) {
      print STDERR (caller(0))[3]." - $@\r\n";
    }
  }
}

sub requeue {
  my $self  = shift;
        my $heap  = shift;
        my $ibex  = shift;
  my $queue = $heap->{'queuelist'}->{'queue'};
  $self->{trace} = $heap->{msgtrace};

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("Requeue patient");
    $self->{trace}->{add}->("Requeuing $queue\\$ibex patient");
  }
  unless(open(FO,">>$queue\\\\$ibex")) {
    print STDERR "[".errortime()."] ERROR: DBUpdated failed to open queue file $queue\\$ibex\n";
    return;
  }
  print FO " ";
  close FO;
  unless(-e "$queue\\\\$ibex") {
    print STDERR "[".errortime()."] ERROR: DBUpdated failed to re-queue ibex number $queue\\$ibex\n";
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{write}->((caller(0))[1..3]);
  }
}

## this routine will requeue all the
## ibex #'s for processing with next run
##
sub requeue_patients {
  my $self     = shift;
        my $heap     = shift;

  $self->{trace} = $heap->{msgtrace};

  my $path  = $heap->{paths};
  my $queue = $heap->{'queuelist'}->{'queue'};
  my $ackerror    = 0;
  my $routerqueue = $heap->{queuelist}->{sourcequeue};

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("Requeue patients");
  }

  for my $filename (keys %{$heap->{'files'}}) {
    for my $ibex (keys %{$heap->{'files'}->{$filename}}) {
      if ($heap->{'files'}->{$filename}->{ack} =~ /^${\ERROR_CODE}_72/i) {
        ## re-attempt delete of file
        ##
        if (-e "$routerqueue\\\\$filename") {
          unless(unlink("$routerqueue\\\\$filename")) {
            print STDERR "[".errortime()."] ERROR: Failed second attempt to delete file $filename\r\n";
          }
        }

        next;
      }

      if ( $heap->{'files'}->{$filename}->{ack} =~ /^${\ERROR_CODE}/i ||
           $heap->{'files'}->{$filename}->{ack} !~ /^(${\MESSAGE_CODE}_|${\MESSAGE_LIST}_)/i) {
        $ackerror = 1;
        delete $heap->{'files'}->{$filename};
      }

      if ($ackerror && $ibex !~ /ack/i) {
        if ($self->{trace}->{trace_on}) {
          $self->{trace}->{add}->("\tRequeueing patient ibex: $ibex");
        }

        $self->requeue($heap,$ibex);
        $ackerror = 0;
      }  
    }
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return;  
}

sub update_hie_tables {
  my $self = shift;
  my $heap = shift;

  ## Set tracing
  ##
  $self->{'trace'} = $heap->{'msgtrace'};
  $heap->{'dbh'}->set_trace($heap->{'msgtrace'});

  my $site     = $heap->{'msh_site'};
  my $personid = $heap->{'personid'};
  my $acctnum  = $heap->{'acctnum'};

  $self->{'dbh'}        = $heap->{'dbh'};
  $heap->{'rxn_object'} = RXNorm->new($heap->{'dbh'});

  ## Three tables to update
  ##
  ## hie_alg
  ## hie_meds

  ## Other is set just for receiving a new document
  ##
  my $amoflags    = { 'other' => 'O' };
  my $log_entries = {};

  ## CCD code translation table
  ## applies to allergies 
  ##
  $heap->{'ccd_code'} = {
                 'ACTIVE'     => 'A',
                 'ABORTED'    => 'B',
                 'CANCELLED'  => 'C',
                 'COMPLETED'  => 'D',
                 'HELD'       => 'H',
                 'NEW'        => 'N',
                 'INACTIVE',  => 'T',
                 'SUSPENDED'  => 'S',
  };

  for my $docid ( keys %{$heap->{'parser_results'}} ) {
    my $parser_results = $heap->{'parser_results'}->{$docid};

    ## do meds and alg first then others
    ##
    for my $section ( keys %{ $parser_results } ) {
      if ( $section =~ /(alerts|allergies|reactions)/i ) {
        if ( $self->_update_hie_alg( $heap, $parser_results->{$section}, $heap->{ 'current_allergies' } ) ) {
          $amoflags->{'alg'} = 'A';
        }

        if ( exists $heap->{'log_error'} && $heap->{'log_error'} ) {
          $log_entries->{'alg'} .= $docid . ' ( ' . $heap->{'log_error_message'} . ' ), ';
          delete $heap->{'log_error'};
          delete $heap->{'log_error_message'};
        }
      }

      if ( $section =~ /medications/i ) {
        if ( $self->_update_hie_meds( $heap, $parser_results->{$section}, $heap->{ 'current_medications' } ) ) {
          $amoflags->{'med'} = 'M';
        }
        if ( exists $heap->{'log_error'} && $heap->{'log_error'} ) {
          $log_entries->{'med'} .= $docid . ' ( ' . $heap->{'log_error_message'} . ' ), ';
          delete $heap->{'log_error'};
          delete $heap->{'log_error_message'};
        }
      }
    }

    if ( exists $heap->{'log_error'} && $heap->{'log_error'} ) {
      $log_entries->{'docs'} .= $docid.', ';
      delete $heap->{'log_error'};
      delete $heap->{'log_error_message'};
    }
  }

  ## Add Log entries to log viewer
  ##  
  for my $key (keys %{$log_entries}) {
    $log_entries->{$key} =~ s/\,\s+$//;
    $heap->{'logger'}->add_info( $heap->{'message_id'}, 'PE_111', "Failed to update hie_$key - [$log_entries->{$key}]" );
  }

  ## update ccd_confirmation column
  ##
  my $values = join'', sort values %{$amoflags};

  if ( $values =~ /\S/ ) {
    ## Is this patient on the tracking board?
    ##
    my $table = '';
    my $ibex  = '';
    eval { $ibex = $heap->{'dbh'}->exec_sql(
      "SELECT ibex FROM pat WHERE site = '$site' AND person = '$heap->{'personid'}'")->[0]->{'ibex'};
    };
    if ( $@ ) {
      print STDERR '['.corelib::errortime().']'.__PACKAGE__."::update_hie_tables() personid: $heap->{'personid'} - $@\r\n";
    }

    ## ccd_confirmation check
    ##
    my $where = ( $ibex =~ /\S/ ? "pat WHERE ibex = '$ibex'" : "adt WHERE acctnum = '$acctnum'" );

    my $ccd_confirmation;
    eval {
      $ccd_confirmation = $heap->{'dbh'}->exec_sql("SELECT ccd_confirmation FROM $where")->[0]->{'ccd_confirmation'};
    };

    ## Preserve current ccd confirmation values and append only
    ##
    for my $amo ( keys % { $amoflags } ) {
      if ( $ccd_confirmation =~ /$amoflags->{ $amo }/i ) {
         delete $amoflags->{ $amo };
         next;
      }
      $ccd_confirmation .= $amoflags->{ $amo };
    }

    if ( $ibex =~ /\S/ ) {
      eval { my $result = $heap->{'dbh'}->exec_sql( "UPDATE pat SET ccd_confirmation = '$ccd_confirmation' WHERE ibex = '$ibex'" ); };
      $table = 'PAT';
      # Add Audit Entry to Chart
      _add_audit_entry( $heap, $ibex );

    } else {
      eval { my $result = $heap->{'dbh'}->exec_sql( "UPDATE adt SET ccd_confirmation = '$ccd_confirmation' WHERE acctnum = '$acctnum' AND site = '$heap->{'msh_site'}'" ); };
      $table = 'ADT';
    }

    if ( $@ ) {
      print STDERR '['.corelib::errortime().']'.__PACKAGE__."::update_hie_tables() personid: $heap->{'personid'} - $@\r\n";
    }

    if ( $heap->{'dbh'}->Error() ) {
      $heap->{'logger'}->add_info( $heap->{'message_id'}, 'PE_111', "$table failed ccd_confirmation update $ccd_confirmation" );
    }
  }
}

# Method:  _update_hie_alg
# Purpose: Processes CCD allergies that have been parsed and mapped.
# Params:  0: POE heap
#          1: sections
#          2: name of section (alerts, allergies, reactions)
#          3: array ref, list of hash references where each reference is a entry from hie_alg table
# 
# Returns: boolean (success = 1, failure = 0)
#
sub _update_hie_alg {
  my ( $self, $heap, $list, $current_allergies ) = @_;

  # Log errors
  my @errors;
  my $error_message = 'Unable to process allergy entry #%02d - %s';
 
  my $index = 0;
  for my $section ( @{ $list } ) {
    $index++;

    # Create allergy and default actionstatus
    # to UNKNOWN
    my $allergy = TPED::Drug::Allergy->new(
      'actionstatus' => TPED::Drug::STATUS_CODES()->{ 'UNKNOWN' } );

    # Parse allergy
    $allergy->parse_hie($section);

    # If allergy is not valid, log error message
    # and advance to next allergy entry
    if ( ! $allergy->is_valid() ) {
      push @errors,
          sprintf( $error_message, $index, 'Not a valid allergy entry' );
      next;
    }

    # Create values hash to help
    # create SQL INSERT statement
    my $values = {

      # Patient Info
      'acctnum' => $heap->{ 'acctnum' },
      'person'  => $heap->{ 'personid' },
      'site'    => $heap->{ 'msh_site' },

      # Allergy Info
      'actionstatus'    => $allergy->actionstatus(),
      'alg_drug_id'     => $allergy->alg_drug_id(),
      'algtype'         => $allergy->algtype(),
      'cat'             => $allergy->cat(),
      'class'           => $allergy->class(),
      'comment'         => $allergy->comment(),
      'drug'            => $allergy->drug(),
      'entered_drug_id' => $allergy->entered_drug_id(),
      'entered_name'    => $allergy->entered_name(),
      'name'            => $allergy->name(),
      'ndc'             => $allergy->ndc(),
      'rxcui'           => $allergy->rxcui(),
      'severity'        => $allergy->severity(),
      'severity_desc'   => $allergy->severity_desc(),
      'source'          => $allergy->source(),
      'status'          => $allergy->status(),
      'statusdt'        => $allergy->statusdt(),
      'vendor'          => $allergy->vendor(),
      'vendor_oid'      => $allergy->vendor_oid(),
    };

    ## add reaction to entry, reaction currently goes into sensitive && sensitive_desc column
    if ( $allergy->reaction_code() =~ /\S/ ) {
      $values->{ 'sensitive' }      = $allergy->reaction_code();
      $values->{ 'sensitive_desc' } = $allergy->reaction_name();
    } else {
      $values->{ 'sensitive' }      = $allergy->reaction_name();
      $values->{ 'sensitive_desc' } = $allergy->reaction_name();
    }

    ## is the new entry a duplicate from previous entries
    ##
    if ( $self->_is_duplicate_entry( 'new_entry' => $values, 'current_entries' => $current_allergies ) ) {
      next; 
    }
 
    # Create and Execute Statement
    my $sql = $self->_create_sql_insert( $values, 'hie_alg' );
    eval { my $results = $heap->{ 'dbh' }->exec_sql( $sql ); };

    # Log error message
    if ($@) {
      push( @errors,
        sprintf( $error_message, $index, 'Database insert error.' ) );
      printf STDERR $error_message, $index, "Database insert error.\r\n";
      printf STDERR "[%s] %s::update_hie_alg() - personid: %s - %s\r\n",
          corelib::errortime(), __PACKAGE__, $heap->{ 'personid' }, $@;
    } else { 
        # if no insert error add current entry $values to $current_allergies list to avoid new entry duplicates from same document
        push ( @ { $current_allergies } , $values );
    }
  }

  # Combine error messages
  if (@errors) {
    $heap->{ 'log_error_message' } = join( ',', @errors );
  }

  # If errors occured, return failure
  return @errors ? FAILURE() : SUCCESS();
}

# Method:  _update_hie_meds
# Purpose: Processes CCD medications that have been parsed and mapped.
# Params:  0: POE heap
#          1: sections
#          2: name of section (medication)
#          3: array ref, list of hash references where each reference is a entry from hie_meds table
#
# Returns: boolean (success = 1, failure = 0)
#
sub _update_hie_meds {
  my ( $self, $heap, $list, $current_medications ) = @_;

  # Log errors
  my @errors;
  my $error_message = 'Unable to process medication entry #%02d - %s';

  my $index = 0;
  for my $section ( @{ $list } ) {
    $index++;

    # Create medication and default
    # actionstatus to UNKNOWN
    my $medication = TPED::Drug::Medication->new(
      'actionstatus' => TPED::Drug::STATUS_CODES()->{ 'UNKNOWN' } );

    # Parse medication
    $medication->parse_hie($section);

    # If medication is not valid, log error message
    # and advance to next allergy entry
    if ( ! $medication->is_valid() ) {
      push @errors,
          sprintf( $error_message, $index, 'Not a valid allergy entry' );
      next;
    }

    # Create values hash to help
    # create SQL INSERT statement
    my $values = {

      # Patient Info
      'acctnum' => $heap->{ 'acctnum' },
      'person'  => $heap->{ 'personid' },
      'site'    => $heap->{ 'msh_site' },

      # Medication Info
      'actionstatus'    => $medication->actionstatus(),
      'alg_drug_id'     => $medication->alg_drug_id(),
      'cat'             => $medication->cat(),
      'class'           => $medication->class(),
      'comment'         => $medication->comment(),
      'dose'            => $medication->dose(),
      'drug'            => $medication->drug(),
      'entered_drug_id' => $medication->entered_drug_id(),
      'entered_name'    => $medication->entered_name(),
      'form_id'         => $medication->form_id(),
      'name'            => $medication->name(),
      'ndc'             => $medication->ndc(),
      'route'           => $medication->route(),
      'rxcui'           => $medication->rxcui(),
      'sched'           => $medication->sched(),
      'source'          => $medication->source(),
      'status'          => $medication->status(),
      'statusdt'        => $medication->statusdt(),
      'strength'        => $medication->strength(),
      'unit'            => $medication->unit(),
      'vendor'          => $medication->vendor(),
      'vendor_oid'      => $medication->vendor_oid(),
    };

    ## is the new entry a duplicate from previous entries
    ##
    if ( $self->_is_duplicate_entry( 'new_entry' => $values, 'current_entries' => $current_medications ) ) {
      next; 
    } 

    # Create and Execute Statement
    my $sql = $self->_create_sql_insert( $values, 'hie_meds' );
    eval { my $results = $heap->{ 'dbh' }->exec_sql($sql); };

    # Log error message
    if ($@) {
      push( @errors,
        sprintf( $error_message, $index, 'Database insert error.' ) );
      printf STDERR $error_message, $index, "Database insert error.\r\n";
      printf STDERR "[%s] %s::update_hie_meds() - personid: %s - %s\r\n",
          corelib::errortime(), __PACKAGE__, $heap->{ 'personid' }, $@;
    } else { 
        # if no insert error add current entry $values to $current_medications list to avoid new entry duplicates from same document
        push ( @ { $current_medications } , $values );
    }
  }

  # Combine error messages
  if (@errors) {
    $heap->{ 'log_error_message' } = join( ',', @errors );
  }

  # If errors occured, return failure
  return @errors ? FAILURE() : SUCCESS();
}

# Method:  _create_sql_insert
# Purpose: Creates SQL insert statement using the keys and values
#          from hashref.  All values will be escaped using the
#          DBI::quote function
# Params:  0: hashref
#          1: table
# Returns: sql statement
sub _create_sql_insert {
  my ( $self, $original_hashref, $table ) = @_;
  my $hashref = { % { $original_hashref } };

  # Escape any sql values
  for ( values %{ $hashref } ) { $_ = $self->{ 'dbh' }->quote($_) }

  return sprintf(
    'INSERT INTO %s (%s) VALUES (%s)',
    $table,
    join( ',', keys %{ $hashref } ),
    join( ',', values %{ $hashref } )
  );
}

## _is_duplicate_entry - this function will receive one parameter hash with two key/value pairs where the first key/value
##                       is a single hash ref and the second is a list of hash refs.  The code will then determine if 
##                       the first key/hash values already exist in any of the second list hash ref key/values.
## parameters - 1 hash with 2 key/value pairs
##  1. new_entry       - hash ref
##  2. current_entries - array ref, list of hash refs, each hash ref is a current entry from hie table 
##
## return - boolean
##  1. SUCCESS - new_entry key/values already exists in current_entries list
##  2. FAILURE - new_entry key/values do NOT exist in current_entries list
##
sub _is_duplicate_entry {
  my ( $self, %args ) = @_;

  for my $current_entry_hash ( @ { $args{ 'current_entries' } } ) {
    my $match_flag = SUCCESS();
    for my $current_entry_key ( keys % { $current_entry_hash } ) { 
      if (  exists $args{ 'new_entry' }->{ $current_entry_key } ) {
        unless ( $current_entry_hash->{ $current_entry_key } eq $args{ 'new_entry' }->{ $current_entry_key } ) {
          $match_flag = FAILURE();
          last;
        }
      } else {
          $match_flag = FAILURE();
          ## trying to compare a hash key entry that does not exist in source
          printf STDERR "[%s] %s::_is_duplicate() - hash key: %s does not exist\r\n",
          corelib::errortime(), __PACKAGE__, $current_entry_key;
          last;
      }
    }
    ## if there is a match then stop checking
    if ( $match_flag ) {
      return SUCCESS();
    }
  }

  ## no match found
  return FAILURE();
}

1;
