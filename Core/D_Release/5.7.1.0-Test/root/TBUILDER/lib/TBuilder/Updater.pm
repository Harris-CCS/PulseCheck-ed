use strict;

# Package: TBuilder::Updater
#
# Purpose: Object to handle exporting and importing of parts and templates.
#
# Methods: new
#          clean_dir
#          _exp_dir
#          _pub_dir
#          status
#          actions
#          create_export_package
#          execute
#          export_data
#          export_meta_data
#          export_parts
#          export_txt
#          export_risk
#          export_idx
#          export_nct
#          export_templates
#          export_zip
#          extract_data
#          extract_doctypes
#          extract_meta_data
#          get_part_meta_data
#          extract_parts
#          extract_pertinents
#          extract_risk
#          extract_templates
#          extract_txt
#          find_import_zip_version
#          find_compatible_versions
#          find_current_version
#          find_used_parts
#          import_part_selection
#          full_restore
#          add_actions
#          get_import_data
#          idx_data
#          nct_data
#          import_inputs
#          import_parts
#          import_templates
#          import_doctypes
#          import_nct
#          import_pertinents
#          import_risk
#          import_zip
#          meta_data
#          check_publish_in_package
#          check_publish_on_server
#          check_publish
#          org
#          preloader
#          process_import_package
#          publish_all
#          risk_lights
#          risk_vendor
#          save_zip
#          get_export_file_name
#          find_my_version
#          set_compatibility_mode

package TBuilder::Updater;
use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use Storable qw(nstore retrieve nfreeze thaw);
use JSON;
use IBEX::Utils;
use IBEX::Time;
use TBuilder::Element::Part;
use TBuilder::Utils::Serializable;
use TBuilder::Utils::Config;
use TBuilder::Updater::Status;
use TBuilder::Database::Preloader;
use TBuilder::Database::IDXData;
use TBuilder::Database::NCTData;
use TBuilder::Database::RiskData;


use constant {
  # Import modes
  ALL     => 'A',
  FULL    => 'F',
  PARTS   => 'P',
  INVALID => 'I',

  # Publish modes
  KEEP    => 'K',
  NONE    => 'N',
  REPLACE => 'R',

  # Package types
  TRV_PACKAGE     => 'T',
  BACKUP_PACKAGE  => 'B',
  CUSTOM_PACKAGE  => 'C',
  RAW_PACKAGE     => 'R',
  UNKNOWN_PACKAGE => 'U',

  # File names
  DOCTYPES_FILE  => 'doctypes.json',
  META_DATA_FILE => 'meta_data.json',
  PERTINENT_FILE => 'pertinent.json',
  RISK_DATA_FILE => 'risk_data.json',
  TEMPLATES_FILE => 'templates.json',
};

use constant PACKAGE_DESCRIPTION => {
  TRV_PACKAGE()     => 'TRV',
  BACKUP_PACKAGE()  => 'Full Server Backup',
  CUSTOM_PACKAGE()  => 'Custom Parts Backup',
  RAW_PACKAGE()     => 'Raw Backup',
  UNKNOWN_PACKAGE() => 'Unknown',
};

use constant IMPORT_MODE_TEXT => {
  ALL()     => 'Import All',
  FULL()    => 'Full Restore',
  PARTS()   => 'Import Parts',
  INVALID() => 'Unable to Import',
};

use constant PUBLISH_MODE_TEXT => {
  KEEP()    => 'Keep Custom',
  NONE()    => 'None',
  REPLACE() => 'Replace Custom',
};

use constant IMPORT_MODE_PUBLISH_OPTIONS => {
  ALL()     => [NONE(), REPLACE(), KEEP()],
  FULL()    => [REPLACE()],
  PARTS()   => [NONE(), REPLACE(), KEEP()],
};

use constant ACTION_TEXT => {
  'templates' => 'Templates',
  'parts'     => 'Parts',
};

use constant ACTIONS => [
  'parts',
  'templates',
];

use constant META_DATA_ITEMS => {
  'version'   => '',
  'parts'     => [],
  'type'      => '',
  'trv_base'  => '',
  'published' => {},
  'date'      => '',
};

use constant IMPORT_INPUT_ITEMS => [
  'import_mode',
  'import_name',
  'import_backup',
  'import_publish',
  'import_parts',
];

# Method:  new
# Purpose: Create a new TBuilder::Updater
# Params:  0: site number, org hash, or IBEX::Org
#          1: ajax pid or TBuilder::Updater::Status (optional)
# Returns: self
sub new {
  my $class = shift;
  my $site  = shift;
  my $pid   = shift;

  die "Site id is required.\n" if !$site;

  my $self = bless {}, $class;
  $self->org($site);
  $self->status($pid) if $pid;

  $self->clean_dir();
  return $self;
}

# Method:  clean_dir
# Purpose: Delete zip files older than 30 days and all other files older than 1 day.
# Params:  none
# Returns: none
sub clean_dir {
  my $self = shift;
  if ( opendir my $dir, $self->_exp_dir ) {
    foreach my $file ( readdir $dir ) {
      next if $file =~ /read_nstore\.pl/;
      my $fullpath = $self->_exp_dir.$file;
      my $days = -M $fullpath;
      if ( ($file !~ /.*\.zip$/ && $days > 1) || $days > 30 ) {
        unlink $fullpath;
      }
    }
    closedir $dir;
  }
  return;
}

# Method:  _exp_dir
# Purpose: Gets export directory
# Params:  none
# Returns: Export directory
sub _exp_dir {
  my $self = shift;
  if ( !exists $self->{'config'} ) {
    $self->{'config'} = TBuilder::Utils::Config->new( $self->org->site() );
  }
  return $self->{'config'}->get_config( 'exp_dir' );
}

# Method:  _pub_dir
# Purpose: Gets publish directory
# Params:  none
# Returns: Publish directory
sub _pub_dir {
  my $self = shift;
  if ( !exists $self->{'config'} ) {
    $self->{'config'} = TBuilder::Utils::Config->new( $self->org->site() );
  }
  return $self->{'config'}->get_config( 'pub_dir' );
}

# Method:  status
# Purpose: Set and get status object
# Params:  0: ajax pid or TBuilder::Updater::Status object (optional)
# Returns: TBuilder::Updater::Status object
sub status {
  my $self = shift;
  my $status = shift;

  if ($status) {
    if (!UNIVERSAL::isa($status,'TBuilder::Updater::Status')) {
      $status = TBuilder::Updater::Status->new($self->org->site(),$status);
    }
    $self->{'status'} = $status;
  }
  return $self->{'status'};
}

# Method:  actions
# Purpose: Set and get actions to be executed
# Params:  0: array or arrayref of actions {'action'=>'Display Text'} (optional)
# Returns: arrayref of actions
sub actions {
  my $self = shift;
  my $actions = ref $_[0] eq ref [] ? shift : [@_];

  foreach my $action (@{$actions}) {
    my ($name, $text) = %{$action};
    push @{$self->{'actions'}}, $name;
    $self->status()->actions($action);
  }
  return $self->{'actions'};
}

# Method:  create_export_package
# Purpose: Set parameters for export package
# Params:  0: hash or hashref of meta_data (optional)
# Returns: none
sub create_export_package {
  my $self = shift;
  my $data = ref $_[0] eq ref {} ? shift : {@_};

  if (!$data->{'version'}) {
    $data->{'version'} = $self->find_current_version();
  }
  if (!$data->{'type'}) {
    $data->{'type'} = BACKUP_PACKAGE();
  }
  $self->meta_data($data);

  $self->set_compatibility_mode($data->{'version'});

  $self->add_actions('export');
  $self->actions({'save_zip'=>'Save Zip File'});

  return;
}

# Method:  execute
# Purpose: Execute queued actions
# Params:  none
# Returns: none
sub execute {
  my $self = shift;

  foreach my $action (@{$self->actions()}) {
    $self->$action();
    if ($action eq 'save_zip' && $self->import_zip()) {
      $self->set_compatibility_mode($self->find_import_zip_version());
    }
  }
  $self->status()->finish();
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

  my $json = to_json($data, {'pretty'=>1});
  my $zip = $self->export_zip();
  my $member = $zip->addString( $json, $file );
  $member->desiredCompressionMethod( COMPRESSION_DEFLATED() );
  return;
}

# Method:  export_meta_data
# Purpose: Save meta data in the export zip file
# Params:  none
# Returns: none
sub export_meta_data {
  my $self = shift;

  $self->export_data(META_DATA_FILE(), $self->meta_data());
  return;
}

# Method:  export_parts
# Purpose: Save tbuilder parts in the export zip file
# Params:  none
# Returns: none
sub export_parts {
  my $self = shift;

  my $find_part = TBuilder::Element::Part->new();
  my $parts = $find_part->find({'status'=>'A','site'=>$self->org->site()});

  my $meta_data = $self->meta_data('parts'=>$parts);
  my $version = $meta_data->{'version'} ne $self->find_current_version() ? $meta_data->{'version'} : '';
  my $trv_base = $meta_data->{'type'} eq TRV_PACKAGE() ? $meta_data->{'trv_base'} : '';

  my $zip = $self->export_zip();
  my $count = 0;
  my $total = @{$parts} + 1;
  foreach my $data (@{$parts}) {
    my $part = TBuilder::Element::Part->new();
    $part->load($data);

    $part->store_meta_data({'trv'=>'T','trv_base'=>$trv_base}) if $trv_base;
    $part->compatibility_mode($version) if $version;

    my $member = $zip->addString( $part->toJson(), $part->file_name('js') );
    $member->desiredCompressionMethod( COMPRESSION_DEFLATED() );
    my $progress = ++$count/$total;
    $self->status()->save_progress('export_parts', $progress);
  }

  $self->export_txt();

  $self->status()->save_progress('export_parts',1);
  return;
}

# Method:  export_txt
# Purpose: Save published parts in the export zip file
# Params:  none
# Returns: none
sub export_txt {
  my $self = shift;

  my $published = {};
  my $include = $self->meta_data->{'type'} eq BACKUP_PACKAGE();
  my $files = $self->find_used_parts();
  my $zip = $self->export_zip();

  foreach my $file (keys %{$files}) {
    if (my $data = $files->{$file}) {
      $published->{$data->{'id'}} = $data->{'name'};
    }
    elsif ($include) {
      my $path = $self->_pub_dir().$file.'.txt';
      if (-e $path) {
        $zip->addFile($path);
      }
    }
  }
  $self->meta_data('published'=>$published);
  return;
}

# Method:  export_risk
# Purpose: Save tpl_risk_mapping data in the export zip file
# Params:  none
# Returns: none
sub export_risk {
  my $self = shift;

  my $risk_data = TBuilder::Database::RiskData->new();
  my $risk = $risk_data->get_table();

  $self->export_data( RISK_DATA_FILE(), $risk );
  return;
}

# Method:  export_idx
# Purpose: Save doctype and pertinent data in export zip file
# Params:  none
# Returns: none
sub export_idx {
  my $self = shift;

  my $idx_data = $self->idx_data();
  $self->export_data($self->DOCTYPES_FILE(), $idx_data->get_table({'where'=>{'type'=>'Y'}}));
  $self->export_data($self->PERTINENT_FILE(), $idx_data->get_table({'where'=>{'type'=>'3'}}));
  return;
}

# Method:  export_nct
# Purpose: Save template data in export zip file
# Params:  none
# Returns: none
sub export_nct {
  my $self = shift;

  my $nct_data = $self->nct_data();
  $self->export_data($self->TEMPLATES_FILE(), $nct_data->get_table());
  return;
}

# Method:  export_templates
# Purpose: Save template structure files in export zip file
# Params:  none
# Returns: none
sub export_templates {
  my $self = shift;

  $self->export_idx();
  $self->status()->save_progress('export_templates',0.4);

  $self->export_nct();
  $self->status()->save_progress('export_templates',0.8);

  $self->export_risk();
  $self->status()->save_progress('export_templates',1);
  return;
}

# Method:  export_zip
# Purpose: Get export zip file
# Params:  none
# Returns: Archive::Zip object
sub export_zip {
  my $self = shift;

  if (!$self->{'export_zip'}) {
    $self->{'export_zip'} = Archive::Zip->new();
  }
  return $self->{'export_zip'};
}

# Method:  extract_data
# Purpose: Retrieve data from import zip file
# Params:  0: file name
# Returns: file data
sub extract_data {
  my $self = shift;
  my $file = shift;

  my $data;
  my $zip = $self->import_zip();
  if (my $member = $zip->memberNamed($file)) {
    $data = from_json($member->contents());
  }
  return $data;
}

# Method:  extract_doctypes
# Purpose: Retrieve doctypes from import zip file
# Params:  0: none
# Returns: arrayref of doctype data
sub extract_doctypes {
  my $self = shift;
  return $self->extract_data(DOCTYPES_FILE()) || [];
}

# Method:  extract_meta_data
# Purpose: Retrieve meta data from import zip file
# Params:  0: none
# Returns: hashref of meta data
sub extract_meta_data {
  my $self = shift;
  return $self->extract_data(META_DATA_FILE());
}

# Method:  get_part_meta_data
# Purpose: Get part data from tbuilder json string
# Params:  0: part json string
# Returns: hashref of part data
sub get_part_meta_data {
  my $self = shift;
  my $json = shift;

  $json =~ s/"groups":\[.*\]/"groups":[]/;
  $json =~ s/"_pk":"/"id":"/;
  return from_json($json);
}

# Method:  extract_parts
# Purpose: Retrieve part json strings from import zip file
# Params:  0: hashref of part ids requested
# Returns: arrayref of part json strings
sub extract_parts {
  my $self = shift;
  my $part_selection = shift;

  my $zip = $self->import_zip();
  my @parts;
  my @members = $zip->membersMatching( '.*\.js$' );
  foreach my $member (@members) {
    # keep this separate, it returns 2 fields in array context
    my $json = $member->contents();
    if ($part_selection) {
      my $part_data = $self->get_part_meta_data($json);
      next if !$part_selection->{$part_data->{'id'}};
    }
    push @parts, $json;
  }
  return \@parts;
}

# Method:  extract_pertinents
# Purpose: Retrieve pertinent parts data from import zip file
# Params:  none
# Returns: arrayref of pertinent parts data
sub extract_pertinents {
  my $self = shift;
  return $self->extract_data(PERTINENT_FILE()) || [];
}

# Method:  extract_risk
# Purpose: Retrieve risk mapping data from import zip file
# Params:  none
# Returns: arrayref of risk mapping data
sub extract_risk {
  my $self = shift;
  return $self->extract_data(RISK_DATA_FILE()) || [];
}

# Method:  extract_templates
# Purpose: Retrieve template data from import zip file
# Params:  none
# Returns: arrayref of template data
sub extract_templates {
  my $self = shift;
  return $self->extract_data(TEMPLATES_FILE()) || [];
}

# Method:  extract_txt
# Purpose: Retrieve published parts from import zip file
# Params:  none
# Returns: hashref of published parts
sub extract_txt {
  my $self = shift;

  my $files = {};
  my $zip = $self->import_zip();
  my @parts;
  my @members = $zip->membersMatching( '.*\.txt$' );
  foreach my $member (@members) {
    if ($member->fileName() =~ /([^\/]*\.\w*)$/) {
      my $name = $1;
      $files->{$name} = $member->contents();
    }
  }
  return $files;
}

# Method:  find_import_zip_version
# Purpose: Try to estimate what version the zip file what created in
# Params:  none
# Returns: version string
sub find_import_zip_version {
  my $self = shift;

  my $version;
  if (my $meta_data = $self->extract_meta_data()) {
    $version = $meta_data->{'version'};
  }
  else {
    $self->set_compatibility_mode('0501');
    if (my $type = $self->find_import_file_type()) {
      if ($type eq TRV_PACKAGE() || $type eq BACKUP_PACKAGE()) {
        my $pertinents = $self->extract_pertinents();
        if (@{$pertinents}) {
          $version = '0501';
        }
      }
      elsif ($type eq CUSTOM_PACKAGE()) {
        $version = '0501';
      }
    }
    $self->set_compatibility_mode();
  }
  if (!$version) {
    $version = '0500';
  }
  return $version;
}

# Method:  find_compatible_versions
# Purpose: Get a list of versions that are backward compatible
# Params:  none
# Returns: arrayref of version
sub find_compatible_versions {
  my $self = shift;
  my @versions;
  foreach my $version ($self->find_current_version(),'0506','0505') {
    push @versions, {
      'value'   => $version,
      'display' => int(substr($version, 0, 2)).'.'.int(substr($version, 2)),
    };
  }
  return \@versions;
}

# Method:  find_current_version
# Purpose: Get the current version of PulseCheck
# Params:  none
# Returns: version string
sub find_current_version {
  my $self = shift;
  return $self->org->get_field('mversion');
}

# Method:  find_used_parts
# Purpose: Find all parts used in templates
# Params:  none
# Returns: hashref of parts (keys are file names, values are hashref (if found in tbuilder) or 0 (if not found))
sub find_used_parts {
  my $self = shift;

  my $files = {};
  my $nct_data = $self->nct_data();
  my $templates = $nct_data->get_table();
  foreach my $template (@{$templates}) {
    foreach my $field ('fname','lvl') {
      $files->{$template->{$field}} = 0 if $template->{$field};
    }
  }

  my $idx_data = $self->idx_data();
  my $pertinents = $idx_data->get_table({'where'=>{'type'=>'3','misc'=>'4'}});
  foreach my $pertinent (@{$pertinents}) {
    $files->{$pertinent->{'misc2'}} = 0 if $pertinent->{'misc2'};
  }

  my $part = TBuilder::Element::Part->new();
  $part->site($self->org->site());
  foreach my $name (keys %{$files}) {
    $files->{$name} = $part->find_from_name($name);
  }

  return $files;
}

# Method:  import_part_selection
# Purpose: Get the requested part ids to import
# Params:  none
# Returns: hashref of part ids if import_mode is import parts
sub import_part_selection {
  my $self = shift;

  my $import_parts;
  my $inputs = $self->import_inputs();
  if ($inputs->{'import_mode'} eq PARTS()) {
    $import_parts = {};
    if (ref $inputs->{'import_parts'} eq ref []) {
      foreach my $part_id (@{$inputs->{'import_parts'}}) {
        $import_parts->{$part_id} = 1;
      }
    }
  }
  return $import_parts;
}

# Method:  full_restore
# Purpose: Check import mode
# Params:  none
# Returns: true if import mode is full restore
sub full_restore {
  my $self = shift;
  my $inputs = $self->import_inputs();
  return $inputs->{'import_mode'} eq FULL();
}

# Method:  add_actions
# Purpose: Set actions for type
# Params:  0: type (import or export)
# Returns: none
sub add_actions {
  my $self = shift;
  my $type = shift;

  foreach my $action (@{ACTIONS()}) {
    $self->actions({lc($type).'_'.$action => ucfirst($type).' '.ACTION_TEXT()->{$action}});
  }

  return;
}

# Method:  get_import_data
# Purpose: Get import zip file meta data
# Params:  0: import zip file name
# Returns: hashref of meta data to show on import
sub get_import_data {
  my $self = shift;
  my $zip = shift;

  $self->import_zip($zip);
  $self->set_compatibility_mode($self->find_import_zip_version());

  my $meta_data = $self->extract_meta_data();

  $meta_data->{'file_name'} = $zip;

  my $type = $meta_data->{'type'} || UNKNOWN_PACKAGE();
  $meta_data->{'type'} = PACKAGE_DESCRIPTION()->{$type} || PACKAGE_DESCRIPTION()->{UNKNOWN_PACKAGE()};
  $meta_data->{'type'} .= ' '.$meta_data->{'trv_base'} if $type eq TRV_PACKAGE();
  $meta_data->{'version'} = $meta_data->{'version'} ? int(substr($meta_data->{'version'}, 0, 2)).'.'.int(substr($meta_data->{'version'}, 2)) : 'Unknown';
  $meta_data->{'date'} = $meta_data->{'date'} ? IBEX::Time::short_date_time($meta_data->{'date'}) : 'Unknown';

  if (grep {$type eq $_} (BACKUP_PACKAGE(), TRV_PACKAGE(), CUSTOM_PACKAGE())) {
    foreach my $part_data (@{$meta_data->{'parts'}}) {
      $part_data->{'modification_date'} = $part_data->{'modification_date'} ? IBEX::Time::short_date_time($part_data->{'modification_date'}) : 'Unknown';
      $part_data->{'trv'} = $part_data->{'trv'} eq 'T' ? 'TRV' : 'Custom';
    }
    $meta_data->{'publish'} = [];
    foreach my $publish (NONE(), REPLACE(), KEEP()) {
      push @{$meta_data->{'publish'}}, {
        'value'   => $publish,
        'display' => PUBLISH_MODE_TEXT()->{$publish},
      };
    }
    $meta_data->{'modes'} = [];
    my @modes = $type eq CUSTOM_PACKAGE() ? (PARTS()) : (FULL(), ALL(), PARTS());
    foreach my $mode (@modes) {
      push @{$meta_data->{'modes'}}, {
        'value'    => $mode,
        'display'  => IMPORT_MODE_TEXT()->{$mode},
        'publish'  => IMPORT_MODE_PUBLISH_OPTIONS()->{$mode},
        'selector' => $mode eq PARTS(),
      };
    }
  }
  else {
    $meta_data->{'invalid'} = 1;
  }

  return $meta_data;
}

# Method:  idx_data
# Purpose: Get an TBuilder::Database::IDXData object
# Params:  none
# Returns: TBuilder::Database::IDXData object
sub idx_data {
  my $self = shift;

  if (!$self->{'idx_data'}) {
    my $idx_data;
    if (my $nct_data = $self->{'nct_data'}) {
      $idx_data = $nct_data->idx();
      $idx_data->nct($nct_data);
    }
    else {
      $idx_data = TBuilder::Database::IDXData->new($self->org->site(), $self->find_my_version());
    }
    $self->{'idx_data'} = $idx_data;
  }
  return $self->{'idx_data'};
}

# Method:  nct_data
# Purpose: Get an TBuilder::Database::NCTData object
# Params:  none
# Returns: TBuilder::Database::NCTData object
sub nct_data {
  my $self = shift;

  if (!$self->{'nct_data'}) {
    my $nct_data;
    if (my $idx_data = $self->{'idx_data'}) {
      $nct_data = $idx_data->nct();
      $nct_data->idx($idx_data);
    }
    else {
      $nct_data = TBuilder::Database::NCTData->new($self->org->site(), $self->find_my_version());
    }
    $self->{'nct_data'} = $nct_data;
  }
  return $self->{'nct_data'};
}

# Method:  import_inputs
# Purpose: Set and get import parameters
# Params:  0: hash or hashref of import parameters
# Returns: hashref of import parameters
sub import_inputs {
  my $self = shift;
  my $inputs = ref $_[0] eq ref {} ? shift : {@_};

  if (%{$inputs} || !$self->{'import_inputs'}) {
    foreach my $item (@{IMPORT_INPUT_ITEMS()}) {
      if (exists $inputs->{$item}) {
        $self->{'import_inputs'}->{$item} = $inputs->{$item};
      }
      elsif (!exists $self->{'import_inputs'}->{$item}) {
        $self->{'import_inputs'}->{$item} = '';
      }
    }
  }
  return $self->{'import_inputs'};
}

# Method:  import_parts
# Purpose: Import TBuilder parts from import zip file
# Params:  none
# Returns: none
sub import_parts {
  my $self = shift;

  my $status = $self->status();
  my $preloader = $self->preloader();
  my $inputs = $self->import_inputs();
  my $import_publish = $inputs->{'import_publish'};

  my $part_selection = $self->import_part_selection();
  my $parts = $self->extract_parts($part_selection);

  my $count = 0;
  foreach my $json (@{$parts}) {
    my $part_data = $self->get_part_meta_data($json);
    my $part = TBuilder::Element::Part->new();

    eval {
      if ($part_data->{'trv'} eq 'T') {
        my $where = {
          'name'              => $part_data->{'name'},
          'version'           => $part_data->{'version'},
          'creation_date'     => $part_data->{'creation_date'},
          'modification_date' => $part_data->{'modification_date'},
          'trv'               => $part_data->{'trv'},
        };
        if (my $match = $preloader->get_data(TBuilder::Element::Part::TABLE_NAME(), $where)) {
          $part->load($match);
          $part->store_meta_data({'trv_base'=>$part_data->{'trv_base'}});
        }
        # if version is missing, set it so it gets imported as trv
        elsif (!$part_data->{'version'}) {
          $json =~ s/"version":""/"version":"1"/;
        }
      }
      if (!$part->name()) {
        $part->import_json( $json );
        $part->anonymize();
        $part->site( $self->org->site() );
        $part->begin();
        $part->store();
        $part->commit();
      }
      if ($import_publish && $self->check_publish($part_data)) {
        $part->publish();
      }
    };
    if ($@) {
      $status->log_message('Could not import part '.$part_data->{'name'}.': '.$@, -1);
    }
    my $progress = ++$count/@{$parts};
    $status->save_progress('import_parts', $progress);
  }


  if (!$part_selection) {
    if ($self->full_restore()) {
      $self->import_txt();
    }
    else {
      # Doing this to make get_data run in array context.
      # Don't acutally need custom_parts, but it removes them from preloader
      my @custom_parts = $preloader->get_data(TBuilder::Element::Part::TABLE_NAME(), {'trv'=>'C'});
    }
    eval {
      $preloader->remove_parts();
    };
    if ($@) {
      $status->log_message('Could not remove old parts: '.$@, -1);
    }
  }
  $status->save_progress('import_parts', 1);
  return;
}

# Method:  import_txt
# Purpose: Import published parts
# Params:  none
# Returns: none
sub import_txt {
  my $self = shift;

  my $files = $self->extract_txt();
  foreach my $file (keys %{$files}) {
    my $path = $self->_pub_dir().$file.'.txt';
    unlink $path if !-w $path;
    if (open my $published_part, '>', $path) {
      print $published_part $files->{$file};
      close $published_part;
    }
    else {
      $self->status->log_message('Could not write file: '.$file);
    }
  }
  return;
}

# Method:  import_templates
# Purpose: Import template structure from import zip file
# Params:  none
# Returns: none
sub import_templates {
  my $self = shift;

  my $status = $self->status();

  my $count = 0;
  my $total = 4;
  foreach my $data ('doctypes','nct','pertinents','risk') {
    my $method = 'import_'.$data;
    eval {
      $self->$method();
    };
    if ($@) {
      $status->log_message('Could not import '.$data.': '.$@, -1);
    }
    my $progress = ++$count/$total;
    $status->save_progress('import_templates', $progress);
  }

  $status->save_progress('import_templates', 1);
  return;
}

# Method:  import_doctypes
# Purpose: Import doctypes from import zip file
# Params:  none
# Returns: none
sub import_doctypes {
  my $self = shift;

  my $idx_data = $self->idx_data();
  my $doctypes = $self->extract_doctypes();
  foreach my $doctype (@{$doctypes}) {
    $idx_data->import_row($doctype);
  }
  return;
}

# Method:  import_nct
# Purpose: Import templates from import zip file
# Params:  none
# Returns: none
sub import_nct {
  my $self = shift;

  my $status = $self->status();
  my $nct_data = $self->nct_data();
  $nct_data->load_current();
  my $templates = $self->extract_templates();
  foreach my $template (@{$templates}) {
    if (!$nct_data->import_row($template, $self->full_restore())) {
      $status->log_message('Could not import nct row: '.$template->{'tname'}.':'.$template->{'hname'},-1);
    }
  }
  $nct_data->remove_current($self->full_restore());
  return;
}

# Method:  import_pertinents
# Purpose: Import pertinent parts from import zip file
# Params:  none
# Returns: none
sub import_pertinents {
  my $self = shift;

  # skip if it was not saved
  if (my $pertinents = $self->extract_pertinents()) {
    my $idx_data = $self->idx_data();
    $idx_data->remove_pertinent();
    foreach my $pertinent (@{$pertinents}) {
      $idx_data->import_row($pertinent);
    }
  }
  return;
}

# Method:  import_risk
# Purpose: Import risk mapping from import zip file
# Params:  none
# Returns: none
sub import_risk {
  my $self = shift;

  my $risk_data = TBuilder::Database::RiskData->new();
  my $risk_mappings = $self->extract_risk();
  foreach my $risk_mapping (@{$risk_mappings}) {
    $risk_data->import_row($risk_mapping);
  }
  return;
}

# Method:  import_zip
# Purpose: Set and get import zip file
# Params:  0: import zip file name
# Returns: Archive::Zip object
sub import_zip {
  my $self = shift;
  my $zfile = shift;

  if ($zfile) {
    my $fullpath = $self->_exp_dir.$zfile;
    my $zip = Archive::Zip->new();
    die "Could not open zip file: $zfile\n" if $zip->read($fullpath) != AZ_OK();
    $self->{'import_zip'} = $zip;

  }
  return $self->{'import_zip'};
}

# Method:  meta_data
# Purpose: Set and get meta data information
# Params:  0: hash or hashref of meta data (optional)
# Returns: hashref of meta data
sub meta_data {
  my $self = shift;
  my $data = ref $_[0] eq ref {} ? shift : {@_};

  if (%{$data} || !$self->{'meta_data'}) {
    foreach my $field (keys %{META_DATA_ITEMS()}) {
      if (exists $data->{$field}) {
        $self->{'meta_data'}->{$field} = $data->{$field};
      }
      elsif (!exists $self->{'meta_data'}->{$field}) {
        my $default = META_DATA_ITEMS()->{$field};
        if (ref $default eq ref {}) {
          $default = {};
        }
        elsif (ref $default eq ref []) {
          $default = [];
        }
        $self->{'meta_data'}->{$field} = $default;
      }
    }
  }
  return $self->{'meta_data'};
}

# Method:  check_publish_in_package
# Purpose: Check the import package to see if part should be published on import
# Params:  0: hashref of part data
# Returns: true or false
sub check_publish_in_package {
  my $self = shift;
  my $part_data = shift;

  my $meta_data = $self->meta_data();
  if ($meta_data->{'type'} ne BACKUP_PACKAGE()) {
    return 1;
  }

  my $part_id = $part_data->{'id'} || $part_data->{'_pk'};
  return exists $meta_data->{'published'}->{$part_id};
}

# Method:  check_publish_on_server
# Purpose: Check the server to see if the part should be published on import
# Params:  0: hashref of part data
# Returns: true or false
sub check_publish_on_server {
  my $self = shift;
  my $part_data = shift;

  my $part = TBuilder::Element::Part->new();
  $part->site($self->org->site());
  my $server_part = $part->find_from_name($part_data->{'name'});
  return (!$server_part || $server_part->{'trv'} eq 'T');
}

# Method:  check_publish
# Purpose: Check if the part should be published on import
# Params:  0: hashref of part data
# Returns: true or false
sub check_publish {
  my $self = shift;
  my $part_data = shift;

  my $inputs = $self->import_inputs();
  my $import_publish = $inputs->{'import_publish'};

  # Check the setting
  return if !$import_publish || $import_publish eq NONE();

  # Check the server
  my $publish = $import_publish eq REPLACE() ? 1 : $self->check_publish_on_server($part_data);

  # Check the package
  $publish = $self->check_publish_in_package($part_data) if $publish && $inputs->{'import_mode'} ne PARTS();
  return $publish;
}

# Method:  org
# Purpose: Set and get IBEX::Org object
# Params:  0: site or IBEX::Org object (optional)
# Returns: IBEX::Org object
sub org {
  my $self = shift;
  my $org = shift;

  if ($org || !$self->{'org'}) {
    if (!UNIVERSAL::isa($org, 'IBEX::Org')) {
      $org = IBEX::Org->new($org);
    }
    $self->{'org'} = $org;
  }
  return $self->{'org'};
}

# Method:  preloader
# Purpose: Get TBuilder::Database::Preloader object
# Params:  none
# Returns: TBuilder::Database::Preloader object
sub preloader {
  my $self = shift;

  if (!$self->{'preloader'}) {
    my $preloader = TBuilder::Database::Preloader->new();
    $preloader->load_table({
        'table' => TBuilder::Element::Part::TABLE_NAME(),
        'where' => {
          'status' => 'A',
          'site'   => $self->org->site(),
        }
      });
    $self->{'preloader'} = $preloader;
  }
  return $self->{'preloader'};
}

# Method:  process_import_package
# Purpose: Set parameters for import package
# Params:  0: hashref of import inputs (optional if already set)
# Returns: none
sub process_import_package {
  my $self = shift;
  my $inputs = shift;

  $inputs = $self->import_inputs($inputs);

  die "Import package file is required.\n" if !$inputs->{'import_name'};
  die "Import package mode is required.\n" if !$inputs->{'import_mode'};

  $self->import_zip($inputs->{'import_name'});
  if ($inputs->{'import_backup'}) {
    $self->create_export_package();
  }
  else {
    $self->set_compatibility_mode($self->find_import_zip_version());
  }

  if ($inputs->{'import_mode'} eq PARTS()) {
    $self->actions({'import_parts'=>'Import Parts'});
  }
  else {
    $self->add_actions('import');
  }

  return;
}

# Method:  publish_all
# Purpose: Publish all parts
# Params:  0: force republish
# Returns: none
sub publish_all {
  my $self = shift;
  my $force = shift;

  $self->actions({'publish_all'=>'Publish All Parts'});

  my $status = $self->status();
  $status->save_progress();

  my $site = $self->org->site();
  my $files = $self->find_used_parts();
  $status->save_progress();

  my $count = 0;
  my $total = keys %{$files};
  foreach my $file (keys %{$files}) {
    if (my $data = $files->{$file}) {
      eval {
        my $part = TBuilder::Element::Part->new();
        if ($force || $part->republish_required($data)) {
          $part->load( $data );
          $part->risk_vendor( $self->risk_vendor() );
          $part->risk_lights( $self->risk_lights() );
          $part->set_unique_names();
          $part->publish();
        }
      };
      if ($@) {
        $status->errors('Could not publish '.$data->{'name'}.'.');
        IBEX::Utils::dtfl('',$@,IBEX::Utils::get_root(),$site);
      }
    }
    my $progress = ++$count/$total;
    $status->save_progress('publish_all',$progress);
  }
  $status->save_progress('publish_all', 1);
  $status->finish();
  return;
}

# Method:  risk_lights
# Purpose: Set and get risk lights setting
# Params:  0: risk lights setting
# Returns: risk lights setting
sub risk_lights {
  my $self = shift;
  my $risk_lights = shift;

  if ($risk_lights) {
    $self->{'risk_lights'} = $risk_lights;
  }
  return $self->{'risk_lights'};
}

# Method:  risk_vendor
# Purpose: Set and get risk vendor setting
# Params:  0: risk vendor setting
# Returns: risk vendor setting
sub risk_vendor {
  my $self = shift;
  my $risk_vendor = shift;

  if ($risk_vendor) {
    $self->{'risk_vendor'} = $risk_vendor;
  }
  return $self->{'risk_vendor'};
}

# Method:  save_zip
# Purpose: Save meta data and save export zip file
# Params:  none
# Returns: none
sub save_zip {
  my $self = shift;

  my $status = $self->status();
  my $date = $status->pid();

  my $meta_data = $self->meta_data('date'=>$date);
  $self->export_meta_data();
  $status->save_progress('save_zip',0.5);

  my $zfile = $self->get_export_file_name();
  my $fullpath = $self->_exp_dir.$zfile;
  my $zip = $self->export_zip();
  if ($zip->writeToFileNamed($fullpath) != AZ_OK()) {
    $status->errors('Could not create zip file: '.$zfile);
  }

  $status->save_progress('save_zip',1);
  $status->return_file($zfile);

  return;
}

# Method:  get_export_file_name
# Purpose: Build export zip file name based on settings
# Params:  none
# Returns: export zip file name
sub get_export_file_name {
  my $self = shift;

  my $meta_data = $self->meta_data();

  my $text = $meta_data->{'type'} eq TRV_PACKAGE() ? 'trv_'.$meta_data->{'trv_base'} : $meta_data->{'date'};
  my $zfile = 'tbuilder_'.$text.'.zip';
  return $zfile;
}

# Method:  find_my_version
# Purpose: Find the version of self
# Params:  none
# Returns: version string
sub find_my_version {
  my $self = shift;

  my $version = ref $self;
  if ($version eq __PACKAGE__) {
    return $self->find_current_version();
  }
  $version =~ s/^.*:://;
  return $version;
}

# Method:  set_compatibility_mode
# Purpose: Rebless object to older version if needed
# Params:  0: version string (optional)
# Returns: none
sub set_compatibility_mode {
  my $self = shift;
  my $version = shift;

  my $current = $self->find_current_version();
  if (!$version) {
    $version = $current;
  }

  if ($version ne $self->find_my_version()) {
    my $class = __PACKAGE__;
    if ($version ne $current) {
      $class .= '::'.$version;
      if (!eval "require $class") {
        die "Unknown version: $version.\n";
      }
    }
    bless $self, $class;
  }
  return;
}

1;
