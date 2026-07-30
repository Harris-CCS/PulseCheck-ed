use strict;

## Package: IBEX::MakeTableMarkup
##
## Purpose: PulseCheck class to make chart markup for printing a
##          IBEX::PostScript::Grid in the medical record
##
## Methods: new
##          add_header_row
##          add_non_table_text
##          add_raw
##          add_row
##          get_chart_string
##          get_count
##          _text_with_label
##
## Tests: IBEX_MakeTableMarkup.t
package IBEX::MakeTableMarkup;

use IBEX::Escape;

# Markup field prefix
use constant FLD_PREFIX => '^';

# Markup constants
use constant {
  NEW_ROW           => FLD_PREFIX . 'G',
  NEW_CELL          => FLD_PREFIX . 'g',
  NEW_FLAT_NORMAL   => FLD_PREFIX . 'D',
  NEW_FLAT_ABNORMAL => FLD_PREFIX . 'U',
  FLD_SEP           => '=',
  CELL_SEP          => '&',
  HEADER_ID         => '2',
  FLAT_NEWLINE      => '<LF>',
  KEEP_ROW_COLOR    => 'KC',
  BOLD_FONT         => 'B',
};

# Column span markup
use constant COLUMN_SPAN => NEW_CELL . 'cs';

# Simple constructor
sub new {
  my $self = bless({}, $_[0]);

  $self->{'row_header'} = [];
  $self->{'rows'}       = [];
  $self->{'non_table'}  = [];

  return $self;
}

## Method: add_header_row
##
## Purpose: Adds header row to grid. Doesn't matter what order this method is
##          called. This is a bit poorly named. It should have been
##          set_header_row() to indicate that there's only one header per table
##
## Parameters: 0 - Array reference of hash references containing header column
##                 names/data
##                 { value => <data to display>, col_span => <number> }
##
## Returns: Current count of rows
sub add_header_row {
  my $self = shift;
  my ($rdata) = @_;

  $self->{'row_header'} = $rdata;
  $self->{'has_header'} = 1;

  # Header row needs to be first
  unshift(@{ $self->{'rows'} }, [ $rdata, HEADER_ID, undef ]);

  return scalar(@{ $self->{'rows'} });
}

## Method: add_non_table_text
##
## Purpose: Add non-table text to print after the table does. This can be
##          called more than once. Order matters.
##
## Parameters: 0 - String of text
##
## Returns: Current count of non-table text rows
sub add_non_table_text {
  my $self = shift;
  my $text = shift;

  $text = IBEX::Escape::chart_escape ( $text );
  push(@{ $self->{'non_table'} }, $text);

  return scalar(@{ $self->{'non_table'} });
}

## Method: add_raw
##
## Purpose: Sometimes it is necessary to add raw chart markup in the middle of
##          table data (example: ^M). This routine does that. Order matters.
##
## Parameters: 0 - String of text (should be normal chart markup without pre
##                 or post '&')
##
## Returns: Current count of table rows
sub add_raw {
  my $self = shift;
  my $data = shift;

  return $self->add_row([$data], undef, 1);
}

## Method: add_row
##
## Purpose: Adds rows to the grid. Order this method is called matters.
##          Order of the rows in the table rely upon it.
##
## Parameters: 0 - String of text (should be normal chart markup without pre
##                 or post '&')
##             1 - Abnormal flag
##             2 - Raw data
##
## Returns: Current count of table rows
sub add_row {
  my $self = shift;
  my ($rdata, $abnormal, $raw) = @_;
  
  push(@{ $self->{'rows'} }, [ $rdata, $abnormal ? 1 : '', $raw ]);

  return $self->get_count();
}

## Method: get_chart_string
##
## Purpose: Render the output into chart entry markup
##
## Parameters: None
##
## Returns: String of chart markup used to display table
sub get_chart_string {
  my $self = shift;

  my $string;
  my $count = 0;

  foreach my $arow (@{ $self->{'rows'} }) {
    if ($arow->[2]) {    #raw chart markup (handle ^M for results)
      $string .= $arow->[0]->[0] . CELL_SEP;
    } else {
      my $skip_this_header = ($self->{'has_header'} && $count == 0) ? 1 : 0;
      $string .= NEW_ROW . $arow->[1] . FLD_SEP . CELL_SEP;    #row start markup

      for (my $acell = 0; $acell < @{ $arow->[0] }; $acell++) {
        my $display_value;
        if (exists $arow->[0]->[$acell]->{'query'} && $arow->[0]->[$acell]->{'query'}) {
          $display_value = " - $arow->[0]->[$acell]->{'value'}";
        } else {
          $display_value = $arow->[0]->[$acell]->{'value'};
        }
        $display_value = IBEX::Escape::chart_escape ( $display_value );
        
        if (exists $arow->[0]->[$acell]->{'col_span'} && $arow->[0]->[$acell]->{'col_span'} =~ /\d+/) {
          if (exists $arow->[0]->[$acell]->{'bold'} &&
              $arow->[0]->[$acell]->{'bold'} &&
              exists $arow->[0]->[$acell]->{'keep_row_color'} &&
              $arow->[0]->[$acell]->{'keep_row_color'}) {
            $string .= COLUMN_SPAN . $arow->[0]->[$acell]->{'col_span'} . KEEP_ROW_COLOR . BOLD_FONT . FLD_SEP . $display_value . CELL_SEP;
          } elsif (exists $arow->[0]->[$acell]->{'bold'} && $arow->[0]->[$acell]->{'bold'}) {
            $string .= COLUMN_SPAN . $arow->[0]->[$acell]->{'col_span'} . BOLD_FONT . FLD_SEP . $display_value . CELL_SEP;
          } elsif (exists $arow->[0]->[$acell]->{'keep_row_color'} && $arow->[0]->[$acell]->{'keep_row_color'}) {
            $string .= COLUMN_SPAN . $arow->[0]->[$acell]->{'col_span'} . KEEP_ROW_COLOR . FLD_SEP . $display_value . CELL_SEP;
          } else {
            $string .= COLUMN_SPAN . $arow->[0]->[$acell]->{'col_span'} . FLD_SEP . $display_value . CELL_SEP;
          }
        } else {
          if (exists $arow->[0]->[$acell]->{'bold'} &&
              $arow->[0]->[$acell]->{'bold'} &&
              exists $arow->[0]->[$acell]->{'keep_row_color'} &&
              $arow->[0]->[$acell]->{'keep_row_color'}) {
            $string .= NEW_CELL . KEEP_ROW_COLOR . BOLD_FONT . FLD_SEP . $display_value . CELL_SEP;    #table data
          } elsif (exists $arow->[0]->[$acell]->{'bold'} && $arow->[0]->[$acell]->{'bold'}) {
            $string .= NEW_CELL . BOLD_FONT . FLD_SEP . $display_value . CELL_SEP;                     #table data
          } elsif (exists $arow->[0]->[$acell]->{'keep_row_color'} && $arow->[0]->[$acell]->{'keep_row_color'}) {
            $string .= NEW_CELL . KEEP_ROW_COLOR . FLD_SEP . $display_value . CELL_SEP;                #table data
          } else {
            $string .= NEW_CELL . FLD_SEP . $display_value . CELL_SEP;                                 #table data
          }
        }
      }

      # Text data, skip the first printing of the header for text data.
      # The header information is a label on each value for text.
      if (!$skip_this_header) {
        my $prefix = '';
        my $flat   = NEW_FLAT_NORMAL;

        if ($arow->[1]) {
          $flat   = NEW_FLAT_ABNORMAL;
          $prefix = '*';
        }

        my $cell_count = 0;
        $string .= $flat . FLD_SEP . FLAT_NEWLINE . $prefix .
        IBEX::Escape::chart_escape ( join(', ', map { $self->_text_with_label($_, $cell_count++) } @{ $arow->[0] }) ) .
        CELL_SEP;
      }

      $count++;
    }
  }

  # Close table
  $string .= NEW_ROW . FLD_SEP;

  # Add non-table elements after close of table
  $string .= CELL_SEP .
             join(CELL_SEP, map { NEW_FLAT_NORMAL . FLD_SEP . $_ } @{ $self->{'non_table'} });

  return $string;
}

## Method: get_count
##
## Purpose: Get a count of rows in the grid
##
## Parameters: None
##
## Returns: The number of rows in the grid
sub get_count {
  my $self = shift;

  return scalar(@{ $self->{'rows'} });
}

## Method: _text_with_label
##
## Purpose: Add a label to text
##
## Parameters: 0 - Text string
##             1 - Cell position
##
## Returns: String of text with a label
sub _text_with_label {
  my $self          = shift;
  my $text          = shift;
  my $cell_position = shift;

  my $output_text = $text->{'value'};
  ## When doing the queries for orders don't add a header to the line.
  if ($self->{'has_header'} && !exists $text->{'query'}) {
    $output_text = $self->{'row_header'}->[$cell_position]->{'value'} . ': ' . $output_text;
  }

  if (exists $text->{'query'}) {
    $output_text = " - $output_text";
  }

  return $output_text;
}

1;
