use strict;

## Package: IBEX::Printout.pm
##
## Purpose: The base package for all printouts
##
## Methods:
##   new
##   add_line
##   add_bold_line
##   add_gray_line (PCL only)
##   add_table
##   create_print
##   set_type
##   _calculate_pcl_total_column_widths - used to generate the total width
##                                        of the table from the PCL columns.
##   _calculate_pcl_column_widths - used to generate PCL column widths.
##   _generate_pcl_row
##   _generate_pcl_table - used to generate the PCL table as output array
##                         lines before a call to text2pcl/text2ps
##   _generate_ps_table - used to generate the ps tables for insertion after
##                        the call to text2ps.
##
## Tests:

package IBEX::Printout;
use IBEX::Print;
use IBEX::PostScript::Grid;
use IBEX::Utils;
use Text::Wrap;

use constant {
  PCL_PRINT_TYPE        => 'C',
  POSTSCRIPT_PRINT_TYPE => 'P',
};

use constant PRINT_TYPES => {
  PCL_PRINT_TYPE()        => 1,
  POSTSCRIPT_PRINT_TYPE() => 1,
};

use constant PCL_CODES => {
  NO_WRAP => IBEX::Print::esc . '<NOWRAP>',
  BOLD_START => IBEX::Print::esc . '<B>',
  BOLD_END => IBEX::Print::esc . '</B>',
};

use constant PCL_TABLE => {
  VERTICAL => '|',
  HORIZONTAL => '-',
  CORNER => '+',
};

#===============================================================================
#
# Method - new
#
# Purpose - creates the IBEX::Printout object
#
# Parameters -
#   0 - class id
#   1 - hash ref to parameters  or 1..n list content form of the hash
#       'site'      => site id,
#       'ibex'      => ibex number,
#       'org'       => reference to org information
#       'drs'       => reference to drs information for the user doing the print
#       'type'      => printout type
#       'title'     => printout title
#       'hospital'  => hospital name
#       'patline'   => patient info line
#       'prepline'  => preparation info line
#       'copyright' => copyright statement (PCL only)
#       'bc_sel'    => bar bode output selection (PS only)
#       'settings'  => options for text2ps/text2pcl
#
# Returns - a reference to the IBEX::Printout object
#
#===============================================================================

sub new {
  my $class = shift;
  my $self = ( ref $_[0] eq ref {} ) ? $_[0] : { @_ };
  bless $self, $class;
  
  # provide default values for text2pcl and pcl table creation
  $self->{'settings'}->{'left_margin'} = 4 unless exists $self->{'settings'}->{'left_margin'};
  $self->{'settings'}->{'right_margin'} = 0 unless exists $self->{'settings'}->{'right_margin'};

  $self->{'ps_input'} = [];
  $self->{'pcl_input'} = [];
  $self->{'ps_table_id'} = 0;
  
  die "'site' not specified" unless $self->{'site'};
  die "Invalid printout type '$self->{'type'}'" unless exists PRINT_TYPES()->{$self->{'type'}};

  return $self;
}

#===============================================================================
#
# Method - add_line
#
# Purpose -
#   add a paragraph of text for text2ps or text2pcl processing
#   process the call to text2ps/text2pcl that generates the output
#   inserts the PS tables into the output.
#
# Parameters - 0 - class id
#              1 - one or more paragrqaph of text to be wrapped on conversion
#
# Returns - n/a
#
#===============================================================================
sub add_line {
  my $self = shift;

  for ( @_ ) {
    my $line = $_;
    push @{$self->{'pcl_input'}}, $line;
    $line =~ s/\e<PB>/<PB>/g;
    push @{$self->{'ps_input'}}, $line;
  }
}

#===============================================================================
#
# Method - add_bold_line
#
# Purpose -
#   add a paragraph of text for text2ps or text2pcl processing
#   process the call to text2ps/text2pcl that generates the output
#   inserts the PS tables into the output.
#
# Parameters - 0 - class id
#              1 - one or more bolded paragrqaph of text to be wrapped on conversion
#
# Returns - n/a
#
#===============================================================================
sub add_bold_line {
  my $self = shift;

  for ( @_ ) {
    my $content = "<PB>$_";
    push @{$self->{'pcl_input'}}, IBEX::Print::esc . $content;
    push @{$self->{'ps_input'}}, $content;
  }
}

#===============================================================================
#
# Method - add_gray_line
#
# Purpose -
#   add a paragraph of text with a gray background for text2ps or text2pcl processing
#   process the call to text2ps/text2pcl that generates the output
#   inserts the PS tables into the output.
#
# Parameters - 0 - class id
#              1 - indent (dots)
#              2 - number of char positions to be gray
#              3.. - one or more paragrqaph of text to be wrapped on conversion
#
# Returns - n/a
#
#===============================================================================
sub add_gray_line {
  my $self   = shift;
  my $indent = shift;
  my $chars  = shift;

  push @{$self->{'pcl_input'}}, IBEX::Print::esc . '(g' . scalar @_ . '-' . $indent . '-' . ( $chars * 29.855 ), @_;
}

#===============================================================================
#
# Method - add_table
#
# Purpose -
#   build the data for text2ps or text2pcl
#   process the call to text2ps/text2pcl that generates the output
#   inserts the PS tables into the output.
#
# Parameters - 0 - class id
#   0 - class id
#   1 - hash ref to parameters  or 1..n list content form of the hash
#       'table_title'  => table title
#       'table_header' => array ref to the list of column headers
#       'table_rows'   => array ref to the list
#
# If the output type is PS, the output needs to be fixed font
#
# Returns - N/A
#
#===============================================================================
sub add_table {
  my $self = shift;

  my $table = ( ref $_[0] eq ref {} ) ? $_[0] : { @_ };

  die "no table data for '" . $table->{'table_title'} . "'" unless $table->{'table_rows'} && @{$table->{'table_rows'}};

  foreach my $key (keys %{$table}) {
    $self->{'ps_' . $key} = $table->{$key};

    # Need to create a copy so that references do not step on each other
    $self->{'pcl_' . $key} = IBEX::Utils::copy_struct( $table->{$key} );
    
  }

  $self->{'ps_table_bold'} = [] unless defined $self->{'ps_table_bold'};
  $self->{'pcl_table_bold'} = [] unless defined $self->{'pcl_table_bold'};

  $self->_generate_ps_table( 'table-'.$self->{'ps_table_id'}++ );
  $self->_generate_pcl_table();
}

#===============================================================================
#
# Method - create_print
#
# Purpose -
#   perform the text2ps or text2pcl
#   inserts the PS tables into the output.
#
# Parameters -
#   0 - class id
#   1 - hash ref to parameters  or 1..n list content form of the hash
#       'patline'   => patient info line
#       'prepline'  => preparation info line
#       'copyright' => copyright statement (PCL only)
#       'hospital'  => hospital name
#       'title'     => printout title
#       'org'       => hash reference to database info
#       'pat'       => hash reference to database info
#       'bc_sel'    => bar bode output selection (PS only)
#
# Returns - an array of text lines suitable for input to text2ps or text2pcl
#
#===============================================================================
sub create_print {
  my $self = shift;

  my $table = ( ref $_[0] eq ref {} ) ? $_[0] : { @_ };
  @{$self}{keys %{$table}} = values %{$table};
  unless ($self->{'ps_input'} || $self->{'pcl_input'}) {
    die "No 'input' for '$self->{'hospital'}' printout of '$self->{'title'}'";
  }

  my @output;
  if ( $self->{'type'} ne POSTSCRIPT_PRINT_TYPE ) {
    return IBEX::Print::text2pcl(
      $self->{'pcl_input'}, $self->{'patline'}, $self->{'prepline'}, $self->{'copyright'},
      $self->{'hospital'} || $self->{'org'}->{'name'}, $self->{'title'}, $self->{'settings'}
    );

  } else {
    $self->{'bc_sel'} = 2 unless exists $self->{'bc_sel'}; # only supply default when a value is not supplied
    for my $ps_info (IBEX::Print::text2ps(
      $self->{'ps_input'}, $self->{'patline'}, $self->{'prepline'},
      $self->{'hospital'}, $self->{'title'}, $self->{'org'}, $self->{'pat'}, $self->{'bc_sel'}
    )) {
      next unless $ps_info; ##it's possible we don't have patient information
      for my $ps_line ( split ( /\n/, $ps_info ) ) {
        push @{$self->{'ps_output'}}, $ps_line;
      }
    }
    my $last_font_set;
    my $y_position;
    for my $line ( @{$self->{'ps_output'}} ) {
      $y_position = $1 if $line =~ /^% before show (\d+)/;

      $last_font_set = $line if substr $line, 0, 1 eq '/';
      if ( $line =~ /^\(\033\*table\-(\d+)\-(\d+)\) show/ ) {
        my $table_id = $1;
        my $line_no  = $2;

        my $table_info = $self->{'table-'.$table_id}->[$line_no];
        $table_info->[1] = ''; # use the current row position from the line tag

        # determine correct column count for the display to allow for column spans ('merge' of cells)
        my $row_cols = 0;
        for my $sel ( @{$table_info} ) {
          $row_cols++ if $sel eq '%internal grid lines';
        }

        # adjust the move for the box
        my $box_top = $y_position - 2;
        $table_info->[3] = "40 $box_top moveto"; # adjust for top left corner of box
                                                 # the box is drawn using relative positions
        if ( $line_no > 0 ) {
          $table_info->[5] = '0 12 rlineto';     # proper left/right borders after row 1
          $table_info->[7] = '0 -12 rlineto';
        }

        if ( $row_cols == 0 ) {

          if ( $table_info->[11] =~ /^([^ ]*) / ) { # get the first numeric value
            $table_info->[11] = "$1 $y_position moveto"; # proper position for the text
          }
          if ( $table_info->[13] =~ /^([^ ]*) / ) { # get the first numeric value
            $table_info->[13] = "$1 $y_position moveto"; # proper position of an empty text position to avoid errors
          }
        } else {
          #  adjust the '|' cell separators coordinates
          for ( 1 .. $row_cols ) {
            my $sep_sel  = 8 + ( 3 * $_ );
            # location of the '|' at the end of the cell
            if ( $table_info->[$sep_sel] =~ /^([^ ]*) / ) { # get the first numeric value
              $table_info->[$sep_sel] = "$1 $box_top moveto"; # proper position of the horizontal cell separators
              $table_info->[$sep_sel+1] ='  0 12 rlineto  stroke' if $line_no > 0;
            }
          }
        }

        #  adjust the text output coordinates
        my $text_start = @{$table_info} - ( ( 2 * $row_cols ) + 2 );
        for ( 0 .. $row_cols ) {
          # location of the text output in the cell
          my $text_sel = $text_start + ( 2 * ( $_ ) );
          if ( $table_info->[$text_sel] =~ /^([^ ]*) / ) { # get the first numeric value
            $table_info->[$text_sel] = "$1 $y_position moveto"; # proper position of the horizontal cell separators
          }
        }
        push @{$self->{'output'}}, @{ $table_info };

        # If this is the last row of the table, reset to the font set before the table
        # which is the font assigned for the text associated with the table tag
        push @{$self->{'output'}}, $last_font_set if $last_font_set;

      } else {
        # not a table row line

        push @{$self->{'output'}}, $line;
      }
    }
  }
  return ( join "\n", @{$self->{'output'}} );
}

#===============================================================================
#
# Method - set_type
#
# Purpose -
#   Change the output type (PS or PCL) for the printout
#
# Parameters -
#   0 - class id
#   1 - New output type (must exist in PRINT_TYPES constant)
#
# Returns - N/A
#
#===============================================================================
sub set_type {
  my ($self, $new_type) = @_;

  if (exists PRINT_TYPES()->{$new_type}) {
    $self->{'type'} = $new_type;
  }

  return;
}

#===============================================================================
#
# Method - _calculate_pcl_total_column_widths
#
# Purpose - Calculate total width of table based on PCL column widths.
#
# Parameters -
#  0 - self
#  1 - table analysis
#
# Returns - Total column widths for use with checking if columns fit within
#           allowed PCL width.
#
#===============================================================================
sub _calculate_pcl_total_column_widths {
  my $self = shift;
  my $table_analysis = shift;
  my $total = 0;
  for (@{$table_analysis}) {
    $total += $_->{'max_column_width'} + 1; # Add 1 for '|'
  }
  return $total;
}

#===============================================================================
#
# Method - _calculate_pcl_column_widths
#
# Purpose - Calculate column widths for PCL table.
#
# Parameters -
#  0 - self
#  1 - PCL width
#
# Returns - an array of column widths for use with generating columns.
#
#===============================================================================
sub _calculate_pcl_column_widths {
  my $self = shift;

  my @table_analysis;

  my $max_columns = scalar @{$self->{'pcl_table_header'}};
  # Get header and column max widths and spans.
  # Span defined: longest word width, used in the event of header wrapping.
  for my $col (0 .. @{$self->{'pcl_table_header'}} - 1) {

    # Trim extraneous spaces.
    $self->{'pcl_table_header'}->[$col] =~ s/\s+$//;
    my $header_str = $self->{'pcl_table_header'}->[$col];

    # Set max header width and max column width to the full length of the header text.
    # This ensures we start with the widest (non-wrapped) width.
    $table_analysis[$col]->{'max_column_width'} = length($header_str);

    # Determine the length of the largest word in the header in case it needs to be wrapped later.
    $table_analysis[$col]->{'max_header_span'} = (sort { $b <=> $a } map { length } split /\s+/, $header_str)[0];

    for my $row (@{$self->{'pcl_table_rows'}}) {
      # If the cell text is longer than the current max column width, use the cell text width instead.
      if ( @{$row} > 1 ) {
        if (length($row->[$col]) > $table_analysis[$col]->{'max_column_width'}) {
          $table_analysis[$col]->{'max_column_width'} = length($row->[$col]);
        }
      }
      # Check for more columns than in any previous row
      $max_columns = scalar @{$row} if @{$row} > $max_columns;
    }
  }
  
  # adjust the header and all rows to be the max columns (except spanned rows)
  while ( @{$self->{'pcl_table_header'}} < $max_columns ) {
    push @{$self->{'pcl_table_header'}}, '';
  }
  for my $row (@{$self->{'pcl_table_rows'}}) {
    next if @{$row} == 1;
    while ( @{$row} < $max_columns ) {
      push @{$row}, '';
    }
  }

  # Get the total column widths.
  # Note that this needs to be recalculated any time the column widths are adjusted.
  my $total_col_width = $self->_calculate_pcl_total_column_widths(\@table_analysis);

  # $adjustment_needed keeps track of whether a column width adjustment was needed.
  my $adjustment_needed = 0;
  
  # $adjustment_made keeps track of whether a column width adjustment was made.
  # Initialize to 1 to enter the while loop, then switch it off.
  my $adjustment_made = 1;
  
  # If the total column width is larger than the table and an adjustment has been made,
  # continue shorting each column until it is no longer wider than the total table width.
  while ($total_col_width > $self->{'pcl_wrap'} && $adjustment_made) {
    
    # Setting this flag to 1 because columns need to be adjusted.
    $adjustment_needed = 1;
    
    # To prevent an infinite loop, $adjustment_made needs to be set to 0 here.
    # If an adjustment is to be made to any of the columns in the next loop,
    # we need to set this back to 1 to track the fact that an adustment was made.
    $adjustment_made = 0;
    
    # Adjust each column as needed by the ratio of the PCL wrap to the total column width.
    # The ratio will always start as less than 1 here.
    my $ratio = $self->{'pcl_wrap'} / $total_col_width;
    for my $col (@table_analysis) {
      if ($col->{'max_column_width'} > $col->{'max_header_span'}) {
        
        # Need to signal that an adjustment is being made to a column so the
        # parent while loop will repeat if needed.
        $adjustment_made = 1;
        
        # Because the column needs to be resized if the total column width is wider than allowed,
        # it will be multiplied by the ratio (which will be less than 1 here) to shorten it.
        $col->{'max_column_width'} *= $ratio;
        
        # Column width needs to be expressed in clean integers, not fractionals.
        $col->{'max_column_width'} = int($col->{'max_column_width'});
        
        # If the max header span is larger than the column, the column should be set to it instead.
        # This is done to ensure the column doesn't wrap before it reaches the largest word in the header.
        $col->{'max_column_width'} = $col->{'max_header_span'}
          if $col->{'max_column_width'} < $col->{'max_header_span'};
      }
    }

    # Recalculate the total column widths in case they've changed.
    $total_col_width = $self->_calculate_pcl_total_column_widths(\@table_analysis);
  }

  # If an adjustment wasn't made to the columns, it's because the column width has hit the header span width.
  # In this case we need to force the largest column smaller until all columns fit in the table.
  unless ($adjustment_made) {
    my $diff = abs($total_col_width - $self->{'pcl_wrap'});
    while ($diff) {
      # Always take from the largest column.
      my $row_ref = (sort { $b->{'max_column_width'} <=> $a->{'max_column_width'} } @table_analysis)[0];
      $row_ref->{'max_column_width'}--;
      $diff--;
    }

    # Recalculate the total column widths in case they've changed.
    $total_col_width = $self->_calculate_pcl_total_column_widths(\@table_analysis);
  }

  # Add back any extra only if an adjustment was needed and the total column width is smaller than the PCL wrap.
  if ($total_col_width < $self->{'pcl_wrap'}) {
    my $diff = $self->{'pcl_wrap'} - $total_col_width;
    while ($diff) {
      # Always add to the smallest column.
      my $row_ref = (sort { $a->{'max_column_width'} <=> $b->{'max_column_width'} } @table_analysis)[0];
      $row_ref->{'max_column_width'}++;
      $diff--;
    }

    # Recalculate the total column widths in case they've changed.
    $total_col_width = $self->_calculate_pcl_total_column_widths(\@table_analysis);
  }
  return map { $_->{'max_column_width'} } @table_analysis;
}

#===============================================================================
#
# Method - _generate_pcl_row
#
# Purpose - wrap the cells from the single row into multiple rows.
#
# Parameters -
#  0 - self
#  1 - row format used in the printf
#  2 - ref to array of row data
#  3 - table width
#  4 - ref to array of column widths
#
# Returns - an array of text lines suitable for input to text2ps or text2pcl
#
#===============================================================================
sub _generate_pcl_row {
  my $self = shift;
  my $row_bold = shift;
  my $row = shift;
  my $col_widths = shift;

  my @wrapped_row;
  my $row_height = 1;

  my @pcl;

  # A row has either multiple columns or a single spanned column.
  # If the row has multiple columns, it should be formatted with the respective column width.
  # If the row is spanned, it should flow across the table as a single cell.
  if (@{$row} > 1) {
    # Build a multidimensional array to remap the data structure.
    # Wrap the lines in each cell if the content is wider than the column width.
    # Cell heights should be equal to the row height so adjust accordingly.
    for my $col (0 .. @{$row} - 1) {
      $Text::Wrap::columns = $col_widths->[$col] + 1; # Add 1 for '|'
      # Move the words into an array.
      my @words = split /\s+/, $row->[$col];
      # Wrap the words into a new array.
      my @wrapped_cell = map { sprintf('%-' . $col_widths->[$col] . 's', $_) } split /\n/, wrap('', '', @words);
      # Increase row height if cell is taller.
      $row_height = @wrapped_cell if @wrapped_cell > $row_height;
      $wrapped_row[$col] = \@wrapped_cell;
    }

    # Now that the data structure is wrapped properly, the PCL lines need to be generated.
    # Unspool the data structure into a PCL line and push it to the final PCL array.
    for my $line (0 .. $row_height - 1) {
      my $pcl_line;
      $pcl_line .= PCL_CODES->{BOLD_START} if $row_bold;
      $pcl_line .= PCL_CODES->{NO_WRAP} . PCL_TABLE->{VERTICAL};
      for my $col (0 .. @{$row} - 1) {
        $pcl_line .= sprintf('%-' . $col_widths->[$col] . 's', $wrapped_row[$col][$line]);
        $pcl_line .= PCL_TABLE->{VERTICAL};
      }
      $pcl_line .= PCL_CODES->{BOLD_END} if $row_bold;

      push @pcl, $pcl_line;
    }
  } else {
    # If the row has a single spanned column, it should take the whole table space. Wrap the cell if needed.
    $Text::Wrap::columns = $self->{'pcl_wrap'};
    my @words = split /\s+/, $row->[0];
    my @wrapped_cell = map { sprintf('%-' . ($self->{'pcl_wrap'} - 1) . 's', $_) } split /\n/, wrap('', '', @words);
    push @pcl, map { PCL_CODES->{NO_WRAP} . PCL_TABLE->{VERTICAL} . $_ . PCL_TABLE->{VERTICAL} } @wrapped_cell;
  }

  return @pcl;
}

#===============================================================================
#
# Method - _generate_pcl_table
#
# Purpose - creates the IBEX::Printouts::Procedures object
#
# Parameters - 0 - class id
#
# If the output type is PS, the output needs to be fixed font
#
# Don't include length of rows with a single column, they span all columns
#
# Returns - an array of text lines suitable for input to text2ps or text2pcl
#
#===============================================================================
sub _generate_pcl_table {
  my $self = shift;

  $self->{'pcl_wrap'} = IBEX::Print::pcl_wrap - 1;
  $self->{'pcl_wrap'} -= $self->{'settings'}->{'left_margin'} + $self->{'settings'}->{'right_margin'};
  my @col_widths = $self->_calculate_pcl_column_widths();
  my $hline = PCL_CODES->{NO_WRAP} .
    PCL_TABLE->{CORNER} . (PCL_TABLE->{HORIZONTAL} x ($self->{'pcl_wrap'} - 1)) . PCL_TABLE->{CORNER};

  # Add table header
  push @{$self->{'pcl_input'}}, $hline;
  push @{$self->{'pcl_input'}}, $self->_generate_pcl_row(
    0, # not bold
    $self->{'pcl_table_header'},
    \@col_widths
  );
  push @{$self->{'pcl_input'}}, $hline;

  # Add data rows
  my $gray = 0;
  for my $pcl_table_row (@{$self->{'pcl_table_rows'}}) {
    my $row_bold = shift @{$self->{'pcl_table_bold'}};
    my @pcl_row = $self->_generate_pcl_row(
      $row_bold,
      $pcl_table_row,
      \@col_widths
    );
    if ($gray) {
      # Indent 16 dots, gray width to fill between table borders, array with row content
      $self->add_gray_line(16, ($self->{'pcl_wrap'}), @pcl_row);
      $gray = 0;
    } else {
      push @{$self->{'pcl_input'}}, @pcl_row;
      $gray = 1;
    }
  }

  # Add closing hline separator
  push @{$self->{'pcl_input'}}, $hline;
}

#===============================================================================
#
# Method - _generate_ps_table
#
# Purpose - creates the IBEX::Printouts::Procedures object
#
# Parameters - 0 - class id
#              1 - table title
#              2 - array ref to the list of column headers
#              3..n - list of array refs that contain column data
#
# If the output type is PS, the output needs to be fixed font
#
# Returns - an array of text lines suitable for input to text2ps or text2pcl
#
#===============================================================================
sub _generate_ps_table {
  my $self = shift;
  my $table_id = shift;

  my $table = IBEX::PostScript::Grid->new(
    vertical   => 0, # The table will be fit into the printout and the verticals will be adjusted
    horizontal => 42,
    fontsize   => 8
  );

  # Generate table column 'table_header' info if it is specified
  #
  # create the input for text2ps with the tags that will be used for inserting the actual PostScript table
  # and add the rows cell data into PostScript::Grid  object for creating the output
  my $row = 0;
  my @header;
  push @header, '<PB>' . $self->{'ps_table_title'}, ' ' if $self->{'ps_table_title'};
  if ( $self->{'ps_table_header'} ) {
    $self->{'ps_max_columns'} = @{$self->{'ps_table_header'}} - 1;

    # adding the row once will match the output to the row tags automatically
    $table->add_row( $self->{'ps_table_header'}, 1 ) ;
  } else {
    foreach ( @{$self->{'ps_table_rows'}} ) {
      my $row_cols = @{$self->{'ps_table_rows'}} - 1;
      $self->{'ps_max_columns'} = $row_cols if $row_cols > $self->{'ps_max_columns'};
    }
  }
  # Generate the table columns for 'table_rows' info
  #
  # create the input for text2ps with the tags that will be used for inserting the actual PostScript table
  # and add the rows cell data into PostScript::Grid  object for creating the output
  #
  # the row and the immediately the header are marked with a 'fixed' tag to avoid splitting info at page breaks.
  push @{ $self->{'ps_input'} }, ' ';

  for my $row_sel ( @{$self->{'ps_table_rows'}} ) {
    my $bold = shift @{$self->{'ps_table_bold'}};

    # if the column values supplied are less than the total columns,
    # start the span on the last col with data
    my $start_merge = 0;
    my $end_merge = 0;
    if ( @{$row_sel} - 1 < $self->{'ps_max_columns'} ) {
      for ( 0 .. $self->{'ps_max_columns'} ) {
        $start_merge = $_ if $row_sel->[$_];
      }
      $end_merge = $self->{'ps_max_columns'};
    }
    $start_merge++;
    # adding the row once will match the output to the row tags automatically
    my $current_row = $table->add_row( $row_sel, $bold );

    if ( $end_merge ) {
      $table->merge_cells( $start_merge, $end_merge, $current_row );
    }
  }

  # group the array elements for the individual table rows to be inserted in the
  # actual PostScript output for the matching 'table_id'
  #
  # Every group of array entries for a table row starts with a /<fontname>
  # Starting with -1 allows all info before the array items to be skipped
  my $group = -1;
  my @row_size;
  while ( $table->render_next( 1 ) ) {
    for my $line ( split /\n/, $table->get_row() ) {
      $group++ if substr ( $line, 0, 1 ) eq '/';
      next if $group == -1;
      push @{ $self->{$table_id}->[$group] }, split /\n/, $line;
    }
    $row_size[$table->{'current_row'}-1]++;
  }
  
  push @{ $self->{'ps_input'} }, @header if @header;
  foreach my $i ( 0 .. $#row_size ) {
    foreach my $size (1 .. $row_size[$i]) {
      push @{ $self->{'ps_input'} }, IBEX::Print::esc . "*$table_id-" . $row++;
    }     
  }
    
}

1;
