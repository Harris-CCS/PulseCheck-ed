use strict;

## Package: IBEX::Printouts::Procedures.pm
##
## Purpose: Generate the Procedures and Tests information suitable for generating printouts
##          using either text2pcl or text2ps
##
## Methods Inherited from IBEX::Printouts
##   new
##   add_line
##   add_bold_line
##   add_gray_line
##   add_table
##   create_print
##
## Methods:
##  get_print_status
##  get_printout_lines
##  _get_cpt_procedure
##  _get_physician_procedure
##  _get_procedure_lines
##  _get_results_lines
##  _get_test_lines
##  _have_procedures
##  _have_results
##  _have_tests
##
## Tests:

package IBEX::Printout::Procedures;

use base 'IBEX::Printout';

use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::Escape;
use IBEX::OrgOptions;
use IBEX::Print;
use IBEX::Procedures;
use IBEX::Time;

use constant {
  title             => IBEX::Print::esc . '(f2',
  NO_ENTRIES_TEXT   => 'No Information Available',
  PROCEDURES_TESTS  => 'PROCEDURES AND TESTS',
};

sub new {
  my $class = shift;
  my $self = __PACKAGE__->SUPER::new(@_);
  
  die "IBEX '$self->{'ibex'}' not specified" unless $self->{'ibex'};

  $self->{'emr'} = IBEX::EMR->new(
    $self->{'site'},
    $self->{'ibex'}, {
      'keep_raw_lines' => 1
    }
  );

  unless ($self->{'emr'}) {
    die "unable to load Chart for '$self->{ 'ibex' }' on site $self->{'site'}\n - $IBEX::EMR::last_error";
  }

  my $site_opts = IBEX::OrgOptions->new($self->{'org'}->{'opts'});
  $self->{'include_results'} = $site_opts->get_option(IBEX::OrgOptions::RESULTS_IN_PANDT());
  $self->{'procedure_opts'} = $site_opts->get_option(IBEX::OrgOptions::PROCEDURE_OPTS());
  
  return $self;
}

# Method - get_print_status
#
# Purpose - check to see if there is any data to print
#
# Parameters - 0 - class id
#
# Returns - Boolean value
sub get_print_status {
  my $self  = shift;

  return ( $self->_have_procedures() || $self->_have_tests() || $self->_have_results() ) ? 1 : 0;
}

# Method - get_printout_lines
#
# Purpose - provide a package method to be used to create the Procedures and Tests printout
#
# NOTE: parameters for use are attached to the object by the inhereted 'new' procedure
#
# Parameters - 0 - class id
#
# Returns - the array of strings that make up the complete printout in the appropriate format
#

use constant SELECT_PROCEDURES_SQL => 'SELECT distinct num FROM nct WHERE site = ? AND doctype = ? AND status <> ?';

use constant SELECT_TEST_SQL =>
    ' ord_info.name from ord_info,svc WHERE ord_info.ibex = ? AND ord_info.site = ? AND ord_info.status NOT IN (?, ?) '
  . 'AND ord_info.alienkey = svc.code AND svc.site = ? AND svc.disp_in_proc_test != ?';

sub get_printout_lines {
  my $self = shift;

  $self->{'emr'} = IBEX::EMR->new( $self->{ 'site' }, $self->{ 'ibex' }, { 'keep_raw_lines' => 1 } );
  die "unable to load Chart for '$self->{ 'ibex' }' on site $self->{'site'}\n - $IBEX::EMR::last_error" unless $self->{'emr'};

  my $triage_date = IBEX::Time::date2str(substr($self->{'ibex'}, 0, 8));
  $self->add_line("You were seen in the Emergency Department on: $triage_date");

  $self->_get_procedure_lines;
  $self->_get_test_lines;
  $self->_get_results_lines if $self->{ include_results } eq 'Y';

  return ( $self->create_print );
}

# Method - _get_cpt_procedure
#
# Purpose - gather the outbound nct procedure data to create an array
#
# Parameters - 0 - class id
#
# Returns - the array of strings of outbound nct procedures
sub _get_cpt_procedure {
  my $self  = shift;

  return if ( $self->{ procedure_opts } ne IBEX::OrgOptions::PRINT_PROC_CPT &&
              $self->{ procedure_opts } ne IBEX::OrgOptions::PRINT_PROC_BOTH );

  unless(exists $self->{'cpt_procedures'}) {
    my $proc_obj   = IBEX::Procedures->new({ ibex => $self->{'ibex'}, site => $self->{'site'} });
    my $procedures = $proc_obj->get_procedures();
    my @proc_lines;
    foreach my $myproc ( @{$procedures} ) {
      push @proc_lines, $myproc->get_code->get_display_name();
    }
    $self->{'cpt_procedures'} = \@proc_lines;
  }

  return @{$self->{'cpt_procedures'}};
}

# Method - _get_physician_procedure
#
# Purpose - gather the physician procedure data to create an array
#
# Parameters - 0 - class id
#
# Returns - the array of strings of physician procedures
sub _get_physician_procedure {
  my $self  = shift;

  return if ( $self->{ procedure_opts } ne IBEX::OrgOptions::PRINT_PROC_DOC &&
              $self->{ procedure_opts } ne IBEX::OrgOptions::PRINT_PROC_BOTH );

  unless(exists $self->{'physician_procedures'}) {
    my @nctnum;
    while ( my $res = $self->{'IDB'}->select_rows( SELECT_PROCEDURES_SQL, $self->{ org }->{ nctcs }, 'D', 'I' ) ) {
      push @nctnum, $res->{ num };
    }

    my $emrline = $self->{ emr }->get_active_emr_lines(@nctnum);
    my %pprocedure;
    foreach my $line (@{$emrline}){
      $pprocedure { $line->{ section } } = 1 if $line;
    }

    my @physician_procedures = sort { lc $a cmp lc $b } keys %pprocedure;
    $self->{'physician_procedures'} = \@physician_procedures;
  }

  return @{$self->{'physician_procedures'}};
}

# Method - _get_procedure_lines
#
# Purpose - gather the appropriate data to create an array suitable for processing by test2ps/text2pcl
#
# Parameters - 0 - class id
#
# Returns - the array of strings for processing
sub _get_procedure_lines {
  my $self  = shift;

  return if exists $self->{'procedure_lines'};

  my @proc_lines = ($self->_get_cpt_procedure, $self->_get_physician_procedure);

  @proc_lines = (NO_ENTRIES_TEXT()) unless grep { /\S/ } @proc_lines;
  my @lines = ('', title, IBEX::Print::bold . 'PROCEDURES PERFORMED'. IBEX::Print::norm, @proc_lines);
  $self->{'procedure_lines'} = \@lines;
  $self->add_line(@lines);
}

# Method - _get_results_lines
#
# Purpose - gather the appropriate data to create an array suitable for processing by test2ps/text2pcl
#
# Parameters - 0 - class id
#
# Returns - the array of strings for processing
sub _get_results_lines {
  my $self = shift;

  return if exists $self->{'result_lines'};

  $self->{'result_lines'} = $self->{ emr }->get_active_emr_lines( IBEX::EMR::NCT_RESULTS() );

  unless ( @{$self->{'result_lines'}} ) {
    $self->add_line ( '', title, IBEX::Print::esc . '<PB>RESULTS', NO_ENTRIES_TEXT() );
    return;
  }

  my %part_info;
  for ( @{ $self->{'result_lines'} } ) {

    # gather the text output
    my @lines;
    for my $item ( @{IBEX::EMR::Line->new($_)->data()} ) {
      my $key = substr ( $item->chart_writer(), 0, 1 );
      if ( $key eq 'G' ) {
        @lines = (); # this part will output in a table format
        last;
      }
      if ( $key eq 'D' || $key eq 'U' ) {
        # The entries for results contain the <LF> inserted from HL7 that gets escaped
        # and the unescape leaves the <LF> that still needs to be traslated to newlines
        # Chart entries for 'notes', etc. from charting/greet/ambulance/call-in do not
        # need this additional tranlation
        for my $line ( split /<LF>/, $item->value() ) {
          $line =~ s^<pre>^^g;   # strip the fixed font tags.
          $line =~ s^</pre>^^g;  # they don't appear to work for EMR print anyway
          push @lines, $line;
        }
      }
    }
    if ( @lines ) {
      # a blank line, the title and at least 2 line to display
      push @{ $part_info{$_->{'part'}}{'lines'} }, IBEX::Print::esc . '(f2', @lines, '';
    }
    else {
      # gather the table output
      my $row_type;
      my $row_sel = 0;
      my ( @header, @rows, @bold, @cols );
      for my $item ( @{IBEX::EMR::Line->new($_)->data()} ) {
        my ( $key, $val ) = ($item->chart_writer(), $item->value());
        $val =~ s/^\s*// if $row_type eq 'G2'; # trim left if in a header
        $val =~ s/\s*$// if $row_type ne 'G2' && $self->{'type'} eq 'C'; # trim right for PCL when not a header
        if ( $key eq 'g' ) {
          if ( $row_type eq 'G2' ) { # column header names
            push @header, $val;
          }
          elsif ( $row_type eq 'G1' ) { # abnormal result - make the row bold
            push @{$rows[$row_sel]}, $val;
            $row_type = 'G'; # only do an * in the first column
          }
          elsif ( $row_type eq 'G' ) { # normal result
            push @{$rows[$row_sel]}, $val;
          }
        } elsif ( substr ( $key, 0, 1 ) eq 'G' ) {
          $row_sel++ if $rows[$row_sel];
          $bold[$row_sel] = substr ( $key, 1, 1 )  eq '1' ? 1 : 0;
          $row_type = $key;
        }
      }
      if ( @rows ) {
        push @{ $part_info{$_->{'part'}}{'table'} }, [ \@header, \@rows, \@bold ];
      }
    }
  }

  # Generate the Results sections
  $self->add_line ( '', IBEX::Print::esc . '(f5', IBEX::Print::esc . '<PB>RESULTS' );
  foreach my $part ( sort keys %part_info ) {
    if ( exists $part_info{$part}{'lines'} ) {
      # a blank line, the title and at least 1 line to display
      $self->add_line ('', title, IBEX::Print::esc . '<PB>' . $part, @{ $part_info{$part}{'lines'} } );
    }
    if ( exists $part_info{$part}{'table'} ) {
      $self->add_line ( '', title, IBEX::Print::esc . '<PB>' . $part );
      foreach my $table ( @{ $part_info{$part}{'table'} } ) {
        my ( $header, $rows, $bold ) = @{$table};
        $self->add_table (
          'table_header' => $header,
          'table_rows'   => $rows,
          'table_bold'   => $bold,
        );
      }
    }
  }
}

# Method - _get_test_lines
#
# Purpose - gather the appropriate data to create an array suitable for processing by test2ps/text2pcl
#
# Parameters - 0 - class id
#
# Returns - the array of strings for processing
sub _get_test_lines {
  my $self  = shift;

  return if exists $self->{'test_lines'};

  my @test_lines;
  my $sql = 'SELECT ' . SELECT_TEST_SQL() . ' ORDER BY ord_info.name';
  while ( my $res = $self->{'IDB'}->select_rows( $sql, $self->{'ibex'}, $self->{'site'},
      IBEX::EMR::CANCELED_TYPE_1(), IBEX::EMR::CANCELED_TYPE_2(), $self->{org}->{svccs}, 'N' )
  ) {
    push @test_lines, $res->{'name'};
  }

  @test_lines = (NO_ENTRIES_TEXT()) unless @test_lines;
  my @lines = ('', title, IBEX::Print::bold . 'TESTS PERFORMED'. IBEX::Print::norm, @test_lines);
  $self->{'test_lines'} = \@lines;
  $self->add_line(@lines);
}

# Method - _have_procedures
#
# Purpose - check to see if there is procedures
#
# Parameters - 0 - class id
#
# Returns - Boolean value
sub _have_procedures {
  my $self  = shift;

  return ( $self->_get_cpt_procedure() || $self->_get_physician_procedure() ) ? 1 : 0;
}

# Method - _have_results
#
# Purpose - check to see if there is results
#
# Parameters - 0 - class id
#
# Returns - Boolean value
sub _have_results {
  my $self  = shift;

  return 0 unless $self->{ include_results } eq 'Y';

	my $results_data = $self->{ emr }->get_active_emr_lines( IBEX::EMR::NCT_RESULTS() );
	return @{ $results_data } ? 1 : 0;
}

# Method - _have_tests
#
# Purpose - check to see if there are orders for the patient
#
# Parameters - 0 - class id
#
# Returns - Boolean value
sub _have_tests {
  my $self  = shift;

  my $sql = 
    'SELECT TOP 1 ' . SELECT_TEST_SQL();
  my $tests_data = $self->{'IDB'}->select_row( $sql,
    $self->{'ibex'}, $self->{'site'}, IBEX::EMR::CANCELED_TYPE_1(), IBEX::EMR::CANCELED_TYPE_2(), $self->{org}->{svccs}, 'N' );

  return ( $tests_data->{ name } ) ? 1 : 0;
}

1;
