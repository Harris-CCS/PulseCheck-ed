use strict;
package IBEX::Patient::HeaderBar;

# Package: IBEX::Patient::HeaderBar
#
# Purpose: Build the Patient header bar
#
# Methods: new
#          get_display
#          param
#          _add_col_pipe
#          _add_row_pipe 
#          _get_callback
#          _get_clinician
#          _get_comments
#          _get_dispo
#          _get_done
#          _get_pmd
#          _get_rntimer
#          _get_vs_field
#          _list_to_values
#          _make_cell
#          _make_los_cell
#          _make_empty_cell
#          _make_name_cell
#          _make_row
#          _make_section
#          _make_sub_cells
#          _make_table
#          _pat
#
# Test:   IBEX_Patient_HeaderBar.t

use IBEX::CustomIndicators;
use IBEX::Escape;
use IBEX::Time;
use IBEX::OrgOptions;
use IBEX::Patient;
use IBEX::Patient::Constants qw(:all);
use IBEX::Patient::Field;
use IBEX::Patient::Value;
use IBEX::PatientIndicators;
use IBEX::RenderObject;
use IBEX::RenderObject::Element;

use constant {
    # parameter constants
    PARAMS     => 'params',
    COL_PIPE   => 'col_pipe',
    ROW_PIPE   => 'row_pipe',

    # CELL description constants
    LABEL      => 'label',
    VALUE      => 'value',
    CELL       => 'cell',
    PROC       => 'proc',

    # on off
    OFF   => '0',
    ON    => '1',

    # code ref 
    REF_CODE => 'CODE',
};

# default settings
use constant PARAM_DEFAULT => {
    AERIAL()     => OFF(),
    NO_LINK()    => OFF(),
    CHART_LOCK() => OFF(),
    COL_PIPE()   => ON(),
    ROW_PIPE()   => OFF(),
};

# Definition for each section the Header Bar display
#   Each cell needs to be defined in the CELLS constant below
#   A cell in a row declared as an arrayref of cells displays the cells without a divider
use constant SECTIONS => {
    PAT() => [
        [NAME(),        BED(),          COMPLAINT(),    [VSBP(),VSRESP(),VSO2()]],
        [MEDREC(),      GENDERAGEDOB(), ORDERS(),       [VSPULSE(),VSTEMP(),VSPAIN()]],
        [ACCTNUM(),     WEIGHTHEIGHT(), DONE(),         VSMAP(), VSEND_TIDAL(), COMMENT()],
    ],
    HST() => [
        [NAME(),                GENDERAGEDOB(), COMPLAINT(),    TRIAGE(),  ACUITY()],
        [[MEDREC(),ACCTNUM()],  WEIGHTHEIGHT(), DISPO_FIELDS(),  EXITDATE(), EMPTY()],
    ],
    AERIAL() => [
        [MD_FIELDS(),          CALLBACK(),     PMD(),          ROOMTIMER(),    RNTIMER()],
        [RN_FIELDS(),          CUSTOM(),       DISPO_FIELDS(), DISPO(),        LOS()],
    ],
};

use constant SECTIONS_CANADIAN => {
    PAT() => [
        [NAME(),        BED(),          COMPLAINT(),    [VSBP(),VSRESP(),VSO2()]],
        [[MEDREC(),ACCTNUM()],      GENDERAGEDOB(), ORDERS(),       [VSPULSE(),VSTEMP(),VSPAIN()]],
        [CUSTINSID(),    WEIGHTHEIGHT(), DONE(),     VSMAP(), VSEND_TIDAL(), COMMENT()],
    ],
    HST() => [
        [NAME(),                GENDERAGEDOB(), COMPLAINT(),    TRIAGE(),  ACUITY()],
        [[MEDREC(), ACCTNUM()],  WEIGHTHEIGHT(), DISPO_FIELDS(),  EXITDATE(), EMPTY()],  
        [CUSTINSID(),EMPTY(),EMPTY(),EMPTY(),EMPTY()],
    ],
    AERIAL() => [
        [MD_FIELDS(),          CALLBACK(),     PMD(),          ROOMTIMER(),    RNTIMER()],
        [RN_FIELDS(),          CUSTOM(),       DISPO_FIELDS(), DISPO(),        LOS()],
    ],
};

# Definition for each cell
#     bypass mode - definition is a ref to a method
#                   the method will make the whole cell
#                   it must take a param of IBEX::RenderObject::Element and append the whole cell
#     field explanations:
#         LABEL - Display label (required)
#         VALUE - Retrieve value (default: IBEX::Patient->get_field):
#                     coderef - Method in this package
#                     string  - Method in IBEX::Patient
#                 the method will be sent a parameter of the cell name
#                 it must create and return one of the following:
#                     string   - value retrieved
#                     arrayref - list of IBEX::Patient::Values or value strings
#                     hashref  - values field is list of IBEX::Patient::Values or value strings
#                                all other fields are parameters to IBEX::Patient::Field
#                     IBEX::Patient::Value
#         CELL  - none: one TD for Field name and one TD for Value
#                 1:    one TD with Field name and Value
#                 n:    one TD for Field name and one TD for Value (fill n cell spaces)
#         PROC  - post processing done on value if it's a string
#         WRAP  - allow the value to wrap in a TD cell
use constant CELLS => {
    ACCTNUM()      => { LABEL() => ' Acct', # Need a space to separate Medrec and Acctnum for archive patients
        CELL()  => 1
    },
	CUSTINSID()     => \&_display_CustInsuranceId,
    ACUITY()       => { LABEL() => 'Acuity' },
    BED()          => { LABEL() => 'Bed',         VALUE() => 'get_bed' },
    VSBP()         => { LABEL() => 'BP',          VALUE() => \&_get_vs_field },
    CALLBACK()     => { LABEL() => 'Call Back',   VALUE() => \&_get_callback },
    COMMENT()      => { LABEL() => 'Comment',     VALUE() => \&_get_comments,
        CELL()  => 3,
        WRAP()  => YES(),
    },
    COMPLAINT()    => { LABEL() => 'Complaint',
        WRAP()  => YES(),
        PROC()  => \&IBEX::Escape::html_escape
    },
    CUSTOM()       => { LABEL() => 'Custom',      VALUE() => 'get_custom' },
    DISPO()        => { LABEL() => 'Dispo Time',  VALUE() => 'get_timer' },
    DISPO_FIELDS() => { LABEL() => 'Dispo',       VALUE() => \&_get_dispo },
    EMPTY()        => \&_make_empty_cell,
    EXITDATE()     => { LABEL() => 'Discharge',
        PROC()  => \&IBEX::Time::date2str
    },
    DONE()         => { LABEL() => 'Done',        VALUE() => \&_get_done, },
    GENDERAGEDOB() => { LABEL() => 'Sex/Age',     VALUE() => 'get_gender_age_dob', },
    LOS()          => \&_make_los_cell,
    MD_FIELDS()    => { LABEL() => 'MD',          VALUE() => \&_get_clinician,
        CELL()  => 1
    },
    MEDREC()       => { LABEL() => 'MRN',
        CELL()  => 1
    },
    NAME()         => \&_make_name_cell,
    VSO2()         => { LABEL() => 'O2 sat',      VALUE() => \&_get_vs_field, },
    ORDERS()       => { LABEL() => 'Orders',      VALUE() => 'get_orders', },
    VSPAIN()       => { LABEL() => 'Pain',        VALUE() => \&_get_vs_field, },
    VSEND_TIDAL() => { LABEL() => 'End-Tidal CO2',            VALUE() => \&_get_vs_field, },
    PMD()          => { LABEL() => 'PMD',         VALUE() => \&_get_pmd,
        WRAP()  => YES(),
        PROC()  => \&IBEX::Escape::html_escape,
    },
    VSPULSE()      => { LABEL() => 'Pulse',       VALUE() => \&_get_vs_field, },
    VSRESP()       => { LABEL() => 'Resp',        VALUE() => \&_get_vs_field, },
    VSMAP()        => { LABEL() => 'MAP',         VALUE() => \&_get_vs_field  },
    ROOMTIMER()    => { LABEL() => 'Room Time',   VALUE() => 'get_timer', },
    RN_FIELDS()    => { LABEL() => 'RN',          VALUE() => \&_get_clinician,
        CELL()  => 1
    },
    RNTIMER()      => { LABEL() => 'RN Time',     VALUE() => \&_get_rntimer,
        CELL()  => 2
    },
    VSTEMP()       => { LABEL() => 'Temp',        VALUE() => \&_get_vs_field, },
    TRIAGE()       => { LABEL() => 'Triage',      PROC()  => \&IBEX::Time::date2str
    },
    WEIGHTHEIGHT() => { LABEL() => 'Wt/Ht',      VALUE() => 'get_weight_height', },
};

# Method:  new
# Purpose: Create a new IBEX::Patient::HeaderBar
# Params:  0: an IBEX::Patient object or
#             a pat/hst hashref or
#             an ibex number
# Returns: self
sub new {
    my $class = shift;
    my $pat = (ref $_[0] eq 'IBEX::Patient') ? shift: IBEX::Patient->new(shift);

    my $self = {
        PAT() => $pat,
    };
    bless $self, $class;
    return $self;
}

# Method:  get_display
# Purpose: Build the header bar and return it as html
# Params:  0: type (html, json, or IBEX::RenderObject::Element)
# Returns: header bar
sub get_display {
    my $self = shift;
    my $type = shift;

    my $element = $self->_make_table;

    if ($type eq HTML()) {
        return $element->get_html();
    }
    elsif ($type eq JSON()) {
        my $obj = IBEX::RenderObject->new();
        $obj->append('patient_bar_span', $element);
        return $obj->get_json();
    }
    else {
        return $element;
    }
}

# Method:  param
# Purpose: Set or get header bar parameters
# Params:  0: field to set or get
#          1: value to set (optional)
# Returns: Value
sub param {
    my $self = shift;
    my $field = shift;
    my $value = shift;

    return if !exists PARAM_DEFAULT->{$field};

    # set the value if it has data
    if ($value =~ /\S/) {
        $self->{PARAMS()}->{$field} = $value;
    }
    # retrieve the value if one exists
    elsif (exists $self->{PARAMS()}->{$field}) {
        $value = $self->{PARAMS()}->{$field};
    }
    # get the default value
    else {
        $value = PARAM_DEFAULT->{$field};
    }
    return $value;
}

# Method:  _add_col_pipe
# Purpose: add a vertical table divider
# Params:  0: a 'TR' IBEX::RenderObject::Element
#          1: show or hide
# Returns: none
sub _add_col_pipe {
    my $self = shift;
    my $tr = shift;
    my $show = shift;
    $tr->append_child('td', {
            'class'   => $show ? 'PATIENTBAR_PIPE' : NULL(),
            'width'   => '1',
            'rowspan' => '3',
        });
    return;
}

# Method:  _add_row_pipe
# Purpose: add a horizontal table divider
# Params:  0: a 'TBODY' IBEX::RenderObject::Element
# Returns: none
sub _add_row_pipe {
    my $self = shift;
    my $table = shift;

    $table->append_child('tr', {
            'bgcolor' => '#CACBCB',
            'children' => [
                ['td', {'colspan'=>'20'}],
            ],
        });
    return;
}

# Method:  _get_callback
# Purpose: Calls _pat->get_callback and builds a Value object
# Params:  none
# Returns: Value object
sub _get_callback {
    my $self = shift;

    my $cb = $self->_pat->get_callback;

    my @title;
    my @callback;
    foreach my $field (@{CALLBACK_FIELDS()}) {
        my ($key) = keys %{$field};
        my $data = $cb->{$key};
        if ($data->{VALUE()}) {
            push @title, $data->{NAME()}.': '.$data->{VALUE()};
            push @callback, $data->{VALUE()};
        }
    }
    if (@callback) {
        my $value = IBEX::Patient::Value->new(join(' / ', @callback));
        $value->title(join(' / ', @title));
        return $value;
    }
    return;
}

# Method:  _get_clinician
# Purpose: Builds Value objects for type MD or RN
# Params:  0: MD_FIELDS or RN_FIELDS constants (arrayref of pat "DRS" fields)
# Returns: arrayref of values
sub _get_clinician {
    my $self = shift;
    my $type = shift;

    my @data;
    my $clin = $self->_pat->get_clinician($type);
    foreach my $field (@{$type}) {
        if (exists $clin->{$field} && exists DRS_LOOKUP->{$field}) {
            push @data, SPACE() if @data;

            my $init = $clin->{$field};
            my $title;
            my $class;
            if (exists DRS_LOOKUP->{$field}->{BRACKET()}) {
                my $value = DRS_LOOKUP->{$field}->{BRACKET()};
                $value =~ s/${\INITIALS}/$init/;
                $init = $value;
            }
            elsif (exists DRS_LOOKUP->{$field}->{TITLE()}) {
                $title = $clin->{DRS_LOOKUP->{$field}->{TITLE()}};
                if ($title eq $init) {
                    $title = NULL();
                }
                elsif ($title) {
                    $class = 'title_info';
                }
            }
            push @data, {
                CLASS() => $class,
                TITLE() => $title,
                TEXT()  => $init,
            };
        }
    }
    return \@data;
}

# Method:  _get_comments
# Purpose: Builds Value objects for the comments cell
# Params:  none
# Returns: hashref containing Value objects and information for its surrounding tag
sub _get_comments {
    my $self = shift;
    return if !$self->_pat->{IBEX()};

    my $comments = $self->_pat->get_comments;

    my $data;

    # Check link settings
    if ($comments->{NO_LINK()} || $self->param(NO_LINK())) {
        $data = {
            VALUE_TAG() => 'div',
            CLASS()     => 'pat_comments',
        };
    }
    else {
        $data = {
            VALUE_TAG() => 'a',
            PARAMS()    => {'href'=>'ibex1a.ibx?p='.$self->_pat->{IBEX()},'target'=>'_top'},
        };
    }

    # no comments default
    if (!@{$comments->{COMMENTS()}}) {
        push @{$data->{VALUES()}}, ' ___ ';
    }
    else {
        foreach my $comment (@{$comments->{COMMENTS()}}) {
            if (exists $data->{VALUES()}) {
                push @{$data->{VALUES()}}, NEWLINE();
            }
            push @{$data->{VALUES()}}, qq[<span class="$comment->{'class'}">$comment->{'text'}</span>];
        }
    }

    # Add the patient note icon infront
    if ($comments->{NOTE()}) {
        unshift @{$data->{VALUES()}}, {
            TITLE() => 'Patient Note',
            IMAGE() => 'notes.gif',
        };
    }

    return $data;
}

# Method:  _get_dispo
# Purpose: Builds the dispo cell based on requested fields
# Params:  0: DISPO_FIELDS constant (for aerial view Dispo cell) or
#             EXITTYPE or EXITCODE constant (returns idx lookup name for archived Disposition cell)
# Returns: arrayref of values or requested field value
sub _get_dispo {
    my $self = shift;
    my $fields = shift;
    
    my $data;
    my $dispo = $self->_pat->get_dispo($fields);

    # Aerial view requests all the fields
    # Archive only wants the dispo and dispo type, 
    if ($fields eq DISPO_FIELDS()) {
        # set exittype and exitcode
        my @exit;
        foreach my $field (@{EXIT_FIELDS()}) {
            if (exists $dispo->{$field}->{VALUE()}) {
                push @exit, {text  => IBEX::Escape::html_escape($dispo->{$field}->{VALUE()}), 
                             title => DISPLAY_TEXT->{$field} . ': ' . $dispo->{$field}->{NAME()}};
            }
        }

        if (@exit) {          
            push @{$data}, IBEX::Patient::Value->new(TEXT()  => join(' : ', map { $_->{'text'} } @exit), 
                                                     TITLE() => join("\n",  map { $_->{'title'} } @exit));
        }

        # set admitroom and admitarea
        my @admit;
        foreach my $field (@{ADMIT_FIELDS()}) {
            if (exists $dispo->{$field}->{VALUE()}) {
                push @admit, IBEX::Escape::html_escape($dispo->{$field}->{VALUE()});
            }
        }
        if (@admit) {
            if (@exit) {
                push @{$data}, NEWLINE();
            }
            push @{$data}, join(SPACE(), @admit);
        }
    }
    # Just in case
    else {
        $data = $dispo->{VALUE()};
    }
    return $data;
}

# Method:  _get_done
# Purpose: Builds Value object for the done cell
# Params:  none
# Returns: hashref containing Value objects and information for its surrounding tag
sub _get_done {
    my $self = shift;

    my $done = $self->_pat->get_done;

    my $data = {
        CLASS()  => ($done->{READYTOGO()} ? 'readytogo' : NULL()),
        VALUES() => $done->{DONE()},
    };
    return $data;
}

# Method:  _get_pmd
# Purpose: Build pmd list
# Params:  none
# Returns: comma separated list of pmds
sub _get_pmd {
    my $self = shift;

    my @data;
    my $pmd = $self->_pat->get_pmd;
    foreach my $doc (@{PMD_FIELDS()}) {
        push @data, $pmd->{$doc} if $pmd->{$doc} =~ /\S/;
    }
    return join ', ', @data;
}

# Method:  _get_rntimer
# Purpose: Builds RN Timer value cell
# Params:  none
# Returns: Value object
sub _get_rntimer {
    my $self = shift;
    my $value;
    if (my $data = $self->_pat->get_rntimer()) {
        $value = IBEX::Patient::Value->new($data->{DISPLAY()});
        if ($data->{SECONDS()} > ($data->{TIMER()} * .25)) {
            $value->class('Time_good');
        }
        elsif ($data->{SECONDS()} > ($data->{TIMER()} * .10)) {
            $value->class('Time_warn');
        }
        else {
            $value->class('Time_bad');
        }
    }
    return $value;
}

# Method:  _get_vs_field
# Purpose: Builds requested vs Value cell
# Params:  0: VS field from VS_FIELDS list
# Returns: Value object
sub _get_vs_field {
    my $self = shift;
    my $field = shift;

    return IBEX::Patient::Value->new(
        CLASS() => $self->_pat->get_vs_level($field),
        TITLE() => $self->_pat->get_vs_stamp(),
        TEXT()  => $self->_pat->get_vs_field($field),
    );
}

# Method:  _list_to_values
# Purpose: Convert data items to IBEX::Patient::Value objects
# Params:  0: array ref of data items
# Returns: list of Value objects
sub _list_to_values {
    my $self = shift;
    my $list = shift || [];

    my @values;
    foreach my $item (@{$list}) {
        # don't process plain text or IBEX::Patient::Value
        if (!ref $item || ref $item eq 'IBEX::Patient::Value') {
            push @values, $item;
            next;
        }

        my $value = IBEX::Patient::Value->new($item);
        if ($value->type eq IMAGE() && !$value->class) {
            $value->class('icon');
        }
        push @values, $value;
    }
    return @values;
}

# Method:  _make_cell
# Purpose: Builds a Field object and populates Values for the fields
# Params:  0: parent IBEX::RenderObject::Element
#          1: cell name from CELLS constant (or arrayref of cell names)
#          2: make the Field object 'SPAN' not 'TD'
# Returns: none
sub _make_cell {
    my $self = shift;
    my $parent = shift;
    my $cell = shift;
    my $not_table = shift;

    # must exist in the CELLS constant
    if (!exists CELLS->{$cell}) {

        # this cell is made up of sub cells
        if (ref $cell eq ref []) {
            return $self->_make_sub_cells($parent,$cell);
        }

        # nothing defined, nothing built
        return;
    }

    my $data = CELLS->{$cell};

    # The entire Field object is built by the passed in method
    if (ref CELLS->{$cell} eq REF_CODE()) {
        return $self->$data($parent);
    }

    # start with a generic Field object
    my $field = IBEX::Patient::Field->new(
        LABEL()     => $data->{LABEL()},
        CELL()      => $data->{CELL()},
        NOT_TABLE() => $not_table,
        WRAP()      => $data->{WRAP()},
    );

    # retrieve the value/s
    # assign the defined method to retrieve the value/s (default to get_field)
    my $value;
    my $get_field = $data->{VALUE()} || 'get_field';

    # no code ref means call the method on pat
    if (!ref $get_field) {
        $value = $self->_pat->$get_field($cell);
    }
    # code ref means call the method on self
    elsif (ref $get_field eq REF_CODE()) {
        $value = $self->$get_field($cell);
    }

    # $value can be [], {}, scalar, or Value object
    #  arrayref, a list of plain text, hashref of text/image data, or Value objects
    if (ref $value eq ref []) {
        $field->values($self->_list_to_values($value));
    }
    #  hashref, values contains a list of Value objects
    #           the rest are parameters for the Field object
    elsif (ref $value eq ref {}) {
        # add the values to the field
        $field->values($self->_list_to_values($value->{VALUES()}));
        delete $value->{VALUES()};

        # add all the remaining data to the Field object
        foreach my $key (keys %{$value}) {
            $field->$key($value->{$key});
        }
    }
    #  single scalar or Value object
    #   send it directly to the Field object
    else {
        # for formating and escaping on scalars only
        if (exists $data->{PROC()} && !ref $value) {
            $value = $data->{PROC()}->($value);
        }
        $field->values($value);
    }

    # append all the IBEX::RenderObject::Elements to the parent
    foreach my $elem (@{$field->get_display()}) {
        $parent->append_child($elem);
    }
    return;
}

# Method:  _make_los_cell
# Purpose: Make Field object for LOS
# Params:  0: 'TR' IBEX::RenderObject::Element
# Returns: none
sub _make_los_cell {
    my $self = shift;
    my $row = shift;

    my $field = IBEX::Patient::Field->new(CELL()=>2);

    my $pat_field;
    if ($self->_pat->org->get_org_option(IBEX::OrgOptions::GREET_TIME_IN_LOS()) eq IBEX::OrgOptions::YES()) {
        $pat_field = GREET_TIME();
        $field->label('LOS+');
    }
    else {
        $pat_field = DEPTDATE();
        $field->label('LOS');
    }

    my $los_mins = IBEX::Time::diff_minutes($self->_pat->get_field($pat_field));
    $field->values(IBEX::Time::minutes_to_los($los_mins));
    
    if ($los_mins >= $self->_pat->org->get_field(STAYLONG())) {
        $field->class('Time_bad');
    }
    elsif ($los_mins >= $self->_pat->org->get_field(STAYMED())) {
        $field->class('Time_good');
    }
    foreach my $elem (@{$field->get_display}) {
        $row->append_child($elem);
    }
    return;
}


# Method:  _make_empty_cell
# Purpose: Build a filler cell
# Params:  0: 'TR' IBEX::RenderObject::Element
# Returns: none
sub _make_empty_cell {
    my $self = shift;
    my $row = shift;
    $row->append_child('td', {'colspan'=>'2'});
    return;
}

# Method:  _make_name_cell
# Purpose: Build the Field objects for the name/images cell
# Params:  0: 'TR' IBEX::RenderObject::Element
# Returns: true
sub _make_name_cell {
    my $self = shift;
    my $row = shift;

    # Name and Withdrew consent icon
    my $name_cell = IBEX::Patient::Field->new(
        VALUES() => IBEX::Escape::html_escape($self->_pat->get_name),
        CLASS()  => 'pat_name',
        PARAMS() => {'width'=>'20%'},
    );
    if ($self->_pat->get_field(READMIT()) eq YES()) {
        $name_cell->class('cms_explain_bold');
    }
    if (substr($self->_pat->org->get_field(DATA_ITEMS()),146,1) ne 'A' && $self->_pat->get_field(WITHDRAW()) eq YES()) {
        $name_cell->values(SPACE());
        $name_cell->values(
            IBEX::Patient::Value->new(
                CLASS() => 'icon',
                TITLE() => 'Withdrew consent',
                IMAGE() => 'privacy.gif',
            )
        );
    }

    # Custom Indicators
    my $ci_obj = IBEX::CustomIndicators->new($self->_pat->_idb, $self->_pat->get_field('site'));
    my $pat_display = $ci_obj->get_pat_display();
    my $res = IBEX::PatientIndicators::get_sorted_customindicators('ibex'=>$self->_pat->ibex,'site'=>$self->_pat->get_field('site'),'db'=>$self->_pat->_idb);
    my $ci_ids = $ci_obj->get_image_ids();
    foreach my $ind (@{$res}) {
      next unless $pat_display->{$ind->{'type'}};
      $name_cell->values(SPACE());
      my $data = $ci_obj->get_code_data($ind->{'type'},$ind->{'code'},$ind->{'cs_site'});
      if ( $data->{'image'} && $ci_ids->{$data->{'id'}} ) {
        $name_cell->values(
          IBEX::Patient::Value->new(
                CLASS() => 'icon-small',
                TITLE() => $ind->{'description'}.': '.$data->{'description'},
                IMAGE() => '/ibex6z.ibx?mode=ci&id='.$data->{'id'},
              )
        );
      }
    }

    foreach my $elem (@{$name_cell->get_display}) {
        $row->append_child($elem);
    }

    # Broselow and Patient Photo
    my $img_cell = IBEX::Patient::Field->new(PARAMS()=>{'rowspan'=>'3'});
    if ($self->_pat->org->get_org_option(IBEX::OrgOptions::BROSELOW()) eq IBEX::OrgOptions::YES() &&
        (my $broselow = $self->_pat->get_field(BROSELOW()))) {
        $img_cell->values(
            IBEX::Patient::Value->new(
                CLASS()  => 'broselow',
                IMAGE()  => 'broselow'.$broselow.'.gif',
                PARAMS() => {'style' => 'vertical-align:middle;margin-right:35px;'},
            )
        );
    }
    if (!$self->_pat->archived && $self->_pat->get_field(ID_IMAGE()) eq 'Y') {
        $img_cell->values(
            IBEX::Patient::Value->new(
                CLASS()  => 'patientphoto',
                IMAGE()  => '/ibex6z.ibx?mode=pimg&search='.$self->_pat->{IBEX()} . '&r=' . int(rand(100000)),
                PARAMS() => {'style' => 'vertical-align:middle;'},
            )
        );
    }
    else {
        $img_cell->class('PATIENTBAR_PIPE');
    }
    foreach my $elem (@{$img_cell->get_display}) {
        $row->append_child($elem);
    }

    # don't place a vertical divider after the name cell
    return 1;
}

# Method:  _make_row
# Purpose: Build the header bar row
# Params:  0: TBODY IBEX::RenderObject::Element
#          1: arrayref of cells constants
# Returns: none
sub _make_row {
    my $self = shift;
    my $table = shift;
    my $row = shift;

    # skip column split before first cell
    my $skip_pipe = 1;
    my $tr = $table->append_child('tr', {'class'=>'PATIENTBAR'});
    foreach my $cell (@{$row}) {
        if (!$skip_pipe && $self->param(COL_PIPE())) {
            $self->_add_col_pipe($tr,1);
        }
        $skip_pipe = $self->_make_cell($tr,$cell);
    }
    return;
}

# Method:  _make_section
# Purpose: Build a header bar section
# Params:  0: TBODY IBEX::RenderObject::Element
#          1: Section name (a key from SECTIONS)
# Returns: none
sub _make_section {
    my $self = shift;
    my $table = shift;
    my $sect = shift;
    my $header = SECTIONS;
	
	my $cust_label = $self->_pat->org->get_field(CUSTIDLABEL());
	
	if ($self->_pat->org->get_org_option(IBEX::OrgOptions::CANADIAN()) eq IBEX::OrgOptions::YES() && $cust_label){
	   $header = SECTIONS_CANADIAN;
	}
    if ($self->param(ROW_PIPE())) {
        $self->_add_row_pipe($table);
    }
    # turn on column split for first row
    $self->param(COL_PIPE(),ON());
    foreach my $row (@{$header->{$sect}}) {
        $self->_make_row($table,$row);
        # turn off column split for next row
        $self->param(COL_PIPE(),OFF());
    }
    return;
}

# Method:  _make_sub_cells
# Purpose: Build a cell that is made of sub cells
# Params:  0: TR IBEX::RenderObject::Element
# Returns: none
sub _make_sub_cells {
    my $self = shift;
    my $parent = shift;
    my $sub_cells = shift;

    # skip column split before first cell
    my $skip_pipe = 1;

    foreach my $cell (@{$sub_cells}) {
        my $one_cell = (CELLS->{$cell}->{CELL()} == 1);

        # CELL definition says fit it into 1 TD
        if ($one_cell) {
            my $count = @{$parent->get_children};

            # TD has already been added
            if ($count) {
                $parent->append_child('span', {'innerHTML'=>SPACE()});
            }
            # Create only 1 TD
            else {
                $parent = $parent->append_child('td', {'class'=>'pat_info'});
            }
        }
        # add an invisible vertical divider
        elsif (!$skip_pipe && $self->param(COL_PIPE())) {
            $self->_add_col_pipe($parent);
        }

        # true from _make_cell means don't follow with a vertical divider
        $skip_pipe = $self->_make_cell($parent,$cell,$one_cell);
    }
    return;
}

# Method:  _make_table
# Purpose: Build the header bar
# Params:  none
# Returns: IBEX::RenderObject::Element
sub _make_table {
    my $self = shift;

    my $table = IBEX::RenderObject::Element->new('table', {
            'class' => 'PATIENTBAR '.$self->_pat->get_urgency.'_BORDER',
            'width' => '100%',
            'style' => 'empty-cells:show;',
        });

    # create a tbody for future json output
    my $tbody = $table->append_child('tbody');

    my @sections;
    if ($self->_pat->archived) {
        $tbody->append_child('tr', {
                'class'    =>'grid_header',
                'children' =>[
                    ['td', {
                        'class'     => 'Header_ptn',
                        'align'     => 'center',
                        'bgcolor'   => '#999999',
                        'colspan'   => '20',
                        'innerHTML' => '***** Archived Patient'.($self->param(CHART_LOCK()) ? ' -- Locked' : '').' *****',
                    }],
                ],
            });
        push @sections, HST();
    }
    else {
        push @sections, PAT();
        push @sections, AERIAL() if $self->param(AERIAL());
    }

    # turn off section split for first section
    $self->param(ROW_PIPE(),OFF());
    foreach my $sect (@sections) {
        $self->_make_section($tbody,$sect);
        # turn on section split for next section
        $self->param(ROW_PIPE(),ON());
    }
    return $table;
}

sub _display_CustInsuranceId
{
   my $self = shift;
   my $row = shift;

   my $cust_id = IBEX::Patient::Field->new(CELL()=>1);

      $cust_id->label($self->_pat->org->get_field( CUSTSHORTLABEL() ));
      $cust_id->values($self->_pat->get_field( CUSTINSID() ));

      foreach my $val (@{$cust_id->get_display}) {
             $row->append_child($val);
       }
 return;
}

# Method:  _pat
# Purpose: Retrieves the IBEX::Patient object
# Params:  none
# Returns: IBEX::Patient object
sub _pat {
    my $self = shift;
    return $self->{PAT()};
}

1;
