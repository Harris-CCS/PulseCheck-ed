use strict;
# Package: IBEX::CareBridge
#
# Purpose: Object used for the Lynx CareBridge WebService
#          Calls, stores, retrieves, and overrides
#
# Reference: The Lynx CareBridge SRS API defines the SOAP XML format that must be sent and will be received.
#            http://intranet.picis.com/PD/SoftPM/Joe/CareBridge%20API%201.0%20Message%20Format.0.8.doc
#
# Methods: new
#          calculate
#          convert_dispo_tx_rx
#          get_diagnoses
#          get_img
#          get_last
#          get_last_override
#          get_message
#          get_override_reason
#          get_override_stamp
#          get_override_status_html
#          get_perm
#          get_stamp
#          get_status_html
#          map_dispo_type
#          match_dispo_type
#          org
#          override
#          pat
#          process_result
#          soc_file
#          _create_soc
#          _date
#          _get_cids_and_values
#          _get_name
#          _get_soap_response
#          _get_soap_xml
#          _get_trx
#          _get_warnings
#          _had_error
#          _new_trx
#          _process_soap_response
#          _soc_dir
#          _store_cb_score
#          _store_response
#          _store_trx
#
# Tests: IBEX_CareBridge.t
package IBEX::CareBridge;

use MIME::Base64;

use IBEX::DB;
use IBEX::AUTH;
use IBEX::Override;
use IBEX::Time;
use IBEX::RenderObject;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::PDF;
use IBEX::SOAP;
use IBEX::Transaction;
use IBEX::Escape;
use IBEX::OrgOptions;
use IBEX::Permission;
use IBEX::Patient;

use constant {
    # Dispo types
    NONE   => 'NONE', # None
    ERR    => 'ERR',  # Error
    OBS    => 'OBS',  # Observation
    INPT   => 'INPT', # Inpatient

    NOTRUN   => 'not run',
    TIMEOUT  => 'timeout',
    ACTIVE   => 'A',
    INACTIVE => 'I',
    FAIL     => 10, # Lynx CareBridge defines Severity less than 10 as warnings and 10 as failure.

    # trx table values
    TRX_CB_TYPE         => 'L',
    TRX_CB_SVC_RUN      => 10,
    TRX_CB_SVC_OVERRIDE => 20,
    TRX_DIAG_TYPE       => 'Q',
    TRX_DIAG_PRIMARY    => 201,
    TRX_DIAG_ADDITIONAL => 200,

    # trx field length for riskred and riskgreen
    TRX_FIELD_LENGTH => 250,

    # trx fields
    DISPO_TX_RX => 'alienkey',
    ERROR       => 'riskred',
    MESSAGE     => 'riskgreen',
    OVERRIDE    => 'riskgreen',
    SYSDATE     => 'sysdate',
    USER        => 'usr',
    SERVICE     => 'service',

    # Transmit and Receive constants
    TX => 0, # Transmit
    RX => 1, # Receive

    # Dispo level is reached by documentation
    DOC_MEETS_DISPO => 'should_show_checkered',

    # carebridge_response fields
    IBEX           => 'ibex',
    SITE           => 'site',
    LOSECS         => 'losecs',
    RISK_FACTOR    => 'risk_factor',
    RISK_CONDITION => 'risk_condition',
    MONITORING     => 'monitoring',
    WORKUP         => 'workup',
    TREATMENT      => 'treatment',
    SAFETY         => 'safety',

    # Display table titles
    NECESSITY => 'Medical Necessity',
    INTENSITY => 'Intensity of Service',
    ISSUES    => 'Other Patient Issues',

    # bar image index
    BAR_FULL => 'I',
    BAR_SOME => 'O',
    BAR_NONE => 'N',

    # Lynx CareBridge Level thresholds (Refer to the reference above)
    LVL_FULL => 3,
    LVL_SOME => 2,
    LVL_NONE => 0,

    # CareBridge Status and Override mouseover
    CB_STATUS_TIP   => 'Some of the components of the algorithm have changed since CareBridge was last run. Consider running CareBridge again.',
    CB_OVERRIDE_TIP => 'CareBridge has been run after this override reason was entered.',
};

# status messages
use constant STATUS_MESSAGE => {
    NOTRUN()      => 'CareBridge not run.',
    ERROR()       => 'Error encountered while running CareBridge.',
    TIMEOUT()     => 'Unable to reach the CareBridge service. Please contact your administrator to troubleshoot the connectivity issue and try again later.',
    NONE()        => 'Documentation <b>does not</b> support '.DISPO_TX_RX().'.',
    DISPO_TX_RX() => 'Documentation supports '.DISPO_TX_RX().'.',
};

# Display titles for tables
use constant SCORE_TITLE => {
    RISK_FACTOR()    => 'Diagnosis/Risk Factors',
    RISK_CONDITION() => 'Conditions',
    TREATMENT()      => 'Treatment',
    WORKUP()         => 'Workup',
    MONITORING()     => 'Monitoring',
    SAFETY()         => 'Patient Issues',
};

# mapping from exittype to CareBridge EncounterStatePC
use constant DISPO_MAP => {
    OBS()  => 'AdmitToObs',
    INPT() => 'AdmitToInpatientFloor'
};

# mapping from table fields to CareBridge EncounterState
use constant CB_REMAP => {
    RISK_FACTOR()      => 'CB_RiskFactorsTotal_Level',
    RISK_CONDITION()   => 'CB_ClinicalConditions_Level',
    MONITORING()       => 'CB_Monitoring_Level',
    WORKUP()           => 'CB_Workup_Level',
    TREATMENT()        => 'CB_Treatment_Level',
    SAFETY()           => 'CB_PatientSafety_Level',
    MESSAGE()          => 'CB_DocumentationConsistency_Message',
    DOC_MEETS_DISPO()  => 'CB_DocumentationConsistentWithDisp_Flag',
};

# trx names to store
use constant TRX_SERVICE_MAP => {
    TRX_CB_SVC_OVERRIDE()  => 'CareBridge override',
    TRX_CB_SVC_RUN()       => 'CareBridge calculated',
};

# Display structure
use constant SCORE_TABLE => [
    NECESSITY,
    INTENSITY,
    ISSUES
];
use constant SCORE_BODY  => {
    NECESSITY() => [
        RISK_FACTOR,
        RISK_CONDITION
    ],
    INTENSITY() => [
        TREATMENT,
        WORKUP,
        MONITORING
    ],
    ISSUES()    => [
        SAFETY
    ],
};

# score fields that need to be remapped
use constant SCORE_REMAP => [
    RISK_FACTOR,
    RISK_CONDITION,
    TREATMENT,
    WORKUP,
    MONITORING,
];

# carebridge_response table columns
use constant CB_COLUMNS => [
    IBEX,
    SITE,
    LOSECS,
    SAFETY,
    @{SCORE_REMAP()},
];

# trx columns to store/retrieve
use constant TRX_COLUMNS => [
    LOSECS,
    DISPO_TX_RX,
    ERROR,
    MESSAGE,
    SYSDATE,
    USER,
    SERVICE,
];

use constant BOOLEAN_MAP => {
    'T' => 'True',
    'F' => 'False',
};

# Method:  new
# Purpose: Create a new IBEX::CareBridge object
# Params:  0: ibex number or
#             options hashref
#                 idb   => IBEX::DB
#                 ibex  => ibex number
#                 site  => site number
#                 user  => user number
#                 org   => org hashref
#                 pat   => pat or hst hashref
#                 table => 'pat' or 'hst'
#                 perm  => IBEX::Permission object
#             If called for a specific patent, One of either ibex or pat is required.
#             In reporting, none are required.
# Returns: a new IBEX::CareBridge
sub new {
    my $class = shift;
    my $input = (ref $_[0] eq ref {}) ? shift : {'ibex'=>shift};

    my $self = {
        'idb'   => IBEX::DB->allocate($input->{'idb'}),
        'ibex'  => (exists $input->{'pat'}  ? $input->{'pat'}->{'ibex'} :
                                              $input->{'ibex'}),
        'site'  => (exists $input->{'site'} ? $input->{'site'} :
                    exists $input->{'pat'}  ? $input->{'pat'}->{'site'} :
                    exists $input->{'org'}  ? $input->{'org'}->{'site'} :
                                              $IBEX::AUTH::USER_SITE),
        'user'  => (exists $input->{'user'} ? $input->{'user'} : $IBEX::AUTH::USER),
        'org'   => $input->{'org'},
        'pat'   => $input->{'pat'},
        'perm'  => $input->{'perm'},
    };

    bless $self, $class;
    return $self;
}

# Method:  calculate
# Purpose: Makes the webservice call and stores the data
# Params:  none
# Returns: hashref response body of the soap call
sub calculate {
    my $self = shift;

    $self->{'losecs'} = $self->_new_trx(TRX_CB_SVC_RUN);
    my $xml = $self->_get_soap_xml;
    my $soap_resp = $self->_get_soap_response($xml);
    my $resp = $self->_process_soap_response($soap_resp);
    $self->_store_response($resp);
    $resp->{'timestamp'} = $self->get_stamp($self->{'losecs'});

    return $resp;
}

# Method:  convert_dispo_tx_rx
# Purpose: Converts the alienkey column to an array ref
# Params:  0 - the alienkey column of a CareBridge trx entry
# Returns: array ref with the PulseCheck and CareBridge dispo types
sub convert_dispo_tx_rx {
  my $self = shift;
  my $dispo_tx_rx = shift;
  return [split m/[|]/, $dispo_tx_rx];
}

# Method:  get_diagnoses
# Purpose: Retrieve primary and secondary diagnosis
# Params:  none
# Returns: a list of diagnosis hashref (primary is flagged and first if one exists)
sub get_diagnoses {
    my $self = shift;
    my @diags;

    my $sql = "
SELECT name,service,alienkey
  FROM trx
 WHERE type = '".TRX_DIAG_TYPE."'
   AND service IN (".TRX_DIAG_PRIMARY.",".TRX_DIAG_ADDITIONAL.")
   AND ibex = ?
   AND status = '".ACTIVE."'
 ORDER BY name,alienkey";
    while (my $diag = $self->{'idb'}->select_rows($sql,$self->{'ibex'})) {
        $diag->{'name'} = IBEX::Escape::html_escape($diag->{'name'});
        $diag->{'display'} = $diag->{'alienkey'}.' '.$diag->{'name'};
        if ($diag->{'service'} == TRX_DIAG_PRIMARY) {
            $diag->{'primary'} = 1;
            unshift @diags, $diag;
        }
        elsif ($diag->{'name'} =~ /\S/) {
            push @diags, $diag;
        }
    }
    return @diags;
}

# Method:  get_img
# Purpose: Gets the img file name
# Params:  0: response hashref
#          1: true for large image
# Returns: file name
sub get_img {
    my $self = shift;
    my $resp = shift;
    my $large = shift;

    return if $self->_had_error($resp);

    my @img = ('cb');
    if ($self->match_dispo_type($resp)) {
        push @img, 'match';
    }
    else {
        push @img, 'not', 'equal';
    }
    push @img, 'large' if $large;

    return '/rmi/images/'.join('_', @img).'.gif';
}

# Method:  get_last
# Purpose: Gets the data from the last CareBridge calculation
# Params:  none
# Returns: response hashref
sub get_last {
    my $self = shift;

    my $resp;
    if ($resp = $self->_get_trx(TRX_CB_SVC_RUN)) {
        my $sql = "
SELECT ".join(',', @{CB_COLUMNS()})."
  FROM carebridge_response
 WHERE ibex = ?
   AND losecs = ?";
        if (my $body = $self->{'idb'}->select_rows($sql, $self->{'ibex'}, $resp->{LOSECS()})) {
            $resp->{'body'} = $body;
        }
        $resp->{'timestamp'} = $self->get_stamp($resp);
    }
    return $resp;
}

# Method: get_last_override
# Purpose: Gets the data from the last Carebridge override entered
# Params: none
# Returns: trx override hash
sub get_last_override {
  my $self = shift;
  return $self->_get_trx(TRX_CB_SVC_OVERRIDE);
}

# Method:  get_message
# Purpose: Get the display message
# Params:  0: response hashref
# Returns: message string
sub get_message {
    my $self = shift;
    my $resp = shift;

    my $message;
    if ($resp->{'body'}) {
        $message = $self->match_dispo_type($resp)          ? STATUS_MESSAGE->{DISPO_TX_RX()} :
                   $resp->{DISPO_TX_RX()}->[RX()] eq ERR() ? STATUS_MESSAGE->{ERROR()} :
                                                             STATUS_MESSAGE->{NONE()};
        my $key = DISPO_TX_RX;
        my $name = $self->map_dispo_type($resp->{DISPO_TX_RX()}->[TX]);
        $message =~ s/$key/$name/;
    }
    elsif ($resp->{ERROR()}) {
        $message = $resp->{ERROR()};
    }
    else {
        $message = STATUS_MESSAGE->{NOTRUN()};
    }
    return $message;
}

# Method:  get_override_reason
# Purpose: Get the last active override reason for the patient
# Params:  None
# Returns: the patient's override reason
sub get_override_reason {
  my $self = shift;

  my $override;
  if (my $trx = $self->_get_trx(TRX_CB_SVC_OVERRIDE())) {
    $override = $trx->{OVERRIDE()};
  }
  return $override;
}

# Method: get_override_stamp
# Purpose: Get the user/timestamp for the last active override reason for the patient
# Params: 0: losecs(optional)
# Returns: user/timestamp
sub get_override_stamp {
  my $self = shift;
  my $losecs = shift || $self->{'losecs'};
  return ($losecs) ? $self->get_stamp($losecs) : '';
}

# Methos: get_override_status_html
# Purpose: Get the formatted reason, user/timestamp
# Params: None
# Returns: html string
sub get_override_status_html {
    my $self = shift;

    my $title = '';
    my $class = 'info';
    my $override_reason = $self->get_override_reason;
    if ($override_reason && 
        $self->get_last()->{SYSDATE()} > $self->_get_trx(TRX_CB_SVC_OVERRIDE())->{SYSDATE()}) {
        $title = CB_OVERRIDE_TIP;
        $class = 'required_field';
    }

    my $render = IBEX::RenderObject->new();
    my $row = $render->create_element('table',{
            'style' => 'display:inline;vertical-align:middle;padding:0;'
        }
    )->append_child('tr');

    my $cell = $row->append_child('td',{
            'style'    => 'padding:0;',
            'title'    => $title,
            'children' => [
                ['div',{
                    'id'        => 'override_reason_display',
                    'class'     => $class,
                    'innerHTML' => $override_reason
                }],
            ]
        }
    );
    $cell->append_child('div', {
            'id'        => 'override_reason_stamp',
            'class'     => $class,
            'innerHTML' => $self->get_override_stamp
        }
    );
    return $render->get_html;
}

# Method:  get_perm
# Purpose: Checks if the user has write permission for physician charting
# Params:  none
# Returns: true or false
sub get_perm {
    my $self = shift;
    if (!ref $self->{'perm'}) {
        my $grid = $self->{'idb'}->select_row('SELECT grid FROM drs WHERE num = ?', $self->{'user'})->{'grid'};
        $self->{'perm'} = IBEX::Permission->new($grid);
    }
    return ($self->{'perm'}->is_write( IBEX::Permission::PHYSICIAN_CHART() ) );
}

# Method:  get_stamp
# Purpose: Gets the last user and time stamp
# Params:  0: losecs or trx entry
# Returns: last calculated string
sub get_stamp {
    my $self = shift;
    my $trx = (ref $_[0] eq ref {}) ? shift : {LOSECS()=>shift};

    $trx = $self->_get_trx($trx->{LOSECS()}) if (!exists $trx->{SYSDATE()});
    my $time = IBEX::Time::date2str($trx->{SYSDATE()},0,1);
    my $name = $self->_get_name($trx->{USER()});
    return "$time $name";
}

# Method:  get_status_html
# Purpose: Get the formatted flag, message, and time/user stamp
# Params:  0: response hashref
# Returns: html string
sub get_status_html {
    my $self = shift;
    my $resp = shift;

    my $render = IBEX::RenderObject->new();
    my $row = $render->create_element('table',{
            'style' => 'display:inline;vertical-align:middle;padding:0;'
        }
    )->append_child('tr');
    if ($resp->{'body'}) {
        $row->append_child('td',{'style'=>'padding:0;',
                'children' => [
                    ['img',{
                        'src' => $self->get_img($resp,1),'style'=>'vertical-align:middle;'
                    }]
                ]
            }
        );
    }
    my $cell = $row->append_child('td',{
            'style'    => 'padding:0;',
            'title'    => ($self->pat('carebridge_doc_change') eq 'Y' && $self->pat('carebridge')) ? CB_STATUS_TIP : '',
            'children' => [
                ['div',{
                    'class'     => (($self->pat('carebridge_doc_change') eq 'Y' && $self->pat('carebridge')) ? 'required_field' : 'info'),
                    'innerHTML' => $self->get_message($resp)
                }],
            ]
        }
    );
    if ($resp->{'timestamp'}) {
        $cell->append_child('div',{
                'class'     => (($self->pat('carebridge_doc_change') eq 'Y') ? 'required_field' : 'info'),
                'innerHTML' => $resp->{'timestamp'}
            }
        );
    }
    return $render->get_html;
}

# Method:  map_dispo_type
# Purpose: Get the name for the OBS and INPT
# Params:  0: OBS or INPT
# Returns: name from idx
sub map_dispo_type {
    my $self = shift;
    my $id = shift;

    if (!exists $self->{'exittype_map'}) {
        my $sql = "
SELECT name, id
  FROM idx
 WHERE type = 'ET'
   AND id IN ('".OBS()."','".INPT()."')
   AND site = ".$self->org('exitcs');
        while (my $et = $self->{'idb'}->select_rows($sql)) {
            $self->{'exittype_map'}->{$et->{'id'}} = $et->{'name'};
        }
    }
    return $self->{'exittype_map'}->{$id};
}

# Method:  match_dispo_type
# Purpose: Check if the sent and received dispo types match
# Params:  0: response hashref
# Returns: true if match
sub match_dispo_type {
    my $self = shift;
    my $resp = shift;

    return (exists $resp->{DISPO_TX_RX()} && ($resp->{DISPO_TX_RX()}->[TX] eq $resp->{DISPO_TX_RX()}->[RX]));
}

# Method:  org
# Purpose: Retrieves org data
# Params:  0: field (optional)
# Returns: org hashref or field value
sub org {
    my $self = shift;
    my $field = shift;
    if (!ref $self->{'org'}) {
        my $org = $self->{'idb'}->select_row('SELECT * FROM org WHERE site = ?', $self->{'site'});
        die "Invalid parameters: SITE=$self->{'site'}.\n" if (!$org->{'site'});
        $self->{'org'} = $org;
    }
    return ($field =~ /\S/) ? $self->{'org'}->{$field} : $self->{'org'};
}

# Method:  override
# Purpose: Create an override for the CareBridge result
# Params:  0: override reason
# Returns: undef if reason is missing, otherwise the losecs of the trx entry
#          for the override
sub override {
  my $self = shift;
  my $reason = shift;

  return unless $reason =~ /\S/;
  $reason =~ tr/\n/ /;##newlines can break the display, so we'll replace them with spaces  

  ##To be consistent with running a CareBridge calculation, storing
  ## an override will pipe-delimit the types and put them in alienkey.
  ##We will use the dispo type and CB response from the last CB run,
  ## in order to know what we are really overriding.
  my $last_cb_tx_rx = $self->get_last()->{DISPO_TX_RX()};
  my $dispo_types = $last_cb_tx_rx->[TX()] . '|' . $last_cb_tx_rx->[RX()];

  return $self->_new_trx(TRX_CB_SVC_OVERRIDE(), {OVERRIDE()    => $reason,
                                                 DISPO_TX_RX() => $dispo_types});
}

# Method:  pat
# Purpose: Retrieves or updates/sets pat data
# Params:  0: field (optional)
#          1: new field value (optional)
# Returns: pat field value or IBEX::Patient
sub pat {
    my $self = shift;
    my $field = shift;
    my $new_value = shift;

    if (ref $self->{'pat'} ne 'IBEX::Patient') {
        if (ref $self->{'pat'} eq ref {}) {
            $self->{'pat'} = IBEX::Patient->new($self->{'pat'});
        }
        else {
            $self->{'pat'} = IBEX::Patient->new($self->{'ibex'});
        }
    }

    if ($new_value && $self->{'pat'}->get_field($field) ne $new_value) {
        my $table = $self->{'pat'}->archived ? 'hst' : 'pat';
        my $sql = "
UPDATE $table
   SET $field = ?
 WHERE ibex = ?
   AND site = ?";
        $self->{'idb'}->execute($sql, $new_value, $self->{'ibex'}, $self->{'site'});
        $self->{'pat'}->{$field} = $new_value;
    }
    return $field =~ /\S/ ? $self->{'pat'}->get_field($field) : $self->{'pat'};
}

# Method:  process_result
# Purpose: Creates the display for the CareBridge result
# Params:  0: response hashref
# Returns: IBEX::RenderObject
sub process_result {
    my $self = shift;
    my $result = shift;
    my $render = IBEX::RenderObject->new();
    $render->update('calc_button',{'style'=>'visibility:hidden'});
    $render->delete('carebridge_status');
    $render->delete('carebridge_message');

    my $div = $render->insert_after('carebridge_fields','div', {'id'=>'carebridge_status','style'=>'width:100%;','class'=>'border_div',
            'children' => [
            ['div', {'style'=>'text-align:left;',
                'children' => [
                ['span', {'class'=>'title_info label','innerHTML'=>'Status:'}],
                ['span', {'id'=>'status_message','style'=>'vertical-align:middle;margin-left:-90px;padding-left:90px;width:100%;','innerHTML'=>$self->get_status_html($result)}]
                ]
            }]
            ]
        }
    );
    if (!$self->match_dispo_type($result)) {
        my $tag = $div->append_child('div', {
                'id'       => 'override_tag',
                'children' => [
                    ['span', {
                        'class'     => 'title_info label',
                        'innerHTML' => 'Override Reason:'
                    }],
                    ['span', {
                        'innerHTML' => $self->get_override_status_html
                    }],
                    ['input', {
                        'type'      => 'hidden',
                        'id'        => 'hidden_override_reason',
                        'value'     => $self->get_override_reason
                    }],
                    ['input', {
                        'type'      => 'hidden',
                        'id'        => 'hidden_override_stamp',
                        'value'     => $self->get_override_stamp
                    }]
                ]
            }
        );
        my $override = IBEX::Override->new(
            'db'   => $self->{'idb'},
            'cs'   => $self->org('cborcs'),
            'type' => 'CB'
        );
        foreach (@{$override->get_override('CareBridge')}) {
            $tag->append_child($_);
        }
    }
    if (-e $self->soc_file) {
        $div->append_child('br');
        $div->append_child('a', {
                'class'     => 'section_no_data',
                'style'     => 'padding:5px;',
                'href'      => '',
                'innerHTML' => 'View Summary of Care',
                'id'        => 'soc_link'
            }
        );
    }
    if ($result->{'body'}) {
        my $message;
        my $show_link = ($self->get_perm() && !$self->match_dispo_type($result));
        if ($show_link) {
            $message = {
                'children' => [
                    ['a', {
                        'class'     => 'section_no_data',
                        'href'      => 'ibex4b.mpex?w=M&p='.$self->{'ibex'},
                        'innerHTML' => $result->{MESSAGE()},
                        'title'     => 'Add Documentation'
                    }]
                ]
            };
        }
        else {
            $message = {
                'innerHTML'=>$result->{MESSAGE()}
            };
        }
        $div = $render->insert_after('carebridge_status','div', {
                'id'       => 'carebridge_message',
                'style'    => 'width:100%;',
                'class'    => 'border_div',
                'children' => [
                    ['div', {
                        'children' => [
                            ['span', {
                                'class'     => 'title_info label',
                                'style'     => 'float:left;',
                                'innerHTML' => 'CareBridge Message:'
                            }],
                            ['div', $message],
                            ['div', {
                                'style'     => 'clear:both;'
                            }]
                        ]
                    }]
                ]
            }
        );
        my $table_div = $div->append_child('div', {
                'style' => 'float:left;',
            }
        );
        foreach my $table (@{SCORE_TABLE()}) {
            my $header;
            if ($show_link) {
                $header = {
                    'children' => [
                    ['a', {
                        'href'      => 'ibex4b.mpex?w=M&p='.$self->{'ibex'},
                        'style'     => 'text-decoration:none;',
                        'innerHTML' => $table,
                        'title'     => 'Add Documentation'
                    }]
                    ]
                };
            }
            else {
                $header = {
                    'innerHTML'=>$table,
                };
            }
            my $results = $table_div->append_child('table', {
                    'class' => 'template',
                    'style' =>'margin:5px;',
                })->append_child('tbody', {
                    'children' => [
                        ['tr', {
                            'class'    => 'template_header',
                            'children' => [
                                ['th', $header, {
                                    'colSpan'   => 2,
                                }],
                            ]
                        }],
                    ]
                }
            );
            foreach my $row (@{SCORE_BODY->{$table}}) {
                $results->append_child('tr', {
                        'children' => [
                            ['td', {
                                'class'     => 'template_header',
                                'style'     => 'width:200px;text-align:right;',
                                'innerHTML' => SCORE_TITLE->{$row}
                            }],
                            ['td', {
                                'children' => [
                                    ['img',{
                                        'src' => 'rmi/images/bar'.$result->{'body'}->{$row}.'.gif'}
                                    ]
                                ]
                            }]
                        ]
                    }
                );
            }
        }
        if ($result->{ERROR()}) {
            $div->append_child('div', {
                    'class'     => 'border_div required_field',
                    'style'     => 'float:left;height:165px;text-align:center;margin:5px;',
                    'innerHTML' => $result->{ERROR()}
                }
            );
        }
        $div->append_child('div', {
                'style' => 'clear:both;'
            }
        );
    }
    return $render;
}

# Method:  soc_file
# Purpose: Gets the Summary of Care filename with directory
# Params:  none
# Returns: filename string
sub soc_file {
  my $self = shift;

  return $self->_soc_dir() . $IBEX::DIR . $self->{'ibex'} . '.pdf';
}

# Method:  _create_soc
# Purpose: Create Summary of Care pdf
# Params:  0: base64 encoded string
# Returns: True if file was created
sub _create_soc {
  my $self = shift;
  my $pdf_string = shift;

  return IBEX::PDF::write_base64_pdf($self->soc_file(),
                                     $pdf_string);
}

# Method:  _date
# Purpose: Reformat date to CareBridge format
# Params:  0: YYYYMMDD(hhmmss)
# Returns: string in the format YYYY-MM-DD
sub _date {
    my $self = shift;
    my $date = shift;
    return join '-', unpack('A4A2A2', $date);
}

# Method:  _get_cids_and_values
# Purpose: gets the clinical ids and values from the patient chart
# Params:  none
# Returns: array of hash refs with the clinical ids and values set
sub _get_cids_and_values {
  my $self = shift;
  my $emr = IBEX::EMR->new($self->{'site'},$self->{'ibex'});

  my @cid_vals;
  foreach my $line (@{$emr->get_active_emr_lines}) {
    my @items = @{IBEX::EMR::Line->new($line)->data()};
    foreach my $item (@items) {
      if ($item->clinical_id()) {
        my $cid_val = {'Code' => $item->clinical_id()};
        if (IBEX::EMR::TEXT_WRITER()->{substr($item->chart_writer(),0,1)} && $item->value() =~ /\S/) {
          $cid_val->{'Value'} = IBEX::Escape::xml_escape($item->value());
        }
        push @cid_vals, $cid_val;
      }
    }
  }
  return @cid_vals;
}

# Method:  _get_name
# Purpose: Retrieve user name from drs
# Params:  User number
# Returns: string in the format 'last, first'
sub _get_name {
    my $self = shift;
    my $user = shift;

    if (!exists $self->{'name'}->{$user}) {
        my $drs = $self->{'idb'}->select_row('SELECT first, last FROM drs WHERE num = ?', $user);
        $self->{'name'}->{$user} = $drs->{'last'}.', '.$drs->{'first'};
    }
    return $self->{'name'}->{$user};
}

# Method:  _get_soap_response
# Purpose: Calls the soap webservice
# Params:  0: xml message body
# Returns: IBEX::SOAP call response
sub _get_soap_response {
    my $self = shift;
    my $xml = shift;

    unless (defined $self->{'soap'}) {
      $self->{'soap'} = IBEX::SOAP->new(
          'uri'     => $self->org('carebridgeuri'),
          'service' => $self->org('carebridgeaddr'),
          'timeout' => $self->org('lynxtimeout'),
          'retries' => $self->org('lynxtries')
      );
    }
    my $resp = $self->{'soap'}->call('ProcessMessage',{'pcMessage'=>$xml});

    my $opts = IBEX::OrgOptions->new( $self->org('opts') );

    ##For extended debugging, create an XML file with the info stored in IBEX::SOAP and
    ## the values sent
    if ($opts->get_option($opts->CB_SHOW_EXT_DEBUG()) eq $opts->TRUE() &&
        open my $request_response, '>', $self->org('root').$IBEX::DIR.'temp'.$IBEX::DIR.$self->{'ibex'}.'.xml') {
        print $request_response $self->{'soap'}->get_last_message();
        close $request_response;
    }

    return $resp;
}

# Method:  _get_soap_xml
# Purpose: Build the xml message body (Lynx CareBridge defined, refer to the reference above)
# Params:  none
# Returns: xml text
sub _get_soap_xml {
    my $self = shift;
    my $sitelic = $self->org('sitelic');
    my @diags = $self->get_diagnoses;

    my $opts = IBEX::OrgOptions->new( $self->org('opts') );

    my $xml = IBEX::RenderObject->new();
    my $message = $xml->create_element('Message');
    $message->append_child('TransactionID',{
            'text' => $self->{'ibex'}.$self->{'losecs'}
        }
    );
    $message->append_child('Facility',{
            'children' => [
                ['ExternalCode',{
                    'text' => $sitelic.$self->{'site'}
                }]
            ]
        }
    );
    my $pat = $message->append_child('Patient',{
            'children' => [
                ['Sex',{
                    'text' => ($self->pat()->is_unknown() ||
                               $self->pat()->is_other()) ? $opts->get_option( $opts->LYNX_GENDER )
                                                         : $self->pat()->get_gender()
                }],
                ['MedRecNum',{
                    'text' => $self->pat('medrec')
                }],
                ['AccountNum',{
                    'text' => $self->pat('acctnum')
                }],
                ['Name',{
                    'text' => $self->pat->get_name
                }]
            ]
        }
    );
    if ($self->pat('dob')) {
        $pat->append_child('DOB',{
                'text' => $self->_date($self->pat('dob'))
            }
        );
    }
    $message->append_child('AdmitDateTime',{
            'text' => $self->_date($self->{'ibex'})
        }
    );
    foreach my $diag (@diags) {
        my $pri = ($diag->{'primary'}) ? 1 : 2;
        $message->append_child('Diag',{
                'children' => [
                    ['Code', {
                        'text' => $diag->{'alienkey'}
                    }],
                    ['Text', {
                        'text' => $diag->{'name'}
                    }],
                    ['Priority',{
                        'text' => $pri
                    }]
                ]
            }
        );
    }
    my $es = $message->append_child('EncounterStatePC',{
            'children' => [
                ['PC', {
                    'Code' => DISPO_MAP->{$self->pat('exittype')}
                }]
            ]
        }
    );
    foreach my $code ($self->_get_cids_and_values) {
        $es->append_child('PC', $code);
    }

    $message->append_child('WSConfig', {
            'children' => [
                ['ShowExtendedDebug', {
                    'text' => BOOLEAN_MAP()->{$opts->get_option($opts->CB_SHOW_EXT_DEBUG)}
                }],
                ['HideUnmappedDiagError', {
                    'text' => BOOLEAN_MAP()->{$opts->get_option($opts->CB_HIDE_UNMAP_DIAGS)}
                }],
                ['HideUnmappedPromptError', {
                    'text' => BOOLEAN_MAP()->{$opts->get_option($opts->CB_HIDE_UNMAP_PROMPT)}
                }],
            ]
        }
    );
    return $xml->get_html;
}

# Method:  _get_trx
# Purpose: Get the last active trx entry using service type or losecs
# Params:  0: Service number or losecs
# Returns: Hashref of trx data
sub _get_trx {
    my $self = shift;
    my $service = (exists TRX_SERVICE_MAP()->{$_[0]}) ? shift : qw{};
    my $losecs = shift;

    if ($service) {
      return $self->{'trx_entry'}->{$service} if (exists $self->{'trx_entry'}->{$service});
    } else {
      foreach (TRX_CB_SVC_RUN, TRX_CB_SVC_OVERRIDE) {
        if (exists $self->{'trx_entry'}->{$_} && $self->{'trx_entry'}->{$_}->{LOSECS()} == $losecs) {
          return $self->{'trx_entry'}->{$_};
        }
      }
    }

    my $sql = "
SELECT ".join(',', @{TRX_COLUMNS()})."
  FROM trx
 WHERE status = '".ACTIVE."'
   AND ibex = '".$self->{'ibex'}."'";
    if ($losecs =~ /\d/) {
        $sql .= " AND losecs = $losecs";
    }
    elsif ($service =~ /\d/) {
        $sql .= " AND type = '".TRX_CB_TYPE."' AND service = $service ORDER BY ".SYSDATE." desc";
    }
    else {
        die "Parameter required: losecs or trx service.\n";
    }

    my $trx = $self->{'idb'}->select_rows($sql);
    if ($trx) {
        $trx->{DISPO_TX_RX()} = $self->convert_dispo_tx_rx($trx->{DISPO_TX_RX()});
        $self->{LOSECS()} = $trx->{LOSECS()};
        $self->{'trx_entry'}->{$trx->{SERVICE()}} = $trx;
    }
    return $trx;
}

# Method:  _get_warnings
# Purpose: Retrieves the warning messages from the soap response
# Params:  0: hashref of the xml message body
# Returns: warnings as a string
sub _get_warnings {
    my $self = shift;
    my $xml = shift;

    return if (!exists $xml->{'Edits'}->{'Edit'});
    my $edits = (ref $xml->{'Edits'}->{'Edit'} eq ref []) ? $xml->{'Edits'}->{'Edit'} : [$xml->{'Edits'}->{'Edit'}];
    my @msgs;
    foreach my $edit (@{$edits}) {
        push @msgs, $edit->{'Message'};
    }
    return join '<br>', @msgs;
}

# Method:  _had_error
# Purpose: Check if CareBridge had an error
# Params:  0: response hashref
# Returns: true if there was an error
sub _had_error {
    my $self = shift;
    my $resp = shift;

    return (exists $resp->{DISPO_TX_RX()} && $resp->{DISPO_TX_RX()}->[RX] eq ERR());
}

# Method:  _new_trx
# Purpose: Creates a new trx entry for the service number, inactivates the previous entries for the service number
# Params:  0: Service number
#          1: (optional) trx hash reference
# Returns: losecs number
sub _new_trx {
    my $self = shift;
    my $service = shift;
    my $trx = shift;

    my $sql = "
UPDATE trx
   SET status = '".INACTIVE."'
 WHERE ibex = ?
   AND type = '".TRX_CB_TYPE."'
   AND status = '".ACTIVE."'
   AND service = ?";
    $self->{'idb'}->execute($sql, $self->{'ibex'}, $service);

    $trx->{'type'}    = TRX_CB_TYPE;
    $trx->{'service'} = $service;
    $trx->{'name'}    = TRX_SERVICE_MAP()->{$service};

    return IBEX::Transaction::add_transaction($self->{'idb'},$self->{'site'},$self->{'ibex'},$self->{'user'},$self->{'pat'},$trx);
}

# Method:  _process_soap_response
# Purpose: Processes the soap response
# Params:  0: IBEX::SOAP object
# Returns: hashref of IBEX::SOAP call response
sub _process_soap_response {
    my $self = shift;
    my $soap_resp = shift;

    my $result = {
        DISPO_TX_RX() => [$self->pat('exittype'),ERR]
    };
    
    ## If we have a response, don't worry about failed attempts
    if (!$soap_resp && (my $error = $self->{'soap'}->get_last_error)) {
        if ($error =~ /500.*connect/i || $self->{'soap'}->timed_out) {
            $result->{ERROR()} = STATUS_MESSAGE->{TIMEOUT()};
        }
        else {
            $result->{ERROR()} = $error;
        }
    }
    elsif (my $error = $self->_get_warnings($soap_resp)) {
        $result->{ERROR()} = $error;
    }

    # If the response has data and the response did not indicate a failure
    #   Refer to the Lynx CareBridge reference above
    if ($soap_resp->{'EncounterState'} && $soap_resp->{'Edits'}->{'Severity'} < FAIL) {
        $result->{'body'} = {
            IBEX()   => $self->{'ibex'},
            LOSECS() => $self->{'losecs'},
            SITE()   => $self->{'site'}
        };

        my $score_remap_hash;
        foreach my $key (@{SCORE_REMAP()}) {
            $score_remap_hash->{$key} = 1;
        }

        # Remap the xml tags that we are looking for into values we want to display
        foreach my $key (keys %{CB_REMAP()}) {
            # start with the value we are sent
            my $value = $soap_resp->{'EncounterState'}->{CB_REMAP->{$key}};
            if ( (!ref $value && lc $value eq 'false') || (ref $value eq ref {}) ) {
                # set to empty string if we are sent false or nothing(hashref)
                $value = '';
            }
            elsif ($key eq DOC_MEETS_DISPO) {
                # make sure we have a value for the dispo flag, if it isn't false
                $value ||= 1;
            }

            # We only care about the number if we get sent 'LVL*'
            $value = chop $value if ($value =~ /^LVL\d$/);

            if ($key eq SAFETY) {
                # 'safety' is all or none
                $value = ($value) ? BAR_FULL : BAR_NONE;
            }
            elsif (exists $score_remap_hash->{$key}) {
                # other scores are based on the LVL thresholds
                $value = ($value >= LVL_FULL) ? BAR_FULL:
                         ($value >= LVL_SOME) ? BAR_SOME:
                                                BAR_NONE;
            }

            $result->{'body'}->{$key} = $value;
        }

        $result->{MESSAGE()} = $result->{'body'}->{MESSAGE()};

        ##If the calculated score is less than the one we asked for, we do not have a match.
        ##If there is a match, we can use the patient's current dispo type.
        $result->{DISPO_TX_RX()}->[RX] = $result->{'body'}->{DOC_MEETS_DISPO()} ?
                                         $self->pat('exittype') :
                                         NONE();

    }

    if ($soap_resp->{'SummaryOfCareReport'}) {
      $self->_create_soc($soap_resp->{'SummaryOfCareReport'}->{'PDFBase64'});
    }

    return $result;
}

# Method:  _soc_dir
# Purpose: Creates the Summary of Care directory
# Params:  none
# Returns: directory string
sub _soc_dir {
  my $self = shift;

  my $root = $self->org('root');

  my ($year, $mon) = unpack 'A4A2', $self->{'ibex'};

  my $year_dir = $root . $IBEX::DIR . 'soc' . $IBEX::DIR . $year;
  my $mon_dir = $year_dir . $IBEX::DIR . $mon;

  if (! -d $year_dir) {
    mkdir $year_dir, 0777;
    mkdir $mon_dir, 0777;
  }
  elsif (! -d $mon_dir) {
    mkdir $mon_dir, 0777;
  }

  return $mon_dir;
}

# Method:  _store_cb_score
# Purpose: Stores the carebridge scores into carebridge_response
# Params:  0: response hashref
# Returns: none
sub _store_cb_score {
    my $self = shift;
    my $resp = shift;

    return if (!exists $resp->{'body'});
    my @values;
    foreach my $col (@{CB_COLUMNS()}) {
        my $val = $resp->{'body'}->{$col} || BAR_NONE();
        push @values, $val;
    }

    my $sql = "
INSERT INTO carebridge_response (".join(',', @{CB_COLUMNS()}).")
VALUES (".join(',', ( ('?') x @values) ).")";
    $self->{'idb'}->execute($sql, @values);
    return;
}

# Method:  _store_response
# Purpose: Stores the response in to the appropriate tables
# Params:  0: response hashref
# Returns: none
sub _store_response {
    my $self = shift;
    my $resp = shift;

    $self->pat('carebridge', $resp->{DISPO_TX_RX()}->[RX]);
    $self->pat('carebridge_doc_change', 'N');
    $self->_store_cb_score($resp);
    $self->_store_trx($resp);
    return;
}

# Method:  _store_trx
# Purpose: Stores returned data for Carebridge in trx
# Params:  0: response hashref
# Returns: none
sub _store_trx {
    my $self = shift;
    my $resp = shift;

    my $dispo = join '|', @{$resp->{DISPO_TX_RX()}};
    my $sql = "
UPDATE trx
   SET ".DISPO_TX_RX." = ?,
       ".ERROR." = ?,
       ".MESSAGE." = ?
 WHERE ibex = ?
   AND losecs = ?";
    $self->{'idb'}->execute($sql, $dispo, substr($resp->{ERROR()}, 0, TRX_FIELD_LENGTH), substr($resp->{MESSAGE()}, 0, TRX_FIELD_LENGTH), $self->{'ibex'}, $self->{'losecs'});
    return;
}

1;
