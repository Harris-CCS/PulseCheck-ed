use strict;

## Package: IBEX::Results::Config
##
## Purpose: Handle Results configuration XML reading and writing
##
## Methods: new
##          config_info
##          get_config_xml
##          get_entry
##          get_hl7_column_order
##          get_hl7_column_placer
##          get_hl7_column_value
##          get_hl7_columns
##          get_hl7_entry
##          get_hl7_field
##          save_config_xml
##          set_entry
##          _build_hl7_data
##
## Tests: IBEX_Results.t
package IBEX::Results::Config;
use XML::Simple;

our $errstr;

## Method: new
##
## Purpose: Create a new IBEX::Results::Config object
##
## Parameters: 0 - Hash reference containing option/value pairs
##                 Required options:
##                   - config_file => fully-qualified path to config XML file
##
##
## Returns: New IBEX::Results::Config object on success, undef otherwise. Sets
##          $errstr on failure.
sub new {
  my $class = shift;
  my $opt   = shift;

  $errstr = '';
  unless ($opt) {
    $errstr = 'No options';
    return undef;
  }
  my $self;
  if (exists $opt->{'config_file'}) {
    if (-e $opt->{'config_file'}) {
      $self->{'config_file'} = $opt->{'config_file'};
      $self->{'config_info'} = XMLin(
        $self->{'config_file'},
        ForceArray => ['display_type', 'HL7_entry' ],
      );
      _build_hl7_data($self);
    } else {
      $errstr = "Config file $opt->{'config_file'} doesn't exist";
      return undef;
    }
  } else {
    $errstr = 'config_file parameter is required';
    return undef;
  }

  return bless $self, $class;
}

## Method: config_info
##
## Purpose: Retrieve the stored configuration information
##
## Parameters: None
##
## Returns: A reference to a hash of configuration information
sub config_info {
  my $self = shift;
  return $self->{'config_info'};
}

## Method: get_config_xml
##
## Purpose: Retrieve the configuration information as an XML string.
##
## Parameters: None
##
## Returns: A string of XML.
sub get_config_xml {
  my $self = shift;

  return XMLout($self->{'config_info'}, 'RootName' => 'results_config');
}

## Method: get_entry
##
## Purpose: Retrieve a global settings entry
##
## Parameters: 0 - Key anme
##             1 - Subkey name
##
## Returns: If a subkey is not provided and the key information is found,
##          a reference to a hash of the key's information. If a subkey is
##          provided and its information is found, a scalar is returned. If
##          neither of these conditions is true, undef.
sub get_entry {
  my $self   = shift;

  my ($key, $subkey) = @_;

  return undef unless $key;

  ## retrieve all the values for 'entry_key' for 'site'
  my %hash;
  if (exists $self->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{$key}->{'entry_key'}) {
    my $h = $self->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{$key}->{'entry_key'};
    if ($subkey =~ /\S/ && exists $h->{$subkey}->{'value'}) {
      return $h->{$subkey}->{'value'};
    }
    %hash = map { $_ => $h->{$_}->{'value'}; } keys %{$h};
  }

  ## retrieve all the values for 'entry_key' for 'default' and only store the
  ## 'enter_key' that do not have a corresponding key in 'site'
  if (exists $self->{'config_info'}->{'default'}->{'global_settings'}->{'entry'}->{$key}->{'entry_key'}) {
    my $h = $self->{'config_info'}->{'default'}->{'global_settings'}->{'entry'}->{$key}->{'entry_key'};
    if ($subkey =~ /\S/) {
      return exists $h->{$subkey}->{'value'} ? $h->{$subkey}->{'value'} : '';
    }

    ## if there is a key/value pair from site ignore it otherwise add it to the hash
    foreach (keys %{$h}) {
      $hash{$_} = $h->{$_}->{'value'} unless exists $hash{$_};
    }
  }

  if (exists $self->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{$key}->{'value'}) {
    return $self->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{$key}->{'value'};
  } elsif (exists $self->{'config_info'}->{'default'}->{'global_settings'}->{'entry'}->{$key}->{'value'}) {
    return $self->{'config_info'}->{'default'}->{'global_settings'}->{'entry'}->{$key}->{'value'};
  }

  return ($subkey =~ /\S/) ? '' : \%hash;
}

## Method: get_hl7_column_order
##
## Purpose: Retrieve the column order for a particular HL7 test and message
##          type combination.
##
## Parameters: 0 - Test type
##             1 - Message type
##
## Returns: If the test type and message type order were determined from the
##          config, a reference to a list of the appropriate columns, in order.
##          Otherwise an empty array reference.
sub get_hl7_column_order {
  my $self = shift;
  my ($test_type, $message_type) = @_;

  if (exists $self->{'hl7_names'}->{$test_type}->{$message_type}->{'_order'}) {
    return $self->{'hl7_names'}->{$test_type}->{$message_type}->{'_order'};
  }

  return [];
}

## Method: get_hl7_column_placer
##
## Purpose: Retrieve the placer for a particular HL7 test type, message type,
##          and column name combination.
##
## Parameters: 0 - Test type
##             1 - Message type
##             2 - Column name
##
## Returns: If the placer was determined from the config, the placer is returned.
##          Otherwise undef.
sub get_hl7_column_placer {
  my $self = shift;
  my ($test_type, $message_type, $column_name) = @_;

  if (exists $self->{'hl7_placers'}->{$test_type}->{$message_type}->{$column_name}) {
    return $self->{'hl7_placers'}->{$test_type}->{$message_type}->{$column_name};
  }

  return undef;
}

## Method: get_hl7_column_value
##
## Purpose: Retrieve the value for a particular HL7 key.
##
## Parameters: 0 - Column name
##
## Returns: The key value if the key exists in the config. Undef otherwise
sub get_hl7_column_value {
  my $self = shift;
  my $key  = shift;

  if (exists $self->{'hl7_column_values'}->{$key}) {
    return $self->{'hl7_column_values'}->{$key};
  }

  return undef;
}

## Method: get_hl7_columns
##
## Purpose: Get a list of HL7 columns, or a particular column at a specified
##          index.
##
## Parameters: 0 - (optional) column index
##
## Returns: A reference to a list, or a scalar
sub get_hl7_columns {
  my $self  = shift;
  my $index = shift;

  return @{ $self->{'hl7_columns'} } unless length $index;

  return $self->{'hl7_columns'}->[$index];
}

## Method: get_hl7_entry
##
## Purpose: Retrieve an HL7 settings entry. This method will first look at
##          the site settings and if the key is not found, look at the
##          default settings.
##
## Parameters: 0 - Key name
##             1 - (optional) subkey name
##             2 - (optional) database format flag. When provided, values
##                 returned from subkey use are converted to their database
##                 column name.
##
## Returns: If subkey is not provided, a hash reference to the key value if
##          it exists in the config.
##          If subkey is provided, a scalar for the subkey value if it exists
##          in the config, unless the subkey is 'display_types', which returns
##          an array reference.
##          Undef for all other cases
sub get_hl7_entry {
  my $self = shift;

  my ($key, $subkey, $database_format) = @_;

  return undef unless $key;

  foreach my $location ('site', 'default') {
    my $path = $self->{'config_info'}->{$location}->{'HL7_settings'}->{'HL7_entry'};
    if ($subkey) {
      if (exists $path->{$key}->{$subkey}) {
        my $entry_value = $path->{$key}->{$subkey};
        $entry_value =~ s/\W+/_/g if $database_format;
        return $entry_value;
      }
    } else {
      return $path->{$key} if exists $path->{$key};
    }
  }

  return undef;
}

## Method: get_hl7_field
##
## Purpose: Retrieve the field for a particular placer
##
## Parameters: 0 - Test type
##             1 - Placer
##
## Returns: The field name scalar if found, undef otherwise.
sub get_hl7_field {
  my $self = shift;
  my ($type, $placer) = @_;

  return undef unless $type and $placer;

  if (exists $self->{'hl7_fields'}->{$type}->{$placer}) {
    return $self->{'hl7_fields'}->{$type}->{$placer};
  }

  return undef;
}

## Method: save_config_xml
##
## Purpose: Save the current configuration to the config XML file
##
## Parameters: None
##
## Returns: 1 on success, undef otherwise and sets $errstr appropriately
sub save_config_xml {
  my $self = shift;
  my $out;
  require 'lib34.ibx';
  unless (open $out, '>', $self->{'config_file'}) {
    $errstr = "Cannot open $self->{'config_file'} for output";
    return undef;
  }
  IBEX::CHART::file_lock(\*$out, 1);
  print $out $self->get_config_xml();
  unless (close $out) {
    $errstr = "Cannot close $self->{'config_file'}";
    return undef;
  }
  return 1;
}

## Method: set_entry
##
## Purpose: Set a configuration key's value
##
## Parameters: 0 - Key
##             1 - Value (scalar or reference to a hash)
##             2 - Default flag. If set to 1, setting is stored as a default
##                 setting.
##
## Returns: If the placer was determined from the config, the placer is returned.
##          Otherwise an empty string.
sub set_entry {
  my $self    = shift;
  my ($key, $val, $default) = @_;

  return undef unless length $key and length $val;

  my $section = ($default == 1) ? 'default' : 'site';

  unless (exists $self->{'config_info'}->{$section}->{'global_settings'}->{'entry'}->{$key}) {
    $self->{'config_info'}->{$section}->{'global_settings'}->{'entry'}->{$key} = {};
  }

  my $h = $self->{'config_info'}->{$section}->{'global_settings'}->{'entry'}->{$key};

  if (ref $val) {

    # multivalue entry
    return undef unless ref $val eq 'HASH';
    delete $h->{'entry_key'} if exists $h->{'entry_key'};
    for (keys %{$val}) {
      $h->{'entry_key'}->{$_}->{'value'} = $val->{$_};
    }
  } else {
    delete $h->{'value'} if exists $h->{'value'};
    $h->{'value'} = $val;
  }
}

## Method: _build_hl7_data
##
## Purpose: Internal routine to generate various configuration data structures
##          used by other routines in this package.
##
## Parameters: 0 - Reference to a hash of configuration information
##
## Returns: None
sub _build_hl7_data {
  my $self = shift;

  my (%hl7_fields, %seen, %hl7_names, %hl7_placers, @columns, %column_values);

  for my $location ('site', 'default') {
    my $h = $self->{'config_info'}->{$location}->{'HL7_settings'}->{'HL7_entry'};
    for my $hl7name (keys %{$h}) {
      next if $seen{$hl7name}++;
      my $hname = $h->{$hl7name};
      for my $dtype (@{ $hname->{'display_type'} }) {
        my $placer = "$hname->{'segment'}-$hname->{'field'}.$hname->{'subfield'}";
        $hl7_fields{$dtype}{$placer}                          = "$hl7name:$hname->{'max_size'}";
        $hl7_names{$dtype}{"$hname->{'segment'}"}{$hl7name}   = $hname;
        $hl7_placers{$dtype}{"$hname->{'segment'}"}{$hl7name} = $placer;
        if (length $hname->{'column_name'}) {
          if (length $hname->{'column_order'}) {
            $columns[ $hname->{'column_order'} ] = $hname->{'column_name'}
          }
          $column_values{ $hname->{'column_name'} } = $hl7name;
        }
      }
    }
  }

  foreach my $test_type (keys(%hl7_names)) {
    foreach my $message_type (keys(%{ $hl7_names{$test_type} })) {
      $hl7_names{$test_type}{$message_type}{'_order'} = [
        sort {
          $hl7_names{$test_type}{$message_type}{$a}->{'field'} <=> $hl7_names{$test_type}{$message_type}{$b}->{'field'} ||
            $hl7_names{$test_type}{$message_type}{$a}->{'subfield'} <=> $hl7_names{$test_type}{$message_type}{$b}->{'subfield'}
          }
          keys %{ $hl7_names{$test_type}{$message_type} }
      ];
    }
  }

  $self->{'hl7_names'}   = \%hl7_names;
  $self->{'hl7_placers'} = \%hl7_placers;
  %{ $self->{'hl7_fields'} }        = %hl7_fields;
  @{ $self->{'hl7_columns'} }       = @columns;
  %{ $self->{'hl7_column_values'} } = %column_values;

  return;
}

1;