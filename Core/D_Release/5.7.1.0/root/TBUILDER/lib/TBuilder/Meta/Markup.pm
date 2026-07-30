use strict;

# Package: TBuilder::Meta::Markup
#
# Purpose: The markup object for Template Builder objects
#
# Methods: new
#          down_convert
#          up_convert
#          _init
#          label
#          wording
#          _get_writer
#          get_id
#          _get_charge
#          _get_risk
#          _get_abnormal
#          _get_vve
#          get_name_attr
#          __get_caret_string
#          __has_more
#          get_value_attr
#          get_label
#          layer

package TBuilder::Meta::Markup;
use base qw(TBuilder::Utils::Renderable
            TBuilder::Utils::Serializable
            TBuilder::Database::Persistent);

use constant {
    TABLE_NAME => 'tpl_markup',
};

use constant CHILD_INFO => {
    'children' => 'layer',
    'relation' => TBuilder::Database::Persistent::SINGLE(),
    'class'    => 'TBuilder::Element::Group',
};

use constant FIELDS => [
    'is_abnormal',
    'identifier',
    'charge_code_prefix',
    'charge_code_set',
    'charge_code_number',
    'risk_factor',
    'risk_alert',
    'mdm',
    'vve',
    'label',
    'wording',
    'part_id',
    'parent_id',
    'parent_type',
    'score',
    'seq',
    'status',
];

use constant EXPORT_FIELDS => [
  'is_abnormal',
  'identifier',
  'charge_code_prefix',
  'charge_code_set',
  'charge_code_number',
  'risk_factor',
  'risk_alert',
  'mdm',
  'vve',
  'label',
  'wording',
  'score',
];

use constant MARKUP_VALUE => {
  'TBuilder::Widget::Checkbox'      => 1,
  'TBuilder::Widget::DropDown'      => 1,
  'TBuilder::Widget::RadioGroup'    => 1,
  'TBuilder::Widget::SelectBox'     => 1,
  'TBuilder::Widget::SuperCheckbox' => 1,
};

use constant NO_VALUE => {
  'TBuilder::Widget::DateCalendar'      => 1,
  'TBuilder::Widget::DateTimeCalendar'  => 1,
  'TBuilder::Widget::PepidResult'       => 1,
  'TBuilder::Widget::TextBox'           => 1,
  'TBuilder::Widget::TextField'         => 1,
};


# Method:  new
# Purpose: Create new markup object
# Params:  0: label (optional)
#          1: wording (optional)
#          2: selected (optional)
# Returns: new markup object
sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );
  $self->_init;

  $self->label( $_[0] )    if ( $_[0] );
  $self->wording( $_[1] )  if ( $_[1] );
  $self->selected( $_[2] ) if ( $_[2] );

  return $self;
}

# Method:  down_convert
# Purpose: Convert export fields for previous version
# Params:  0: fields hashref
#          1: version to match
# Returns: none
sub down_convert {
  my $self = shift;
  my $fields = shift;
  my $version = shift;

  return if !$version;
  if ($version le '0501') {
    my $score = delete $fields->{'score'};
    my $is_added_to_score = '';
    my $is_forced_high_score = '';
    if ($score eq 'E') {
      $is_forced_high_score = 1;
    }
    elsif ($score eq 'D' || $score eq 'N') {
      $is_added_to_score = 1;
    }
    $fields->{'is_added_to_score'} = $is_added_to_score;
    $fields->{'is_forced_high_score'} = $is_forced_high_score;
  }
  if ($version le '0500') {
    if ($fields->{'risk_alert'}) {
      my $risk;
      if (my $vendor = $self->get_part()->risk_vendor()) {
        my $risk_mapping = TBuilder::Utils::RiskMapping->( $self );
        if (my $data = $risk_mapping->get_info( $vendor )) {
          $risk = $data->{'id'};
        }
      }
      $fields->{'risk_alert'} = $risk;
    }
  }
  return;
}

# Method:  up_convert
# Purpose: Convert import fields from previous version
# Params:  0: fields hashref
# Returns: none
sub up_convert {
  my $self = shift;
  my $fields = shift;

  if (delete $fields->{'is_forced_high_score'}) {
    $fields->{'score'} = 'E';
  }
  elsif (delete $fields->{'is_added_to_score'}) {
    $fields->{'score'} = 'D';
  }
  return;
}

# Method:  _init
# Purpose: Initialize instance parameters
# Params:  none
# Returns: none
sub _init {
  my $self = shift;
  $self->SUPER::_init;

  $self->{'LAYER'} = '';   # layer, needs to be sub-class of renderable

  # attributes
  $self->{'IDENTIFIER'}         = '';    #for javascript; possible take from widget name
  $self->{'IS_ABNORMAL'}        = '';    #^U
  $self->{'CHARGE_CODE_PREFIX'} = 'Q';
  $self->{'CHARGE_CODE_SET'}    = '';      #P,I,S, or X
  $self->{'CHARGE_CODE_NUMBER'} = '';
  $self->{'RISK_FACTOR'}        = '';
  $self->{'RISK_ALERT'}         = '';
  $self->{'MDM'}                = '';
  $self->{'VVE'}                = '';
  $self->{'LABEL'}              = '';
  $self->{'WORDING'}            = '';
  $self->{'PART_ID'}            = undef;
  $self->{'PARENT_ID'}          = undef;
  $self->{'PARENT_TYPE'}        = undef;
  $self->{'STATUS'}             = 'A';
  $self->{'SCORE'}              = '';
  $self->{'SEQ'}                = '';
  $self->{'SELECTED'}           = undef;
  return;
}

# Method:  label
# Purpose: Set or get label
# Params:  0: label (optional)
# Returns: label string (if not setting it)
sub label {
  my $self = shift;
  my $word = shift;
  if ( $word ) {
    $self->{ LABEL } = $word;
    return;
  }
  else {
    $word = $self->{ LABEL };
    $word =~ s/\"/\'\'/g;
    return $word;
  }
}

# Method:  wording
# Purpose: Set or get wording
# Params:  0: wording (optional)
# Returns: wording string (if not setting it)
sub wording {
  my $self = shift;
  my $word = shift;
  if ( $word ) {
    $self->{ WORDING } = $word;
    return;
  }
  else {
    $word = $self->{ WORDING };
    $word =~ s/\"/\'\'/g;
    return $word;
  }
}

# Method:  _get_writer
# Purpose: Get the caret value
# Params:  none
# Returns: Carat value
sub _get_writer {
  my $self  = shift;
  my $ptype = $self->_parent->type();
  my $score = $self->score();

  my $string;
  if (exists NO_VALUE()->{$ptype} && $self->is_abnormal()) {
    $string = 'U';
  }
  elsif ($score eq 'E') {
    $string = 'E';
  }
  elsif (exists NO_VALUE()->{$ptype}) {
    $string = $score ? 'C' : 'c';
  }
  elsif (exists MARKUP_VALUE()->{$ptype}) {
    $string = $score eq 'N' ? 'n' : $score ? 'D' : 'd';
  }
  elsif ($ptype =~ /Title/) {
    $string = 'd';
  }

  if (exists NO_VALUE()->{$ptype}) {
    $string .= $self->wording;
  }

  return $string;
}

# Method:  get_id
# Purpose: Get the markup level id for widget
# Params:  0: boolean if called from layer
# Returns: id
sub get_id {
    my $self = shift;
    my $layer = shift;
    my $widget = $self->_parent;

    my $id = $widget->name();
    my $type = $widget->type;
    if ($type eq 'TBuilder::Widget::SelectBox' ||
        ($layer && ($type eq 'TBuilder::Widget::RadioGroup' ||
                    $type eq 'TBuilder::Widget::DropDown')) ) {
        my $i;
        for ($i=0; $i<@{$widget->markups}; $i++) {
            last if $self == $widget->markups->[$i];
        }
        $id .= '.'.$i;
    }
    
    return $id;
}

# Method:  _get_charge
# Purpose: Get charge code
# Params:  none
# Returns: charge code
sub _get_charge {
  my $self = shift;
  if ( $self->{ CHARGE_CODE_SET } && $self->{ CHARGE_CODE_NUMBER } ) {
    return $self->{ CHARGE_CODE_PREFIX } . $self->{ CHARGE_CODE_SET } . $self->{ CHARGE_CODE_NUMBER };
  }
  return '';
}

# Method:  _get_risk
# Purpose: Get risk light
# Params:  none
# Returns: risk light
sub _get_risk {
  my $self = shift;
  return $self->get_part->risk_lights() ? $self->risk_factor() : '';
}

# Method:  _get_abnormal
# Purpose: Get abnormal tag
# Params:  none
# Returns: U if abnormal
sub _get_abnormal {
  my $self = shift;
  return $self->is_abnormal() ? 'U' : '';
}

# Method:  _get_vve
# Purpose: Get vve tag (used to be for vital signs, but not enterable via tbuilder anymore)
# Params:  none
# Returns: vve tag
sub _get_vve {
  my $self = shift;
  if ( $self->{ VVE } ) {
    return 'VVE' . $self->{ VVE };
  }
  return;
}

# Method:  get_name_attr
# Purpose: Create the name value of the html input
# Params:  none
# Returns: name string
sub get_name_attr {
  my $self = shift;
  my @c = ( $self->_get_writer, $self->get_id );

  my $widget_type = $self->_parent->type;
  if (exists MARKUP_VALUE()->{$widget_type}) {
    push @c, '', $self->_get_risk;
  }
  else {
    push @c, $self->_get_charge, $self->_get_risk, $self->identifier,  $self->mdm();
  }
  return __get_caret_string( @c );
}

# Method:  __get_caret_string
# Purpose: Build caret string
# Params:  0+: items in caret string
# Returns: caret string
sub __get_caret_string {
  my $s;

  for ( my $i = 0; $i < @_; $i++ ) {
    $s .= '^' if ( __has_more( $i, \@_ ) );
    $s .= $_[$i] if ( $_[$i] );
  }
  return $s;
}

# Method:  __has_more
# Purpose: Look ahead for additional fields
# Params:  0: index
#          1: arrayref of caret items
# Returns: true if more exist
sub __has_more {
  my ( $c, $p ) = @_;
  for ( my $i = $c; $i < @$p; $i++ ) {
    return 1 if ( $$p[$i] );
  }
  return;
}

# Method:  get_value_attr
# Purpose: Create the value for the html input
# Params:  none
# Returns: value
sub get_value_attr {
  my $self = shift;
 
  my $parent = $self->_parent;
  my $p_type = $parent->type;
  if (exists NO_VALUE()->{$p_type}) {
    return;
  }

  if ( $parent->name =~ /\.u$/ ) {
    return $self->label;
  }

  my $str;
  if ( $self->wording ) {
    $str = $self->wording;
  }
  elsif ( $p_type =~ /Checkbox$/ ) {
    if ($parent->markups->[0] != $self) {
      $str = ($parent->markups->[2] == $self ? 'No ' : '') . $parent->label;
    }
  }
  else {
    $str = $self->label;
  }

  if (exists MARKUP_VALUE()->{$p_type}) {
    my $i = 0;
    foreach my $m (@{$parent->markups}) {
      last if ($m == $self);
      $i++ if ($str && $str eq $m->wording);
    }
    $str .= __get_caret_string( $self->_get_charge, $self->_get_abnormal, $self->identifier, '', $i, $self->mdm());
  }
  else {
    $str .= __get_caret_string( '', $self->_get_abnormal );
  }

  return $str;
}

# Method:  get_label
# Purpose: Get label text
# Params:  none
# Returns: label
sub get_label {
  my $self = shift;
  my $text = $self->label;

  if ( !$text ) {
    my $parent = $self->_parent;
    if ( $parent->type =~ /^TBuilder::Widget::(Super)*Checkbox$/ ) {
      if ( $parent->markups->[2] == $self ) {
        $text = 'No ' . $parent->label;
      }
      elsif ( $parent->markups->[0] != $self ) {
        $text = $parent->label;
      }
    }
    else {
      $text = $parent->label;
    }
  }
  return $text;
}

# Method:  layer
# Purpose: Set or get layer
# Params:  0: Group object (optional)
# Returns: Layer Group object
sub layer {
  my $self  = shift;
  my $layer = shift;

  if ( $layer ) {
    $layer->tag->{ CLASS } .= ' Layer';
    $layer->_parent( $self );
    $layer->is_layer( 1 );
    $self->SUPER::layer( $layer );
  }
  return $self->{ 'LAYER' };
}

1;
