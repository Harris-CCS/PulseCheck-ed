use strict;

# Package: TBuilder::Element::Part
#
# Purpose: The part object for Template Builder objects
#
# Methods: new
#          cbd
#          file_name
#          find
#          find_from_name
#          groups
#          load
#          order_by
#          preload
#          preloader
#          store
#          republish_required
#          publish
#          store_meta_data
#          render
#          get_div_block
#          stop_div_block
#          _file_path
#          _get_height_of_elements
#          _init

package TBuilder::Element::Part;
use IBEX::Time;
use IBEX::RenderObject;
use TBuilder::Database::CBDData;
use TBuilder::Database::Preloader;
use TBuilder::Utils::Config;
use base qw(TBuilder::Utils::Renderable
            TBuilder::Database::Persistent
            TBuilder::Utils::Serializable);

use constant {
    DEFAULT_COLUMNS => 3,
    TABLE_NAME      => 'tpl_part',
};

use constant CHILD_INFO => {
    'children' => 'groups',
    'relation' => TBuilder::Database::Persistent::MULTIPLE(),
    'class'    => 'TBuilder::Element::Group',
};

use constant FIELDS => [
    'name',
    'site',
    'status',
];

use constant DATE_FIELDS => [
  'creation_date',
  'modification_date',
  'publication_date',
];

use constant META_FIELDS => [
  @{DATE_FIELDS()},
  'version',
  'trv',
  'trv_base',
  'layout_cols',
];

use constant EXPORT_FIELDS => [
  @{META_FIELDS()},
  'name',
  'site',
];


# Method:  new
# Purpose: Create a TBuilder::Element::Part
# Params:  0: name
# Returns: self
sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );
  $self->_init;
  $self->name( $_[0] ) if ( $_[0] );
  return $self;
}

# Method:  cbd
# Purpose: Set and return CBDData object
# Params:  0: flag to enable cbd
# Returns: CBDData object
sub cbd {
  my $self = shift;
  my $cbd  = shift;
  if ( $cbd && !$self->{ CBD } ) {
    $self->{ CBD } = TBuilder::Database::CBDData->new( $self->site );
  }
  return $self->{ CBD };
}

# Method:  file_name
# Purpose: Get file name for publishing
# Params:  0: extention
# Returns: file name
sub file_name {
    my $self = shift;
    my $ext = shift || 'txt';

    my $name = $self->name.'.'.$ext;
    $name =~ tr/ \t\n/___/;
    return $name;
}

# Method:  find
# Purpose: Get list of parts that match criteria
# Params:  0: hashref of where conditions
#          1: convert dates and trv to display format
# Returns: arrayref of hashref of part data
sub find {
  my $self = shift;
  my $where = shift;
  my $display = shift;

  my $found = $self->SUPER::find($where);
  if ($display) {
    foreach my $part_data (@{$found}) {
      foreach my $field (@{DATE_FIELDS()}) {
        $part_data->{$field} = IBEX::Time::short_date_time($part_data->{$field});
      }
      $part_data->{'trv'} = $part_data->{'trv'} eq 'T' ? 'TRV' : 'Custom';
    }
  }
  return $found;
}

# Method:  find_from_name
# Purpose: Get part or parts that match the name
# Params:  0: part filename
# Returns: arrayref of hashref of part data
sub find_from_name {
  my $self = shift;
  my $name = shift;

  my $all = wantarray();
  
  $self->name($name);
  my $id;
  my $file = $self->_file_path().$self->file_name();
  if (-e $file && open my $file, '<', $file) {
    my $part_info = <$file>;
    close $file;
    if ($part_info =~ /^<!--.part name="(.+)" id="(\d+)"/) {
      $name = $1;
      $id = $2;
    }
  }

  my $where = {
    'site'   => $self->site(),
    'status' => 'A',
  };
  if ($all) {
    my $search_name = $name;
    $search_name =~ s/\.\w+$//;
    $where->{'name'} = $search_name.'%';
  }
  else {
    $where->{'name'} = $name;
  }
  my @found = @{$self->find($where,1)};
  my $selected;
  foreach my $part_data (@found) {
    if ($part_data->{'id'} == $id) {
      delete $selected->{'selected'} if $selected;
      $part_data->{'selected'} = 'true';
      $selected = $part_data;
      last;
    }
    elsif (lc $part_data->{'name'} eq lc $name) {
      delete $selected->{'selected'} if $selected;
      $part_data->{'selected'} = 'true';
      $selected = $part_data;
    }
  }
  if ($all && !$selected) {
    unshift @found, {
      'name'              => $name,
      'trv'               => 'Text file',
      'modification_date' => '',
      'selected'          => 'true',
    };
  }

  return $all ? @found : $selected;
}

# Method:  groups
# Purpose: Append and return groups
# Params:  0+: groups
# Returns: arrayref of groups
sub groups {
    my $self = shift;
    my @groups = @_;

    foreach my $g ( @groups ) {
        $g->_parent( $self );
    }
    return $self->SUPER::groups( @groups );
}

# Method:  load
# Purpose: Loads the part based on id
# Params:  0: part hashref or part id (optional if _pk is set)
# Returns: none
sub load {
    my $self = shift;
    my $data = shift || $self->_pk;

    $self->_init;
    if (!ref $data) {
        $self->_pk( $data );
    }
    elsif (ref $data eq ref {}) {
        $self->_pk( $data->{'id'} );
    }
    die "Id needed to load a part.\n" unless $self->_pk;
    $self->preload($data);
    $self->SUPER::load;
    return;
}

# Method:  order_by
# Purpose: Order by for find
# Params:  none
# Returns: order by string
sub order_by {
  return 'name,trv desc,modification_date';
}

# Method:  preload
# Purpose: preload db rows for part
# Params:  0: part hashref or part id (optional)
# Returns: none
sub preload {
    my $self = shift;
    my $data = shift || $self->_pk;

    $self->preloader->load($data);
    return;
}

# Method:  preloader
# Purpose: Creates and returns Preloader object
# Params:  none
# Returns: Preloader object
sub preloader {
  my $self = shift;
  if ( !exists $self->{ '_PRELOADER' } ) {
    $self->{ '_PRELOADER' } = TBuilder::Database::Preloader->new;
  }
  return $self->{ '_PRELOADER' };
}

# Method:  store
# Purpose: Save part to DB
# Params:  none
# Returns: none
sub store {
    my $self = shift;

    my $new  = !$self->_pk;
    my $meta_data = {'layout_cols'=>$self->layout_cols};
    my $date = IBEX::Time::timestamp();

    $self->preload if !$new;
    my $rows = $self->SUPER::store;
    $rows += $self->preloader->remove_delta if !$new;

    if ( $new ) {
        # Importing
        if ($self->version) {
            foreach my $field ('version','trv','trv_base','creation_date','modification_date') {
                $meta_data->{$field} = $self->$field;
            }
        }
        # Creating
        else {
            $meta_data->{'trv'} = 'C';
            $meta_data->{'version'} =  1;
            $meta_data->{'creation_date'} = $date;
            $meta_data->{'modification_date'} = $date;
        }
        foreach my $field (@{META_FIELDS()}) {
            $self->$field('');
        }
    }
    # Editing
    elsif ( $rows ) {
        $meta_data->{'trv'} = 'C';
        $meta_data->{'version'} = $self->version + 1;
        $meta_data->{'modification_date'} = $date;
    }
    $self->store_meta_data($meta_data);
    return;
}

# Method:  republish_required
# Purpose: Check if a republish is required on a part
# Params:  0: part hashref
# Returns: true if required
sub republish_required {
    my $self = shift;
    my $data = shift;

    $self->site($data->{'site'});
    $self->name($data->{'name'});

    if ($data->{'publication_date'} < $data->{'modification_date'}) {
        return 1;
    }
    my $file = $self->_file_path . $self->file_name;
    if (!-e $file) {
        return 1;
    }

    my $days = IBEX::Time::diff_seconds($data->{'publication_date'}) / IBEX::Time::SECONDS_IN_DAY();
    if (-M $file > $days) {
        return 1;
    }
    return 0;
}

# Method:  publish
# Purpose: Saves the html part file in the parts folder
# Params:  none
# Returns: part name
sub publish {
    my $self = shift;
    my $force = shift;
    die "Require name!\n" unless ( $self->name );
    die "Require site!\n" unless ( $self->site );

    my $file = $self->_file_path . $self->file_name;

    unlink $file if -e $file && !-w $file;
    open my $txt, '>', $file or die 'Couldn\'t publish ' . $file;
    print $txt $self->render( 1 );
    close $txt;

    $self->store_meta_data({'publication_date'=>IBEX::Time::timestamp()});

    return $self->name;
}

# Method:  store_meta_data
# Purpose: Store and load meta data
# Params:  0: meta data hashref
# Returns: none
sub store_meta_data {
    my $self = shift;
    my $data = shift;

    foreach my $field (@{META_FIELDS()}) {
        next if !exists $data->{$field};
        if ($data->{$field} eq $self->$field) {
            delete $data->{$field};
            next;
        }
        $self->$field($data->{$field});
    }
    return if !keys %{$data} || !$self->_pk;

    my $sql = $self->_upd_stmt( TABLE_NAME(), $data, { 'id' => $self->_pk } );
    $self->begin;
    $self->_execute( $sql );
    $self->commit;

    return;
}

# Method:  render
# Purpose: Creates html from object
# Params:  0: flag to indicate PartPublish.tmpl file
# Returns: html
sub render {
    my $self = shift;
    my $publish = shift;

    $self->transform;
    $self->_get_height_of_elements;

    my $tbuilder;
    my $obj = IBEX::RenderObject->new();
    if ($publish) {
        $obj->create_element('!--', {
                'part name'  => $self->name,
                'id'    => $self->_pk,
            });
        my $row = $obj->create_element('tr', {
                'newline'=>1,
                'children' => [
                    ['input', {'type'=>'hidden','name'=>'^H','value' => $self->name}],
                    ['script', {'text'=>'TBUILDER=true;loadJS(\'tbuilder/htdocs/main/tbuilder.js\');'}],
                ]
            });
        $tbuilder = $row->append_child('td', {
                'id'    => $self->name,
                'class' => 'normaln',
                'children' => [
                    ['input', {'type'=>'hidden','name'=>'part_node'}],
                ]
            });
    }
    else {
        my $js = 'if (typeof loadJS != \'undefined\') {'.
            'loadJS(\'tbuilder/htdocs/main/tbuilder.js\');'.
            'loadJS(\'tbuilder/htdocs/main/calendar/calendar.js\');'.
            'loadJS(\'tbuilder/htdocs/main/calendar/calendar-setup.js\');'.
            'loadJS(\'tbuilder/htdocs/main/calendar/lang/calendar-en.js\');'.
            'loadCSS(\'tbuilder/htdocs/main/calendar/calendar-blue.css\');'.
        '}';
        my $html = $obj->create_element('html', {
                'children' => [
                    ['head', {
                        'children' => [
                            ['title', {'innerHTML'=>$self->name}],
                            ['script', {'src'=>'javascript/load.js'}],
                            ['script', {'text'=>$js}],
                        ]
                    }]
                ]
            });
        my $body = $html->append_child('body', {'class'=>'TBuilder'});
        $tbuilder = $body->append_child('form',{
                'method' => 'POST',
                'id'     => 'form',
                'action' => '/tbuilder.ibx',
                'children' => [
                    ['input', {'type'=>'hidden','name'=>'action','value'=>'inspect'}]
                ]
            });
    }

    my $inputs = $tbuilder->append_child('div', {
            'class'   => 'hidden',
            'id'      => 'tbuilder_hidden_elements',
            'name'    => 'tbuilder_hidden_elements',
            'newline' => 1,
        });

    $tbuilder = $tbuilder->append_child('div', {
            'class' => 'TBuilder',
        });

    my $javascript = '';
    foreach my $group ( @{ $self->groups } ) {
        my $input = $group->render( $tbuilder );
        $javascript .= $group->get_javascript();
        foreach my $in ( @{ $input } ) {
            $inputs->append_child( $in );
        }
    }
    my $width = ($self->layout_col * 206)+6;
    $tbuilder->set_attribs({'style'=>'width:'.$width.'px;'});

    if (!$publish) {
        $javascript = "if (typeof WidgetType != 'undefined'){\n$javascript\n}";
    }
    $tbuilder->append_child('script', {'text'=>$javascript});

    return $obj->get_html;
}

# Method:  get_div_block
# Purpose: Calculates which column to place the widget
# Params:  0: widget
# Returns: column number
sub get_div_block {
    my $self   = shift;
    my $widget = shift;

    my $layout_cols = $self->layout_cols || DEFAULT_COLUMNS();
    my $height = $widget->get_height;
    my $add    = ( $self->{ 'LAYOUT_COL' } == 1 ) ? 0 : $height / 2;
    my $cutoff = $self->{ 'FIRST_HEIGHT' } || $self->{ 'LAYOUT_HEIGHT_COL' };

    if ( $self->{ 'NO_DIV' }
        || ( $self->{ 'LAYOUT_COL' } == $layout_cols )
        || ( ( $add + $self->{ 'LAYOUT_HEIGHT_CNT' } ) < $cutoff )
        || ( $widget->type eq 'TBuilder::Widget::CheckAll' ) ) {
        $self->{ 'LAYOUT_HEIGHT_CNT' } += $height;
        $self->{ 'NO_DIV' } = 0;
    }
    else {
        if ( !$add ) {
            $self->{ 'FIRST_HEIGHT' } = $self->{ 'LAYOUT_HEIGHT_CNT' };
        }
        $self->{ 'LAYOUT_COL' }++;
        $self->{ 'LAYOUT_HEIGHT_CNT' } = $height;
    }

    return $self->layout_col;
}

# Method:  stop_div_block
# Purpose: Prevents the next widget from wrapping to the next column
# Params:  none
# Returns: none
sub stop_div_block {
  my $self = shift;
  $self->{ 'NO_DIV' } = 1;
  return;
}

# Method:  _file_path
# Purpose: Get directory for publish, create it if it doesn't exist
# Params:  none
# Returns: publish path
sub _file_path {
    my $self = shift;
    if (!$self->{'CONFIG'}) {
        $self->{'CONFIG'} = TBuilder::Utils::Config->new($self->site);
    }
    my $path = $self->{'CONFIG'}->get_config('pub_dir');
    if (!-d $path) {
        my ($start,@folders) = split /[\\\/]+/, $path;
        $start = '\\\\'.shift @folders if !$start;
        foreach my $f ( @folders ) {
            next if !$f;
            $start .= '\\' . $f;
            if ( !-d $start && !mkdir( $start ) ) {
                die "Couldn't create folder $start\n";
            }
        }
    }

    return $path;
}

# Method:  _get_height_of_elements
# Purpose: Stores the total height of all widgets on the top layer
# Params:  none
# Returns: none
sub _get_height_of_elements {
    my $self = shift;
    my $height = 0;

    foreach my $grp ( @{ $self->groups } ) {
        foreach my $wdg ( @{ $grp->widgets } ) {
            $height += $wdg->get_height;
        }
    }

    my $layout_cols = $self->layout_cols || DEFAULT_COLUMNS();
    $self->{ 'LAYOUT_HEIGHT' }     = $height;
    $self->{ 'LAYOUT_HEIGHT_COL' } = $height / $layout_cols;
    return
}

# Method:  _init
# Purpose: Sets default values
# Params:  none
# Returns: none
sub _init {
    my $self = shift;
    $self->SUPER::_init;

    # table fields
    $self->{ NAME }        = undef;
    $self->{ SITE }        = undef;
    $self->{ STATUS }      = 'A';

    # Meta data fields
    $self->{ VERSION }           = 0;
    $self->{ CREATION_DATE }     = undef;
    $self->{ MODIFICATION_DATE } = undef;
    $self->{ PUBLICATION_DATE }  = undef;
    $self->{ TRV }               = undef;
    $self->{ TRV_BASE }          = undef;
    $self->{ LAYOUT_COLS }       = DEFAULT_COLUMNS();

    # Part data
    $self->{ GROUPS }      = [];
    $self->{ RISK_VENDOR } = 0;
    $self->{ RISK_LIGHTS } = 0;
    $self->{ CBD }         = 0;

    # Parameters used for rendering
    $self->{ LAYOUT_HEIGHT }      = 0;
    $self->{ LAYOUT_HEIGHT_CNT }  = 0;
    $self->{ LAYOUT_HEIGHT_COL }  = 0;
    $self->{ LAYOUT_COL }         = 1;
    $self->{ FIRST_HEIGHT }       = 0;
    $self->{ NO_DIV }             = 0;

    # compatibility mode for exporting
    $self->{'COMPATIBILITY_MODE'} = '';
    return;
}

1;
