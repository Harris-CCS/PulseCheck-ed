## Package: IBEX::Medication::Common
##
## Purpose: Includes several classes for encapulating medications and medications applied to a patient.
##          Eventually the classes here will use or replace several of the functions in lib05.
##
## Methods: _cached_ndc
##          _get_description
##          _get_printed_description
##          _init
##          _object_destroy
##
## Tests: see tests in lib16.t
package IBEX::Medication::Common;

use constant MULTUM_OBJ_MAP => {
  'active'    => 'active_name',
  'route'     => 'drug_route',
  'dose_form' => 'drug_form',
  'dose_form_id' => 'drug_form_id',
  'strength'  => 'drug_strength',
  'drug'      => 'active_id',
  'multum'    => 'drug_id',
  'ndc'       => 'packaging_id',
  'drugcat'   => 'drug_category_id',
  'brand'     => 'brand_name',
};

# object module global variables and routines used to minimize overhead
our ($object_counter, $org, $show_drug_form, $show_drug_strength, %idx_info, %idx_info_printed, %idx_info_iv_type, %ndc_loaded);

## Method: _cached_ndc
##
## Purpose: Get/Set cached data for a drug, based on ndc
##
## Parameters: 0 - the ndc
##             1 (optional) - the drug's data
##
## Returns: The idx.name for the entry
sub _cached_ndc {
  shift if ref $_[0];
  my $ndc = shift;
  my $ndc_info = shift;

  if (defined $ndc_info) {
    $ndc_loaded{$ndc} = $ndc_info;
  }

  return $ndc_loaded{$ndc};
}

## Method: _get_description
##
## Purpose: Get a description for a drug detail (route, unit, etc.)
##
## Parameters: 0 - the idx type
##             1 - the id of the idx entry
##
## Returns: The idx.name for the entry
##
## Notes: Since the 'idx' information is loaded using a package global, use a package subroutine to access the info
sub _get_description {
  shift if ref $_[0];
  my ($type, $id) = @_;

  return $idx_info{$type}->{$id} || $id;
};

## Method: _get_printed_description
##
## Purpose: Get a printed description for a route, unit, etc.
##
## Parameters: 0 - the idx type
##             1 - the id for the idx entry
##
## Returns: The printed description for the entry
##
## Notes: If a printed description is not defined, use its name description instead.
sub _get_printed_description{
  shift if ref $_[0];
  my ($type, $id) = @_;
  return $idx_info_printed{$type}->{$id} || $idx_info{$type}->{$id} || $id;
};

## Method: _init
##
## Purpose: initialize data for caching
##
## Parameters: 0 - an IBEX::DB object
##             1 - the current site
##
## Returns: None, but sets cached data
sub _init {
  my $self = shift;
  my $db = shift;
  my $site = shift;

  $object_counter++;
  if (!$org->{'opts'}) {
    $org = $db->select_row('SELECT opts,medroutecs,medunitcs,medschdcs,tidcs FROM org WHERE site=?', $site);
    $show_drug_form     = substr($org->{'opts'}, 0, 1) eq 'Y';
    $show_drug_strength = substr($org->{'opts'}, 1, 1) eq 'Y';

    while (my $res = $db->select_rows('SELECT type,id,name,misc,misc3 FROM idx WHERE ((type=? AND site=?) OR (type=? AND site=?) OR (type=? AND site=?) or (type=? AND site=?))', 'AC', $org->{'medroutecs'}, 'BE', $org->{'medunitcs'}, 'S', $org->{'tidcs'}, 'BS', $org->{'medschdcs'})) {
      $idx_info{$res->{'type'}}->{$res->{'id'}} = $res->{'name'};
      if ($res->{'type'} eq 'AC') {
        $idx_info_iv_type{$res->{'id'}} = $res->{'misc3'};
      } elsif ($res->{'type'} eq 'BE') {
        $idx_info_printed{$res->{'type'}}{$res->{'id'}} = $res->{'misc'};
      }
    }
  }

  $self->{'show_drug_form'} = $show_drug_form;
  $self->{'show_drug_strength'} = $show_drug_strength;
  $self->{'iv_info'} = \%idx_info_iv_type;

  return;
};

## Method: _object_destroy
##
## Purpose: clear out cached data
##
## Parameters: None
##
## Returns: None
sub _object_destroy {
  $object_counter--;
  if ($object_counter == 0) {
    # destroy cached info used for 'options' creation indicator
    undef $org;
    undef %idx_info;
    undef %ndc_loaded;
  }
  return;
};

sub _org {
  return $org;
}

1;