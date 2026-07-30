use strict;

# Package: TBuilder::Updater::0501
#
# Purpose: Backward compatibility for 5.1
#
# Methods: check_publish_in_package
#          export_data
#          export_idx
#          export_meta_data
#          export_risk
#          export_txt
#          extract_doctypes
#          extract_meta_data
#          extract_nstore
#          extract_pertinents
#          extract_risk
#          extract_sanity
#          extract_templates
#          find_import_file_type
#          find_import_file_date
#          find_parts_meta_data
#          find_import_trv_base
#          get_export_file_name

package TBuilder::Updater::0501;

use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use Storable qw(nstore retrieve nfreeze thaw);
use TBuilder::Database::RiskData;
use TBuilder::Element::Part;
use base 'TBuilder::Updater';

use constant {
  DOCTYPES_FILE  => 'idx.nstore',
  META_DATA_FILE => 'sanity.nstore',
  PERTINENT_FILE => 'idx.nstore',
  RISK_DATA_FILE => 'tpl_risk_mapping.bcp',
  TEMPLATES_FILE => 'nct.nstore',
};

use constant PACKAGE_MAP => {
  'tbuilder_trv_'          => TBuilder::Updater::TRV_PACKAGE(),
  'tbuilder_test_to_prod_' => TBuilder::Updater::BACKUP_PACKAGE(),
  'tbuilder_custom_'       => TBuilder::Updater::CUSTOM_PACKAGE(),
  'tbuilder_backup_'       => TBuilder::Updater::RAW_PACKAGE(),
};

# Method:  check_publish_in_package
# Purpose: Check if the part should be published on import
# Params:  0: hashref of part data
# Returns: true or false
sub check_publish_in_package {
  my $self = shift;
  my $part_data = shift;

  if ($self->find_import_file_type() ne $self->BACKUP_PACKAGE()) {
    return 1;
  }

  my $part_name = $part_data->{'name'};
  my $part_id = $part_data->{'id'} || $part_data->{'_pk'};
  my $part = TBuilder::Element::Part->new();
  $part->name($part_name);

  my $zip = $self->import_zip();
  if (my $member = $zip->memberNamed($part->file_name())) {
    my $part_info = $member->contents();
    if ($part_info =~ /^<!--.part name="(.+)" id="(\d+)"/) {
      my $name = $1;
      my $id = $2;
      return $name eq $part_name && $id == $part_id;
    }
  }
  return;
}

# Method:  export_data
# Purpose: Save data in the export zip file
# Params:  0: file name to export
#          1: data to export
# Returns: none
sub export_data {
  my $self = shift;
  my $file = shift;
  my $data = shift;

  my $zip = $self->export_zip();

  my $member = $zip->addString( nfreeze($data), $file );
  $member->desiredCompressionMethod( COMPRESSION_DEFLATED() );
  return;
}

# Method:  export_idx
# Purpose: Save doctype and pertinent data in export zip file
# Params:  none
# Returns: none
sub export_idx {
  my $self = shift;

  my $idx_data = $self->idx_data();
  $self->export_data(DOCTYPES_FILE(), $idx_data->get_table());
  return;
}

# Method:  export_meta_data
# Purpose: Save meta data in the export zip file
# Params:  none
# Returns: none
sub export_meta_data {
  my $self = shift;

  my $zip = $self->export_zip();
  my $data = {
    'count' => $zip->numberOfMembers(),
  };

  my $meta_data = $self->meta_data();
  foreach my $type (keys %{PACKAGE_MAP()}) {
    if ($meta_data->{'type'} eq PACKAGE_MAP()->{$type}) {
      $data->{'type'} = $type;
      last;
    }
  }
  $self->export_data( META_DATA_FILE(), $data );
  return;
}

# Method:  export_risk
# Purpose: Save tpl_risk_mapping data in the export zip file
# Params:  none
# Returns: none
sub export_risk {
  my $self = shift;

  my $risk_data = TBuilder::Database::RiskData->new();
  eval {
    if (!$risk_data->export_table($self->export_zip())) {
      $self->status->log_message('Could not export risk mapping table.',-1);
    }
  };
  if ($@) {
    $self->status->errors('Could not export risk mapping table: '.$@);
  }
  return;
}

# Method:  export_txt
# Purpose: Save published parts in the export zip file
# Params:  none
# Returns: none
sub export_txt {
  my $self = shift;

  my $meta_data = $self->meta_data();
  if ($meta_data->{'type'} eq $self->BACKUP_PACKAGE()) {
    my $files = $self->find_used_parts();
    my $zip = $self->export_zip();

    foreach my $file (keys %{$files}) {
      my $path = $self->_pub_dir().$file.'.txt';
      if (-e $path) {
        $zip->addFile($path);
      }
    }
  }
  return;
}

# Method:  extract_doctypes
# Purpose: Retrieve doctypes from import zip file
# Params:  0: none
# Returns: arrayref of doctype data
sub extract_doctypes {
  my $self = shift;

  my $doctypes = $self->extract_nstore(DOCTYPES_FILE()) || [];
  my @doctypes = grep {$_->{'type'} eq 'Y'} @{$doctypes};
  return \@doctypes;
}

# Method:  extract_meta_data
# Purpose: Retrieve meta data from import zip file
# Params:  0: none
# Returns: hashref of meta data
sub extract_meta_data {
  my $self = shift;

  my $data = {
    'type'     => $self->find_import_file_type(),
    'version'  => $self->find_my_version(),
    'parts'    => $self->find_parts_meta_data(),
    'date'     => $self->find_import_file_date(),
    'trv_base' => $self->find_import_trv_base(),
  };
  return $data;
}

# Method:  extract_nstore
# Purpose: Retrieve data from import zip file
# Params:  0: file name
# Returns: file data
sub extract_nstore {
  my $self = shift;
  my $file = shift;

  my $data;
  my $zip = $self->import_zip();
  if (my @members = $zip->membersMatching($file)) {
    if (!eval {$data = thaw $members[0]->contents;}) {
      $file = $self->_exp_dir.$file;
      $members[0]->extractToFileNamed($file);
      $data = retrieve $file;
      unlink $file;
    }
  }

  return $data;
}

# Method:  extract_pertinents
# Purpose: Retrieve pertinent parts data from import zip file
# Params:  none
# Returns: arrayref of pertinent parts data
sub extract_pertinents {
  my $self = shift;

  my $pertinent = $self->extract_nstore(PERTINENT_FILE()) || [];
  my @pertinent = grep {$_->{'type'} eq '3'} @{$pertinent};
  return \@pertinent;
}

# Method:  extract_risk
# Purpose: Retrieve risk mapping data from import zip file
# Params:  none
# Returns: arrayref of risk mapping data
sub extract_risk {
  my $self = shift;

  my @data;
  my $zip = $self->import_zip();
  if (my $member = $zip->memberNamed(RISK_DATA_FILE())) {
    my @rows = split /\n/, $member->content();
    foreach my $row (@rows) {
      my @row = split /\t/, $row;
      push @data, {
        'id'          => $row[0],
        'filename'    => $row[1],
        'description' => $row[2],
        'type'        => $row[3],
        'vendor'      => $row[4],
      };
    }
  }
  return \@data;
}

# Method:  extract_sanity
# Purpose: Retrieve sanity data from import zip file
# Params:  none
# Returns: hashref of sanity data
sub extract_sanity {
  my $self = shift;

  return $self->extract_nstore(META_DATA_FILE());
}

# Method:  extract_templates
# Purpose: Retrieve template data from import zip file
# Params:  none
# Returns: arrayref of template data
sub extract_templates {
  my $self = shift;

  return $self->extract_nstore(TEMPLATES_FILE()) || [];
}

# Method:  find_import_file_type
# Purpose: Get file type from import zip file
# Params:  none
# Returns: import package type
sub find_import_file_type {
  my $self = shift;

  my $meta_data = $self->extract_sanity() || {};
  return PACKAGE_MAP()->{$meta_data->{'type'}} || $self->UNKNOWN_PACKAGE();
}

# Method:  find_import_file_date
# Purpose: Get file date from import zip file name
# Params:  none
# Returns: import package creation date if available
sub find_import_file_date {
  my $self = shift;

  my $date;
  my $zip = $self->import_zip();
  foreach my $file (META_DATA_FILE(), DOCTYPES_FILE(), TEMPLATES_FILE()) {
    if (my @members = $zip->membersMatching($file)) {
      $date = IBEX::Time::timestamp($members[0]->lastModTime());
      last;
    }
  }

  if (!$date && $zip->fileName() =~ /tbuilder_.*_(\d+)\.zip/) {
    my $file_date = $1;
    if (IBEX::Time::is_sane_date($file_date)) {
      $date = $file_date;
    }
  }
  return $date;
}

# Method:  find_parts_meta_data
# Purpose: Get part meta data import zip file
# Params:  none
# Returns: arrayref of parts meta data
sub find_parts_meta_data {
  my $self = shift;

  my @parts;
  my $files = $self->extract_parts();
  foreach my $json (@{$files}) {
    push @parts, $self->get_part_meta_data($json);
  }
  return \@parts;
}

# Method:  find_import_trv_base
# Purpose: Get trv base from import zip file name
# Params:  none
# Returns: trv base if found
sub find_import_trv_base {
  my $self = shift;

  my $trv_base;
  my $zip = $self->import_zip();
  if ($zip->fileName() =~ /tbuilder_trv_(\d+)\.zip/) {
    $trv_base = $1;
  }
  return $trv_base;
}

# Method:  get_export_file_name
# Purpose: Build export zip file name based on settings
# Params:  none
# Returns: export zip file name
sub get_export_file_name {
  my $self = shift;

  my $meta_data = $self->meta_data();

  my $text = $meta_data->{'type'} eq $self->TRV_PACKAGE() ? 'trv_'.$meta_data->{'trv_base'} : 'test_to_prod_'.$meta_data->{'date'};
  my $zfile = 'tbuilder_'.$text.'.zip';
  return $zfile;
}

1;
