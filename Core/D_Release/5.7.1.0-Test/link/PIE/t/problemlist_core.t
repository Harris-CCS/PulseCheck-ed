use strict;
use POESIM;
use TPED::DB;
use Data::Dumper;
use Test::More 'no_plan';

my $dbh   = TPED::DB->new();
my $class = 'problemlist_core';
use_ok( $class );

my ($site,$instance,$type,$path) = (1,1,'inbound','problemlist');

my $test_message_id = 100;
my $mock_log_handle = my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my %test_values = _get_test_args( 'dbh' => $dbh );

ok( _clear_patient_problems( %test_values, 'dbh' => $dbh ), "Clear test patient problem entries" );

my $raw_msg = _get_raw_msg( %test_values );
my $heap    = $kernel->create_heap( $raw_msg, $path, $site, $instance, $type);

my $pl_object = $class->new($paths);
ok( ref $pl_object eq $class, "Created $class object" );

my %args = (
  'option_message_event' => $heap->{ 'options' }->{ 'messageeventtypes' }->{ 'val' },
  'map_message_event'    => $heap->{ 'message'}->{ 'mapped' }->{ 'message' }->{ 'event' },
  'message_id'           => $test_message_id,
  'log_handle'           => $mock_log_handle,
);
ok( $pl_object->_validate_message( %args ), "_validate_message() correct value"); 

$args{ 'map_message_event' } = 'PCX';
ok( ! $pl_object->_validate_message( %args ), "_validate_message() Invalid type check"); 

my %args = (
  'message_event' => $heap->{ 'options' }->{ 'messageeventtypes' }->{ 'val' },
  'message_type'  => $heap->{ 'message'}->{ 'mapped' }->{ 'message' }->{ 'event' },
  'config_path'   => $heap->{ 'path' },
  'message_id'    => $test_message_id,
  'log_handle'    => $mock_log_handle,
  'patient'       => $heap->{ 'message'}->{ 'mapped' }->{ 'patient' }
);

$pl_object->_add_logger_title_info( %args );
ok( ref $kernel->get_update_hl7() eq ref {}, "_add_logger_title_info() update_hl7() method called");


my $parsed_map_values = $pl_object->_get_problem_and_comment_mapping_values( 
                                                                        'config_path' => $heap->{ 'path' },
                                                                        'map_rules'   => $heap->{ 'map rules' }
                                                                      );

ok( $parsed_map_values->{ 'comment_field' } eq 3, "_get_problem_and_comment_mapping_values() comment_field " );
ok( $parsed_map_values->{ 'comment_segment_name' } eq 'NTE', "_get_problem_and_comment_mapping_values() comment segment name" );
ok( $parsed_map_values->{ 'problem_segment_name' } eq 'PRB', "_get_problem_and_comment_mapping_values() problem segment name" );

my $mapped_fields = $heap->{ 'message'}->{ 'mapped' };
my $comments_updated = $pl_object->_update_problem_comments( 
                                                        'subcomponent_delimiter' => $heap->{ 'message' }->{ 'delimiters' }->{ 'subcomponent' },
                                                        'problem_segment_name'   => $parsed_map_values->{ 'problem_segment_name' }, 
                                                        'comment_segment_name'   => $parsed_map_values->{ 'comment_segment_name' }, 
                                                        'comment_subcomponent'   => $parsed_map_values->{ 'comment_subcomponent' },
                                                        'component_delimiter'    => $heap->{ 'message' }->{ 'delimiters' }->{ 'component' },
                                                        'comment_component'      => $parsed_map_values->{ 'comment_component' },
                                                        'problem_map_list'       => $mapped_fields->{ 'problem' },
                                                        'field_delimiter'        => $heap->{ 'message' }->{ 'delimiters' }->{ 'field' },
                                                        'comment_field'          => $parsed_map_values->{ 'comment_field' },
                                                        'hl7_message'            => $heap->{ 'message' }->{ 'raw' }
                                                       );

ok( $mapped_fields->{ 'problem' }->[0]->{ 'comment' } eq 'prb1 comment, comment 2', "_update_problem_comments() problem 1 comment mapping updated" );
ok( $mapped_fields->{ 'problem' }->[1]->{ 'comment' } eq 'prb2 comment, comment 1, comment 2, comment 3', "_update_problem_comments() problem 2 comment mapping updated" );

$mapped_fields->{ 'problem' } = $pl_object->_order_problem_entries( 'message_map'  => $mapped_fields );
ok( $mapped_fields->{ 'problem' }->[0]->{ 'actioncode' } eq 'AD', "_order_problem_entries() ADD (AD) is first" );
ok( $mapped_fields->{ 'problem' }->[1]->{ 'actioncode' } eq 'UP', "_order_problem_entries() UPDATE (UP) is second after" );
ok( $mapped_fields->{ 'problem' }->[2]->{ 'actioncode' } eq 'DE', "_order_problem_entries() DELETE (DE) is last" );

ok( $pl_object->_process_problem_list(
                               'account_number' => $test_values{ 'acctnum' },
                               'message_id'     => $test_message_id,
                               'log_handle'     => $mock_log_handle,
                               'mapping'        => $mapped_fields,
                               'options'        => $heap->{ 'options' },
                               'site'           => $test_values{ 'site' },
                               'dbh'            => $dbh
                              ), "_process_problem_list() add, update and delete" );


ok( $pl_object->_get_patient_ibex(
                                   'account_number' => $test_values{ 'acctnum' },
                                   'site' => $test_values{ 'site' },
                                   'dbh' => $dbh ), "_get_patient_ibex() returned patient ibex value" );

sub _clear_patient_problems {
  my ( %args ) = @_;

  my @delete_list = (
    'DELETE FROM problem_episode WHERE ibex = ' . "'" . $args{ 'ibex' } . "'",
    'DELETE FROM interface_problem_episode WHERE account_number = ' . "'" . $args{ 'acctnum' } . "'", 
    'DELETE FROM problem_episode_history WHERE ibex = ' . "'" . $args{ 'ibex' } . "'"
  );

  eval{
    for my $sql ( @delete_list ) {
      $args{ 'dbh' }->exec_sql( $sql );
    } 
  };
  if ( $@ ) {
    diag( "Failed problem table reset for $args{ 'acctnum' } $@" );
    return 0;
  }
  return 1;
}

sub _get_test_args {
  my ( %args ) = @_;
  my $values = $args{'dbh'}->exec_sql( "SELECT TOP 1 ibex,acctnum,site,fname,lname,medrec FROM pat WHERE ibex > '' AND acctnum > '' AND site > '' ", 'ibex')->[0];
  return % { $values };
}

sub _get_raw_msg {
  my ( %args ) = @_;

  my $msg = "MSH|^~\&|TEST3|site_one|ED|site_one|20120322162606||PPR^PC1|20120322161121|D|2.5|||||" . "\x0D";
  $msg .= "PID|1|int1|$args{ 'medrec' }||$args{ 'lname' }^$args{ 'fname' }^|||M|||^^^^||||E|||$args{ 'acctnum' }|" . "\x0D";
  $msg .= "PRB|UP|20120322161012|789.00^ABDOMINAL PAIN, UNSPECIFIED SITE^ICD9|df89fbd4-6e86-4a50-a7a4-60179b8f804e|||||20120202|||||C^Chronic^||20120110|prb1 comment||||||||||| " . "\x0D";
  $msg .= "NTE|1|||||||" . "\x0D";
  $msg .= "NTE|1||comment 2|||||" . "\x0D";
  $msg .= "PRB|AD|20120322161003|338.3^Neoplasm related pain (acute) (chronic)^ICD9|67941d6a-3a83-488e-a3ad-fda11e358018|||||20120218|||||ACTV^Active^||20120129|prb2 comment|||||||||||" . "\x0D";
  $msg .= "NTE|1||comment 1|||||" . "\x0D";
  $msg .= "NTE|1||comment 2|||||" . "\x0D";
  $msg .= "NTE|1||comment 3|||||" . "\x0D";
  $msg .= "PRB|DE|20120322161022|789.00^ABDOMINAL PAIN, UNSPECIFIED SITE^ICD9|df89fbd4-6e86-4a50-a7a4-60179b8f804e|||||20120202|||||C^Chronic^||20120110|prb1 comment||||||||||| " . "\x0D";

  return $msg;
}

