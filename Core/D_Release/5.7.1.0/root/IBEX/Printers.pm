use strict;

## Package: IBEX::Printers
##
## Purpose: This package handles the displaying of printer information
##
## Methods: printer_info
##          sel_area_printers
##          sel_printers
##
## Tests: IBEX_Printers.t
package IBEX::Printers;

use constant {
  ACTIVE_STATUS   => 'Y',

  # Printer function constants
  ADMISSION_REQUEST      => 'A',
  DEFAULT                => 'X',
  DISCHARGE_INSTRUCTIONS => 'D',
  FORM                   => 'F',
  MEDICATION_SERVICES    => 'M',
  ORDERS                 => 'O',
  PRESCRIPTION           => 'P',
  RESULTS                => 'R',
};

# Printer columns used by printer functions
use constant PRINTER_COLUMNS => {
  ADMISSION_REQUEST()      => 'admprn',
  DEFAULT()                => 'prn',
  DISCHARGE_INSTRUCTIONS() => 'disprn',
  FORM()                   => 'frmprn',
  MEDICATION_SERVICES()    => 'medprn',
  ORDERS()                 => 'ordprn',
  PRESCRIPTION()           => 'rxprn',
  RESULTS()                => 'resprn',
};

use IBEX::DB;

## Method: printer_info
##
## Purpose: Retrieve printer information
##
## Parameters: 0 - Database handle
##             1 - Site number
##
## Returns: A hash of printer information for the site
sub printer_info {
  my ($DB, $SITE) = @_;

  my $db = IBEX::DB->allocate($DB);

  # Provide the database column id/name for the valid printer functions
  # Make a copy of PRINTER_COLUMNS so that calling programs that modify dbcol
  # do not end up changing our constant's values.
  my %printer_columns = %{PRINTER_COLUMNS()};
  my %PFUNC = (
    'dbcol' => \%printer_columns,

    'colname' => {
      ADMISSION_REQUEST()      => 'Admission Request',
      DEFAULT()                => 'Default',
      DISCHARGE_INSTRUCTIONS() => 'Instruction',
      FORM()                   => 'Form',
      MEDICATION_SERVICES()    => 'Medication',
      ORDERS()                 => 'Orders',
      PRESCRIPTION()           => 'Rx',
      RESULTS()                => 'Results',
    },

    'order' => [
       DEFAULT(),
       PRESCRIPTION(),
       FORM(),
       DISCHARGE_INSTRUCTIONS(),
       ORDERS(),
       MEDICATION_SERVICES(),
       RESULTS(),
       ADMISSION_REQUEST(),
    ]
  );

  require IBEX::Department;
  require IBEX::Ward;
  
  my $dept_info = IBEX::Department::get_dept({'site' => $SITE});

  my %AREA;
	$PFUNC{'parea'} = {};
  my $ward_info = IBEX::Ward::get_ward({'site' => $SITE, 'status' => IBEX::Ward::ACTIVE(), 'type' => IBEX::Ward::AREA()});
  foreach(keys %{$ward_info}) {
    my $info = $ward_info->{$_};
    $AREA{$info->{'dept'} . '/' . $info->{'ward'}} = $dept_info->{$info->{'dept'}}->{'name'} . ' / ' . $info->{'name'}
  }

  my $sql = "SELECT descrip,num,location,pfunction FROM dvc WHERE type IN ('P','I','W','D') AND site=? AND status=? ORDER BY descrip";
  while (my $res = $db->select_rows($sql, $SITE, ACTIVE_STATUS)) {
    my $PF  = $res->{'pfunction'};
    my $NUM = $res->{'num'};
    my $LOC = $res->{'location'};

    # Only load the area name if the location exists and is active
    if (exists $AREA{$LOC}) {
      $PFUNC{'parea'}{$LOC} = $AREA{$LOC};
    }

    # The number of printers for each function
    $PFUNC{'pcnt'}{$PF}++;

    # Load the num/description/location for each printer based on its function
    push @{ $PFUNC{'pfunc'}{$PF}{'num'} },      $res->{'num'};
    push @{ $PFUNC{'pfunc'}{$PF}{'descrip'} },  $res->{'descrip'};
    push @{ $PFUNC{'pfunc'}{$PF}{'location'} }, $LOC;
  }

  return %PFUNC;
}

## Method: sel_area_printers
##
## Purpose: Set area printers for a user
##
## Parameters: 0 - Database handle
##             1 - User number
##             2 - Site number
##             3 - Area
##
## Returns: String of columns and their values that were set
sub sel_area_printers {
  my ($DB, $USER, $SITE, $AREA) = @_;

  my $db = IBEX::DB->allocate($DB);

  my %FCOL = %{PRINTER_COLUMNS()};
  delete $FCOL{ADMISSION_REQUEST()};

  my %printers;
  my $sql = 'SELECT num,pfunction FROM dvc WHERE location=? AND site=? AND status=?';
  while (my $res = $db->select_rows($sql, $AREA, $SITE, ACTIVE_STATUS)) {
    $printers{ $FCOL{ $res->{'pfunction'} } } = $res->{'num'};
  }

  return sel_printers($db, $USER, $SITE, \%printers);
}

## Method: sel_printers
##
## Purpose: Set printers for a user
##
## Parameters: 0 - Database handle
##             1 - User number
##             2 - Site number
##             3 - Reference to a  hash of printer information
##
## Returns: String of columns and their values that were set
sub sel_printers {
  my ($DB, $USER, $SITE, $PRIN) = @_;

  my $db = IBEX::DB->allocate($DB);

  my $PRNSEL = join ',', values %{$PRIN};
  my $res = $db->select_row("SELECT count(status) AS cnt FROM dvc WHERE num IN ($PRNSEL) AND site=? AND status<>?", $SITE, ACTIVE_STATUS);
  return 0 if $res->{'cnt'};

  my $SQLPRN = join(',', map { "$_=$PRIN->{$_}" } keys %{$PRIN});

  $db->execute("UPDATE drs SET $SQLPRN WHERE num=$USER");

  return $SQLPRN;
}

1;
