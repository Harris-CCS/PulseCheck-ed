use strict;

# Package: IBEX::Disposition
#
# Purpose: Object to handle Disposition type and location
#
# Methods: new
#          get_html
#          get_json
#          add_title
#          add_field
#          add_hidden
#          add_selected
#          add_dropdown
#          mapping_count
#          remove_dropdown
#          _set_selected
#          _permission
#          _data_item
#          _get_options
#          _find_selected

package IBEX::Disposition;
use IBEX::Permission;
use IBEX::RenderObject;
use IBEX::RenderObject::Element;
use IBEX::Escape;
use base 'IBEX::FormCommons';

use constant {
    # dataitem options
    PRESENT  => 'P',
    REQUIRED => 'R',
    ABSENT   => 'A',

    # permissions
    READ     => IBEX::Permission::READ_PERM(),
    WRITE    => IBEX::Permission::WRITE_PERM(),
    EXCLUDE  => IBEX::Permission::EXCLUDE_PERM(),

    # idx types
    EXITTYPE => 'ET',
    EXITCODE => 'E',

    # Med Reconciliation
    NOT_APPLICABLE => ' (not applicable for this disposition type)',
};

# mapping for display text
use constant DISPLAY_MAP => {
    EXITTYPE() => 'Disposition Type',
    EXITCODE() => 'Disposition',
};

# mapping for input name
use constant INPUT_MAP => {
    EXITTYPE() => 'exittype',
    EXITCODE() => 'exitcode',
};


# Method:  new
# Purpose: Create a new IBEX::Disposition object
# Params:  0: org hashref
#          1: drs hashref
#          2: optional hashref (pat, display, medrecon, dropdown_class, no_spacer)
# Returns: self
sub new {
    my $class = shift;
    my $org = shift;
    my $drs = shift;
    my $params = (ref $_[0] eq ref {}) ? shift : {};

    my $self = $class->SUPER::new();
    $self->set_org($org);
    $self->set_drs($drs);
    $self->set_pat($params->{'pat'}) if (exists $params->{'pat'});
    bless($self, $class);

    $self->_set_selected($self->{'pat'}->{INPUT_MAP->{EXITTYPE()}},$self->{'pat'}->{INPUT_MAP->{EXITCODE()}});

    $self->{'set_default'} = $params->{'set_default'};
    $self->{'display'} = $params->{'display'} || PRESENT;
    $self->{'medrecon_needed'} = $self->{'pat'}->{'medrecon_needed'};
    $self->{'medrecon_dataitem'} = $params->{'medrecon'};
    $self->{'dropdown_class'} = $params->{'dropdown_class'} || 'fixed_select';
    $self->{'no_spacer'} = $params->{'no_spacer'};

    $self->{'output'} = IBEX::RenderObject->new();
    $self->_check_required('new', 'org', 'drs');
    return $self;
}

# Method:  get_html
# Purpose: Draw the html
# Params:  none
# Returns: html string
sub get_html {
    my $self = shift;
    $self->add_field(EXITTYPE);
    $self->add_field(EXITCODE);
    return $self->{'output'}->get_html;
}

# Method:  get_json
# Purpose: Get json text for ajax call (build new dropdown)
# Params:  0: dispo type id
#          1: dispo code id
# Returns: json string
sub get_json {
    my $self = shift;
    my $type = shift;
    my $code = shift;
    $self->_set_selected($type,$code);

    # Need to add the conditional check so that even if the dispo types are not mapped for a site,
    # the medrecon status info needs to be updated.
    if ($self->{'change_medrecon'}) {
        $self->get_medrecon;
    }
    if ($self->{'change_dropdown'}) {
        $self->remove_dropdown(EXITCODE);
        $self->add_dropdown(EXITCODE);
    }
    return $self->{'output'}->get_json;
}

# Method: change_dropdown
# Purpose: set's the variable only if the site has atleast one dispo type mapped to disposition
# Params: None
# Returns: None
sub change_dropdown {
  my $self = shift;
  $self->{'change_dropdown'} = 1;
  return;
}

# Method:  change_medrecon
# Purpose: set's the variable only if Med Recon data item is required for dispo
#          and reconciliation is incomplete for the patient
# Params:  0: flag to indicate that the med reconciliation data item is not absent and is incomplete
#          1: flag to indicate that the med reconciliation is required
# Returns: None
sub change_medrecon {
  my $self = shift;
  my $change_medrecon = shift;
  my $medrecon_dt_required = shift;
  $self->{'change_medrecon'} = 1 if ($change_medrecon);
  $self->{'medrecon_dt_required'} = 1 if ($medrecon_dt_required);
  return;
}

# Method:  get_medrecon
# Purpose: updates the style and display of the Med recon section under dispo based on the dispo type selected
# Params:  0: dispo type id
# Returns: None
sub get_medrecon {
  my $self = shift;
  my $dispo_type = $self->{'selected'}->{EXITTYPE()};

  if ($self->{'change_medrecon'}) {
    my $sql = "SELECT misc FROM idx WHERE site=? AND type='ET' AND id=?";
    my $recon_not_needed = $self->{'db'}->select_row($sql, $self->{'org'}->{'exitcs'}, $dispo_type)->{'misc'};
    my $dispotype_display = ($recon_not_needed eq 'Y') ? NOT_APPLICABLE : '';
    my $recon_class = '';
    if ($self->{'medrecon_dt_required'}) {
      $recon_class = ($recon_not_needed eq 'Y') ? '' : 'strong_info';
    }

    $self->{'output'}->update('dispotype', {'innerHTML' => $dispotype_display});
    $self->{'output'}->update('medrecon', {'class' => $recon_class});
  }
  return;
}

# Method:  add_title
# Purpose: Adds the title for the field
# Params:  0: exittype (ET) or exitcode (E)
# Returns: none
sub add_title {
    my $self = shift;
    my $tag = shift;

    my $class = ($self->_data_item(REQUIRED) && ($tag eq EXITCODE || $self->mapping_count) ? 'strong_info' : 'title_info') . ' label label-input form-control';
    $self->{'output'}->create_element('label',{'id'=>'title_'.INPUT_MAP->{$tag},'class'=>$class,'innerHTML'=>DISPLAY_MAP->{$tag}});
    return;
}

# Method:  add_field
# Purpose: Adds the field
# Params:  0: exittype (ET) or exitcode (E)
# Returns: none
sub add_field {
    my $self = shift;
    my $tag = shift;

    if (!$self->_data_item(ABSENT) && $self->{'usr_grid'}->is_write( IBEX::Permission::DISPOSITION ) ) {
        $self->add_dropdown($tag);
    }
    else {
        $self->add_selected($tag);
    }
    return;
}

# Method:  add_hidden
# Purpose: Adds a hidden input
# Params:  0: exittype (ET) or exitcode (E)
# Returns: none
sub add_hidden {
    my $self = shift;
    my $tag = shift;
    $self->{'output'}->create_element('input',{'type'=>'hidden','name'=>INPUT_MAP->{$tag},'value'=>$self->{'pat'}->{INPUT_MAP->{$tag}}});
    return;
}

# Method:  add_selected
# Purpose: Adds the title and text display for the selected choice
# Params:  0: exittype (ET) or exitcode (E)
# Returns: none
sub add_selected {
    my $self = shift;
    my $tag = shift;
    my $selected = $self->{'selected'}->{$tag};
    if (!$self->_data_item(ABSENT) && ($tag eq EXITCODE || $self->_get_options($tag))) {
        $self->add_title($tag);
        my $opt = {'innerHTML'=>'(blank)'};
        if ($selected =~ /\S/ && !($opt = $self->_find_selected($tag))) {
            $opt->{'innerHTML'} = $selected;
        }
        $self->{'output'}->create_element('span',{'class'=>'info value','innerHTML'=>$opt->{'innerHTML'}});
    }
    $self->add_hidden($tag);
    return;
}

# Method:  add_dropdown
# Purpose: Adds the title and dropdown for the field or (a hidden input if no exittypes are found)
# Params:  0: exitcode (E) or exittype (ET)
# Returns: none
sub add_dropdown {
    my $self = shift;
    my $tag = shift;

    my @opts = $self->_get_options($tag);
    if ($tag eq EXITCODE || @opts) {
        $self->add_title($tag);
        my $sel_att = {
            'id'    => INPUT_MAP->{$tag},
            'name'  => INPUT_MAP->{$tag},
            'class' => $self->{'dropdown_class'},
        };

        if ($tag eq EXITTYPE) {
            my $query_str = '';

            # send the recon variable only if the Med recon data item is present or required and its status is incomplete
            if ($self->{'medrecon_needed'} eq 'Y' && $self->{'medrecon_dataitem'} ne ABSENT) {
                $query_str .= q[+'&recon=1'];
                $query_str .= q[+'&recondt=1'] if ($self->{'medrecon_dataitem'} eq REQUIRED);
            }

            # send the dispo code to the query string only if mapping is present
            if ($self->mapping_count) {
                $query_str .= q[+'&code='+document.getElementById('exitcode').value];
                $query_str .= q[+'&set_default=1'] if $self->{'set_default'};
            }

            $query_str .= q[+'&dropdown_class=] . IBEX::Escape::url_escape($self->{'dropdown_class'}) . q['];

            # onchange event should happen only if one of the above criteria is met.
            if ($query_str) {
                $sel_att->{'onchange'} = qq[sendRequest('ibex6z.ibx?mode=dispo&type='+this.value$query_str);];
            }
        }
        my $select = IBEX::RenderObject::Element->new('select',$sel_att);
        $select->append_child('option');
        foreach my $atts (@opts) {
            $select->append_child('option',$atts);
        }
        $self->{'output'}->insert_after('title_'.INPUT_MAP->{$tag},'span',{'class'=>'dispo-wrapper', 'children' => [$select]});
        if (!$self->{'no_spacer'}) {
            $self->{'output'}->create_element('#text', {'text' => ' '});
            $self->{'output'}->create_element('span',{'class'=>'spacer'}) if $tag eq EXITTYPE();
        }
    }
    else {
        $self->add_hidden($tag);
    }
    return;
}

# Method:  mapping_count
# Purpose: Count of the active rows in dispo_type_mapping table
# Params:  none
# Returns: number of rows
sub mapping_count {
    my $self = shift;
    if (!exists $self->{'count'}) {
        my $sql = "
SELECT count(*) AS count
  FROM dispo_type_mapping d, idx et, idx e
 WHERE d.dispo_type = et.id
   AND et.type = '".EXITTYPE."'
   AND d.site = et.site
   AND et.status IN ('A', 'D')
   AND d.dispo = e.id
   AND e.type = '".EXITCODE."'
   AND d.site = e.site
   AND e.status IN ('A', 'D')
   AND d.site = ".$self->{'org'}->{'exitcs'};

        $self->{'count'} = $self->{'db'}->select_row($sql)->{'count'};
    }
    return $self->{'count'};
}

# Method:  remove_dropdown
# Purpose: Ajax remove of the previous dropdown
# Params:  0: exitcode (E) or exittype (ET)
# Returns: none
sub remove_dropdown {
    my $self = shift;
    my $tag = shift;
    $self->{'output'}->delete(INPUT_MAP->{$tag});
    return;
}

# Method:  _set_selected
# Purpose: Set the selected dispo type or code
# Params:  0: selected exittype id
#          1: selected exitcode id
# Returns: none
sub _set_selected {
    my $self = shift;
    $self->{'selected'}->{EXITTYPE()} = shift;
    $self->{'selected'}->{EXITCODE()} = shift;
    return;
}

# Method:  _permission
# Purpose: Compares the disposition permission from DRS->GRID
# Params:  0: read (R), write (W), exclude (X)
# Returns: true or false
sub _permission {
    my $self = shift;
    my $match = shift;
    if (!exists $self->{'permission'}) {
        $self->{'permission'} = $self->{'usr_grid'}->get_perm( IBEX::Permission::DISPOSITION );
    }
    return ($self->{'permission'} eq $match);
}

# Method:  _data_item
# Purpose: Compares the data_item
# Params:  0: present (P), required (R), or absent (A)
# Returns: true or false
sub _data_item {
    my $self = shift;
    my $match = shift;
    return ($self->{'display'} eq $match);
}

# Method:  _get_options
# Purpose: Select options from idx for exittype or exitcode
# Params:  0: exittype (ET) or exitcode (E)
# Returns: Array of hashrefs
sub _get_options {
    my $self = shift;
    my $tag = shift;
    my $selected = $self->{'selected'}->{$tag};
    my @opts;

    if (!$self->mapping_count || $tag eq EXITTYPE || $self->{'selected'}->{EXITTYPE()} =~ /\S/) {
        my $sql = "SELECT i.name AS innerHTML, i.id AS value";
        if ($selected =~ /\S/) {
            $sql .= ", CASE i.id WHEN '$selected' THEN 1 ELSE 0 END AS selected";
        }
        elsif ($self->{'set_default'}) {
            $sql .= ", CASE i.status WHEN 'D' THEN 1 ELSE 0 END AS selected";
        }
        $sql .= "
  FROM idx i";
        $sql .= "
 INNER JOIN dispo_type_mapping d
    ON i.id = d.dispo
   AND d.dispo_type = '".$self->{'selected'}->{EXITTYPE()}."'
   AND d.site = i.site" if ($tag eq EXITCODE && $self->mapping_count);
        $sql .= "
 WHERE i.type = '$tag'
   AND i.site = ".$self->{'org'}->{'exitcs'}."
   AND i.status IN ('A', 'D')
 ORDER BY";
        $sql .= " i.misc2," if ($tag eq EXITTYPE);
        $sql .= " i.name";
        while (my $row = $self->{'db'}->select_rows($sql)) {
            if ($row->{'selected'}) {
                $selected = '';
            }
            elsif (exists $row->{'selected'}) {
                delete $row->{'selected'};
            }
            $row->{'innerHTML'} = IBEX::Escape::html_escape( $row->{'innerHTML'} );
            push @opts, $row;
        }
    }
    if ($tag eq EXITCODE() && $selected =~ /\S/ && $selected eq $self->{'pat'}->{INPUT_MAP->{$tag}}) {
        if (my $opt = $self->_find_selected($tag)) {
            push @opts, $opt;
        }
    }
    return @opts;
}

# Method:  _find_selected
# Purpose: Find name for selected exittype or exitcode
# Params:  0: exittype (ET) or exitcode (E)
# Returns: hashref {value=>id,innerHTML=>name}
sub _find_selected {
    my $self = shift;
    my $tag = shift;
    my $selected = $self->{'selected'}->{$tag};
    my $sql = "
SELECT id AS value, name AS innerHTML, 1 AS selected
  FROM idx
 WHERE id = '$selected'
   AND type = '$tag'
   AND site = ".$self->{'org'}->{'exitcs'};

    my $row = $self->{'db'}->select_row($sql);
    return keys %{$row} ? $row : undef;
}

1;
