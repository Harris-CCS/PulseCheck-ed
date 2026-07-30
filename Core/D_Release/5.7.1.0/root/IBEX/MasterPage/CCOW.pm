use strict;

# Package: IBEX::MasterPage::CCOW
#
# Purpose: MasterPage object to draw CCOW object
#
# Methods: ccow
#          get_ccow_object
#          use_ccow
#          _ccow_time
#          _make_ccow_input
#
# Test: IBEX_MasterPage_CCOW.t

package IBEX::MasterPage::CCOW;

use IBEX::OrgOptions;
use IBEX::Time;
use IBEX::RenderObject::Element;
use IBEX::MasterPage::Constants qw(:all);

use base 'IBEX::MasterPage::Expander';


use constant {
    ERROR_PAGE    => 'ibex1h',
    ERROR_INDEX   => 1,
    SITELIC_INDEX => 3,
};

# Settings for CCOW hidden input fields
use constant CCOW_INPUTS => {
    'CCOWEXCEPT'  => 'EXCEPT', ## Don't follow patient context
    'CCOWNOTHING' => 'NOTHING', ## Display CCOW, but don't do anything
    'CCOWCHK'     => { 'table' => 'pat', 'field' => 'ibex' }, ##
    'CCOWIBEX'    => { 'table' => 'pat', 'field' => 'ibex' }, ## ibex number
    'CCOWMEDREC'  => { 'table' => 'pat', 'field' => 'medrec' }, ## Medical Record number
    'CCOWACCTNUM' => { 'table' => 'pat', 'field' => 'acctnum' }, ## Account Number
    'CCOWPID'     => { 'table' => 'pat', 'field' => 'person' }, ## Person ID
    'CCOWSSN'     => { 'table' => 'pat', 'field' => 'ssn' }, ## SSN
    'CCOWUSR'     => '', ## Current user
    'CCOWSITE'    => { 'table' => 'org', 'field' => 'site' }, ## Current site
    'CCOWSUFF'    => { 'table' => 'org', 'field' => 'ccowsuffix' }, ## Suffix needed to for PulseCheck to identify users and patients
    'CCOWPAGE'    => { 'table' => 'org', 'field' => 'ccowpage' }, ## Page CCOW navigates to and error handler, pipe-delimited
    'CCOWDATE'    => '', ## Date in a format CCOW uses
    'DBGMODE'     => 'Y', ## CCOW is in debug mode, creating a file in the Windows temp directory for the user
};

# Method:  ccow
# Purpose: Once included, always use ccow
# Params:  none
# Returns: true
sub ccow {
    return 1;
}

# Method:  get_ccow_object
# Purpose: Create a RenderObjectElement for the ccow object
# Params:  none
# Returns: RenderObjectElement
sub get_ccow_object {
    my $self = shift;

    my $ccow = IBEX::RenderObject::Element->new('div', {
      'id'    => 'header_ccow',
      'class' => 'header_ccow',
    });

    ## The CCOW error page is probably ibex1h, but it is technically a setting
    ##   in the org table, so we need to find out what it is.
    my $ccow_error_page = ERROR_PAGE();
    if (my @ccow_pages = split /\|/, $self->org->get_field('ccowpage')) {
        $ccow_error_page = $ccow_pages[ERROR_INDEX()];
        $ccow_error_page =~ s/\.\w+$//;
    }

    ## Don't follow patient context before we've logged in or if we are on the error page
    if ($self->page_in_list(LOGIN_SCREEN(), $ccow_error_page)) {
        $ccow->append_child($self->_make_ccow_input('CCOWEXCEPT'));
    }
    ## During a failed CCOW login, don't continue to try to log in
    elsif ($self->page_in_list(LOGIN_HANDLER())) {
        $ccow->append_child($self->_make_ccow_input('CCOWNOTHING'));
    }

    if ( $self->ibex ) {
        # Skip screens that are patient screens BUT were not navigated to WITH a patient (i.e. got patient from drs.ibex)
        if ($self->page_in_list(PATIENT_NO_IBEX_PAGES()) && $ENV{'QUERY_STRING'} =~ /(?:^|&)[pc]=(?!\d{14})/) {
            $ccow->append_child($self->_make_ccow_input('CCOWCHK'));
        }

        ## Set up the patient identifiers used by CCOW
        foreach my $input ( 'CCOWIBEX', 'CCOWMEDREC', 'CCOWACCTNUM', 'CCOWPID', 'CCOWSSN' ) {
            $ccow->append_child($self->_make_ccow_input($input));
        }
    }

    if ( $self->user ) {
        my @ccow_suffix = split /\|/, $self->org->get_field('ccowsuffix');
        $ccow->append_child($self->_make_ccow_input('CCOWUSR', $ccow_suffix[SITELIC_INDEX()].$self->user));
    }

    foreach my $input ( 'CCOWSITE', 'CCOWSUFF', 'CCOWPAGE' ) {
        $ccow->append_child($self->_make_ccow_input($input));
    }
    $ccow->append_child($self->_make_ccow_input('CCOWDATE', $self->_ccow_time));
    
    if ( $self->org->get_org_option(IBEX::OrgOptions::CCOW_AVAIL_DEBUG()) eq IBEX::OrgOptions::DEBUG() ) {
        $ccow->append_child($self->_make_ccow_input('DBGMODE'));
    }

    ## Set up the clsid for displaying the CCOW ActiveX control
    my ( $CLSID, $CDBASE ) = split /\|/, $self->org->get_field('ccowclsid');
    (my $CODEBASE, $CDBASE) = split '=', $CDBASE, 2;
    $CDBASE =~ tr/"//d;

    $ccow->append_child('object', {
      'classid' => 'clsid:'.$CLSID,
      $CODEBASE => $CDBASE,
      'id'      => 'ccow_control',
    });

    return $ccow;
}

# Method:  use_ccow
# Purpose: Once included, always use ccow
# Params:  none
# Returns: true
sub use_ccow {
    return 1;
}

# Method:  _ccow_time
# Purpose: Create a timestamp formatted for ccow
# Params:  none
# Returns: ccow formatted time
sub _ccow_time {
    my $self = shift;
    my ( $SS, $MN, $HH, $DD, $MM, $YY ) = IBEX::Time::formatted_times();
    my $CENT = substr( $YY, 0, 2 );
    $YY = substr( $YY, -2 );
    my $CCOWDATE = $MM . $HH . $CENT . $DD . $YY;    #special date formulation... no IBEX::Time package
    return $CCOWDATE;
}

# Method:  _make_ccow_input
# Purpose: Create a RenderObjectElement for a ccow hidden input field
# Params:  0: ccow input id
#          1: value (optional)
# Returns: RenderObjectElement
sub _make_ccow_input {
    my $self = shift;
    my $id = shift;
    my $value = shift;

    return if !exists CCOW_INPUTS()->{$id};

    if (!$value) {
        if (!ref CCOW_INPUTS()->{$id}) {
            $value = CCOW_INPUTS()->{$id};
        }
        elsif (my $table = CCOW_INPUTS()->{$id}->{'table'}) {
            $value = $self->$table->get_field(CCOW_INPUTS()->{$id}->{'field'});
            $value =~ s/^\s*//;
            $value =~ s/\s*$//;
        }
    }

    return IBEX::RenderObject::Element->new('input', {
            'name'  => $id,
            'type'  => 'hidden',
            'value' => $value,
            'id'    => $id,
        });
}

1;
