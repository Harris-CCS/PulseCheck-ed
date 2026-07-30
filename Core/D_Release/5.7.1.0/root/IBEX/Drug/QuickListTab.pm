################################################################################
##
##  Name:   QuickListTab.pm
##
##  Description: creates an object which contains the values and structure needed
##               to render the tabbed quick list for either Med SVC or Prescriptions
##               quick list.
##                      Tab name  => [ { brand  => [ {rxl_fields => rxl_values},
##                                                   {rxl_fields => rxl_values}]
##                                     },
##                                     { brand1 => [ {rxl_fields => rxl_values},
##                                                   {rxl_fields => rxl_values}]
##                                     }
##                                   ],
##                      Tab name2 => [ { brand  => [ {rxl_fields => rxl_values},
##                                                   {rxl_fields => rxl_values}]
##                                     },
##                                     { brand1 => [ {rxl_fields => rxl_values},
##                                                   {rxl_fields => rxl_values}]
##                                     },
##                                   ]
##
##  Methods: new
##           init
##           get_tabs
##
##           _get_drs_org_info
##           _most_used_tab
##           _build_tabs
##           _do_alpha_tabs
##           _do_category_tabs
##           _create_tab_names
##           _build_tab_array
##           _make_id
##           _data_error
##
##  Test: IBEX_Drug_Quick_List_Tab.t
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  38.0
##  Created:  12/8/2008 1:03:17 PM Central Standard Time##
##
################################################################################
package IBEX::Drug::QuickListTab;

use strict;
use feature 'state';

use IBEX::DB;
use IBEX::DrugDB;
use IBEX::Medication;
use IBEX::Utils;

use constant {
  ## drs.shw postion values for tab type
  CATEGORY => 'C',
  ALPHA    => 'A',

  DB_PACKAGE => 'IBEX::DB',

  ## drs.shw location for tab type
  MED_SVC_POSITION => 28,
  RX_POSITION      => 29,

  ## value passed in when calling new method
  RX_LIMIT => 'rx_ql_user_limit',
  MS_LIMIT => 'ms_ql_user_limit',

  ## the type value in the rxl table
  MED_SVC => 'M',
  RX      => 'P',

  ## The ID of Category entries in the 'idx' table
  CATEGORY_ID => 'BC',

  # the ID of the Other category
  CATEGORY_OTHER => '000',

  ## General status for items in tables
  INACTIVE => 'I',

  ## Error ID
  DATA_WRITE_FAIL => 'F',

  ## Tab IDs
  RECALL_ID => 0,
  QUICK_LIST_ID => 1,
  MOST_USED_ID  => 2,
  SEARCH_ALL_ID => 3,
  NON_MEDICATION_ID => 4,
  ERX_FAILURES_ID => 5,
  ERX_CHANGES_ID => 6,
  FIRST_AVAILABLE_ID => 7,
  ERX_REFILLS_ID => 8,

  ## Tab names
  MOST_USED      => 'Most Used',
  NON_MEDICATION => 'Non-Medication',
  QUICK_LIST     => 'Quick List',
  RECALL         => 'Recall',
  SEARCH_ALL     => 'Search All',
  ERX_FAILURES   => 'e-Rx Failures',
  ERX_CHANGES    => 'e-Rx Changes',
  ERX_REFILLS    => 'e-Rx Refills',

  ## CSS classes for the tabs
  CSS_CLASS => 'tab-ql',
  CSS_CLASS_SELECTED => 'tab-ql tab-ql-select macro_Tabselect',
};

################################################################################
##
##  Subname: new
##
##  Parameter(s): (optional) init parameters see comments for inti method
##
##  Return(s): a reference to the IBEX::Drug::QuickListTab object
##
##  Description: creates a IBEX::Drug::QuickListTab object
##               if optional init parameters are passed the init method will be
##               called initializing the object.
##
################################################################################
sub new {
    my $class   = shift;
    my $obj_ref = {};
    bless $obj_ref, $class;

    ## call init if optional init parameters are passed in
    ref $_[0] eq ref {} ? init($obj_ref, %{$_[0]}) : init($obj_ref, @_) if @_;

  return $obj_ref;
}

################################################################################
##
##  Subname: init
##
##  Parameter(s): hash or hash reference with the following key/value pairs
##                  user    => user id
##                  site    => site id
##                  ibex    => ibex number
##                  ql_type => 'P' for prescriptions quick list
##                             'M' for med svc quick list
##                  optional
##                  db => IBEX::DB database handle
##
##  Return(s): reference to the IBEX::Drug::QuickListTab object
##             (Hashes of Arrays of Hashes of Arrays of Hashes)
##
##  Description: creates a IBEX::Drug::QuickListTab object
##
################################################################################
sub init {
  my $self = shift;
  my %params = ref $_[0] eq ref {} ? %{ $_[0] } : @_;

  my $ql_type = ( $params{'ql_type'} eq 'P' || $params{'ql_type'} eq 'M' )
                ? $params{'ql_type'}
                : die("An invalid quick list type has been passed: $params{'ql_type'}\n");

  $self->{'type'} = $ql_type;
  $self->{'user'} = $params{'user'} =~ /\d+/ ? $params{'user'} : die("An invalid user id has been passed: $params{'user'}\n");

  $self->{'site'} = ( $params{'site'} =~ /^\d{1,3}$/ && $params{'site'} > 0 && $params{'site'} < 256 )
                    ? $params{'site'}
                    : die("An invalid site has been passed: $params{'site'}\n");
                   
  $self->{'erx_only'} = $params{'erx_only'};

  my $ibex = $params{'ibex'} =~ /^\d{14}$/ ? $params{'ibex'} : die("An invalid ibex number has been passed: $params{'ibex'}\n");

  ## create db handle if db handle
  $self->{'db'} = ref $params{'db'} eq DB_PACKAGE ? $params{'db'} : IBEX::DB->create();

  ## get user info for quick list
  $self->_get_drs_org_info($ql_type);

  ## find out what type the RX or Med SVC quick list is ('C' - Category or 'A' - Alphabetical)
  $self->{'cat_alpha'} = $ql_type eq RX ? substr( $self->{'shw'}, RX_POSITION, 1 ) : substr( $self->{'shw'}, MED_SVC_POSITION, 1 );

  my @all_meds;
  my %usage_meds;

  # store the medications as they are received and, for entries with a usage count, place them
  # into a hash based on the usage count to allow the sorting to fill the @top_meds
  for (IBEX::Medication->load_quick_list($self->{'db'}, $self->{'user'}, $ibex, $self->{'site'}, $ql_type)) {
    push @all_meds, $_;
    push @{ $usage_meds{ $_->{'usage'} } }, $_ if $_->{'usage'};
  }
  $self->{'med_count'} = @all_meds;

  ## build the most used tab's drug information only if the quick list is larger than the tab user limit
  $self->_most_used_tab( \%usage_meds ) if @all_meds > $self->{'limit'};

  ## collect all the tab's drug information
  $self->_build_tabs( \@all_meds );

  return;
}

################################################################################
##
##  Subname: get_tabs
##
##  Parameter(s): $self - reference to the IBEX::Drug::QuickListTab object
##                0 - a reference to the tab index to select
##                1 - a list of meds for allergy/interaction checking
##
##  Return(s): a hash reference containing the tabs
##
##  Description: goes through the object and returns the tabs
##
################################################################################
sub get_tabs {
    my $self = shift;
    my $selected_tab = shift;
    my $checklist = shift;
    my @tab_selects;
    my $tabs = $self->{'tabs'};

    my $most_used_tab = {'id' => MOST_USED_ID, 'label' => MOST_USED, 'class' => CSS_CLASS()};
    my $ql_tab = {'id' => QUICK_LIST_ID, 'label' => QUICK_LIST, 'class' => CSS_CLASS()};

    # the order of the following check determines the appropriate selection of 'Most Used' or 'Quick List'
    if (exists $tabs->{QUICK_LIST()} && @{$tabs->{QUICK_LIST()}}) {
      push @tab_selects, $ql_tab;
    }
    elsif (exists $tabs->{ MOST_USED() } && @{ $tabs->{ MOST_USED() } }) {
      push @tab_selects, $most_used_tab;
    }

    if ($self->{'type'} eq RX) {
      ## Rx tabs should have Recall, Search All, and Non-med tabs, with recall being hidden
      unshift @tab_selects, {'id' => RECALL_ID, 'label' => RECALL, 'class' => 'cloaked ' . CSS_CLASS()};
      push @tab_selects, {'id' => SEARCH_ALL_ID, 'label' => SEARCH_ALL, 'class' => CSS_CLASS()};
      push @tab_selects, {'id' => NON_MEDICATION_ID, 'label' => NON_MEDICATION, 'class' => CSS_CLASS()} unless $self->{'erx_only'};
      push @tab_selects, {'id' => ERX_FAILURES_ID, 'label' => ERX_FAILURES, 'class' => 'cloaked ' . CSS_CLASS()};
      push @tab_selects, {'id' => ERX_CHANGES_ID, 'label' => ERX_CHANGES, 'class' => 'cloaked ' . CSS_CLASS()};
      push @tab_selects, {'id' => ERX_REFILLS_ID, 'label' => ERX_REFILLS, 'class' => 'cloaked ' . CSS_CLASS()};
    }

    my ($current_tab, $current_tab_label);
    # attach tabs of quick list medication selections
    foreach my $label (sort {lc $a cmp lc $b} keys %{$tabs}) {
      next if $label eq QUICK_LIST || $label eq MOST_USED;
      state $id = FIRST_AVAILABLE_ID;

      my $tab = {'id' => $id, 'label' => $label, 'class' => CSS_CLASS()};
      if ($id == ${$selected_tab}) {
        $current_tab_label = $label;
        $tab->{'class'} = CSS_CLASS_SELECTED;
      }
      push @tab_selects, $tab;

      $id++;
    }

    unless ($current_tab_label) {
      if (${$selected_tab} == MOST_USED_ID) {
        if (exists $tabs->{MOST_USED()}) {
          $current_tab_label = MOST_USED;
          $most_used_tab->{'class'} = CSS_CLASS_SELECTED();
        }
        else {
          ${$selected_tab} = QUICK_LIST_ID;
          $current_tab_label = QUICK_LIST;
          $ql_tab->{'class'} = CSS_CLASS_SELECTED();
        }
      }
      elsif (${$selected_tab} == QUICK_LIST_ID) {
        $current_tab_label = QUICK_LIST;
        $ql_tab->{'class'} = CSS_CLASS_SELECTED();
      }
    }

    # if there are still no tabs, default to an empty 'Quick List' tab
    push @tab_selects, {'id' => QUICK_LIST_ID, 'label' => QUICK_LIST, 'class' => CSS_CLASS()} unless @tab_selects;

    $current_tab = $tabs->{$current_tab_label};
    # use the first tab selection when there is no user selected tab
    unless (${$selected_tab} =~ /\S/ && exists $tabs->{$current_tab_label}) {
      ${$selected_tab} = $tab_selects[0]->{'id'};
      $current_tab = $tabs->{$tab_selects[0]->{'label'}};
    }

    # Prepare the checklist for allergy/interactaion checking
    foreach my $sel (@{$current_tab}) {
      foreach my $brand (keys %{$sel}) {
        unless ($sel->{$brand}[0]->{'dnum'} || $sel->{$brand}[0]->{'ndc'} eq 'ft') {
          my $drugdb = IBEX::DrugDB->new();
          $sel->{$brand}[0]->{'dnum'} = $drugdb->get_drug_id_by_formulation_id( $sel->{$brand}[0]->{'multum'} );
        }
        $checklist->{$sel->{$brand}[0]->{'dnum'}} = $brand if $sel->{$brand}[0]->{'dnum'};
      }
    }

    # Drugs with the same name are not grouped in an accordian if the single Quick List or Most Used tab is selected
    my $do_grouping = ( $selected_tab eq QUICK_LIST_ID || $selected_tab eq MOST_USED_ID ) ? 0 : 1;

    return ($current_tab, $do_grouping, @tab_selects);
}

################################################################################
##
##  Subname: _get_drs_org_info
##
##  Parameter(s): $self        - reference to the IBEX::Drug::QuickListTab object
##                $limit_field - contains the name of the field where the
##                               tab limit is stored
##
##  Return(s): N/A
##
##  Description: collects user and site information to be used in other methods
##
################################################################################
sub _get_drs_org_info {
    my $self    = shift;

    my $limit_field = $self->{'type'} eq RX ? RX_LIMIT : MS_LIMIT;

    ## get the quick list limit and the type of tabs to be used in the quick list
    my $sql = "SELECT $limit_field, shw FROM drs WHERE num = ?";
    my $drs = $self->{'db'}->select_row( $sql, $self->{'user'} );
    $self->{'limit'} = $drs->{$limit_field};
    $self->{'shw'}   = $drs->{'shw'};

    my $error = $self->{'db'}->error();
    $self->_data_error( $error, $sql ) if $error;
    
    my $org = $self->{'db'}->select_row('SELECT * FROM org WHERE site = ?', $self->{'site'});
    $self->{'org'} = $org;
    $self->{'rxcatcs'} = $org->{'rxcatcs'};

    $error = $self->{'db'}->error();
    $self->_data_error( $error, $sql ) if $error;

    return;
}

################################################################################
##
##  Subname: _most_used_tab
##
##  Parameter(s): $self       - reference to the IBEX::Drug::QuickListTab object
##                $usage_meds - reference of a hash of quick_list entries where
##                              the key identifies the usage count and the content
##                              for that key is an array of drugs with that usage
##
##  Return(s): N\A
##             Note: sets the 'Most Used' property in the object
##
##  Description: collects the top X (X = the user limit for each tab) from the
##               rxl table for a user and sets the 'Most Used' property with all
##               the drug information.
##                 'Most Used' => [ { brand  => [ {rxl_fields => rxl_values},
##                                              ],
##                                  },
##                                  { brand1 => [ {rxl_fields => rxl_values},
##                                              ]
##                                  },
##                                ]
##
################################################################################

sub _most_used_tab {
    my $self       = shift;
    my $usage_meds = shift;

    # Create the top_meds array based on the usage up to the limit allowed on the page.
    # The sort is from greatest usage down.
    my @top_meds;
  MED:
    foreach my $usage ( sort { $b <=> $a } keys %{$usage_meds} ) {
        for my $sel ( @{ $usage_meds->{$usage} } ) {
            push @top_meds, $sel;
            last MED if @top_meds >= $self->{'limit'};
        }
    }

   # Order the top meds in alphabetical order for the actual display on the page
    foreach ( sort { lc $a->{'brand'} cmp lc $b->{'brand'} } @top_meds ) {
        push @{ $self->{'tabs'}->{MOST_USED()} }, { $_->{'brand'} => [$_] };
    }

    return;
}

################################################################################
##
##  Subname: _build_tabs
##
##  Parameter(s): $self     - reference to the IBEX::Drug::QuickListTab object
##                $all_meds - array reference of the array returned by the call
##                            to IBEX::Medication->load_quick_list
##
##  Return(s): N\A
##
##  Description: collects all the drugs in a users RX/Med SVC quick list and
##               organizes them setting the property for each tab.
##                 'Tab name' => [ { brand  => [ {rxl_fields => rxl_values},
##                                             ],
##                                 },
##                                 { brand1 => [ {rxl_fields => rxl_values},
##                                             ]
##                                 },
##                               ]
##
################################################################################
sub _build_tabs {
    my $self     = shift;
    my $all_meds = shift;

    my %brand;
    foreach my $med ( @{$all_meds} ) {
        push @{ $brand{ $med->{'brand'} } }, $med;
    }

    if ( $self->{'cat_alpha'} eq ALPHA ) {
        $self->_do_alpha_tabs( \%brand );
    }
    elsif ( $self->{'cat_alpha'} eq CATEGORY ) {
        $self->_do_category_tabs( \%brand );
    }

    return;
}

################################################################################
##
##  Subname: _do_alpha_tabs
##
##  Parameter(s): $self  - reference to the IBEX::Drug::QuickListTab object
##                $drug  - hash reference where the key is the brand for the
##                         drug and the content is an array of hashes of the
##                         drug information pulled from the rxl table
##
##  Return(s): N\A
##
##  Description: Process the RX/Med SVC quick list if the user setting is set to
##               Alphabetical tabs
##
################################################################################
sub _do_alpha_tabs {
    my $self = shift;
    my $drug = shift;

    ## get the total count of drugs in quick list and only create one tab
    ## if the number of drugs is less than tab limit
    if ( $self->{'med_count'} <= $self->{'limit'} ) {
        $self->{'tabs'}->{QUICK_LIST()} = [$drug];
    }
    else {
        $self->_create_tab_names( $self->{'limit'}, $drug );
    }

    return;
}

################################################################################
##
##  Subname: _do_category_tabs
##
##  Parameter(s): $self    - reference to the IBEX::Drug::QuickListTab object
##                $drug    - hash reference where the key is the brand for the
##                           drug and the values is an array of hashes of the
##                           drug information pulled from the rxl table
##
##  Return(s): N\A
##
##  Description: Process the RX/Med SVC quick list if the user setting is set to
##               Categories tabs
##
################################################################################
sub _do_category_tabs {
    my $self = shift;
    my $drug = shift;

    ## get the list of category names to be used when creating the tab names
    my %categories;
    my $sql = "SELECT id,name FROM idx WHERE type = ? AND site=? and status <> ?";
    while ( my $idx_ref = $self->{'db'} ->select_rows( $sql, CATEGORY_ID, $self->{'rxcatcs'}, INACTIVE ) ) {
        $categories{ $idx_ref->{'id'} } = $idx_ref->{'name'};
    }

    my $error = $self->{'db'}->error();
    $self->_data_error( $error, $sql ) if $error;

    ## only create a tab with all the drugs if the number of drugs is less than tab limit no matter what usage
    if ( $self->{'med_count'} <= $self->{'limit'} ) {
        $self->{'tabs'}->{QUICK_LIST()} = [$drug];
    }

    ## set the category to other for all inactive categories
    foreach my $drg ( keys %{$drug} ) {
        foreach ( @{ $drug->{$drg} } ) {
            $_->{'listcat'} = CATEGORY_OTHER unless exists $categories{ $_->{'listcat'} };
        }
    }

    ## group the list of drugs by their categories and process a category at a time
    foreach my $id ( keys %categories ) {
        my %drugs_in_cat = ();    ## hash to store the drugs for a particular category
        foreach my $drg ( keys %{$drug} ) {
            foreach ( @{ $drug->{$drg} } ) {
                push @{ $drugs_in_cat{$drg} }, $_ if $_->{'listcat'} eq $id;
            }
        }

        $self->_create_tab_names( $self->{'limit'}, \%drugs_in_cat, \%categories, $id ) if %drugs_in_cat;
    }

    return;
}

################################################################################
##
##  Subname: _create_tab_names
##
##  Parameter(s): $self  - reference to the IBEX::Drug::QuickListTab object
##                $limit - tab limit for the amount of drugs listed on each tab
##                $drugs - hash reference where the key is the brand for the
##                         drug and the values is an array of hashes of the
##                         drug information pulled from the rxl table
##
##               only passed in when tab type is set to Categories
##               $cat    - hash reference with the category id as the key and
##                           name as the value
##               $cat_id - category id
##
##  Return(s): N\A
##
##  Description: creates the tab properties for the IBEX::Drug::QuickListTab
##                 'Tab name' => [ { brand  => [ {rxl_fields => rxl_values},
##                                             ],
##                                 },
##                                 { brand1 => [ {rxl_fields => rxl_values},
##                                             ]
##                                 },
##                               ]
##
##
## The tabs will only use the first word portion of the brand name including the '-' character.
## This means that there is the potential for having more than the user defined limit of drug
## selections in cases like Tylenol, Tylenol PM, Tylenol Extra Strength, etc. where that entire
## group of drugs would go under a tab with the single name 'Tylenol'.
##
## Note: The use of 'our' for the $limit and @tab is required
##    to share those variables properly with the _build_tab_array subroutine due to
##    sharring issues in perl. There should never be any reason for this code to do
##    any calls to methods or subroutines where this would cause conflicts.
##
################################################################################
sub _create_tab_names {
    my $self = shift;
    our $limit = shift;

    my ( $drugs, $cat, $cat_id ) = @_;

    my @drugs = sort { lc($a) cmp lc($b) } keys %{$drugs};
    ## if the tab type is categories and the number of drugs is less than or equal to the tab limit
    ## then just create the tab using the category as the tab name and return
    if ( @drugs < $limit && $cat->{$cat_id} ) {
        push @{ $self->{'tabs'}->{ $cat->{$cat_id} } }, { $_ => $drugs->{$_} } foreach (@drugs);
        return;
    }

    # Build the content of a single tab.
    #
    # The initial call to this subroutine supplies a the list of drugs to that will be used to
    # fill the current tab that is being generated. Each recursion will build a smaller array of
    # items to be placed in the tab until no more items can be added to the tab.
    #
    # This routine does not make any determination of what tab id strings will be assigned to the tab.

    our @tab; # The current tab content (this is cleared after each tab is built).

    sub _build_tab_array {
        my ( $depth, $drug_list ) = @_;

        # Check for drugs to be processed based on the current depth of recursion
        # This will always have information on the initial call.
        # When there are no drugs in recursion, this identifies that no additional drugs from the
        # array of drugs can be fit onto the current tab tab. Each return needs to rebuild the
        # base array for the creation of the next tab.
        return 0 if !@{$drug_list};

        # The group of drugs based on the current recursion level will fit on the current tab
        # being built. Append the current drug list to the tab and clear the current list.
        # by returning a 1, continuing recursion for any remaining drugs in its drug array.
        if ( ( @tab + @{$drug_list} ) <= $limit ) {
            push @tab, @{$drug_list};
            @{$drug_list} = ();
            return 1;
        }

        # The drug list for this level of recursion could not fit in the tab. Use the substring
        # of the first word of the brand name of the next drug on the list based on the depth
        # of recursion to gather all drugs starting with that string into a new array. It is
        # used in finding a group of drugs that can be attached to the current tab. If the match
        # name is shorter than the current depth because of a space character or other character
        # we exclude, no more drugs from the working list can be placed on the tab.
        my @local_drugs;
        my $match;
        if ( $drug_list->[0] !~ /^([-\S]{$depth})/ ) {
            $depth--;
            push @local_drugs, shift @{$drug_list} while $drug_list->[0] =~ /^[-\S]{$depth}[^-\S]/;

            if ( !@local_drugs || ( @tab + @local_drugs ) > $limit ) {
                unshift @{$drug_list}, @local_drugs;
                return 0;
            }
        }
        else {
            # find the match based on current depth
            $match = $1;

            # Move the drugs from the list for the current level of recursion onto a local array
            # to be used by the next level of recursion.
            push @local_drugs, shift @{$drug_list} while $drug_list->[0] =~ /^\Q$match/i;
        }

        # Perform a recursion with the next level of depth to see if the local drug list will fit on the tab
        # Each recursion reduces the number of drugs from the front of the main list to be placed on the tab.
        #
        # If the return_code is 1, the drugs at the current level were placed on the tab and upon the return
        # from recursion attaching of drugs will continue until no more drugs can be attached to the tab.
        #
        # If the return code is 0, no more drugs from the current drug list can be placed on the tab.
        #
        # If no drugs were placed on the tab array ( $return_code will always be 0 if this occurs ), there
        # were more drugs with the same matched portion than will fit based on the user specified limit.
        # When creating the tab list, an additional check is necessary to stop when the condition of the next
        # name in the base list is longer than the match (ie. 'Aspir Mox', etc. all under 'Aspir', and the
        # next entry is 'Aspirin').
        #
        # This is an exception condition where all drugs with the same matched portion are places in a tab
        # that uses that header portion of the name as the tab selector name.
        #
        # The drugs that remain on the current levels drug list are placed back at the front of the next lower
        # levels drug list.
        my $return_code = _build_tab_array( $depth + 1, \@local_drugs );

        if ( !@tab ) {
            while ( lc( substr( $local_drugs[0], 0, $depth ) ) eq lc($match) ) {
                last if substr( $local_drugs[0], $depth, 1 ) =~ /[\S\-]/;
                push @tab, shift @local_drugs;
            }
            $return_code = 0;    # The full tab has been loaded, so exit to make the tab
        }
        unshift @{$drug_list}, @local_drugs;

        return $return_code;
    }

    my $previous_last_id = ' ';    # needs to be a 'blank to have the first check work properly
    while ( @drugs > 0 ) {
        # Build the contents of a single tab.
        # Each call will attempt to attach some drugs to the current tab being generated.
        # As long as the return code is not 0, another attempt is made.
        # If the return code is 0, no more drugs can be attached to the tab.
        while ( my $rc = _build_tab_array( 1, \@drugs ) ) { }

        # Build the text of the tab selectors
        #
        # Use only the first word portion of the first tab selection, last tab selectio and the
        # selection that will be the first id on the next tab.
        $tab[0] =~ /^([-\S]*)/;
        my $first_sel = $1;
        $tab[-1] =~ /^([-\S]*)/;
        my $last_sel = $1;
        $drugs[0] =~ /^([-\S]*)/;
        my $next_sel = $1;

        # Calculate the first and last id values for the current tab.
        # Each is based on the adjacent id's from the previous/current/next tab appropriatelly.
        my $first_id = _make_id( $previous_last_id, $first_sel, $last_sel );
        my $last_id  = _make_id( $first_id,         $last_sel,  $next_sel );
        $previous_last_id = $last_sel;

        my $tabname = $cat->{$cat_id} ? $cat->{$cat_id} . " :" : '';
        $tabname = ( lc($last_id) eq lc($first_id) ) ? $first_id : "$first_id - $last_id";

        foreach (@tab) {
            if ( $cat->{$cat_id} ) {
                push @{ $self->{'tabs'}->{ $cat->{$cat_id} . ": $tabname" } }, { $_ => $drugs->{$_} };
            }
            else {
                push @{ $self->{'tabs'}->{$tabname} }, { $_ => $drugs->{$_} };
            }
        }
        @tab = ();
    }
    return;
}

################################################################################
##
##  Subname: _data_error
##
##  Parameter(s): $data_error - database error string
##                $sql        - sql statement that caused the error
##
##  Return(s): N\A
##
##  Description: checks to see if an error has occurred from executing an sql
##               statement and create a dtfl entry and call wlr
##
################################################################################
sub _data_error {
    my ( $self, $data_error, $sql ) = @_;

    IBEX::Utils::dtfl( $sql, $data_error, '', $self->{'site'} );
    IBEX::Utils::wlr(DATA_WRITE_FAIL);
}


# Function: Determine what the tab id should be based on the previous and next ids.
#
# Inputs:
#  $prev_id : the max length id from the previous id creation
#  $this_id : the max length id to be calculated
#  $next_id : the max length id form the string that will be the folloing tab id
#
# Return:
#  The substring of $this_id which will be used as the current id being calculated for a tab
sub _make_id {
    my ( $prev_id, $this_id, $next_id ) = @_;

    # find the point of the first mismatch between the previous id and this id
    # save the id_length in case the next id requires a longer id than the previous id
    my $max_length = ( length $prev_id > length $this_id ) ? length $prev_id : length $this_id;
    my $id_length = 1;
    while ( $id_length < $max_length ) {
        last if lc substr( $prev_id, 0, $id_length ) ne lc substr( $this_id, 0, $id_length );
        $id_length++;
    }

    # find the point of mismatch between this id and the next id if it is greater than the
    # previous point of mismatch
    $max_length = ( length $this_id > length $next_id ) ? length $this_id : length $next_id;
    while ( $id_length < $max_length ) {
        last if lc substr( $this_id, 0, $id_length ) ne lc substr( $next_id, 0, $id_length );
        $id_length++;
    }

    # return the portion of the current id to be used in the tab
    return ( substr $this_id, 0, $id_length );
}

1;
