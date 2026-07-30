use strict;

## Package: IBEX::Picklist
##
## Purpose: Upload Medication picklist for a site
##
## Methods: new
##          upload
##          get_additional_fields
##          set_external_id
##          get_external_id
##          extract
##
package IBEX::Picklist;

use DBI;

use constant PICKLIST_FIELDS => qw(fields drug_id alt_name picklist_type external_id);

use constant PICKLIST_FIELDS_SQL_TYPE => {
  'fields'        => DBI::SQL_VARCHAR,
  'site'          => DBI::SQL_TINYINT,
  'drug_id'       => DBI::SQL_VARCHAR,
  'alt_name'      => DBI::SQL_VARCHAR,
  'picklist_type' => DBI::SQL_CHAR,
  'external_id'   => DBI::SQL_VARCHAR,
  'type'          => DBI::SQL_CHAR,
  'picklist_id'   => DBI::SQL_INTEGER
};

use constant {
  MED_PL_TYPE    => 'S',
};

## Method: new
##
## Purpose: create a new IBEX::Picklist object
##
## Parameters: 0 - an IBEX::DB object
##             1 - the current site
##
## Returns: an IBEX::Picklist object
sub new {
  my $class = shift;
  my $db = shift;
  my $site = shift;

  my $self = bless {'db' => $db, 'site' => $site}, $class;

  return $self;
}

# Get the additional fields info for the upload
sub get_additional_fields {
  my $self = shift;
  my $site = shift;
  my $type = shift;

  my %picklist_fields;
  my $sql = "SELECT picklist_additional_field_id, field FROM picklist_additional_field WHERE site=? AND type=?";
  while ( my $res = $self->{'db'}->select_rows($sql, $site, $type) ) {
    $picklist_fields{$res->{'picklist_additional_field_id'}} = $res->{'field'};
  }
  return \%picklist_fields;
}

# Set external ID field from the Advanced Admin page that needs to be used during the upload
sub set_external_id {
  my $self = shift;
  my $site = shift;
  my $type = shift;
  my $db   = shift;
  my @id   = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@id) {
	  my $sql = "UPDATE picklist_additional_field SET used_for_extID = 1 WHERE site=$site AND type='$type' AND picklist_additional_field_id IN (" . join(',', @id) . ")";
	  $db->execute($sql);
	  return $db->error()->num() if $db->error()->num();
	  my $sql = "UPDATE picklist_additional_field SET used_for_extID = 0 WHERE site=$site AND type='$type' AND picklist_additional_field_id NOT IN (" . join(',', @id) . ")";
	  $db->execute($sql);
	  return $db->error()->num() if $db->error()->num();
  } else {
	  my $sql = "UPDATE picklist_additional_field SET used_for_extID = 0 WHERE site=$site AND type='$type'";
	  $db->execute($sql);
  }
  return;
}

# Get the external ID that is set on the Advanced Admin Page
sub get_external_id {
  my $self = shift;
  my $site = shift;
  my $type = shift;

  my @ext_ids;
  my $sql = "SELECT field, picklist_additional_field_id FROM picklist_additional_field WHERE site=$site AND type='$type' AND used_for_extID = 1";
  while ( my $res = $self->{'db'}->select_rows($sql) ) {
    push @ext_ids, $res->{'picklist_additional_field_id'};
  }
  return @ext_ids;
}

# Picklist Upload
sub upload {
	my $self = shift;
	my $row  = shift;
	my $picklist_fields = shift;
	my $ext_ids   = shift;
	my $use_site = ($row->{'site'} > 0 && $row->{'site'} !~ /\D/) ? $row->{'site'} : $self->{'site'};

	my $cnt;
	my $update=0;
	my @picklist_fld_vals;

	foreach my $fld (keys %{$picklist_fields}) {
	  if ($row->{$fld}) {
	    push @picklist_fld_vals, $fld. '=' . $row->{$fld};
	  }
	}

  # If no external id is set in the advanced admin page, set it to primary_drug_id(DDID)
  my $external_id = ref $ext_ids eq ref [] && @{$ext_ids} ? join '|', @{$row}{@{$ext_ids}} : $row->{'primary_drug_id'};

	$self->{'fields'} = join('|', @picklist_fld_vals);
	$self->{'picklist_type'} = MED_PL_TYPE;
	$self->{'site'} = $use_site;
	$self->{'drug_id'} = $row->{'primary_drug_id'};
	$self->{'alt_name'} = $row->{'alt_name'};
	$self->{'external_id'} = $external_id;

  my @sql_params = map { { 'name' => $_, 'value' => $self->{$_}, 'type' => PICKLIST_FIELDS_SQL_TYPE->{$_} } } PICKLIST_FIELDS;
  unshift @sql_params, { 'name' => 'site', 'value' => $self->{'site'}, 'type' => PICKLIST_FIELDS_SQL_TYPE->{'site'} };

	# Get info to see if this is an update or insert.
	my $res = $self->{'db'}->select_row("SELECT picklist_id FROM picklist WHERE external_id=? AND site=?", $external_id, $use_site);

	if ( $res->{'picklist_id'} =~ /\S/ ) {   # If external_id already exists, do an update
	  unshift @sql_params, { 'name' => 'picklist_id', 'value' => $res->{'picklist_id'}, 'type' => PICKLIST_FIELDS_SQL_TYPE->{'picklist_id'} };
	  $self->{'db'}->execute_sp('pc_meds_picklist_update', \@sql_params);

	  $cnt++;
	  $update=1;
	}
  else {  # If no external_id present, do an insert
	  $self->{'db'}->execute_sp('pc_meds_picklist', \@sql_params);
	  $cnt++
	}

	return($cnt, $update);
}

# Picklist Extraction
sub extract {
  my $self = shift;
  my $site = shift;
  my $type = shift;
  my @extract_results;

  my @sql_params = (
		{ 'name' => 'site', 'value' => $site, 'type' => PICKLIST_FIELDS_SQL_TYPE->{'site'} },
		{ 'name' => 'type', 'value' => $type, 'type' => PICKLIST_FIELDS_SQL_TYPE->{'type'} }
	);
  while (my $res = $self->{'db'}->select_rows_sp('pc_picklist_extract', \@sql_params)) {
    push @extract_results, $res;
  }

  return @extract_results;
}

1;