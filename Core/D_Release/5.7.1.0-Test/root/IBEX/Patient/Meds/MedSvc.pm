use strict;
## Package: IBEX::Patient::Meds::MedSvc
##
## Purpose: Main sub class for reading and writing medication services for patient
##          most anything that is medication services specific (as oppossed to RX) should be done here
##
## Methods: new
##          print_med
##          _doc
##
## Tests:
package IBEX::Patient::Meds::MedSvc;

use parent 'IBEX::Patient::Meds';

use IBEX::Time;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::SitePreferences;

use constant {
               ACKNOWLEDGED => 'Acknowledged',
               CANCELLED    => 'Canceled',
               DELETED      => 'Deleted',
               GIVEN        => 'Given',
               HELD         => 'Held',
               ORDERED      => 'Ordered',
               DISCONTINUE  => 'Discontinue Ordered',
               DISCONTINUED => 'Discontinued',
             };

## Method: new
##
## Purpose: create a new IBEX::Patient::Meds::MedSvc object
##
## Parameters:
##   0: db handle (will be converted to IBEX:DB)
##   1: $IBEX
##   2: $SITE
##   3: $USER
##   4: a hash with (optionally) drs (IBEX::Drs), org (IBEX::Org), and patient (IBEX::Patient) set
##
## Returns: a new IBEX::Patient::Meds::MedSvc object
sub new {
  my $class = shift;
  my ($db, $ibex, $site, $user, $info) = @_;
  my $self = $class->SUPER::new($db, $ibex, $site, $user, $class->MED_SVC_TYPE());

  foreach my $property ('drs', 'org', 'patient') {
    if (exists $info->{$property}) {
      $self->{$property} = $info->{$property};
    }
  }

  return $self;
}

## Method: print_med
##
## Purpose: Print an individual med
##
## Parameters: 0 - a hash ref with the following:
##               - copies - the number of copies to Print
##               - losecs - an array ref of losecs used to identify meds to print
##               - meds   - an array ref of IBEX::Medication objects to print (overrides the losecs list)
##
## Returns: None
sub print_med {
  my $self = shift;
  my $info = shift;

  my $site = $self->{'site'};

  my $gender_system = IBEX::SitePreferences->new($self->{'db'}, $site)->get(IBEX::SitePreferences::ORG_PREFERENCES)->{'gender_system'};
  my $gender_system_label = IBEX::SitePreferences::GENDER_SYSTEM_TABLE()->{$gender_system};

  my @meds = @{$info->{'meds'}};
  unless (@meds) {
    require IBEX::Medication;
    foreach my $losecs (@{$info->{'losecs'}}) {
      push @meds, IBEX::Medication->load_from_patient($self->{'db'}, $self->{'user'}, $self->{'ibex'}, $site, $losecs, 1);
    }
  }
  return unless @meds;

  unless ($self->{'org'}) {
    require IBEX::Org;
    $self->{'org'} = IBEX::Org->new($self->{'site'});
  }

  unless ($self->{'patient'}) {
    require IBEX::Patient;
    $self->{'patient'} = IBEX::Patient->new({'ibex' => $self->{'ibex'}});
  }

  unless ($self->{'drs'}) {
    require IBEX::Drs;
    $self->{'drs'} = IBEX::Drs->new($self->{'user'});
  }

  my $drs = $self->{'drs'};
  my $patient = $self->{'patient'};
  my $org = $self->{'org'};

  my $PATNAME  = $patient->get_name();
  my $AGE      = $patient->get_age();
  my $SEX      = $patient->get_gender();
  my $MEDREC = $patient->get_field('medrec');
  my $HOSPNAME = $org->get_field('name');
  my $HOSPITAL = $HOSPNAME;
  $HOSPITAL =~ tr/a-z/A-Z/;
  my $PREPLINE = 'Prepared: ' . IBEX::Time::datetime_str() . ' by ' . $drs->get_field('init');
  my $PATLINE  = 'Name: ' . $PATNAME . '  Age: ' . $AGE . "  $gender_system_label: " . $SEX;

  if ( $patient->get_field('weight') != 0 ) {
    my $weight;
    $weight   = sprintf( '  Wt: %.1f Kg', abs( $patient->get_field('weight') ) );
    $weight  .= ' (est.)' if ( $patient->get_field('weight') < 0 );
    $PATLINE .= $weight;
  }

  require IBEX::Print;
  $PATLINE .= "  MR: " . IBEX::Print::mask_medrec($MEDREC) if ($MEDREC =~ /\S/);

  my $MPRN = $info->{'printer'} || $drs->get_field('medprn') || $drs->get_field('prn');

  if ($MPRN != $drs->get_field('medprn')) {
    $self->{'db'}->execute("UPDATE drs SET medprn=? WHERE num=?", $MPRN, $self->{'user'});
  }
  my $PTYPE = $self->{'db'}->select_row("SELECT ptype FROM dvc WHERE site=? AND num=?", $site, $MPRN)->{'ptype'};
  my $WRAP = ($PTYPE eq 'P') ? 106 : 78;

  my $LINES = 0;
  my (@TEXT, %location)  = ();

  require IBEX::Department;
  require IBEX::Ward;
  my $dept = $patient->get_field('dept');
  my $ward = $patient->get_field('ward');
  my $bed  = $patient->get_field('bed');
  my $dept_info = IBEX::Department::get_dept({'site' => $site, 'dept' => $dept, 'status' => IBEX::Department::ACTIVE()});
  my $ward_info = IBEX::Ward::get_ward({'site' => $site, 'dept' => $dept, 'ward' => $ward, 'type' => [IBEX::Ward::ACTIVE(), IBEX::Ward::HOLDING_AREA()]});

  my $HD;
  $HD .= "   Dept: " . $dept_info->{$dept}->{'name'} if $dept =~ /\S/;
  $HD .= "   Ward: " . $ward_info->{"$dept|$ward"}->{'name'} if $ward =~ /\S/;
  $HD .= "   Bed: "  . $bed if $bed =~ /\S/;
  if ($HD =~ /\S/) { push @TEXT, $HD, ' '; }
  my $weight;

  if ($patient->get_field('weight') > 0) {
    $weight = '   Weight: ' . $patient->get_field('weight') . ' Kg';
  } elsif ($patient->get_field('weight') < 0) {
    $weight = sprintf('   Weight: %.1f Kg (est.)', -$patient->get_field('weight'));
  }
  push @TEXT, '   For: ' . $PATNAME . $weight;

  my $text;
  my $dob  = $patient->get_field('dob');
  if (length($dob) == 8) {
    $text = '   DOB: ' . IBEX::Time::date2str($dob, 1);
  }
  if ($AGE) { $text .= '   Age: ' . $AGE; }
  if ($text =~ /\S/) { push @TEXT, $text; }

  if ($patient->get_field('complaint')) {
    push @TEXT, '   Complaint: ' . $patient->get_field('complaint');
  }
  if ($patient->get_field('diagnosis')) {
    push @TEXT, '   Diagnosis: ' . $patient->get_field('diagnosis');
  }

  $text = '';
  if ($patient->get_field('medrec') =~ /\S/) {
    $text = '   MR: ' . IBEX::Print::mask_medrec($patient->get_field('medrec'));
  }
  if ($patient->get_field('acctnum') =~ /\S/) {
    $text .= '   Acct Num: ' . $patient->get_field('acctnum');
  }
  if ($text =~ /\S/) { push @TEXT, $text; }

  require IBEX::Drug;
  push @TEXT, IBEX::Drug::known_allergies_printout($self->{'ibex'}, $patient->get_field('medrec'), $site);

  my %checklist;
  my $sql = "SELECT active_id,brand_name FROM med_details WHERE site=? AND ibex=? AND losecs IN (SELECT losecs FROM med WHERE site=? AND ibex=? AND status=?)";
  while (my $res = $self->{'db'}->select_rows($sql, $site, $self->{'ibex'}, $site, $self->{'ibex'}, 'A')) {
    $checklist{$res->{'active_id'}} = $res->{'brand_name'};
  }
  require IBEX::AlgMed;
  my $alg_med = IBEX::AlgMed->new(
    'ibex'   => $self->{'ibex'},
    'site'   => $site,
    'medrec' => $MEDREC,
    'org'    => $org->get_all_fields(),
    'drs'    => $drs->get_all_fields(),
    'target' => 'E',
    'checklist' => \%checklist
  );

  my %drc_results;
  $sql = 'SELECT num, usr, status, message, override_description, sysdate from drc_results WHERE ibex=? AND site=? and type = ?';
  while (my $res = $self->{'db'}->select_rows($sql, $self->{'ibex'}, $site, 'M')) {
    $drc_results{$res->{'num'}} = $res;
  }
  # process the medication orders
  my $NTAG;
  my @med_names;
  foreach my $med (@meds) {
    next if ($med->get_status() ne 'A');

    my @ORDTXT = (' ');
  	my $losecs = $med->{'losecs'};

    my ($printed_name, $printed_fields) = $med->get_printed_name(1);
    push @ORDTXT, IBEX::Print::esc() . '<B>Order:</B> ' . $printed_name;
    push @med_names, $printed_name;
    if ($med->is_freetext()) {
      $NTAG = '';
    }
    else {
      my @component = $med->get_components();
      foreach (@component) {
        my $DNUM = $_->{ 'active_id' };
        push @ORDTXT, '  ** ' . $_->get_printed_name() if $med->is_combo;
        # output interactions from lowest to highest severity, then allergies
        if ( $alg_med->{ 'rtrigger' }->{ $DNUM } ) {
          foreach my $sel (
              sort { lc $a->{ 'dname2' } cmp lc $b->{ 'dname2' } } @{ $alg_med->{ 'rtrigger' }->{ $DNUM } } )
          {
            push @ORDTXT, "   Potential $sel->{ 'sevtxt' } Interaction: $sel->{ 'dname2' }\n";
          }
        }
        if ( $alg_med->{ 'algreact' }->{ $DNUM } ) {
            push @ORDTXT, '   Potential Allergy Reaction:  ' . join ( ', ', map { "'$_'" } keys %{$alg_med->{'algreact'}->{$DNUM}} ) . "\n";
        }
      }
      push @ORDTXT, $printed_fields;

      my @line_parts;
      if ($med->get_med_repeat()) {
        push(@line_parts, 'Repeat: ' . $med->get_med_repeat())
      }
      my $sched = $med->get_med_time_description() =~ /\S/ ? $med->get_med_time_description() : $med->get_med_time();
      if ($sched =~ /\S/) {
        push(@line_parts, 'Schedule: ' . $sched);
      }

      push(@ORDTXT, ' ' . join(' ', @line_parts)) if (@line_parts);
      $NTAG = ' Notes: ';
    }

    my $order_date = IBEX::Time::date2str($med->get_order_date());
    push @ORDTXT, ' Ordered: ' . $order_date . ' By: ' . $self->_doc($med->get_order_for_usr()) . "\n";
    push @ORDTXT, ' Entered by: ' . $self->_doc($med->get_order_usr()) . "\n";

    my $NOTES = $med->get_med_notes();
    $NOTES =~ s/\n/\n   /g;  # Indent the extra lines of notes
    push @ORDTXT, $NTAG . '  ' . $NOTES . "\n" if $NOTES =~ /\S/;

    my @give_data = $med->get_give_data();
    push @ORDTXT, ' Given: ' . IBEX::Time::date2str($give_data[0]) . ' By: ' . $self->_doc($give_data[1]) if ($med->get_give_date());

    # Process drc for the printout
    if (defined $drc_results{$losecs}) {
      require IBEX::WS::DDS;
      my $drc_output = IBEX::WS::DDS::drc_msg_output($drc_results{$losecs});
      push @ORDTXT, " $drc_output\n";
    }

    # if an order will wrap to the next page, force the whole order to the next page
    push @TEXT, IBEX::Print::esc() . '(f' . (scalar @ORDTXT);
    push @TEXT, @ORDTXT;
  }
  my $EMR = IBEX::EMR->new($site, $self->{'ibex'}, {'idb' => $self->{'db'}});
  $EMR->write_lines(IBEX::EMR::Line->new({
    'sys_time' => IBEX::Time::timestamp(),
    'user'     => $self->{'user'},
    'nct'      => IBEX::EMR::NCT_MEANINGFUL_USE(),
    'section'  => IBEX::EMR::SECT_ADMIN(),
    'part'     => 'MEDICATION SERVICE PRINTED',
    'data'     => [map {IBEX::EMR::Line::DataSegment->new({'chart_writer' => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
                                                           'value'        => $_,
                                                          })} @med_names],
  }));

  require IBEX::Utils;
  my $FL = $org->get_field('root') . 'temp' . $IBEX::DIR . $self->{'user'} . '_medication_' . IBEX::Utils::crand(4) . '.txt';
  open my $TXT, '>', $FL;
  if ($PTYPE eq 'P') {
    print $TXT IBEX::Print::text2ps(\@TEXT, $PATLINE, $PREPLINE, $HOSPNAME, 'MEDICATION SERVICE', $org->get_all_fields(), $patient->get_all_fields(), 3);
  } else {
    print $TXT IBEX::Print::text2pcl(\@TEXT, $PATLINE, $PREPLINE, '', $HOSPNAME, 'MEDICATION SERVICE');
  }
  close $TXT;

  IBEX::Print::make_print($MPRN, $FL, $info->{'copies'});
  unlink($FL);

  return;
}

## Method: _doc
##
## Purpose: get the name for a user
##
## Parameters: 0 - a user's drs.num
##
## Returns: The user's name
sub _doc {
  my $self = shift;
  my $num = shift;
  unless ($self->{'dr_cache'}->{$num}) {
    my $res = $self->{'db'}->select_row("SELECT first,last FROM drs WHERE num=?", $num);
    $self->{'dr_cache'}->{$num} = $res->{'first'} . ' ' . $res->{'last'};
  }
  return $self->{'dr_cache'}->{$num};
}

1;
