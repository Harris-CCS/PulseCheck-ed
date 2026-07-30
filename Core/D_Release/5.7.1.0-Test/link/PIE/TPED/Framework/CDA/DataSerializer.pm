############################################################################
## CLASS CDA::DataSerializer
############################################################################
package CDA::DataSerializer;

use strict;

use HL7::DataType;
use HL7::DataBinding;
use HL7::DataSerializer;
use HL7::Vocabulary;
use CDA::Template;
use CDA::PartFactory;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our @ISA = ('HL7::DataSerializer');

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD serialize
##--------------------------------------------------------------------------
sub serialize {
    my ($self, $obj, $xmlns) = @_;
    
    my $tag = $obj->{_name};
    my $binding = $obj->{_binding};
    my $verbose = CDA::PartFactory::verbose();
    
    if(not defined($binding)) {
        die $tag.": no data binding";
    }
    my $template_ids = $binding->get('template_id');
    if (defined($template_ids)) {
        foreach my $id (@{$template_ids->enum()}) {
            my $template = $CDA::Template::Collection{$id};
            if(defined($template)) {
                _conform($obj, $template);
            }
        }
    }

    my ($xml, $attr_xml, $text, $elem_xml);
    $attr_xml .= ' xmlns="'.$xmlns.'"' if(defined($xmlns));    
    my $null = $binding->get('nullFlavor');
    if (defined($null)) {
        if (not $obj->nullable()) {
            die $tag.": not nullable";
        }
        return '<'.$tag.' nullFlavor="'.$null->text().'"/>';
    }
    foreach my $definition (@{$obj->{_properties}}) {
        my ($type, $name, $required, $fixed, $default, $conform, $prohibited) = @$definition;
        next if $prohibited;
        
        my $value;
        if(not $fixed) {
            my $bound = $binding->get($name);
            if (defined($bound)) {
                $value = $bound->text();         
                if (HL7::Vocabulary::defined_domain($type) &&
                    (not HL7::Vocabulary::defined_value($type, $value))) {
                    die $tag.": invalid data '$value' for property '$name'";
                }
            }
        }
        if ((not $fixed || $value || $default) && $required) {
            die $tag.": no data for '$name'";
        }
        $attr_xml .= ' '.$name.'="'.($fixed || $value || $default).'"'
            if ($value || $required || $verbose);
        if ($obj->mixed() && ($name eq 'representation')) {
            $text = $binding->get($fixed || $value || $default);
            if (defined($text)) {
                $text = _escape_xml($text->text());            
            }
        }
    }
    foreach my $definition (@{$obj->{_children}}) {
        my ($type, $name, $min, $max, $conform, $prohibited) = @$definition;
        if ($prohibited) {
            next;
        }
        $elem_xml .= $type eq '_choice'?
            _choose_child($obj, $name, $min, $max):
            _child_to_xml($obj, $type, $name, $min, $max);            
    }
    $xml = "<".$tag.$attr_xml.
        (defined($text) || defined($elem_xml)?
            ">".$text.$elem_xml."</".$tag.">" : "/>");
    
    return $xml;
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD _choose_child
##--------------------------------------------------------------------------
sub _choose_child {
    my ($obj, $name, $min, $max, $count) = @_;

    my $xml;
    my $binding = $obj->{_binding};
    my $choices = $obj->{'_choices'}->{$name};
    if (defined($choices)) {
        foreach my $choice (@$choices) {
            my ($type, $name, $conform, $prohibited) = @$choice;
            if($prohibited) {
                next;
            }
            $xml .= $type eq '_choice'?
                _choose_child($obj, $name, $count) :
                _child_to_xml($obj, $type, $name, 0, $max);
        }
    }
    return $xml;
}

##--------------------------------------------------------------------------
## METHOD _comment
##--------------------------------------------------------------------------
sub _comment {
    my ($obj) = @_;
    
    if ($CDA::PartFactory->verbose()) {
        
    }
}

##--------------------------------------------------------------------------
## METHOD _conform
##--------------------------------------------------------------------------
sub _conform {
    my ($obj, $template) = @_;
    
    my @properties = @{$obj->{_properties}};
    my @children = @{$obj->{_children}};    
    
    for (my $i = 0; $i < @properties; $i++) {
        next if not defined($properties[$i]);
        
        my $name = $properties[$i]->[1];
        my $conform = $template->get($name);
        if ($conform->{definition}) {
            $properties[$i] = $conform->{definition};
        }
    }
    for (my $i = 0; $i < @children; $i++) {
        next if not defined($children[$i]);
        
        my $name = $children[$i]->[1];
        my $conform = $template->get($name);
        if ($conform->{definition}) {
            $children[$i] = $conform->{definition};
        }
    }  
}

##--------------------------------------------------------------------------
## METHOD _child_to_xml
##--------------------------------------------------------------------------
sub _child_to_xml {
    my ($obj, $type, $name, $min, $max) = @_;
    
    my $tag = $obj->{_name};  
    my $binding = $obj->{_binding};
    my $data = $binding->get($name);
    if((not defined($data)) || ($data->count == 0)) {
        if ($min) {
            my $pf = CDA::PartFactory->get_instance();
            my $part = $pf->create($type, $name);
            return $part->serialize();
        }
        return undef;
    }
    if($max > 0 && $data->count > $max) {
        die $tag.": not allow more than $max '$name'";
    }
    my @enum = @{$data->enum()};
    my $xml;
    foreach my $data (@enum) {
        if($data->isa('HL7::DataBinding')) {
            my $pf = CDA::PartFactory->get_instance();
            $data = $data->text()?
                    $data->text() : $data = $pf->create($type, $name, $data);
        }
        $xml .= $data;
    }
    return $xml;
}

##--------------------------------------------------------------------------
## METHOD _escape_xml
##--------------------------------------------------------------------------
sub _escape_xml {
    my ($text) = @_;
    
    $text =~ s/&/&amp;/g;
    $text =~ s/</&lt;/g;
    $text =~ s/>/&gt;/g;
    
    return $text;
}

1;