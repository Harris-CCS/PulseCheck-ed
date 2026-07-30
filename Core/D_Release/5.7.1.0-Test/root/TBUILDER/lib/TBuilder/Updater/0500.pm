use strict;

# Package: TBuilder::Updater::0500
#
# Purpose: Backward compatibility for 5.0
#
# Methods: export_idx
#          extract_doctypes
#          extract_pertinents
#          find_import_file_type

package TBuilder::Updater::0500;

use base 'TBuilder::Updater::0501';

# Method:  export_idx
# Purpose: Save doctype only in export zip file
# Params:  none
# Returns: none
sub export_idx {
  my $self = shift;

  my $idx_data = TBuilder::Database::IDXData->new($self->org->site());
  $self->export_data($self->DOCTYPES_FILE(), $idx_data->get_table({'where'=>{'type'=>'Y'}}));
  return;
}

# Method:  extract_doctypes
# Purpose: Retrieve doctypes from import zip file
# Params:  0: none
# Returns: arrayref of doctype data
sub extract_doctypes {
  my $self = shift;
  return $self->extract_nstore($self->DOCTYPES_FILE());
}

# Method:  extract_pertinents
# Purpose: 5.0 did not store pertinent parts
# Params:  none
# Returns: none
sub extract_pertinents {
  return;
}

# Method:  find_import_file_type
# Purpose: Get file type from import zip file name
# Params:  none
# Returns: import package type
sub find_import_file_type {
  my $self = shift;

  my $type = $self->SUPER::find_import_file_type();
  if ($type eq $self->UNKNOWN_PACKAGE()) {
    my $zip = $self->import_zip();
    my $file_name = $zip->fileName();
    my $package_map = $self->PACKAGE_MAP();
    foreach my $package_type (keys %{$package_map}) {
      if ($file_name =~ /$package_type/) {
        $type = $package_map->{$package_type};
        last;
      }
    }
  }
  return $type;
}

1;
