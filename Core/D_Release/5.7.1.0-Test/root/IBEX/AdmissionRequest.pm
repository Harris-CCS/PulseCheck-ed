use strict;

# Package: IBEX::AdmissionRequest
#
# Purpose: Class to perform various common Admission Request routines,
#          including interface queue file creation and setting timestamps
#          from different screens in the system
#
# Methods: new
#          convert_to_printing_display
#          convert_to_reporting_display
#          get_column_type
#          get_db_value
#          get_display_value
#          get_entry_queries
#          get_entry_query_mnemonics
#          get_pending_queries
#          get_saved_queries
#          get_update_queries
#          get_update_query_mnemonics
#          interface_queue
#          provider_fax
#          query_info
#          save_queries
#          update_admission_request_admit_info
#          _convert_to_display
#          _create_codeset_cache
#          _find_id_from_ibex_number
#          _get_all_queries
#          _get_mnemonics
#          _get_queries
#
# Tests:   IBEX_AdmissionRequest.t
#
# TODO: Extend object-oriented features of this class and clean it up.
# Dijkstra would hate me!
use IBEX::DB;
use IBEX::Time;

package IBEX::AdmissionRequest;
use base 'IBEX::FormCommons';

use constant {
  NEW_ORDER       => 'NO',
  CANCEL_ORDER    => 'CO',
  UPDATE_ORDER    => 'UO',
  ENTRY_DISPLAY   => 'BBD-E',
  UPDATE_DISPLAY  => 'BBD-U',
  PENDING_DISPLAY => 'BBD-P',

  # Constants for display conversion types
  REPORTS  => 'R',
  PRINTING => 'P',

  # Constants for query types
  DATEONLY => 'dateonly',
  NUMBER   => 'number',
  TIME     => 'time',
  TIMEONLY => 'timeonly',

  # Information for fax trx entries
  FAX_TRX_TYPE    => 'F',
  FAX_TRX_SERVICE => 0,

};

# Columns to pull from query_info table
use constant QUERY_INFO_COLS =>
  qw(genderdefaults adreq_maledefault adreq_femaledefault adreq_default position mnemonic codeset req displaytype instruction description maxlength);

our %display_name = (
  diagnosis     => 'Diagnosis',
  concode       => 'Condition',
  exitcode      => 'Disposition',
  cancel_reason => 'Reason for Cancellation'
);

our %codeset_cache  = ();
our %type_cache     = ();
our %mnemonic_cache = ();

return 1;

# Constructor.  See IBEX::FormCommons->new()
sub new {
  my $class = shift;
  $class->SUPER::new( @_ );
}

# Convert query values to value suitable for display in printouts.  See the
# _convert_to_display method documentation for more information.
sub convert_to_printing_display {
  my $self = shift;
  unshift( @_, PRINTING );
  $self->_convert_to_display( @_ );
}

# Convert query values to value suitable for display in reports.  See the
# _convert_to_display method documentation for more information.
sub convert_to_reporting_display {
  my $self = shift;
  unshift( @_, REPORTS );
  $self->_convert_to_display( @_ );
}

# Given a query's display type, return the column type (for reporting)
sub get_column_type {
  require 'lib19.ibx';

  my $displaytype = shift;
  if ( $displaytype eq TIME ) {
  }
  elsif ( $displaytype eq DATEONLY ) {
    return undef;
  }
  elsif ( $displaytype eq NUMBER ) {
    return $IBEX::GRID::NUMERIC;
  }
  else {
    return $IBEX::GRID::CHAR;
  }
}

# Given a "save" value - which would come from input parameter handling -
# convert it to the value that will be written to the database
sub get_db_value {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my $value = shift;
  return ( ref( $value ) eq ref [] )
    ? join( '|', @{ $value } )
    : $value;
}

sub get_display_value {

}

# Returns an ordered list of queries that are to be displayed on initial
# entry screens for admission request
sub get_entry_queries {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  return _get_queries( $db, $site, ENTRY_DISPLAY );
}

sub get_entry_query_mnemonics {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  return _get_mnemonics( $db, $site, ENTRY_DISPLAY );
}

# Returns an ordered list of queries that are to be displayed on the pending
# ED admits screen
sub get_pending_queries {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  return _get_queries( $db, $site, PENDING_DISPLAY );
}

# Retrieves a hashref of all saved query inforation for a particular id in
# the admission_request_query_table.  id is an int that links the query
# information stored in that table to the admission_request table information
#
# Parameters:
#   0: $db: Database handle
#   1: $id: id for queries.  Can be an id (admission_request.id) or an ibex
#           number.  If passed a 14-digit string that passes IBEX::Time's
#           is_sane_date check, assumed to be an ibex number.
#
# Returns: Hashref.  Keys: mnemonic, values: hashref
sub get_saved_queries {
  my $self = shift;
  my $id   = shift;
  my $db   = $self->{ 'db' };

  return {} unless $id;
  $id = $self->_find_id_from_ibex_number( $id );

  my %queries;
  my $sql = "SELECT * FROM admission_request_query WHERE id=?";
  while ( my $res = $db->select_rows( $sql, $id ) ) {
    $queries{ $res->{ 'mnemonic' } } = $res;
  }

  return \%queries;
}

# Returns an ordered list of queries that are to be displayed on update
# screens for admission request
sub get_update_queries {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  return _get_queries( $db, $site, UPDATE_DISPLAY );
}

sub get_update_query_mnemonics {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  return _get_mnemonics( $db, $site, UPDATE_DISPLAY );
}

# Create an interface queue file of a given type for a given ibex number if
# this site is using an interface for Admission Request.  Can be called from an
# object instance or directly.  If called from an object instance, $org is not
# necessary and will be taken from the object instance.
#
# Parameters:
#   0: $type: The type of queue file to create.  Should be a constant from the
#             list of constants defined above, based on the action to take.
#   1: $id:   Admission Request ID.  This will be used in the trigger file
#             to help the interface identify the correct request.
#   2: $ibex: The ibex number of the patient in the admission request
#   2: $org:  Reference to the ORG table hash, to check advanced admin setting
#             for Admission Request and figure out whether or not this site
#             is using an interface, and get the site number, and get the site
#             root
#
# Returns: Nothing
sub interface_queue {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $type, $id, $ibex, $org ) = @_;

  # If object instance, use stored org and ibex values
  # unless they were passed in to this method
  if ( $self ) {
    unless ( ref( $org ) && ($org =~ /HASH/ )) {
      $org = $self->{ 'org' };
    }
    if ( $self->{ 'pat' } && !$ibex ) {
      $ibex = $self->{ 'pat' }->{ 'ibex' };
    }
  }

  # Only queue files if site is using an interface
  if ( substr( $org->{ 'opts' }, 204, 1 ) eq 'I' ) {

    # Create directory for admission request queue files if it does not
    # already exist
    my $dir =
      $org->{ 'root' } . $IBEX::DIR . 'link' . $IBEX::DIR . 'adm';
    unless ( -d $dir ) {
      mkdir( $dir, 0777 );
    }
    unless ( -d $dir . $IBEX::DIR . $org->{ 'site' } ) {
      mkdir( $dir . $IBEX::DIR . $org->{ 'site' }, 0777 );
    }

    # Write queue file
    open my $queue_file,
        '>'
      . $dir
      . $IBEX::DIR
      . $org->{ 'site' }
      . $IBEX::DIR
      . $type . '_'
      . $ibex;
    print $queue_file "$id\n"; 
    close( $queue_file );
  }
}

# Handle fax trx entry information for providers.  This routine accepts
# provider information, takes the appropriate action on the trx table
# based upon whether or not the entry exists and the provider info, and
# returns the trx los if an add transaction occurs.
# This routine handles the all inserts and updates to the trx table and
# no further calls are needed. This function can be called from an
# object instance or directly.  If called from an object instance, $org,
# $pat, and $ibex are not necessary and will be taken from the object instance.
#
# Parameters (non-object instance):
#   1: $org:  Reference to the ORG table hash
#   2: $ibex: The ibex number of the patient receiving fax entries
#   3: $pat:  Reference to the pat table hash
#   4: $pcp:  Reference to a provider information hash containing the
#             following:
#               'type': Provider type (att/adm/ref)
#               'num' : Provider number from fax table (fax.num)
#               'name': Provider name from input screen
#               'prev': Previous provider name from database (compared to
#                       'name' value and code is not executed if values
#                       match.)
#
# Returns: trx losecs
sub provider_fax {
  my ($org, $ibex, $pcp, $pat, $self);
  if (ref($_[0]) eq __PACKAGE__) {
    ($self, $pcp) = @_;
  } else {
    ($org, $ibex, $pat, $pcp) = @_;
  }

  # Get database handle, org, pat, and ibex from $self if coming from an object instance.
  # Otherwise, use parameters passed in.
  my $db;
  if ($self) {
    $db   = $self->{'db'};
    $org  = $self->{'org'};
    $ibex = $self->{'pat'}->{'ibex'};
    $pat  = $self->{'pat'};
  } else {
    $db = IBEX::DB->allocate();
  }

  my ($current_trx, $trx_losecs, $update_trx);
  if ($pcp->{'num'} || $pcp->{'name'} ne $pcp->{'prev'}) {
    require IBEX::AUTH;
    require IBEX::Transaction;

    while ( my $res = $db->select_rows('SELECT name,tid,alienkey FROM trx WHERE ibex=? AND service=? AND type=? AND site=?',
                                       $ibex, FAX_TRX_SERVICE, FAX_TRX_TYPE, $org->{'site'}) ) {
      # Look for a match or a move from one type to another
      # Wasn't able to get the finish() to work properly so the code will continue to fetch after it has found something.
      #  Alternative may be to change the sql query above slightly for each time it runs. 
      if (($res->{'alienkey'} eq $pcp->{'num'} || $res->{'name'} eq $pcp->{'prev'}) && (!$res->{'tid'} || $res->{'tid'} eq $pcp->{'type'})) {
      	# found a match
      	$current_trx = 1;
      } elsif ($res->{'alienkey'} eq $pcp->{'num'} && $res->{'tid'} && $res->{'tid'} ne $pcp->{'type'}) {
      	# found an update from one type to another
        $update_trx = 1;
      }
    }

    if ( $current_trx && !$pcp->{'num'} ) {
      # PCP is removed
      # Remove riskred and tid from existing entry
      $db->execute('UPDATE trx SET riskred=?,tid=?,usrchg=?,datechg=? WHERE ibex=? AND service=? AND type=? AND site=? AND name=? AND tid=?',
                   '','',$IBEX::AUTH::USER,IBEX::Time::timestamp_no_seconds(),$ibex,0,'F',$org->{'site'},$pcp->{'prev'},$pcp->{'type'});
    } elsif ( $current_trx ) {
      # PCP is changed
      # Remove riskred and tid from existing entry and add new entry
      $db->execute('UPDATE trx SET riskred=?,tid=?,usrchg=?,datechg=? WHERE ibex=? AND service=? AND type=? AND site=? AND name=? AND tid=?',
                   '','',$IBEX::AUTH::USER,IBEX::Time::timestamp_no_seconds(),$ibex,0,'F',$org->{'site'},$pcp->{'prev'},$pcp->{'type'});
      # defensive check to make sure that there is a name before adding the transaction
      if ( $pcp->{'name'} =~ /\S/ ) {
        my %trx_dflt = ('alienkey'=>$pcp->{'num'},'tid'=>$pcp->{'type'},'name'=>$pcp->{'name'},'service'=>FAX_TRX_SERVICE,'type'=>FAX_TRX_TYPE,'riskred'=>'FUD');
        $trx_losecs = IBEX::Transaction::add_transaction($db, $org->{'site'}, $ibex, $IBEX::AUTH::USER, $pat, \%trx_dflt);
      }
    } elsif ( $pcp->{'num'} ) {
    	# Check if PCP is the same with a different type
      if ( $update_trx ) {
        $db->execute('UPDATE trx SET riskred=?,tid=?,usrchg=?,datechg=? WHERE ibex=? AND service=? AND type=? AND site=? AND alienkey=?',
                     'FUD',$pcp->{'type'},$IBEX::AUTH::USER,IBEX::Time::timestamp_no_seconds(),$ibex,0,'F',$org->{'site'},$pcp->{'num'});
        return undef;
      }

      # PCP is added
      # Add new entry but check for a non-blank name to prevent tiger error
      if ( $pcp->{'name'} =~ /\S/ ) {
        my %trx_dflt = ('alienkey'=>$pcp->{'num'},'tid'=>$pcp->{'type'},'name'=>$pcp->{'name'},'service'=>FAX_TRX_SERVICE,'type'=>FAX_TRX_TYPE,'riskred'=>'FUD');
        $trx_losecs = IBEX::Transaction::add_transaction($db, $org->{'site'}, $ibex, $IBEX::AUTH::USER, $pat, \%trx_dflt);
      }
    }
  }

  return $trx_losecs;
}

# Get/set the query info for this object
sub query_info {
  my $self = shift;
  my $query_info = shift;
  
  if (ref($query_info) eq ref {} && keys %{$query_info} > 1) {
    $self->{'query_info'} = $query_info;
  } elsif (!exists $self->{'query_info'}) {
    $self->{'query_info'} = $self->_get_all_queries();
  }
  
  return $self->{'query_info'};
}

# Save query inputs from the Admission Request screen to the database
sub save_queries {
  my $self = shift;
  my $db   = $self->{ 'db' };
  my ( $id, $queries_ref ) = @_;

  my %queries          = %{ $queries_ref };
  my %existing_queries = %{ $self->get_saved_queries( $id ) };
  my @fields           = qw(id mnemonic value);

  foreach my $query_ref ( values( %existing_queries ) ) {
    if ( exists( $queries{ $query_ref->{ 'mnemonic' } } ) ) {
      $queries{ $query_ref->{ 'mnemonic' } }->{ 'update' } = 1;
    }
  }

  foreach my $mnemonic ( keys( %queries ) ) {
    $queries{ $mnemonic }->{ 'id' } = $id;
    my $value = get_db_value( $queries{ $mnemonic }->{ 'value' } );
    
    # Time queries only store 12 digits, even though they may receive
    # 14 as input
    if ($self->query_info->{$mnemonic}->{'displaytype'} eq TIME) {
      $value = substr($value, 0, 12);
    }
    $queries{ $mnemonic }->{ 'value' } = $value;    

    if ( $queries{ $mnemonic }->{ 'update' } ) {
      my $updates = join( ',', map { "$_ = ?" } @fields );
      my $sql =
        "update admission_request_query set $updates where id=? and mnemonic='$mnemonic'";
      $db->execute( $sql, @{ $queries{ $mnemonic } }{ ( @fields ) },
                    $id );
    }
    elsif (!exists $existing_queries{$mnemonic}) {
      my $sql =
          "INSERT INTO admission_request_query ("
        . join( ',', @fields )
        . ") VALUES ("
        . join( ',', (('?') x @fields) ) . ")";
      $db->execute( $sql, @{ $queries{ $mnemonic } }{ @fields } );
    }
  }
}

# Update the admitroom and/or admitarea column value for a patient.  This
# handles patients in pat or hst and also appropriately modifies the
# admission_request table if the site is using core admission request
# and this patient has a pending admission request.
#
# Parameters:
#   0: $self/input hash (Depending on whether or not this is called from
#                        instance).  If not called from an object instance,
#                        the input hash should contain admitroom and/or
#                        admitarea keys that specify the new admit room and
#                        admit area for the patient.
#   1: $org: Reference to the org table information hash.  Must have ORG.opts
#            and ORG.site in it.
#   2: $ibex: The patient's ibex number
#
# Returns: Nothing
sub update_admission_request_admit_info {
  my $self = shift if (ref($_[0]) eq __PACKAGE__);
  my ($input, $org, $ibex) = @_;

  # Get database handle, org, and ibex from $self if coming from an object
  # instance.  Otherwise use parameters passed in.
  my $db;
  if ($self) {
    $db   = $self->{'db'};
    $org  = $self->{'org'};
    $ibex = $self->{'pat'}->{'ibex'};
  } else {
    $db = IBEX::DB->allocate();
  }

  # Admission request site setting
  my $gotbbd = substr($org->{'opts'}, 204, 1);

  # Only run code to modify this patient's admission request if this site is
  # using core admission request
  my $assign_date = 'NULL';
  my $current_request;
  my $ready_date;
  if ($gotbbd =~ /[CI]/) {
    $current_request = $db->select_row("SELECT admitroom,admitarea,assign_date_time,ready_date_time,id FROM admission_request WHERE ibex=? AND status='P' AND site=?", $ibex, $org->{'site'});

    # assign_date_time is only updated when admitroom is entered or changed.
    # Entering/changing admitarea DOES NOT affect assign_date_time.
    if ($input->{'admitroom'} =~ /\S/) {
      if (($current_request->{'assign_date_time'} !~ /^\d+$/) ||
          ($input->{'admitroom'} ne $current_request->{'admitroom'})) {
        $assign_date = IBEX::Time::timestamp_no_seconds();
		$ready_date = IBEX::Time::timestamp_no_seconds() if($current_request->{'ready_date_time'} =~ /^\d+$/);
      } elsif ($current_request->{'assign_date_time'} =~ /^\d+$/) {
        $assign_date = $current_request->{'assign_date_time'};
		$ready_date = $current_request->{'ready_date_time'};
      }
    }
  }

  $input->{'admitroom'} ||= '';
  $input->{'admitarea'} ||= '';

  # If this patient has a pending admission request, update it.
  if ($current_request->{'id'}) {
    $db->execute("UPDATE admission_request SET ready_date_time=?,assign_date_time=?,admitroom=?,admitarea=? WHERE id=?", $ready_date, $assign_date, $input->{'admitroom'}, $input->{'admitarea'}, $current_request->{'id'});
  }

  # Always update the admit room and admit area in pat/hst
  my $table = $db->select_row("SELECT ibex FROM pat WHERE ibex=?", $ibex)->{'ibex'} ? 'pat' : 'hst';
  $db->execute("UPDATE $table SET admitroom=?,admitarea=? WHERE ibex=? AND site=?", $input->{'admitroom'}, $input->{'admitarea'}, $ibex, $org->{'site'});
}

# Private method to handle conversion to display for printing or reports.  This
# should not be called directly, only via the convert_to_xxx_display methods
# above.
#
# Parameters:
#   0: $self: Object instance
#   1: $type: 'R' for reports, anything else for printing.
#             Reports leave date/time strings as they are, but
#             printing turns them into "user friendly" representations
#   2: $convert_queries: A hashref of query information representing the
#                        queries that need to be converted.
#   3: $query_info: A hashref of information for the queries that are going
#                   to be converted.  Keys should be mnemonic, values should
#                   be hashrefs with codeset, displaytype, instruction, and
#                   description at minimum.  If not provided, this hashref is
#                   built automatically.  But it would be more efficient to
#                   build it once yourself using one or more of the appropriate
#                   get_XXXX_queries() below, and then pass it in.
#
# Returns: A hashref whose keys are the query mnemonics, and values are hash
#          refs with the following keys:
#          1) 'name': The display name for the query
#          2) 'value': The appropriate display value
#          3) 'mnemonic': The query mnemonic
sub _convert_to_display {
  my $self = shift;
  my ( $type, $convert_queries, $query_info ) = @_;

  my $site = $self->{ 'org' }->{ 'admcs' };

  # Build the query info hash if it was not provided
  $self->query_info($query_info);
  
  # Build table caches if they do not yet exist for this site
  unless ( keys( %{ $codeset_cache{ $site } } ) ) {
    ( $codeset_cache{ $site }, $type_cache{ $site } ) =
      $self->_create_codeset_cache();
  }

  # New hash of queries
  my %convert = %{ $convert_queries };

  # Start converting
  foreach my $query ( values( %convert ) ) {

# All hashref values contain the mnemonic and name/description by default.
# We just need to modify the input value
    my $new_query = {
            'mnemonic' => $query->{ 'mnemonic' },
            'name' =>
              $self->query_info->{ $query->{ 'mnemonic' } }->{ 'description' }
    };

    # Need the codeset and display type
    my $codeset =
      $self->query_info->{ $query->{ 'mnemonic' } }->{ 'codeset' };
    my $dtype =
      $self->query_info->{ $query->{ 'mnemonic' } }->{ 'displaytype' };

   # Text, "Drop down or Other", Number, and Alpha Pager queries are all
   # easy to display because they store the user's text input
    if (    $dtype eq 'text'
         || $dtype eq 'other'
         || $dtype eq 'number'
         || $dtype eq 'email' )
    {
      $new_query->{ 'value' } = $query->{ 'value' };

      # Instruction queries just display their 'instruction' value
    }
    elsif ( $dtype eq 'instruction' ) {
      $new_query->{ 'value' } =
        $self->query_info->{ $query->{ 'mnemonic' } }->{ 'instruction' };

     # For code (drop down) queries, figure out the name of the selected
     # option from the stored id and set it as the value
    }
    elsif ( $dtype eq 'code' ) {
      $new_query->{ 'value' } =
        $codeset_cache{ $site }->{ $type_cache{ $site }->{ $codeset } }
        ->{ $query->{ 'value' } };

    # For cbxset (checkboxes) queries, get all selected checkbox names
    # from their stored ids, join them together with commas, and set the
    # resulting string as the value
    }
    elsif ( $dtype eq 'cbxset' ) {
      $new_query->{ 'value' } = join(
        ', ',
        map {
          $codeset_cache{ $site }
            ->{ $type_cache{ $site }->{ $codeset } }->{ $_ }
          } split( /\|/, $query->{ 'value' } )
      );

# For date and time queries, leave the string (14-digit timestamp) as it is
# for reports, or convert it to a user-friendly representation if printing
    }
    elsif ( $dtype eq TIME ) {
      $new_query->{ 'value' } =
          ( $type eq REPORTS ) ? $query->{ 'value' }
        : ( $query->{ 'value' } =~ /^\d+$/ )
        ? IBEX::Time::date2str( $query->{ 'value' } )
        : '';

# Date only queries are similar to date+time queries, but substring the
# value to avoid displaying the hours and minutes, and do not display the
# day name
    }
    elsif ( $dtype eq DATEONLY ) {
      $new_query->{ 'value' } =
          ( $type eq REPORTS ) ? substr( $query->{ 'value' }, 0, 8 )
        : ( $query->{ 'value' } =~ /^\d+$/ )
        ? IBEX::Time::date2str( substr( $query->{ 'value' }, 0, 8 ), 1 )
        : '';

# Time only queries store their value as hours|minutes.  For these, first
# make sure the value is at least the appropriate length, then convert the
# '|' to a ':' for either reports or printing.
    }
    elsif ( $dtype eq TIMEONLY ) {
      my $val =
        ( length( $query->{ 'value' } ) == 5 )
        ? $query->{ 'value' }
        : '';
      $val =~ tr/|/:/;
      $new_query->{ 'value' } = $val;
    }

    # Store the converted information
    $convert{ $query->{ 'mnemonic' } } = $new_query;
  }
  return \%convert;
}

# Private method.  Sets up some cached hashtables to avoid rereading
# information from the database multiple times.
sub _create_codeset_cache {
  my $self = shift if ( ref( $_[0] ) eq __PACKAGE__ );
  my ( $db, $site );
  if ( $self ) {
    $db   = $self->{ 'db' };
    $site = $self->{ 'org' }->{ 'admcs' };
  }
  else {
    ( $db, $site ) = @_;
  }
  my ( $type_cache, $cs_cache );

  my $sql =
    "SELECT name,id,type FROM ord_codes WHERE type in (SELECT typeid FROM ord_code_set WHERE site=$site AND status='A' AND flag='A') AND status='A'";
  while ( my $res = $db->select_rows( $sql ) ) {
    $cs_cache->{ $res->{ 'type' } }->{ $res->{ 'id' } } =
      $res->{ 'name' };
  }

  $sql =
    "SELECT typeid, name FROM ord_code_set WHERE site=$site AND status='A' AND flag='A'";
  while ( my $res = $db->select_rows( $sql ) ) {
    $type_cache->{ $res->{ 'name' } } = $res->{ 'typeid' };
  }
  return ( $cs_cache, $type_cache );
}

sub _find_id_from_ibex_number {
  my $self = shift;
  my $ibex = shift;
  my $db   = $self->{ 'db' };

  # This looks like an ibex number...  Get the id
  if (    length( $ibex ) == 14
       && $ibex !~ /\D/
       && IBEX::Time::is_sane_date( $ibex ) )
  {
    my $status =
      $db->select_row( "SELECT ibex FROM pat WHERE ibex=?", $ibex )
      ->{ 'ibex' } ? 'P' : 'A';
    my $result = $db->select_row(
      "SELECT id FROM admission_request WHERE ibex=? AND status='$status'",
      $ibex
    )->{ 'id' };
    $ibex = ( $result =~ /\S/ ) ? $result : $ibex;
  }

  return $ibex;
}

# Private method to retrieve all admission request query information for a
# particular site
sub _get_all_queries {
  my $self = shift;
  my $db   = $self->{ 'db' };
  my $site = $self->{ 'org' }->{ 'admcs' };
  my %queries;

  my $sql =
      "SELECT "
    . join( ',', QUERY_INFO_COLS )
    . " FROM query_info WHERE site=$site AND mnemonic in (SELECT mnemonic FROM query_depts WHERE site=$site) AND req<>'A' AND ord_or_adreq='A' AND status='A'";
  while ( my $res = $db->select_rows( $sql ) ) {
    my %h = %{$res};
    $queries{$res->{'mnemonic'}} = \%h;
  }
  
  return \%queries;
}

sub _get_mnemonics {
  my ( $db, $site, $dept ) = @_;
  my @mnemonics;

  my $sql =
    "SELECT mnemonic FROM query_info WHERE site=$site AND mnemonic in (SELECT mnemonic FROM query_depts WHERE site=$site AND dept='$dept') AND req<>'A' AND ord_or_adreq='A' AND status='A'";
  while ( my $res = $db->select_rows( $sql ) ) {
    push( @mnemonics, $res->{ 'mnemonic' } );
  }
  return \@mnemonics;
}

# Private method to retrieve all admission request query information for a
# particular department (screen) at a particulare site.
#
# TODO: Combine this and _get_all_queries.
sub _get_queries {
  my ( $db, $site, $dept ) = @_;
  my @queries;

  my $sql =
      "SELECT "
    . join( ',', QUERY_INFO_COLS )
    . " FROM query_info WHERE site=$site AND mnemonic in (SELECT mnemonic FROM query_depts WHERE site=$site AND dept='$dept') AND req<>'A' AND ord_or_adreq='A' AND status='A' ORDER BY position";
  while ( my $res = $db->select_rows( $sql ) ) {
    $res->{ 'column_type' } = get_column_type( $res->{ 'displaytype' } );
    push( @queries, $res );
  }
  foreach my $query (@queries) {
    if ($query->{'displaytype'} eq 'other') {
      # Build table caches if they do not yet exist for this site
      unless ( keys( %{ $codeset_cache{ $site } } ) ) {
        ( $codeset_cache{ $site }, $type_cache{ $site } ) = _create_codeset_cache($db,$site);
      }
      foreach my $gender ('', 'male', 'female') {
        my $id = $query->{'adreq_'.$gender.'default'};
        if ($id =~ /\S/) {
          my $typeid = $type_cache{$site}->{$query->{'codeset'}};
          $query->{'adreq_'.$gender.'default'} = $codeset_cache{$site}->{$typeid}->{$id};
        }
      }
    }
  }
  return \@queries;
}