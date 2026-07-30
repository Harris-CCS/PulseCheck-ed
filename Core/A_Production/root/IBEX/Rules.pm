use strict;

## Package - IBEX::Rules
##
## Purpose - Creates an object to get information associated with the Insight ED Rules Engine
##
## Methods
##  new                 - Creates a new IBEX::Rules object
##  get_error
##  get_events
##  get_link_ids
##  get_link_info
##  get_root_dir        - Returns the directory location where the Rules Engine is located
##  get_rule_table
##  get_ruleset
##  save_error
##  save_ruleset
##
## Tests - IBEX_Rules.t
package IBEX::Rules;

use IBEX::DB;

## Method - new
##
## Purpose - Creates a new IBEX::Rules object
##
## Parameters:
##   0 - class (IBEX::Rules)
##   1 - database handle
##   2 - Pointer to the systems 'org' information
##
## Returns - A reference to an IBEX::Rules object
sub new {
  my ( $class, $db, $org ) = @_;
  return unless $db;
  my $self = {};
  bless $self, $class;
  $self->{ 'db' }  = IBEX::DB->allocate( $db );
  $self->{ 'org' } = $org;
  return $self;
}

## Method - get_events
##
## Purpose - Return an array of the Rules that have fired for a patient
##
## calling Parameters:
##   0 - 'site' of the patient
##   1 - 'ibex' number for the patient
##   2 - 'D' for Department or 'P' for Patient rules
##   3 - 'all' for Active and Inactive events, anything else for only Active events
##
## Returns - an array of events for each rule triggered based on the input parameters
sub get_events {
  my ( $self, $site, $ibex, $type, $flag, $includelinkedgroup ) = @_;
  my @events;
  my $sel_flag = ( $flag ) ? "AND ($flag='Y'" : '';
  $sel_flag = ( $includelinkedgroup ) ? "$sel_flag OR haslinkedgroup = 'Y')" : ( ($sel_flag) ? $sel_flag . ")" : "" );
  my $sql =
    "SELECT * FROM rul WHERE ibex='$ibex' AND site=$site AND type='$type' $sel_flag ORDER BY trxdate DESC";
  while ( my $res = $self->{ 'db' }->select_rows( $sql ) ) {
    push @events, $res;
  }
  $self->{ 'events' } = \@events;
  @events;
}

## Method - get_root_dir
##
## Purpose - Return the directory where the Rules Engine config file and libruleset.ibx file exist
##
## calling Parameters:
##   none
##
## Returns - The directory where the Rules Engine config file and libruleset.ibx file exist
sub get_root_dir {
  my $self = shift;
  my $org =
    $self->{ 'db' }
    ->select_row( "SELECT rules_path FROM org WHERE site=1" );
  return $org->{ 'rules_path' };
}

## Method - get_ruleset
##
## Purpose - Return the ruleset object for the specified rule file
##
## calling Parameters:
##   1 - $rules_file, the full path is built using information from the 'org' information
##   2 - $inact_inact identifies whether the inactive rules should be loaded as well as the active ones
##
## Returns - An object containing the rule information and methods to access the data
sub get_ruleset {
  my ( $self, $rules_file, $inc_inact ) = @_;
  my $xml_file = "$self->{'org'}->{'root'}inc$IBEX::DIR$self->{'org'}->{'site'}$IBEX::DIR$rules_file";
  return undef if !-e $xml_file;
  $self->{ 'xml_file' } = $xml_file;
  my $root_dir = $self->get_root_dir();
  require $root_dir . '\\libruleset.ibx';
  $self->{ 'ruleset' } = IBEX::RULESET->new( $xml_file, $inc_inact );
  $self->{ 'ruleset' };
}
## Method - get_error
##
## Purpose - Return error text from the ruleset object
##
## calling Parameters:
##   none
##
## Returns - error text from the ruleset object
sub get_error {
  $IBEX::RULESET::ERROR;
}

## Method - save_ruleset
##
## Purpose - Save the contents of a ruleset in the file from which the info was originally read
##
## calling Parameters:
##   none
##
## Returns - the results as returned from 'write_to_file'
sub save_ruleset {
  my $self = shift;
  return undef if !$self->{ 'xml_file' } or !$self->{ 'ruleset' };
  $self->{ 'ruleset' }->write_to_file( $self->{ 'xml_file' } );
}
## Method - save_error
##
## Purpose - Return error text from the ruleset object
##
## calling Parameters:
##   none
##
## Returns - error text from the ruleset object
sub save_error {
  $IBEX::RULESET::ERROR;
}

use IBEX::Permission;
our %links = (
              'c1' => {
                        'link' => 'ibex4p.ibx?',
                        'name' => 'Medication Services',
                        'perm' => IBEX::Permission::MEDICATION_SVC()
                      },
              'c2' => {
                        'link' => 'ibex07.ibx?',
                        'name' => 'Prescription Writer',
                        'perm' => IBEX::Permission::PRESCRIPTIONS()
                      },
              'c3' => {
                        'link' => 'ibex1s.ibx?aorm=R&',
                        'name' => 'Medication Reconciliation',
                        'perm' => IBEX::Permission::MED_RECONCILIATION()
                      },
              'c4' => {
                        'link' => 'ibex93.ibx?',
                        'name' => 'Discharge Instructions',
                        'perm' => IBEX::Permission::INSTRUCTIONS()
                      },
              'c5' => {
                        'link' => 'ibex4d.ibx?',
                        'name' => 'Final Diagnosis',
                        'perm' => IBEX::Permission::FINAL_DIAGNOSIS()
                      },
              'c6' => {
                        'link'    => 'ibex1s.ibx?aorm=A&',
                        'name'    => 'Allergies',
                        'perm'    => IBEX::Permission::ALLERGIES(),
                        'allowed' => \&IBEX::Permission::is_at_least_read,
                      },
              'c7' => {
                        'link' => 'ibex70.mpex?f=c&',
                        'name' => 'Chart Coding',
                        'perm' => IBEX::Permission::CHART_CODING()
                      },
              'c8' => {
                        'link' => 'ibex5b.mpex?w=f&form=full&',
                        'name' => 'Forms',
                        'perm' => IBEX::Permission::FORMS()
                      },
              'c9' => {
                        'link' => 'ibex5b.mpex?w=c&form=full&',
                        'name' => 'Copies',
                        'perm' => IBEX::Permission::FORMS()
                      },
              'c10' => {
                         'link' => 'ibex83.ibx?',
                         'name' => 'Flowsheet',
                         'perm' => IBEX::Permission::FLOWSHEET()
                       },
              'c11' => {
                         'link' => 'ibex13.ibx?',
                         'name' => 'Timers',
                         'perm' => IBEX::Permission::CHANGE_PATIENT()
                       },
              'c12' => {
                         'link' => 'ibex11.ibx?',
                         'name' => 'Disposition',
                         'perm' => IBEX::Permission::DISPOSITION()
                       },
              'c13' => {
                         'link' => 'ibex44.ibx?',
                         'name' => 'Patient Data',
                         'perm' => IBEX::Permission::CHANGE_PATIENT()
                       },
              'c14' => {
                         'link' => 'ibex6a.ibx?',
                         'name' => 'Orders',
                         'perm' => IBEX::Permission::ORDERS()
                       },
              'c15' => {
                         'link' => 'ibex70.mpex?f=t&',
                         'name' => 'My Tasks',
                         'perm' => IBEX::Permission::ORDERS()
                       },
              'c16' => {
                         'link' => 'ibex1v.ibx?',
                         'name' => 'Imaging',
                         'perm' => IBEX::Permission::IMAGING()
                       }
            );

## Method - get_link_list
##
## Purpose - Return information for the selection of rules links for specific rules
##
## calling Parameters:
##   none
##
## Returns - Address of a hash where the key stored in the rule identified the name used in a selection list.
sub get_link_ids {
  my $self = shift;

# For the fixed links, the entire selector to acces the page only needs 'p=<ibex>' appended in the viewing sections
# For the Chart Templates, all that is provided is the 'nct' number, and the viewing program does the rest.
  my %link_info;
  foreach ( keys %links ) {
    $link_info{ $links{ $_ }->{ 'name' } } = $_;
  }
  my $sql =
    "SELECT DISTINCT tname,num FROM nct WHERE site=$self->{'org'}->{'nctcs'} AND status='A' AND readonly<>'Y' AND ((num<399 and doctype='CORE' and readonly='N') OR  num > 399)";
  while ( my $res = $self->{ 'db' }->select_rows( $sql ) ) {
    $link_info{ $res->{ 'tname' } } = $res->{ 'num' };
  }
  return \%link_info;
}

## Method - get_link_info
##
## Purpose - Return information for the links based on the key based on permissions of the user
##
## calling Parameters:
##   1 - pointer to the rule object used for selecting the link info
##   2 - the 'ibex' number of the patient
##   3 - the id of the user which is used to check permissions
##   4 - pointer to the 'drs' information for permission checking.
##
## Returns
##   1) the 'href' information
##   2) the name used for the link
##   3) the 'target' of the href
sub get_link_info {
  my( $self, $rule, $ibex, $user, $drs ) = @_;
  my $perm = IBEX::Permission->new( $drs->{'grid'} );
  my $num  = $rule->{'meta'}->{'chart_num'};
  chomp $num;
  if ( $num =~ /^\d+$/ ) {    # a chart template is linked to this rule
    my $res =
      $self->{'db'}->select_row( "SELECT rwx,tname FROM nct WHERE num=$num AND site=$self->{'org'}->{'nctcs'}" );
    return ( undef, undef ) if ( !$perm->is_write( $res->{'rwx'} ) );

    return ( "ibex4b.mpex?w=w&p=$ibex&n=$num", $res->{'tname'}, 'TARGET=right' );
  }
  elsif ( $num =~ /\S/ ) {    # a core template is linked to this rule
    if ( !exists $links{$num}->{'allowed'} || ref $links{$num}->{'allowed'} ne 'CODE' ) {
      $links{$num}->{'allowed'} = \&IBEX::Permission::is_write;
    }

    return ( undef, undef ) unless $links{$num}->{'allowed'}->( $perm, $links{$num}->{'perm'} );

    if ( $links{$num}->{'link'} eq 'ibex6a.ibx?' ) {
      ## If 'Automatically select the order on order screen' check box is checked then display
      ## the service or services to be ordered for the rule else just display the orders page.
      if ( $rule->{'flags'}->{'auto_check'} ) {
        return ( $links{$num}->{'link'} . "r=$rule->{'id'}&p=$ibex", $links{$num}->{'name'}, 'TARGET=_parent' );
      }

      return ( $links{$num}->{'link'} . "p=$ibex", $links{$num}->{'name'}, 'TARGET=_parent' );
    }

    return ( $links{$num}->{'link'} . "p=$ibex", $links{$num}->{'name'}, 'TARGET=_parent' );
  }
  return ( undef, undef );
}

sub get_groups {
  my $self = shift;
  my $altcode = shift;
  
  my ($sql, @vals, %data);

  #get Group Type
  $sql = 'SELECT num,name,altcode FROM cde WHERE type=? AND site = ? AND status = ? AND altcode in (' . join(',', (('?') x @{ $altcode })) . ')';
  my $cs_site = IBEX::CodeShare->new($self->{ 'db' }, $self->{'org'}->{'site'})->get_cs_site(IBEX::CodeShare::SERVICE());
  my $site = $cs_site || $self->{'org'}->{'site'};
  push @vals, 'T', $site, 'A', @{$altcode};
  
  while (my $res = $self->{ 'db' }->select_rows($sql, @vals)) {
    $data{$res->{'num'}} = $res;
  }

  #get Group
  foreach my $grptype (keys %data) {
    @vals = ();
    $sql = "SELECT num,status,name,grptype,altcode,color FROM cde WHERE grptype=? AND type=? AND site = ? AND status=? AND name NOT LIKE 'Blank%' ORDER BY LOWER(name) ASC";
    push @vals, $grptype, 'G', $site, 'A';
    
    while (my $res = $self->{ 'db' }->select_rows($sql, @vals)) {
      $res->{'linktogroup_name'} = $res->{'name'} . ' (' . %{$data{$grptype}}->{'name'} . ')';
      push @{$data{$grptype}->{'groups'}}, $res;
    }  
  }
  
  return \%data;
}

sub get_group_name {
  my $self = shift;
  my $num = shift;

  my $group = $self->{ 'db' }->select_row("SELECT name,grptype FROM cde WHERE num=$num AND status='A'");
  my $grouptype = $self->{ 'db' }->select_row("SELECT altcode FROM cde WHERE num=$group->{'grptype'}");

  if ($grouptype->{'altcode'} eq 'C') { return ("Orders - " . $group->{'name'}); }
  if ($grouptype->{'altcode'} eq 'M') { return ("Medications - " . $group->{'name'}); }

  return undef;
}

sub get_group_link_info {
  my( $self, $rule, $ibex, $user, $drs ) = @_;
  my $perms = IBEX::Permission->new( $drs->{'grid'} );
  my $num  = $rule->{'meta'}->{'group_num'};
  chomp $num;

  if ( $num =~ /^\d+$/ ) {    # a chart template is linked to this rule
    my $group_name = $self->get_group_name($num);
    if ($group_name =~ /^Orders/) {
      #pathway - check permission
      return ( undef, undef ) unless ($perms->is_write(IBEX::Permission::ORDERS()));
      return ( "ibex6a.ibx?p=$ibex&m=pathway&n=$num", $group_name, 'TARGET=_parent' );
    } elsif ($group_name =~ /^Medications/) {
      #medication service - check permission
      return ( undef, undef ) unless ($perms->is_write(IBEX::Permission::MEDICATION_SVC()));
      return ( "ibex4p.ibx?p=$ibex&cpw=$num", $group_name, 'TARGET=_parent' );
    }
  }
  return ( undef, undef );
}

## Method - get_rule_table
##
## Purpose - Return information for the links based on the key based on permissions of the user
##
## calling Parameters:
##   1 - pointer to the rule object used for selecting the link info
##   2 - the site to be used for the operations
##   2 - the 'ibex' number of the patient
##   3 - the id of the user which is used to check permissions
##   4 - pointer to the 'drs' information for permission checking.
##
## Returns: pointer to an array of hash elements containing the rule name, description, href and link name
sub get_rule_table {
  my ( $self, $site, $ibex, $flag_type, $user, $drs, $includelinkedgroup ) = @_;
  my @events = $self->get_events( $site, $ibex, 'P', $flag_type, $includelinkedgroup );
  return if !@events;
  my $ruleset = $self->get_ruleset( 'ibexrules.xml', 1 );
  return if !$ruleset;
  my @rules;
  foreach ( @events ) {
    next if $_->{ 'status' } ne 'A';
    my $rule = $ruleset->get_rule_by_id( $_->{ 'ruleid' } );
    unless ( $rule ) {
      $rule->{ 'name' }             = $_->{ 'rulename' };
      $rule->{ 'long_description' } = '[RULE NOT FOUND]';
    }
    $rule->{ 'risk_rule' } = $_->{'risk_rule'} eq 'Y' ? 1 : 0;
    push @rules, $rule;
  }
  return if !@rules;
  use locale;
  my @rules_array;
  foreach ( sort { lc( $a->{ 'name' } ) cmp lc( $b->{ 'name' } ) } @rules ) {
    my( $link_href, $link_name, $link_target ) = $self->get_link_info( $_, $ibex, $user, $drs );
    my $num = $_->{ 'meta' }->{ 'chart_num' };
    if ( $link_href && $num =~ /^\d+$/ ) {
      $link_href =~ s/\?/<qq>/;    # format the link that ibex70 will re-construct for the working pane of the window
      $link_href =~ s/\=/<eq>/g;
      $link_href =~ s/&/<amp>/g;
      $link_href = "ibex70.mpex?f=d&w=prog&prog=$link_href";
    }
    
    my $gnum = $_->{ 'meta' }->{ 'group_num' };
    my ($glink_href, $glink_name, $glink_target);
    if ($gnum =~ /^\d+$/) {
      ( $glink_href, $glink_name, $glink_target ) = $self->get_group_link_info( $_, $ibex, $user, $drs );
    }
    
    push @rules_array,
      {
        'rule_name' => $_->{ 'name' },
        'descrip'   => $_->{ 'long_description' },
        'href'      => $link_href,
        'link_name' => $link_name,
        'risk_rule' => $_->{ 'risk_rule' },
        'group_href'      => $glink_href,
        'group_link_name' => $glink_name
      };
  }
  return ( @rules_array ? \@rules_array : undef );
}

1;
