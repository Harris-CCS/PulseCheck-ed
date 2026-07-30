package TBuilder::Utils::Serializable;
use strict;
use JSON;
use TBuilder::Utils::Config;
use base 'Exporter';
our @EXPORT = ( 'remove_identity', 'remove_name' );

use constant EXPORT_FIELDS => [];

sub anonymize {
  my $self = shift;
  my $remove_name = shift;

  $self->{'_PK'} = '';
  $self->{'NAME'} = '' if $remove_name && exists $self->{'NAME'};

  my $method = $self->CHILD_INFO()->{'children'};
  my $children = $self->$method() || [];
  if (ref $children ne ref []) {
    $children = [$children];
  }
  foreach my $child (@{$children}) {
    $child->anonymize($remove_name);
  }
  return;
}

sub remove_identity {
  my $json = shift;
  $json =~ s/"_pk":("?)\d+\1/"_pk":""/g;
  return $json;
}

sub remove_name {
  my $json = shift;
  $json =~ s/("name":("?))\w+(\2)/$1$3/g;
  return $json;
}

sub export {
  my ( $self ) = @_;

  die 'need site id' unless ( $self->site );
  my $cfg = TBuilder::Utils::Config->new( $self->site );
  my $file_path = $cfg->get_config( 'exp_dir' );

  my $file_name = $self->file_name('js');
  $file_path .= $file_name;

  open( F, '>', $file_path ) or die "Couldn't export to file: $!; $file_path";
  print F $self->toJson();
  close F;
  return $file_name;
}

sub toXls {
  my $self = shift;
  my $json = shift;

  return 'No text to spell check.' unless ( $self->site );
  my $cfg    = TBuilder::Utils::Config->new( $self->site );
  my $dir    = $cfg->get_config( 'exp_dir' );
  my @delete = <$dir*.xls>;
  foreach my $del ( @delete ) {
    unlink $del;
  }

  my $name = $self->name || "tbuilder";
  $name =~ s/\s/_/g;

  my $file = $name . '.xls';
  open( F, ">${dir}${file}" )
    or die "Couldn't export to file: $!; >${dir}${file}";
  print F qq[
<?xml version="1.0"?>
<?mso-application progid="Excel.Sheet"?>
<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet"
 xmlns:o="urn:schemas-microsoft-com:office:office"
 xmlns:x="urn:schemas-microsoft-com:office:excel"
 xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet"
 xmlns:html="http://www.w3.org/TR/REC-html40">
  <Worksheet ss:Name="tbuilder">
    <Table>
     <Column ss:Width="80"/>
     <Column ss:Width="120"/>
     <Column ss:Width="120"/>
     <Column ss:Width="80"/>
     <Column ss:Width="50"/>
     <Column ss:Width="80"/>
     <Column ss:Width="120"/>
     <Column ss:Width="120"/>
     <Column ss:Width="80"/>
       <Row>
         <Cell><Data ss:Type="String">Widget</Data></Cell>
         <Cell><Data ss:Type="String">Label</Data></Cell>
         <Cell><Data ss:Type="String">Wording</Data></Cell>
         <Cell><Data ss:Type="String">Identifier</Data></Cell>
         <Cell/>
         <Cell><Data ss:Type="String">Layer</Data></Cell>
         <Cell><Data ss:Type="String">Label</Data></Cell>
         <Cell><Data ss:Type="String">Wording</Data></Cell>
         <Cell><Data ss:Type="String">Identifier</Data></Cell>
       </Row>
       <Row/>
       <Row>
];
  print F $self->xlsXml();
  print F qq[      </Row>
    </Table>
  </Worksheet>
</Workbook>
	];
  close F;
  return $file;
}

sub toJson {
  my $self = shift;
  return to_json($self->get_jsonable());
}

sub get_jsonable {
  my $self = shift;

  my $jsonable = {
    'clazz' => $self->type(),
    '_pk'   => $self->_pk(),
  };
  if (my $child_info = $self->CHILD_INFO()) {
    my $field = $child_info->{'children'};
    my $children = $self->$field();
    if (ref $children eq ref []) {
      my @children;
      foreach my $child (@{$children}) {
        push @children, $child->get_jsonable();
      }
      $jsonable->{$field} = \@children;
    }
    elsif (UNIVERSAL::isa($children,__PACKAGE__)) {
      $jsonable->{$field} = $children->get_jsonable();
    }
  }

  foreach my $field ( @{$self->EXPORT_FIELDS()} ) {
    $jsonable->{$field} = $self->$field() || '';
  }
  if (my $part = $self->get_part()) {
    if (my $version = $part->compatibility_mode()) {
      $self->down_convert($jsonable,$version);
    }
  }
  return $jsonable;
}

sub up_convert {
  return;
}
sub down_convert {
  return;
}

sub xlsXml {
  my $self = shift;
  my $col  = shift || 0;
  my $type = ref( $self );
  my $widget;
  my $aName;
  if ( $type =~ /Part/ ) {
    $aName = "GROUPS";
  }
  elsif ( $type =~ /::Group/ ) {
    $aName = "WIDGETS";
  }
  elsif ( $type =~ /Widget::(.*)/ ) {
    $aName  = "MARKUPS";
    $widget = $1;
  }
  elsif ( $type =~ /Markup/ ) {
    $aName = "LAYER";
  }
  my $result;

  if ( $widget ) {
    if ( !$col ) {
      $result .= "       </Row>\n       <Row>\n";
    }
    $result .= '         <Cell ss:Index="';
    $result .=
        1 + $col
      . '"><Data ss:Type="String">'
      . $widget
      . '</Data></Cell>' . "\n";
    $result .= '         <Cell ss:Index="';
    $result .=
        2 + $col
      . '"><Data ss:Type="String">'
      . $self->{ LABEL }
      . '</Data></Cell>' . "\n";
    if ( !$self->{ $aName } || $self->{ $aName }->[0]->{ LABEL } ) {
      $result .= "       </Row>\n       <Row>\n";
    }
    foreach my $mrk ( @{ $self->{ $aName } } ) {
      if ( $mrk->{ LABEL } ) {
        $result .= '         <Cell ss:Index="';
        $result .=
            2 + $col
          . '"><Data ss:Type="String">'
          . $mrk->{ LABEL }
          . '</Data></Cell>' . "\n";
      }
      if ( $mrk->{ WORDING } ) {
        $result .= '         <Cell ss:Index="';
        $result .=
            3 + $col
          . '"><Data ss:Type="String">'
          . $mrk->{ WORDING }
          . '</Data></Cell>' . "\n";
      }
      if ( $mrk->{'IDENTIFIER'} ) {
          $result .= '         <Cell ss:Index="';
          $result .=
              4 + $col
            . '"><Data ss:Type="String">'
            . $mrk->{'IDENTIFIER'}
            . '</Data></Cell>' . "\n";
      }
      $result .= "       </Row>\n       <Row>\n";
      $result .= $mrk->xlsXml( 5 );
    }
  }
  elsif ( $type =~ /(Part|Group)/ ) {
    foreach my $sub ( @{ $self->{ $aName } } ) {
      $result .= $sub->xlsXml( $col );
    }
  }
  elsif ( $self->{ $aName } ) {
    $result .= $self->{ $aName }->xlsXml( $col );
  }
  return $result;
}

sub import_json {
  my $self = shift;
  my $json = shift;

  $self->import_data(from_json($json));
  $self->set_unique_names();
  return;
}

sub set_unique_names {
  my $self = shift;

  $self->name( 'tbuilder' ) unless ( $self->name );

  #make sure we work on a part
  return unless ( ref $self eq 'TBuilder::Element::Part' );

  my $p_name = $self->name;
  $p_name =~ s/\s/_/g;

  my $i = 0;
  foreach my $group (@{$self->groups()}) {
    $group->_name_group($p_name . 'grp_' . $i++);
  }
  return;
}

sub _name_group {
  my $self = shift;
  my $name = shift;

  $self->name( $name );

  my $i = 0;
  foreach my $widget (@{$self->widgets()}) {
    my $widget_name = $name.'.wgt_'.$i++;
    $widget->name($widget_name);

    my $j = 0;
    foreach my $markup (@{$widget->markups()}) {
      if (my $layer = $markup->layer()) {
        $layer->_name_group($widget_name.'.mrk_'.$j);
      }
      $j++;
    }
  }
  return;
}

sub import_data {
  my $self = shift;
  my $fields = shift;

  $self->up_convert($fields);
  my $class = $fields->{'clazz'};
  if ($self ne $class) {
    return if !eval "require $class";
    bless $self, $class;
  }

  if ( my $info = $self->CHILD_INFO() ) {
    my $field = $info->{'children'};
    my $child_class = $info->{'class'};
    return if !eval "require $child_class";
    if (my $children = $fields->{$field}) {
      if (ref $children ne ref []) {
        $children = [$children];
      }
      foreach my $child (@{$children}) {
        my $child_object = $child_class->new();
        $child_object->import_data($child);
        $self->$field($child_object);
      }
    }
  }

  foreach my $field (keys %{$fields}) {
    my $value = $fields->{$field};
    if (!ref $value && exists $self->{uc $field}) {
      $self->$field($value);
    }
  }
}

1;
