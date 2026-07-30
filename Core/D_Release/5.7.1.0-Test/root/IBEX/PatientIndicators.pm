use strict;

## Package: IBEX::PatientIndicators
##
## Purpose: Maintain the patient indicators for a patient
##
## Methods: get_customindicators
##          get_list_sorted_customindicators
##          get_sorted_customindicators
##          set_customindicators
##
##
## Tests:

package IBEX::PatientIndicators;

use IBEX::DB;

# Method:  get_customindicators
#
# Purpose: This function will retrieve the pat_indicators table data based upon
#          the given patient data.
#
# Params:  0 - hash or hash reference of patient information for retrieving
#              the data:
#              REQUIRED:
#                'ibex'    - ibex/acct/grt number
#                'site'    - site number
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#                'triaged' - triaged patient (defaults to 'Y')
#                'admreq'  - admission request (defaults to 'N')
#
# Returns: Hash ref of patient custom indicator data keyed on unique custom indicator type codes
sub get_customindicators {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  # check the input arguments for validity
  return unless ( $arg{'ibex'} =~ /^.{1,14}$/
               && $arg{'site'} );

  $arg{'triaged'} = 'Y' unless $arg{'triaged'};
  $arg{'admreq'}  = 'N' unless $arg{'admreq'};

  unless ( UNIVERSAL::isa($arg{'db'}, 'IBEX::DB') ) {
    $arg{'db'} = IBEX::DB->allocate();
  }

  my %indicators;
  my $sql = 'SELECT * FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=?';
  while (my $res = $arg{'db'}->select_rows($sql, @arg{'ibex','site','triaged','admreq'})) {
    $indicators{$res->{'type'}} = $res if $res->{'code'} =~ /\S/;
  }

  return \%indicators;
}

# Method:  get_list_sorted_customindicators
#
# Purpose: This function will retrieve the ordered pat_indicators table data based upon
#          the given patient data.
#
# Params:  0 - hash or hash reference of patient information for retrieving
#              the data:
#              REQUIRED:
#                'ibex'    - array ref of ibex/acct/grt number
#                'site'    - site number
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#
# Returns: Hash ref of patient custom indicator data ordered by site, ibex, position fields
sub get_list_sorted_customindicators {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  # check the input arguments for validity
  return unless ( ref $arg{'ibex'} eq ref [] && @{$arg{'ibex'}} && !grep {$_ !~ /^.{1,14}$/} @{$arg{'ibex'}}
               && $arg{'site'} );

  unless ( UNIVERSAL::isa($arg{'db'}, 'IBEX::DB') ) {
    $arg{'db'} = IBEX::DB->allocate();
  }

  my %indicators;
  my $ibexes = join ',', map {'?'} @{$arg{'ibex'}};
  my $sql = 'SELECT pi.type,pi.code,pi.admreq,pi.cs_site,pi.ibex FROM pat_indicators pi '
          . 'JOIN custom_indicators ci ON pi.type=ci.code AND pi.cs_site=ci.site '
          . 'JOIN current_custom_indicators cci ON ci.id=cci.custom_indicator_id AND cci.site=pi.site '
          . "WHERE pi.site=? AND pi.ibex IN ($ibexes) ORDER BY pi.ibex, cci.position";
  # Need to add a check for too many ibexes? (i.e., the sql query becomes too long for DBI and there must be multiple sql calls)
  while (my $res = $arg{'db'}->select_rows($sql, $arg{'site'}, @{$arg{'ibex'}})) {
    next if $res->{'admreq'} eq 'Y';
    push @{$indicators{$res->{'ibex'}}}, {'type' => $res->{'type'}, 'code' => $res->{'code'}, 'cs_site' => $res->{'cs_site'}} if $res->{'code'} =~ /\S/;
#   push @{$indicators{$res->{'cs_site'}}->{$res->{'ibex'}}}, $res if $res->{'code'} =~ /\S/;	
  }

  return \%indicators;
}

# Method:  get_sorted_customindicators
#
# Purpose: This function will retrieve the ordered pat_indicators table data based upon
#          the given patient data.
#
# Params:  0 - hash or hash reference of patient information for retrieving
#              the data:
#              REQUIRED:
#                'ibex'    - ibex/acct/grt number
#                'site'    - site number
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#
# Returns: Array ref of patient custom indicator data ordered by position field
sub get_sorted_customindicators {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  # check the input arguments for validity
  return unless ( $arg{'ibex'} =~ /^.{1,14}$/
               && $arg{'site'} );

  unless ( UNIVERSAL::isa($arg{'db'}, 'IBEX::DB') ) {
    $arg{'db'} = IBEX::DB->allocate();
  }

  my @indicators;
  my $sql = 'SELECT pi.type,pi.code,ci.description,ci.template,pi.admreq,pi.cs_site, ci.id FROM pat_indicators pi '
          . 'JOIN custom_indicators ci ON pi.type=ci.code AND pi.cs_site=ci.site '
          . 'JOIN current_custom_indicators cci ON ci.id=cci.custom_indicator_id AND cci.site=pi.site '
          . 'WHERE pi.ibex=? AND pi.site=? ORDER BY cci.position';
  # need to join in new table to add order by clause
  while (my $res = $arg{'db'}->select_rows($sql, @arg{'ibex','site'})) {
    next if $res->{'admreq'} eq 'Y';
    push @indicators, $res if $res->{'code'} =~ /\S/;
  }

  return \@indicators;
}

# Method:  set_customindicators
#
# Purpose: This function will maintain the patient custom indicators table data
#          based upon the given patient data.
#
# Params:  0 - hash reference of patient information for defining
#              the base values of the data:
#              REQUIRED:
#                'ibex'    - ibex/acct/grt number
#                'site'    - site number
#                'user'    - user number
#
#              OPTIONAL:
#                'db'      - db object (creates when needed)
#                'triaged' - triaged patient (defaults to 'Y')
#                'admreq'  - admission request (defaults to 'N')
#
#          1 - hash reference of patient information for setting
#              the specific values of the data:
#              REQUIRED:
#                None
#
#              OPTIONAL (but at least one must be provided):
#                'ibex'    - ibex/acct/grt number
#                'type'    - hash ref of types (values are codes)
#                'triaged' - triaged patient (defaults to 'Y')
#                'admreq'  - admission request (defaults to 'N')
#                'delete'  - delete all
#                'cs_site' - code share site (defaults to site)
#
# Examples:
#           1. insert patient custom indicator data
#              set_customindicators({'ibex'=>'1234567890','site'=>1,'user'=>42},{'type'=>{'typ1' => 'cde1','typ2' => 'cde2'},'triaged'=>'N'});
#           2. change patient custom indicator data for existing patient (ibex/acct_number/grt and triaged flag)
#             set_customindicators({'ibex'=>'1234567890','site'=>1,'user'=>42,'triaged'=>'N'},{'ibex'=>'20130416233440','triaged'=>'Y'});
#           3. delete all patient custom indicator data for existing patient
#              set_customindicators({'ibex'=>'20130416233440','site'=>1,'user'=>42,'triaged'=>'Y'},{'delete'=>1});
#
# Returns: undefined (no error) or error number of error
sub set_customindicators {
  my %arg_get = (ref $_[0] eq ref {}) ? %{$_[0]} : ();
  my %arg_set = (ref $_[1] eq ref {}) ? %{$_[1]} : ();

  # Check the input arguments for validity
  return unless ( ( $arg_set{'type'}    || $arg_set{'ibex'} =~ /^.{1,14}$/
                 || $arg_set{'triaged'} || $arg_set{'delete'}
                 || $arg_set{'admreq'}  || $arg_set{'cs_site'} )
               && $arg_get{'ibex'} =~ /^.{1,14}$/
               && $arg_get{'site'} !~ /\D/
               && $arg_get{'user'} =~ /-?\d/ );

  my $set_keys = keys %arg_set;
  $arg_get{'triaged'} = 'Y' unless $arg_get{'triaged'};
  $arg_set{'triaged'} = 'Y' unless $arg_set{'triaged'};
  $arg_get{'admreq'}  = 'N' unless $arg_get{'admreq'};
  $arg_set{'admreq'}  = 'N' unless $arg_set{'admreq'};
  $arg_set{'ibex'}    = $arg_get{'ibex'} unless $arg_set{'ibex'};
  $arg_set{'cs_site'} = $arg_get{'site'} unless $arg_set{'cs_site'};

  unless ( UNIVERSAL::isa($arg_get{'db'}, 'IBEX::DB') ) {
    $arg_get{'db'} = IBEX::DB->allocate();
  }

  # Delete all indicators if delete flag set or if there is an empty type key and at most one other key (ibex)
  if ( $arg_set{'delete'} || (ref $arg_set{'type'} eq ref {} && !keys %{$arg_set{'type'}} && $set_keys <= 2) ) {
    if ($arg_get{'ibex'} eq $arg_set{'ibex'}) {
      my $sql = "UPDATE pat_indicators set code='',modified_user=?,modified_date=CURRENT_TIMESTAMP WHERE ibex=? AND site=? AND triaged=? AND admreq=?";
      $arg_get{'db'}->execute($sql, @arg_get{'user','ibex','site','triaged','admreq'});
      my $ret = $arg_get{'db'}->error()->num();
      return $ret ? $ret : undef;
    } else {
      my $sql = 'DELETE FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=?';
      $arg_get{'db'}->execute($sql, @arg_get{'ibex','site','triaged','admreq'});
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();

      my $sql = 'INSERT INTO pat_indicators (type,code,modified_user,site,ibex,triaged,admreq,cs_site) '
              . "SELECT code,'',?,?,?,?,?,site FROM custom_indicators WHERE status = ? AND site = ?";
      $arg_get{'db'}->execute($sql, @arg_get{'user','site'}, @arg_set{'ibex','triaged','admreq'},'A',$arg_get{'site'});
      return $arg_get{'db'}->error()->num() ? $arg_get{'db'}->error()->num() : undef;
    }
  }

  # get all patient custom indicators including blank codes
  my $custom_inds;
  my $sql = 'SELECT * FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=?';
  while (my $res = $arg_get{'db'}->select_rows($sql, @arg_get{'ibex','site','triaged','admreq'})) {
    $custom_inds->{$res->{'type'}} = $res;
  }

  # get all non blank patient custom indicators
  my $hash_inds;
  foreach my $inds (keys %{$custom_inds}) {
    next unless $custom_inds->{$inds}->{'code'} =~ /\S/;
    $hash_inds->{$inds} = $custom_inds->{$inds}->{'code'};
  }

  # Return if nothing is to be changed
  my $nomatch;
  if ( keys %{$arg_set{'type'}} == keys %{$hash_inds} ) {
    foreach my $key (keys %{$arg_set{'type'}}) {
      next if $arg_set{'type'}->{$key} eq $hash_inds->{$key};
      $nomatch = 1;
      last;
    }
  } else {
    $nomatch = 1;
  }
  return if ( $arg_get{'triaged'} eq $arg_set{'triaged'}
           && $arg_get{'admreq'}  eq $arg_set{'admreq'}
           && $arg_get{'ibex'}    eq $arg_set{'ibex'}
           && ( !$arg_set{'type'} || !$nomatch ) );

  # Get all active Custom Indicators
  require IBEX::CustomIndicators;
  my $ci_obj = IBEX::CustomIndicators->new($arg_get{'db'}, $arg_get{'site'});
  my $ci_vals = $ci_obj->get_all_active_ci();

  # get a list of indicators that are active but not included in the set and are not already set to blank
  my %active_unused = map {$_=>1} grep {$arg_set{'type'}->{$_} !~ /\S/ && (!$custom_inds->{$_} || not exists $custom_inds->{$_}->{'code'})} keys %{$ci_vals};

  # Compare the original data to the desired data to determine if an update or
  # insert is needed
  if ( ref $arg_set{'type'} eq ref {} && keys %{$arg_set{'type'}} ) {
    foreach my $type ( keys %{$arg_set{'type'}} ) {
      my $ci_cs   = $ci_obj->get_code_share_site($type);
      if ( $custom_inds->{$type} ) {
        # indicator already exists so determine if it is an update (delete then insert) or unchanged (skip)
        if ( $hash_inds->{$type} ne $arg_set{'type'}->{$type} || $arg_get{'ibex'} ne $arg_set{'ibex'} ) {
          # need to update but will delete then insert instead
          # straight 'UPDATE' wasn't working due to attemped modification of a unique constraint
          # where one of the columns (type) is changed
          my $sql = 'DELETE FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=? AND type=?';
          $arg_get{'db'}->execute($sql, @arg_get{'ibex','site','triaged','admreq'},$type);
          return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
        } else {
          next;
        }
      }

      # type does not exist so perform an insert
      my $sql = 'INSERT INTO pat_indicators (type,code,modified_user,site,ibex,triaged,admreq,cs_site) VALUES '
              . '(?,?,?,?,?,?,?,?)';
      $arg_get{'db'}->execute($sql, $type, $arg_set{'type'}->{$type}, @arg_get{'user','site'}, @arg_set{'ibex','triaged','admreq'},$ci_cs);
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
    }

    # using active and unused list add the missing blank codes
    foreach my $type (keys %active_unused) {
      next if $arg_set{'admreq'} eq 'Y';
      # type does not exist so perform an insert of a blank code
      my $sql = 'INSERT INTO pat_indicators (type,code,modified_user,site,ibex,triaged,admreq,cs_site) VALUES '
              . '(?,?,?,?,?,?,?,?)';
      $arg_get{'db'}->execute($sql, $type, '', @arg_get{'user','site'}, @arg_set{'ibex','triaged','admreq'},$arg_get{'site'});
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
    }
  } else {
    # update ibex, triaged, admreq columns only
    my $sql = 'DELETE FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=?';
    $arg_get{'db'}->execute($sql, @arg_get{'ibex','site','triaged','admreq'});
    return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();

    # add the rows back but with different ibex, triaged, admreq column values
    foreach my $inds (keys %{$custom_inds}) {
      my $ci_cs   = $ci_obj->get_code_share_site($inds);
      my $sql = 'INSERT INTO pat_indicators (type,code,modified_user,site,ibex,triaged,admreq,cs_site) VALUES '
              . '(?,?,?,?,?,?,?,?)';
      $arg_get{'db'}->execute($sql, $inds, $custom_inds->{$inds}->{'code'}, @arg_get{'user','site'}, @arg_set{'ibex','triaged','admreq'},$ci_cs);
      return $arg_get{'db'}->error()->num() ? $arg_get{'db'}->error()->num() : undef;
    }
  }

  # Check against what was there in table and what is not in set list
  if ($arg_get{'user'} != -2) { #InsightED - If the caller is InsightED, leave other enteries as-is
    if ( keys %{$hash_inds} ) {
      foreach my $ind ( keys %{$hash_inds} ) {
        next if ( ( grep {$ind eq $_ } keys %{$arg_set{'type'}} ) || $active_unused{$ind} || $arg_get{'admreq'} eq 'Y' );
        my $sql = "UPDATE pat_indicators set code='',modified_user=?,modified_date=CURRENT_TIMESTAMP WHERE ibex=? AND site=? AND triaged=? AND admreq=? AND type=?";
        $arg_get{'db'}->execute($sql, @arg_get{'user','ibex','site','triaged','admreq'}, $ind);
        return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
      }
    }
  }

  # During call-in, greet, and adt, perform cleanup (update empty code value entries with new ibex and triaged)
  if ( $arg_get{'ibex'} ne $arg_set{'ibex'} ) {
    foreach my $inds (keys %{$custom_inds}) {
      next if $arg_set{'type'}->{$inds} =~ /\S/;
      my $sql = 'DELETE FROM pat_indicators WHERE ibex=? AND site=? AND triaged=? AND admreq=? AND type=?';
      $arg_get{'db'}->execute($sql, @arg_get{'ibex','site','triaged','admreq'},$inds);
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();

      my $sql = 'INSERT INTO pat_indicators (type,code,modified_user,site,ibex,triaged,admreq,cs_site) VALUES '
              . '(?,?,?,?,?,?,?,?)';
      $arg_get{'db'}->execute($sql, $inds, '', @arg_get{'user','site'}, @arg_set{'ibex','triaged','admreq'},$arg_get{'site'});
      return $arg_get{'db'}->error()->num() if $arg_get{'db'}->error()->num();
    }
  }

  return;
}

1;
