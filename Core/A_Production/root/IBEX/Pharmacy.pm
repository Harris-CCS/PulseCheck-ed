use strict;

## Package: IBEX::Pharmacy
##
## Purpose: Class for pharmacy functionality
##
## Methods: new
##          validate
##          get_last
##          get_favorites

package IBEX::Pharmacy;
use IBEX::DB;
use IBEX::OrgOptions;
use IBEX::WS::ERx;

## Method: new
##
## Purpose: Create a new IBEX::Pharmacy object
##
## Hash Values: db - an IBEX::DB handle
##              org - Site org object
##
## Returns: an IBEX::Pharmacy object
sub new {
  my $class = shift;
  my %args = @_;
  my $self = {};
  return unless $args{'db'};
  return unless $args{'org'};
  $self->{'db'} = $args{'db'};
  $self->{'org'} = $args{'org'};
  bless $self, $class;
  return $self;
}

## Method: get_last
##
## Purpose: Get the last valid pharmacy used for a given patient. The historical matching uses medrec or person id, depending on site setting.
##
## Hash Values: medrec - MRN of patient, used for matching against historical records.
##              person - Person ID of patient, used for matching against historical records.
##
## Returns: Hash containing last pharmacy data.
sub get_last {
  my $self = shift;
  my %args = @_;

  return if length($args{'medrec'}) == 0 && length($args{'person'}) == 0;

  my $visit_hist_id = $self->{'org'}->org_options->get_option(IBEX::OrgOptions::VISIT_HIST_ID());

  # Get last pharmacy ID for this patient based on ibex and visit history identifier from org opts.
  my $sql = <<END;
SELECT
  TOP 1 pharmacy
FROM
  ibex..hst
END
  $sql .= ' WHERE ';
  my $patient_id;
  if ($visit_hist_id eq IBEX::OrgOptions::MEDREC()) {
    $sql .= " (medrec IS NOT NULL AND medrec <> '' AND medrec = ?) ";
    $patient_id = $args{'medrec'};
  } elsif ($visit_hist_id eq IBEX::OrgOptions::PERSON_ID()) {
    $sql .= " (person IS NOT NULL AND person <> '' AND person = ?) ";
    $patient_id = $args{'person'};
  }
  $sql .= <<END;
  AND site = ?
  AND (pharmacy IS NOT NULL AND pharmacy <> '')
ORDER BY
  ibex_dt DESC
END
  my $last_pharmacy_id = $self->{'db'}->select_row($sql, $patient_id, $self->{'org'}->{'site'})->{'pharmacy'};

  # Get the pharmacy info, but only if there's an ID.
  if ($last_pharmacy_id =~ /\d+/) {
    my $erx = IBEX::WS::ERx->new($self->{'db'}, { 'rcopia' => $last_pharmacy_id });
    my $response = $erx->send_command('search_pharmacy');
    if ($response->{'Status'}) {
      if ($response->{'PharmacyList'}->{'count'} eq '1' && $response->{'PharmacyList'}->{'Pharmacy'}[0]->{'RcopiaID'} eq $last_pharmacy_id) {
        return $response->{'PharmacyList'}->{'Pharmacy'}[0];
      }
    }
  }

  return {};
}

## Method: get_favorites
##
## Purpose: Get favorite pharmacies for the current site.
##
## Returns: List of hashes containing favorite pharmacies.
sub get_favorites {
  my $self = shift;
  my @pharmacies = ();
  my $site = $self->{'org'}->site();
  my $sql = <<END;
SELECT
  site AS Site,
  id AS RcopiaID,
  name AS Name,
  address1 AS Address1,
  address2 AS Address2,
  city AS City,
  state AS State,
  zip AS Zip,
  phone AS Phone,
  fax AS Fax,
  can_receive_controlled_substance AS CanReceiveControlledSubstance,
  retail AS Retail,
  is_24_hour AS Is24Hour,
  mail_order AS MailOrder,
  long_term_care AS LongTermCare,
  specialty AS Specialty
FROM favorite_pharmacies
WHERE site = ?
END
  while (my $pharmacy = $self->{'db'}->select_rows($sql, $site)) {
    push @pharmacies, $pharmacy;
  }
  return \@pharmacies;
}

1;