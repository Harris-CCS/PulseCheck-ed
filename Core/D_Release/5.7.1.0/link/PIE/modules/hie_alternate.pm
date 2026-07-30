## HIE Alternate Core Module for third party engines
## uses Perl/.NET IOS adapter
##

package hie_alternate;

use strict;
use POE;
use corelib;
use TPED::DB;
use File::Path;
use libcore02;
use XML::XPATH;
use XML::Simple;
use IOS::Adapter;
use IOS::Patient;
use Scalar::Util qw(blessed);
use Win32::TieRegistry;
use outbound::CCDBuilder;
use outbound::TN_CDABuilder;

## global package variables
##
my $singleton         = '';
my $extension         = {};
my $logger_entries    = [];
my $title_message_id  = '';
my $xml_simple_object = '';

use constant {
  'ON'      => 1,
  'OFF'     => 0,
  'FAIL'    => 0,
  'OTHER'   => 'O',
  'SUCCESS' => 1,
  'HIE_ALG_TABLE'  => 'hie_alg',
  'HIE_MEDS_TABLE' => 'hie_meds',
  'DAY_IN_SECONDS' => 86400,

  ## columns used to match duplicate allergy entries
  'HIE_ALG_COLUMNS'  => [
                         'acctnum',
                         'comment',
                         'entered_drug_id',
                         'entered_name',
                         'person',
                         'sensitive',
                         'sensitive_desc',
                         'severity',
                         'site',
                         'source',
                         'vendor_oid',
                        ],

  ## columns used to match duplicate medication entries
  'HIE_MEDS_COLUMNS' => [
                         'acctnum',
                         'comment',
                         'dose',
                         'entered_drug_id',
                         'entered_name',
                         'route',
                         'site',
                         'person',
                         'sched',
                         'unit',
                         'vendor_oid',
                        ],
}; 

sub new {
  my $class = shift;
  my $heap  = @_[HEAP];

  unless ( ref $singleton eq 'hie_alternate' ) {
    $singleton  = {};
    bless( $singleton, $class );
  }

  return $singleton->_init( 'heap' => $heap );
}

## Intialize global package variables and tracing object properties
## 
## parameters 2
##   1. object
##   2. args ( hash 1 key/value pair )
##     a. heap / POE session heap
##
## returns object
##
sub _init {
  my ( $self, %args ) = @_;

  my $heap = $args{'heap'};

  ## Only needs to be set once globally
  ##
  unless ( ref $xml_simple_object eq 'XML::Simple' ) {
    $xml_simple_object = $self->_set_xml_simple();
    unless ( defined $xml_simple_object ) {
       die '['.corelib::errortime().'] '.__PACKAGE__."::_init() XML::Simple failed $@";
    }
  }

  ## Set tracing off object
  ##
  $self->{'trace'}        = $heap->{'msgtrace'};
  $self->{'trace_object'} = $heap->{'trace_object'};
  $title_message_id = $heap->{'outbound_title'};

  ## Tracing is set at this level due to the event loop
  ##
  if ( $self->{'trace'}->{'trace_on'} ) {
    $self->{'trace'}->{'write'}->((caller(0))[1..3]);
    $self->{'trace_object'}->reset_trace();
    $self->{'message id'} = $heap->{'message id'} = $heap->{'outbound_title'};

    if ( ! $self->{'trace_object'}->set_tracefile( $heap ) ) {
      $self->{'trace'}->{'trace_on'} = OFF;
      print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_init() Unable to set tracefile for $heap->{message_id}\r\n";
    } else { 
        $self->{'trace'}->{'trace_on'} = ON;
        $heap->{'logger'}->{'msgtrace'}->{'trace_on'} = ON;
        $self->{'trace'}->{'add'}->("** START OUTBOUND MESSAGE TRACE **");
      }
  } else {
      $self->{'trace'}->{'trace_on'} = 0;
    }

  return $self;
}

## Main method called by POE all values stored in $heap hash ref
##
sub process_message {
  my $self  = shift;

  my ( $kernel, $heap, $alias ) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));

  my $options = $heap->{'options'};

  ## POE heap settings global to both retrieve and update
  ##
  $heap->{'product_id'} = $options->{'productid'}->{'val'} || 'EDPC';

  ## Clear error array
  ##
  @{$logger_entries} = ();

  ## processing retrieve, patient tracking board updates
  ##
  if ( $options->{'interfacetype'}->{'val'} =~ /^r/i ) {
    ## Patient HIE Document retrieve 
    ##
    my $patient_trigger = shift( @{ $heap->{'queuefiles'} } );
    my ($site,$acctnum,$medrec,$patfirstname,$patlastname,$personid) = split/\___/,$patient_trigger,6;

    ## Must have personid, acctnum, site to create file
    ##
    unless( $self->_check_trigger_values( 
      'site'     => $site,
      'acctnum'  => $acctnum,
      'personid' => $personid,
      'trigger'  => $patient_trigger ) ) {
        $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );
        
        # Delete trigger file to prevent further processing
        if ( exists $heap->{'paths'}->{'hieadtqueue'} && -d $heap->{'paths'}->{'hieadtqueue'} ) {
          $patient_trigger =  $heap->{'paths'}->{'hieadtqueue'} . "\\" . $patient_trigger; 
          my $message = sprintf("[%s] %s::process_message() Deleting queue file %s.  Missing required fields.\r\n",
            corelib::errortime(), __PACKAGE__, $patient_trigger);
          print STDERR $message;
          if (! unlink( $patient_trigger ) ) {
            print STDERR "[" . corelib::errortime() . "] Unable to delete queue file: $!\r\n";
          }
        }
        return;
    }

    ## Setup unique $heap key/values
    ##
    $heap->{'personid'}      = $personid;
    $heap->{'msh_site'}      = $site;
    $heap->{'acctnum'}       = $acctnum;
    $heap->{'medrec'}        = $medrec;
    $heap->{'directory'}     = $heap->{'paths'}->{'link'}.${IBEX::DIR}.$heap->{'path'}.${IBEX::DIR}.$site.${IBEX::DIR}.$personid.${IBEX::DIR}.$acctnum.${IBEX::DIR};
    $heap->{'full_personid'} = $self->_format_person_id( 'options' => $options, 'person' => $personid, 'site' => $site );
    $heap->{'convertto'}     = corelib::drug_db( $site );

    $heap->{'patient_info'}       = $self->_get_patient_info( 'dbh' => $heap->{'dbh'}, 'acctnum' => $acctnum );
    $heap->{'patient_trigger'}    = $heap->{paths}->{'hieadtqueue'}."\\\\".$patient_trigger;
    $heap->{'logger'}->{'siteid'} = $heap->{'msh_site'};

    ## Get Documents from HIE repository
    ##
    my $results = $self->_get_documents( 
      'id'             => $heap->{'full_personid'},
      'gender'         => $heap->{'patient_info'}->{'gender'},
      'lastname'       => $heap->{'patient_info'}->{'lname'},
      'firstname'      => $heap->{'patient_info'}->{'fname'},
      'productid'      => $heap->{'product_id'},
      'dateofbirth'    => $heap->{'patient_info'}->{'dob'},
      'engineendpoint' => $options->{'engineendpoint'}->{'val'} );

    ## If no results are returned for patient from IOS::Adapter query
    ## go to next patient to process or reset session scedule run
    ##
    if ( ! defined $results || ! scalar( @{$results} ) ) {
      ## delete triggers 
      ##
      if ( -e $heap->{'patient_trigger'} ) {
        corelib::remove_file( $heap->{'patient_trigger'} );
      }

      if ( $self->{'trace'}->{'trace_on'} ) {
        $self->{'trace'}->{'add'}->("personid: $heap->{'personid'} - No documents returned");
        $self->{'trace'}->{'write'}->((caller(0))[1..3]);
        print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message() personID: $heap->{'personid'} - No documents returned\r\n";
      }

      $self->_add_logging( 
        'message_id'     => $title_message_id,
        'logger_handle'  => $heap->{'logger'},
        'logger_entries' => $logger_entries );

      $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );

      return;
    }

    ## Add touchpoint logviewer entries
    ##
    my %other_data = (
      'patient_fname'   => $heap->{'patient_info'}->{'fname'},
      'patient_lname'   => $heap->{'patient_info'}->{'lname'},
      'patient_medrec'  => $heap->{'patient_info'}->{'medrec'},
      'patient_acctnum' => $heap->{'patient_info'}->{'acctnum'},
      'message_type'    => uc($heap->{'path'}).' Retrieve'
    );

    ## Counters for logging entries
    ##
    my ( $docs_processed, $docids );

    ## Counter for all documents retrieved
    ##
    $heap->{'docctr'} = 0;

    ## Array of hash refs for each valid file
    ##
    my $valid_results = [];

    if ( defined $results ) {
      while( my $document = shift(@{$results}) ) {
        eval {
          next unless ( $document->isa('IOS::Document') );

          $heap->{'docctr'}++;

          my $document_id = $document->get('ID');

          $docids .= $document_id.', ' unless ($docids =~ /$document_id/i);

          if ( $document->get('MimeType') !~ /text\/xml/i ) {
            unless ( $self->_write_alternate_file( 
              'site'      => $heap->{'msh_site'},
              'acctnum'   => $heap->{'acctnum'},
              'personid'  => $heap->{'personid'},
              'document'  => $document,
              'link_path' => $heap->{'paths'}->{'link'} ) ) {
                print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message() personID: $heap->{'personid'} - Could not create alternate file\r\n";
            }

            unless ( $self->_update_ccd_confirmation_flag(
              'dbh'     => $heap->{'dbh'},
              'table'   => $heap->{'patient_info'}->{'patient_table'},
              'acctnum' => $heap->{'acctnum'} ) ) {
                $heap->{'logger'}->add_info( $heap->{'message_id'},'PE_111',"$heap->{'patient_info'}->{'patient_table'} failed ccd_confirmation update" );
            }
            push( @{ $logger_entries }, {
              'docid'    => $document_id,
              'error'    => 'Alternate document type',
              'mimetype' => $document->get('MimeType'),
              'personid' => $heap->{'personid'} } );

            next;
          }

          ## Check bad XML content
          ##
          unless ( $self->_check_xml( 'xml_simple' => $xml_simple_object, 'xml' => $document->{'Content'} ) ) {
            push( @{ $logger_entries }, {
              'docid'    => $document_id,
              'error'    => 'Failed XML parsing',
              'mimetype' => $document->get('MimeType'),
              'personid' => $heap->{'personid'} } );

              next;
          }

          ## Is this a CCR document, if so write it to the patients document directory
          ##
          if ( $self->_check_ccr_format( 'xml' => $document->get( 'Content' ) ) ) {
            if ( $self->_write_alternate_file (
              'site'      => $heap->{'msh_site'},
              'acctnum'   => $heap->{'acctnum'},
              'personid'  => $heap->{'personid'},
              'document'  => $document,
              'link_path' => $heap->{'paths'}->{'link'} ) ) {
                ## add log viewer entry for CCR docuemtn
                ##
                push( @{ $logger_entries }, {
                  'msgtype'  => 'PM_59',
                  'docid'    => $document_id,
                  'error'    => 'CCR document stored' } );

                ## Update ccd_confirmation flag for other
                ##
                 unless ( $self->_update_ccd_confirmation_flag(
                   'dbh'     => $heap->{'dbh'},
                   'table'   => $heap->{'patient_info'}->{'patient_table'},
                   'acctnum' => $heap->{'acctnum'} ) ) {
                     $heap->{'logger'}->add_info( $heap->{'message_id'},'PE_111',"$heap->{'patient_info'}->{'patient_table'} failed ccd_confirmation update for CCR document" );
                 }
            } else {
                print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message() personID: $heap->{'personid'} - Could not create ccr patient document\r\n";
              }

            ## do not add this document to be processed
            ##
            next;
          }

          ## confidentiality code restrictions option "ccrestrictions"
          ##
          if ( $options->{'ccrestrictions'}->{'val'} =~ /\S/ ) {
            unless ( $self->_check_ccd_restrictions ( 
              'xml_content'     => $document->get('Content'),
              'ccd_restriction' => $options->{'ccrestrictions'}->{'val'} ) ) {
              push( @{ $logger_entries }, {
                'docid'    => $document_id,
                'error'    => 'Document restricted by confidentiality code',
                'msgtype'  => 'PM_60',
                'mimetype' => $document->get('MimeType'),
                'personid' => $heap->{'personid'} } );

              unless ( $self->_write_restricted_file(
                'docid'     => $document->get('ID'),
                'site'      => $heap->{'msh_site'},
                'acctnum'   => $heap->{'acctnum'},
                'personid'  => $heap->{'personid'},
                'link_path' => $heap->{'paths'}->{'link'} ) ) {
                  print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message() personID: $heap->{'personid'} - Could not create confidentiality restricted file\r\n";
              }

              next;
            }
          }

          ## Increment documents processed counter
          ##
          $docs_processed++;
          
          if ( -e $heap->{'patient_trigger'} ) {
            corelib::remove_file( $heap->{'patient_trigger'} );
          }
          
          if ( $self->{'trace'}->{'trace_on'} ) {
            $self->{'trace'}->{'add'}->("personid: $heap->{'full_personid'} doctime: $document->get('EffectiveTime'} docid: $document->get('ID') productID: $heap->{ 'product_id' }");
          }

          ## Transfer $document object values to hash ref push onto array
          ##
          push( @{$valid_results}, {
            'docid'    => $document->get('ID'),
            'content'  => $document->get('Content'),
            'mimetype' => $document->get('MimeType') } );

       }; ## End eval

       if ( $@ ) {
         my $error_code    = 'Unknown';
         my $error_message = $@;

         if ( blessed( $@ ) && $@->isa('IOS::Exception') ) {
           $error_code    = $@->error_code;
           $error_message = $@->error_message;
         }

         print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message() -- personID: $heap->{'personid'} -- Document process error returned code: $error_code message: $error_message\r\n";
         push( @{ $logger_entries }, { 'personid' => $heap->{'personid'}, 'error' => 'Code:'.$error_code.' Error:'. $error_message } );
         next;
       }
     } ## End while loop
    } else {
        if ( -e $heap->{'patient_trigger'} ) {
          corelib::remove_file( $heap->{'patient_trigger'} );
        }
      }

    $docids =~ s/\,\s$//;

    ## create logging entry set new message id
    ##
    $heap->{'message id'} = $heap->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});

    if ($docids) {
      $heap->{'document_results'}->{ $heap->{'personid'} } = $valid_results;

      ## create an array of hash refs off the heap for all current allergies
      $heap->{ 'current_allergies' } = $self->_get_hie_entries (
                                                                 'personid'   => $personid,
                                                                 'acctnum'    => $acctnum,
                                                                 'columns'    => HIE_ALG_COLUMNS(),
                                                                 'table'      => HIE_ALG_TABLE(),
                                                                 'dbh'        => $heap->{ 'dbh' }
                                                               );

      ## create an array of hash refs off the heap for all current medications
      $heap->{ 'current_medications' } = $self->_get_hie_entries (
                                                                   'personid'   => $personid,
                                                                   'acctnum'    => $acctnum,
                                                                   'columns'    => HIE_MEDS_COLUMNS(),
                                                                   'table'      => HIE_MEDS_TABLE(),
                                                                   'dbh'        => $heap->{ 'dbh' }
                                                                 );

      if ( $self->{'trace'}->{'trace_on'} ) {
        $heap->{'logger'}->add_info( $heap->{'message_id'},'PM_60',"Repository Document Ids: [ $docids ] " );
        $self->{'trace'}->{'write'}->((caller(0))[1..3]);
        $self->_rename_trace_file( 'heap' => $heap );
      }

      $heap->{'logger'}->update_hl7( $heap->{'message_id'}, $heap->{'path'}, \%other_data );
      $heap->{'logger'}->add_info($heap->{'message_id'},'PM_54',"$personid Total Documents Retrieved: $heap->{'docctr'} -- Total Documents Processed: $docs_processed");
      $kernel->post($alias,'transform outbound');
    } else {
      if ( $self->{'trace'}->{'trace_on'} ) {
        $self->{'trace'}->{'add'}->("full personid: $heap->{'full_personid'}");
        $self->_rename_trace_file( 'heap' => $heap );
      }

      $heap->{'logger'}->update_hl7( $heap->{'message_id'}, $heap->{'path'}, \%other_data );
      $heap->{'logger'}->add_info( $heap->{'message_id'},'PM_60',"NO Documents Found For personID: $personid" );

      if ( -e $heap->{'patient_trigger'} ) {
        corelib::remove_file( $heap->{'patient_trigger'} );
      }

      ## set POE session schedule or core process event
      ##
      $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );

      if ( $self->{'trace'}->{'trace_on'} ) {
        $self->{'trace'}->{'write'}->((caller(0))[1..3]);
      }
    }

    ## Error logging for patient document request errors
    ##
    $self->_add_logging( 
      'message_id'     => $heap->{'message_id'},
      'logger_handle'  => $heap->{'logger'},
      'logger_entries' => $logger_entries );

    return;
  }

  ## HIE Update post CCD to repository
  ##
  if ( $options->{'interfacetype'}->{'val'} =~ /^u/i ) {
    ## Update HIE Interface Section
    ##
    ## Queuefiles is different for update the
    ## array is of hash refs like this {site#, ibex#}
    ##
    ( $heap->{'msh_site'}, my $patient_ibex ) = each( %{ shift( @{ $heap->{'queuefiles'} } ) } );

    $heap->{'patient_info'} = $self->_get_patient_info( 'dbh' => $heap->{'dbh'}, 'ibex' => $patient_ibex );

    ## checks for patient personid, fname, lname, dob, gender, acctnum
    ##
    unless ( $self->_check_patient_info( 'ibex' => $patient_ibex, 'patient_info' => $heap->{'patient_info'} ) ) {
      $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );
      return;
    }

    ## Set POE session heap key/values
    ##
    my $queuefile                 = "$heap->{queuelist}->{queue}\\\\$heap->{'msh_site'}\\\\$patient_ibex";
    $heap->{'personid'}           = $heap->{'patient_info'}->{'person'};
    $heap->{'full_personid'}      = $self->_format_person_id( 'options' => $options, 'person' => $heap->{'personid'}, 'site' => $heap->{'msh_site'} );
    $heap->{'ibex_queue_file'}    = $queuefile;
    $heap->{'logger'}->{'siteid'} = $heap->{'msh_site'};

    ## Keep patients ibex file for 3 days of time then purge
    ##
    my $days_to_keep_ibex = ( $options->{'ibexdel'}->{'val'} =~ /\d+/ ? $options->{'ibexdel'}->{'val'} : 3 );

    unless( ( time() - ( stat("$queuefile"))[9] ) < ( $days_to_keep_ibex * DAY_IN_SECONDS ) ) {
      my $error = "Unable to process person: $heap->{'patient_info'}->{'person'} - medrec: $heap->{'patient_info'}->{'medrec'} - acctnum: $heap->{'patient_info'}->{'acctnum'} queue file was older than $days_to_keep_ibex day(s)";
      print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_message -- personid: $heap->{'personid'} -- $error\r\n";
      corelib::remove_file( $queuefile );
      $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );

      return;
    }
  
    ## TouchPoint log viewer patient entry settings
    ##
    my %other_data = (
      'patient_fname'   => $heap->{'patient_info'}->{'fname'},
      'patient_lname'   => $heap->{'patient_info'}->{'lname'},
      'patient_medrec'  => $heap->{'patient_info'}->{'medrec'},
      'patient_acctnum' => $heap->{'patient_info'}->{'acctnum'},
      'message_type'    => uc($heap->{'path'}).' Update'
    );

    $heap->{'message id'} = $heap->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});
    $heap->{'logger'}->update_hl7( $heap->{'message_id'}, $heap->{'path'}, \%other_data );

    if ( $self->{'trace'}->{'trace_on'} ) {
      $self->{'trace'}->{'add'}->("personid: $heap->{'full_personid'} productID: $heap->{ 'product_id' }");
      $self->{'trace'}->{'write'}->((caller(0))[1..3]);
      $self->_rename_trace_file( 'heap' => $heap );
    }

    ## Get patients CCD/CDA xml content from CCDBuilder
    ##
    $heap->{'xml_content'} = $self->_get_patient_ccd( 
      'dbh'     => $heap->{'dbh'},
      'ibex'    => $patient_ibex,
      'paths'   => $heap->{'paths'},
      'options' => $options ); 

    unless( defined $heap->{'xml_content'} ) {
      ## CCDBuilder returned empty results
      ##
      $heap->{'logger'}->add_info( $heap->{'message_id'},'PM_60',"NO CCD/CDA Content for Person: $heap->{'patient_info'}->{'person'} removed from queue" );

      ## Remove queue file
      ##
      corelib::remove_file( $queuefile );

      $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );

      return;
    }

    $heap->{'logger'}->update_hl7( $heap->{'message_id'}, $heap->{'path'}, {'raw_message' => $heap->{'xml_content'}} );

    if ( $self->{'trace'}->{'trace_on'} ) {
      $self->{'trace'}->{'add'}->("personid: $heap->{'full_personid'} productID: $heap->{ 'product_id' }");
      $self->{'trace'}->{'add'}->("yielding to transform");
      $self->{'trace'}->{'write'}->((caller(0))[1..3]);
    }

    $kernel->post( $alias, 'transform outbound' );

    return;
  }

  $self->_set_event( 'patients' => $heap->{'queuefiles'}, 'alias' => $alias, 'kernel' => $kernel );
}

## _get_hie_entries - retrieve a list of hash refs from table source and return array reference
##
## params - 1 hash
##  1. acctnum  - patient account number
##  2. personid - patient personid 
##  3. table    -  SQL table being used i.e. hie_alg or hie_meds  
##  4. columns  -  columns being selected  
##  5. dbh      -  TPED::DB instance
##
## returns array ref
##
sub _get_hie_entries {
  my ( $self, %args ) = @_;

  my $return_array = [];

  eval {
    my $sql_query = 'SELECT ' . join( ',' , @ { +$args{ 'columns' } } ) . " FROM $args{ 'table' } WHERE acctnum = '$args{ 'acctnum' }' AND person = '$args{ 'personid' }'" ;
    $return_array = $args{'dbh'}->exec_sql( $sql_query );
  };

  if ( $@ ) {
    printf STDERR "[ %d ] %s", corelib::errortime(), __PACKAGE__ . "::_get_hie_allergies_medications() - acctnum: $args{'acctnum'} $@\r\n";
  }

  return $return_array;
}

## This method  will build the CCD document for posting
##
## parameters 2 
##   1. object
##   2. args ( hash 4 key/value pairs )
##     a. dbh     / TPED::DB database handle
##     b. ibex    / patients ibex #
##     c. paths   / hash ref of directory names and paths
##     d. options / hash ref of interface options
##
## returns 
##   1. success / CCD/CDA xml content 
##   2. fail    / undef
##
sub _get_patient_ccd {
  my ( $self, %args ) = @_;

  ## CCDBuilder | TN_CDABuilder arguments
  ##
  my $ccd_args = {
    'dbh'                              => $args{'dbh'},
    'options'                          => $args{'options'},
    'confidentiality_oid_code'         => $args{'options'}->{'confidentialitycode'}->{'val'},
    'confidentiality_code_system_name' => $args{'options'}->{'confidentialityname'}->{'val'}
  };

  ## Gets xml content from ccd/tn_cda builder 
  ##
  my $ccd_object = ( exists $args{'options'}->{'doctypes'} && 
       $args{'options'}->{'doctypes'}->{'val'} =~ /CDA/i    ?
       TN_CDABuilder->new($ccd_args) : CCDBuilder->new($ccd_args) );
  
  my $raw_xml     = $ccd_object->process_ccd( { 'paths' => $args{'paths'} }, $args{'ibex'} );
  my $xml_content = $self->_strip_xml_chars( 'xml' => $raw_xml ); 

  if ( $self->{'trace'}->{'trace_on'} ) {
    $self->{'trace'}->{'add'}->("## PNR CCD/CDA CONTENT ##\n");
    $self->{'trace'}->{'add'}->("$xml_content\n");
    $self->{'trace'}->{'write'}->((caller(0))[1..3]);
  }

  return ( defined $xml_content ? $xml_content : undef );
}

## Get patient information from ADT, PAT or HST table
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pair )
##     a. dbh / TPED::DB object 
##     b. ( ibex or acctnum ) / (ibex# or acctnum#) 
##      - can be either ibex or acctnum key/value
##          *acctnum is for hie retrieve
##          *ibex is for posting hie update
## returns
##  failure - undef
##  success - hash ref of patient info
##
sub _get_patient_info {
  my ( $self, %args ) = @_;

  ## Setup SQL where condition
  ##
  my $where = ( exists $args{'ibex'} ? 
                "WHERE ibex    = '$args{'ibex'}'" : 
                "WHERE acctnum = '$args{'acctnum'}'" );

  my $patinfo    = {};
  my $patient_in = 'ER';
  
  ## Query ADT table if no IBEX number is provided
  ##
  unless( exists $args{'ibex'} ) {
    eval {$patinfo = $args{'dbh'}->exec_sql(
      "SELECT person,first AS fname, init AS mname, last AS lname, dob, gender, acctnum, medrec, withdraw ".
      "FROM adt $where",'ibex')->[0];
    };
    $patinfo->{'patient_table'} = 'adt' if ( $patinfo->{'acctnum'} =~ /\S/ );
  }

  ## No acctnum from query try the pat table
  ##
  if( keys %{ $patinfo } == 0 ) {
    eval {$patinfo = $args{'dbh'}->exec_sql(
      "SELECT person,fname,mname,lname,dob,gender,acctnum,medrec,ibex,withdraw ".
      "FROM pat $where",'ibex')->[0];
    };
    $patinfo->{'patient_table'} = 'pat' if ( $patinfo->{'acctnum'} =~ /\S/ );
  }

  ## If no pat table data select from history
  ##
  if( keys %{ $patinfo } == 0 ) {
    $patient_in = 'ARCHIVE';
    eval {$patinfo = $args{'dbh'}->exec_sql(
      "SELECT person,fname,mname,lname,dob,gender,acctnum,medrec,ibex,withdraw ".
      "FROM hst $where",'ibex')->[0];
    };
  }

  if ( $@ ) {
    $patient_in = '';
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_get_patient_info() -- acctnum: $args{'acctnum'} ibex: $args{'ibex'} No patient data returned $@\r\n";
  } else {
      $patinfo->{'patient_disposition'} = $patient_in;
    }

  return $patinfo;
}

## This will validate patient information needed for CCD build
## This is used by the HIE Update only
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pair )
##     a. ibex         / patients ibex# 
##     b. patient_info / hash ref ( keys below 10 max )
##       1. person
##       2. fname
##       3. mname
##       4. lname
##       5. dob
##       6. gender
##       7. acctnum
##       8. medrec
##       9. ibex ( optional if ADT table query )
##       10. withdraw
##
## returns boolean
##   1. success - 1
##   2. failure - 0
##
sub _check_patient_info {
  my ( $self, %args ) = @_;

  ## person id is checked first
  ## 
  if ( $args{'patient_info'}->{'person'} !~ /\S/ ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_patient_info() Error - missing personID for ibex: $args{'ibex'}\r\n"; 
    return FAIL;
  } 

  my @missing_fields = ();

  ## Validate 5 keys from hash
  ##
  foreach my $field ( 'acctnum', 'fname', 'lname', 'dob', 'gender') {
    if ( $args{'patient_info'}->{$field} !~ /\S/ ) {
      push @missing_fields, $field;
    }
  }

  if ( scalar( @missing_fields ) ) {
    my $missing_fields_info = sprintf "missing '%s' for Person %s",
      join("', '", @missing_fields), $args{'patient_info'}->{'person'};

    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_patient_info() personID: $args{'patient_info'}->{'person'} -- Error - $missing_fields_info\r\n";      

    if ( $self->{'trace'}->{'trace_on'} ) {
      $self->{'trace'}->{'add'}->("ERROR: $missing_fields_info");        
      $self->{'trace'}->{'write'}->((caller(0))[1..3]);
    }
     
    return FAIL; 
  }

  return SUCCESS; 
}

## This will use the IOS::Adaptor to retrieve
## patient documents and store in an array
##
## parameters 2
##   1. object
##   2. args ( hash 7 key/value pairs )
##     a. id          / patients person id
##     b. firstname   / patients first name
##     c. lastname    / patients last name
##     d. gender      / peatients gender
##     e. dateofbirth / patients DOB 
##     f. EngineEndpoint / web service endpoint "ensemble"
##     g. productid     / interface instance name "EDPC"
##
## returns array of document objects
##
sub _get_documents {
  my ( $self, %args ) = @_;

  ## IOS and Patient objects
  ##
  my $ios_adapter;     ## singleton
  my $patient_object;  ## plain object

  ## Array of IOS::Document objects or empty
  ##
  my $results = [];

  eval {
    $ios_adapter = IOS::Adapter->new( 'ProductID'      => $args{'productid'},
                                      'EngineEndpoint' => $args{'engineendpoint'} );

    $patient_object = IOS::Patient->new( 
      'ID'          => $args{'id'},
      'Gender'      => $args{'gender'},
      'LastName'    => $args{'lastname'},
      'FirstName'   => $args{'firstname'},
      'ProductID'   => $args{'productid'},
      'DateOfBirth' => $args{'dateofbirth'} );

    $results = $ios_adapter->get_documents( 'Patient' => $patient_object );
  };



  ## $@ is a IOS::Exception object
  ## person id has the OID extension removed
  ##
  if ( $@ ) {
    my $error_code    = 'Unknown';
    my $error_message = $@;

    if ( blessed( $@ ) && $@->isa('IOS::Exception') ) {
      $error_code    = $@->error_code;
      $error_message = $@->error_message;
    }

    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_get_documents() personID: $args{'id'} -- No documents returned code: $error_code message: $error_message\r\n";
    push( @{ $logger_entries }, { 'personid' => (split /\^/,$args{'id'})[0], 'error' => 'Code:'.$error_code.' Error:'. $error_message } );
    return undef;
  }

  return $results;
}

## Validate arguments passed into process_message 
##
## parameters 2
##   1. object
##   2. args ( hash 4 key/value pairs )
##     a. site     / patients site
##     b. acctnum  / patients acctnum
##     c. personid / patients person 
##     d. trigger  / trigger file location
##
sub _check_trigger_values {
  my ( $self, %args )  = @_;

  unless( $args{'site'} =~ /\d+/ && $args{'acctnum'} =~ /\S/ && $args{'personid'} =~ /\S/) {

    my $error = "ERROR - HIE Retrieve Failed to process patient trigger $args{'trigger'} missing value for ";

    if ( $args{'site'} !~ /\d+/ ) {
      $error .= '- SITE'; 
    }

    if ( $args{'acctnum'} !~ /\S/ ) {
      $error .= '- ACCOUNT NUMBER'; 
    }

    if ( $args{'personid'} !~ /\S/ ) {
      $error .= '- PERSON ID'; 
    }

    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_trigger_values() - $error\r\n";

    return FAIL;
  }

  return SUCCESS;
}

## Set the POE session event which will be a re-schedule or 
## a execution of the core layer if there are still patients 
## to be processed
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pairs )
##    a. patients / Patient array list
##    b. kernel   / POE session kernel
##    c. alias    / POE session alias or name
##
## no return
##
sub _set_event {
  my ( $self, %args ) = @_;

  my $event = ( scalar( @{$args{'patients'}} ) ? 'process outbound' : 'schedule' );

  eval {
    $args{'kernel'}->post( $args{'alias'}, $event );
  };

  if ( $self->{'trace'}->{'trace_on'} ) {
    $self->{'trace'}->{'add'}->("Yielding To $event for $args{'alias'}");
    $self->{'trace'}->{'add'}->("-- END TRACE MESSAGE --");
    $self->{'trace'}->{'write'}->((caller(0))[1..3]);
    $self->{'trace'}->{'reset_trace'}->();
  }

  if ( $@ ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_set_event() -- Failed to set POE event: $event for alias: $args{'alias'} - $@\r\n"; 
  }

  return ( $@ ? FAIL : SUCCESS );
}

## Used add log messages to touchpoint log viewer
##
## parameters 2
##   1. object
##   2. args ( hash 3 key/value pairs )
##     a. message_id     / unique logging id
##     b. logger_handle  / logger object
##     c. logger_entries / ( array list of hash refs ) 
##       i. hash ref ( 5 key/value pairs)
##         1. docid    / document id value
##         2. error    / error message to log
##         3. msgtype  / message code PM | PE ...
##         4. mimetype / document mimetype
##         5. personid / patients personid value
##
## no return value
##
sub _add_logging {
  my ( $self, %args ) = @_;

  for my $item ( @{ $args{'logger_entries'} } ) {
    next unless ( ref $item eq 'HASH' && $item->{'error'} =~ /\S/ );

    my $msgtype = ( exists $item->{'msgtype'} ? $item->{'msgtype'} : 'PE_111' );

    my $error_msg;

    $error_msg  = "personid: $item->{'personid'} " if ( $item->{'personid'} =~ /\S/ );
    $error_msg .= "docid: $item->{'docid'} " if ( $item->{'docid'} =~ /\S/ );
    $error_msg .= "mimeType: $item->{'mimetype'} " if ( $item->{'mimetype'} =~ /\S/ );
    $error_msg .= $item->{'error'};

    eval {
      $args{'logger_handle'}->add_info( $args{'message_id'}, $msgtype, "$error_msg" );
    };

    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_add_logging() -- Failed to create logging entry $@\r\n" if ($@);
  }

  return ( $@ ? FAIL : SUCCESS );

}

## Creates new trace file for patient being processed
##
## _rename_trace_file()
##
## parameters - 2
##   1. object
##   2. args ( hash 1 key/value pair ) 
##     a. heap / POE heap hash ref
##
## calls pie_trace.pm method to rename temp file to correct filename
##
sub _rename_trace_file {
  my ( $self, %args ) = @_;

  my $newname = $args{'heap'}->{path}.'_'.$args{'heap'}->{'message id'}.'_'.$args{'heap'}->{'instance_id'};

  eval {
    $self->{'trace_object'}->rename_tracefile( $args{'heap'},$newname );
  };
}

## creates a file for the patient other than the expected CCD xml
##
## Parameters 2
##  1. object
##  2. args ( hash 5 key/values )
##    a. document  / object IOS::Document
##    b. link_path / *\ibex\link directory path 
##    c. site      / patients site 
##    d. personid  / patients person value 
##    e. acctnum   / patients account number
##
## return boolean
##  1. success 1
##  2. failed  0
##
sub _write_alternate_file {
  my ( $self, %args ) = @_;

  my $ext = $self->_get_extension( 'mime_type' => $args{'document'}->get('MimeType') );

  unless( defined $ext ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_write_alternate_file() personID: $args{'personid'} -- Alternate File mimeType $args{'document'}->get('MimeType') has no defined file extension in registry\r\n";
    return FAIL;
  }

  ## File directory and file name
  ##
  my $file_path = "$args{'link_path'}\\ccd\\$args{'site'}\\$args{'personid'}\\$args{'acctnum'}\\";
  my $file_name = $args{'document'}->get('ID').'.'.$ext;

  eval{ mkpath("$file_path") };

  if ($@) { 
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_write_alternate_file() personID: $args{'personid'} -- $@ $!\r\n";
    return FAIL;
  }

  my $fo;
  unless ( open( $fo, ">$file_path\\$file_name") ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_write_alternate_file() personID: $args{'personid'} -- Alternate File Type - Failed to open file $file_path $!\r\n";
    return FAIL;
  }

  binmode $fo;
  print $fo $args{'document'}->get('Content');
  close $fo;

  return SUCCESS;  
}

## Return file extension type for mimeType from registry
##
## parameters 2
##   1. object
##   2. args ( hash 1 key/value pair ) 
##
## returns
##   1. success - file extension
##   2. failure - undef
##
sub _get_extension {
  my ( $self, %args ) = @_;
    
  if ( $args{'mime_type'} && ( ! exists $extension->{ $args{'mime_type'} } ) ) {
    my $key = $Registry->{"HKEY_CLASSES_ROOT\\MIME\\Database\\Content Type\\$args{'mime_type'}"};

    if ($key) {
      $extension->{ $args{'mime_type'} } = $key->{'Extension'};
      $extension->{ $args{'mime_type'} } =~ tr/\.//d;
    } else {
      return undef;
    }
  }

  return $extension->{ $args{'mime_type'} }; 
}

## Parses ccd/cda confidentiality code and
## validates code against n.xml ccrestriction option
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pairs )
##     a. xml_content     / patients CCD xml document
##     b. ccd_restriction / pipe delimited list of restricted codes for confidentiality
##
## returns boolean
##   1. TRUE  1
##   2. FALSE 0
##
sub _check_ccd_restrictions {
  my ( $self, %args ) = @_;

  ## xpath to confidentiality node
  ##
  my $xpath      = '/ClinicalDocument/confidentialityCode/';
  my $parser_obj = $self->_get_xpath_parser( 'xml' => $args{'xml_content'} );

  unless(defined $parser_obj) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_ccd_restrictions() xpath object request failed\r\n";
    return FAIL;
  }

  my $cc_code;

  eval { $cc_code = lc($parser_obj->find("$xpath/\@code")->string_value); };

  if ( $@ ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_ccd_restrictions() $@\r\n";
    return FAIL;
  }

  ## N is Normal
  ##
  unless ( $cc_code eq 'n' ) {
    for my $restrict_code ( split/\||\,/,$args{'ccd_restriction'} ) {
      $restrict_code =~ s/\s+//;
      return FAIL if ( $cc_code eq lc($restrict_code) );
    }
  }

  return SUCCESS;
}

## parameters 2
##   1. object
##   2. args ( hash 1 key/value pair )
##     a. xml - patients ccd document
##
## returns
##   failure - undef
##   success - XML::XPath parser object
##
sub _get_xpath_parser {
  my ( $self, %args ) = @_;
  my $xml  = shift;

  my $parser;

  eval{
    $parser = XML::XPath->new( xml => $args{'xml'} );
  };

  if ($@) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_get_xpath_parser() failed to create xpath object $@\r\n";
    return undef;  
  }

  return $parser;
}

## Parameters 2
##  1. object
##  2. args ( hash 5 key/values )
##    a. docid  / document id or name in XDS system
##    b. link_path / *\ibex\link directory path 
##    c. site      / patients site 
##    d. personid  / patients person value 
##    e. acctnum   / patients account number
##
## return boolean
##   1. success 1
##   2. failed  0
##
sub _write_restricted_file {
  my ( $self, %args ) = @_;

  ## File directory and name
  ##
  my $file_path = "$args{'link_path'}\\ccd\\$args{'site'}\\$args{'personid'}\\$args{'acctnum'}";
  my $file_name = "$args{'docid'}\.txt";

  unless( -d "$file_path" ) {
    eval{mkpath("$file_path")};
    if ( $@ ) { 
      print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_write_restricted_file() personID: $args{'personid'} -- $@ $!\r\n";
      return FAIL;
    }
  }

  my $fo;
  unless ( open( $fo, ">$file_path\\$file_name") ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_write_restricted_file() personID: $args{'personid'} -- Restricted File Type - Failed to open replacement file $file_path\\$file_name $!\r\n";
    return FAIL;
  }

  print $fo "Document Contents Restricted By Confidentiality";
  close $fo;

  return SUCCESS;  
}

## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
##
## parameters 2
##   1. object
##   2. args ( hash 1 key/value pair )
##
## returns xml without multiple spaces and line feeds
##
sub _strip_xml_chars {
  my ( $self, %args ) = @_;

  $args{'xml'} =~ s/\x0D|\x0A/ /g;
  $args{'xml'} =~ s/>\s+</></g;
  $args{'xml'} =~ s/\s+/ /g;

  return $args{'xml'};
}

## Create person id with domain OID and Name space
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pairs)
##     a. options / ( hash ref )
##        - looks at 3 option settings ( idtype, namespaceid, namespace )
##     b. person / ( pat or hst person value )
##     c. site
##
## returns formatted personID string
##   example: abc1234^^NAME^&1.2.3.4.5678.307&^ISO
##
sub _format_person_id {
  my ( $self, %args ) = @_;

  my $personid         = $args{'person'};
  my $name_space_id    = $args{'options'}->{'namespaceid'}->{'val'};
  my $name_space_value = $args{'options'}->{'namespace'}->{'val'};
  my $local_domain_oid = $args{'options'}->{'idtype'}->{'val'};
  my $site             = $args{'site'};

  return $personid.'^'.$site.'^'.( $name_space_id eq 'Y' ? $name_space_value : '^' ).'&'.$local_domain_oid.'&ISO';
}

## Update ccd_confirmation column in ADT or PAT for other document
##
## parameters 2
##   1. object
##   2. args ( hash 3 key/value pairs )
##     a. dbh     / TPED::DB object
##     b. table   / ( pat or adt )
##     c. acctnum / patients acctnum
##
## returns boolean
##   1. success 1
##   2. failure 0
##
##
sub _update_ccd_confirmation_flag {
  my ( $self, %args ) = @_;

  my $cc_value;

  eval {
    $cc_value = $args{'dbh'}->exec_sql("SELECT ccd_confirmation FROM $args{'table'} WHERE acctnum = '$args{'acctnum'}'")->[0]->{'ccd_confirmation'};
  };
  
  unless( $cc_value =~ /${\OTHER}/i ) {
    $cc_value .= OTHER;
    eval { $args{'dbh'}->exec_sql("UPDATE $args{'table'} SET ccd_confirmation = '$cc_value' WHERE acctnum = '$args{'acctnum'}'");};
  }

  if ($@) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_update_ccd_confirmation_flag() acctnum:$args{'acctnum'} - Error - $@\r\n";
    return FAIL;
  }

  return SUCCESS;
}

## Validate patients CCD XML document
## Uses global $xml_simple_object variable XML::Simple
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pairs )
##     a. xml        / patients CCD XML document
##     a. xml_simple / XML::Simple object
##
## returns boolean
##   1. success 1
##   2. failure 0
##
sub _check_xml {
  my ( $self, %args ) = @_;

  eval{
    my $obj = $args{'xml_simple'}->XMLin( $args{'xml'} );
  };

  if ( $@ ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_xml() Error [$@] - XML [$args{'xml'}]\r\n";
    return FAIL;	
  }

  return SUCCESS;	
}

## Create XML::Simple object
##
## parameters 1
##   1. object
##
## returns boolean
##   1. success / XML::Simple object
##   2. failure undef
##
sub _set_xml_simple {
  my ( $self ) = @_;

  my $simple;

  eval {
    $simple  = new XML::Simple(
      'KeyAttr'	=> '',
      'KeepRoot'      => 1,
      'ForceArray'    => 1,
      'SuppressEmpty' => 1
    ) || undef;
  };

  if ($@) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_set_xml_simple() Error - $@\r\n";
    return undef;
  }

  return $simple;
}

## _check_ccr_format() - check xml document see if it is a ccr
##
## parameters 1
##   1. object
##   2. hash
##     a. xml - xml content
##
## returns boolean
##   1. success - 1
##   2. failure - 0
##
sub _check_ccr_format {
  my ( $self, %args ) = @_;

  ## xpath to ccr object id or document id - required in all documents
  ##
  my $ccr_xpath = '/ContinuityOfCareRecord/CCRDocumentObjectID';
  my $parser_obj = $self->_get_xpath_parser( 'xml' => $args{ 'xml' } );

  unless( defined $parser_obj ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::_check_ccr_format() xpath object request failed\r\n";
    return FAIL;
  }

  ## search xpath for value
  ##
  my $return_val = 0;

  ## Wrap in a eval in case the XML::XPath throws die exception
  ##
  eval {
    if ( $parser_obj->find( $ccr_xpath )->string_value ) {
      $return_val = SUCCESS;
    }
  };

  ## return boolean
  ##
  if ( $@ || ! $return_val ) {
    return FAIL;
  }

  return SUCCESS;

}

1;
