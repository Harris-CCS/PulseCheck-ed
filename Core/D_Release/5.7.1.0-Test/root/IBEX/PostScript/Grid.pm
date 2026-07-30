no strict;
use strict qw(vars subs);

## Package:
##   IBEX::PostScript::Grid
##
## Purpose:
##   Work with PostScript grids/tables
##
## Methode:
##   new
##   add_row
##   char_length
##   get_row
##   get_vertical
##   merge_cells
##   render_next
##   reset
##   rowcount
##   set_vertical
##   table_width (in case another table need to be to the right of the current table)
##   _adjust_table_widths
##   _ps_row
##   _render
##   _swap_values
##
## Tests:
##   IBEX_PostScript_Grid.t
##
package IBEX::PostScript::Grid;

use IBEX::PostScript;

use constant {
  LINE_BASE      => .5,
  LINE_FONT_BASE => 10,
};

use constant TOP_HLINE    => 0;
use constant BOTTOM_HLINE => 1;
use constant BOTH_HLINE   => 2;
use constant NO_HLINE     => 3;

# The dot-pitch width of output on the paper type
# based on profile/lanscape orientation 
use constant PAPER_WIDTH => {
  'letter'      => [ 612, 792 ],
  'us letter'   => [ 612, 792 ],
  'executive'   => [ 522, 756 ],
  'legal'       => [ 612, 1008 ],
  '11x17'       => [ 792, 1224 ],
  'tabloid'     => [ 792, 1224 ],
  'tabloid2'    => [ 842, 1274 ],
  'a4'          => [ 595, 842 ],
  'a3'          => [ 842, 1191 ],
  'b4'          => [ 729, 1032 ],
  'jis b4'      => [ 729, 1032 ],
  'b5'          => [ 516, 729 ],
  'jis b5'      => [ 516, 729 ],
  'comm10'      => [ 297, 684 ],
  'env comm10'  => [ 297, 684 ],
  'monarch'     => [ 279, 540 ],
  'env monarch' => [ 279, 540 ],
  'dl'          => [ 312, 624 ],
  'env dl'      => [ 312, 624 ],
  'c5'          => [ 459, 649 ],
  'env c5'      => [ 459, 649 ],
  'envb5'       => [ 499, 708 ],
  'env iso b5'  => [ 499, 708 ],
};

# proportional size for charcters used to determine text fit in the cells
# based on the number of characterss that fit in a 500 dot-pitch width line
# based on the font of Arial size 10
use constant EMS_RATIO => (3.528 * 2);
use constant BASE_WEIGHT => 1.0;
use constant BORDER_PADDING => 5;

use constant FIXED_WEIGHT => 0.825 * EMS_RATIO();

# Variable Fone weights based on Arial fonttype
use constant VF_WEIGHT => {
  'ijl\'`'                => 0.300 * EMS_RATIO(),
  ' ![]I.,:;'             => 0.380 * EMS_RATIO(),
  '1ft/\\'                => 0.400 * EMS_RATIO(),
  'r(){}'                 => 0.475 * EMS_RATIO(),
  '"'                     => 0.500 * EMS_RATIO(),
  '*'                     => 0.550 * EMS_RATIO(),
  'cksvxyJ'               => 0.700 * EMS_RATIO(),
  'z'                     => 0.725 * EMS_RATIO(),
  'nopquL#$'              => 0.775 * EMS_RATIO(),
  'abdegh?'               => 0.800 * EMS_RATIO(),
  '^~<>-+=_'              => 0.825 * EMS_RATIO(),
  '023456789FTZ'          => 0.875 * EMS_RATIO(),
  'ABEKPSVXY'             => 0.950 * EMS_RATIO(),
  'CD'                    => 1.000 * EMS_RATIO(),
  'wRU'                   => 1.025 * EMS_RATIO(),
  'OQ'                    => 1.100 * EMS_RATIO(),
  'HN'                    => 1.030 * EMS_RATIO(),
  'GQ'                    => 1.140 * EMS_RATIO(),
  'mM'                    => 1.175 * EMS_RATIO(),
  '%'                     => 1.250 * EMS_RATIO(),
  'W'                     => 1.325 * EMS_RATIO(),
  '@'                     => 1.425 * EMS_RATIO(),

  # items I can't check yet
  '|'                     => 0.600 * EMS_RATIO(),
  '^'                     => 0.600 * EMS_RATIO(),
  '&'                     => 1.000 * EMS_RATIO(),
};

## Method: new
##
## Purpose: Create a new IBEX::PostScript::Grid object
##
## Parameters: Settings hash:
##   left_margin  = horizontal PS cooridnate offset for the left side margin of the page (supercedes horizontal)
##   right_margin = horizontal PS cooridnate offset for the right side margin of the page (supercedes horizontal)
##   horizontal   = horizontal PS cooridnate for the margin on both sides of the page 
##   vertical = PS cooridnates for vertical starting point (does not start at the top)
##   colwidths = Reference to an array of fixed width column lengths (number of characters)
##   landscape = true/false. Print in landscape instead of portrait (page is wider than tall)
##   paper = width of page (loaded from %paper_width if entered as a paper type)
##   fontsize = font size
##   fontface = font face
##
## Usage example:
##   $g = new IBEX::PostScript::Grid(horizontal=>10,vertical=>100);
##   $g->add_row(['head1','head2','head3','head4'],1);
##   $g->add_row(['DATA1HAPPY','DATA2HAPPY','DATA3SAD','DATA4SAD']);
##   $g->add_row(['AA','BB','Cc','dD']);
##   $g->add_row(['Ab','cd','EF','gH']);
##   while($g->render_next(8,1,0,'TimesNewRoman')) {
##     print $g->get_row(),'%VERT: ',$g->get_vertical(),"\n";
##   }
##   print 'showpage';
##
## Returns: An IBEX::PostScript::Grid object
sub new {
  my ($type) = shift;
  my %settings = @_;

  if ($settings{'horizontal'} < 0 || $settings{'vertical'} < 0) {
    warn('Bad input parameters on location');
    return (undef);
  }

  if ($settings{'colwidths'} && ref $settings{'colwidths'} ne ref []) {
    warn('Bad data widths provided');
    return (undef);
  }
  
  # left/right margins need 2 ems for border spacing even if none of the margins are supplied
  $settings{'left_margin'}  = ( int $settings{'left_margin'}  || int $settings{'horizontal'} ) + 2;
  $settings{'right_margin'} = ( int $settings{'right_margin'} || int $settings{'horizontal'} ) + 2;
  $settings{'horizontal'}   = $settings{'left_margin'} + $settings{'right_margin'};
  
  $settings{'vertical'}   = int $settings{'vertical'} || 0;
  $settings{'landscape'}  = $settings{'landscape'} ? 1 : 0;
  $settings{'colwidths'}  ||= [];
  $settings{'fontsize'}   ||= 10;
  my $self = bless {};
  
  if ( $settings{'paper'} =~ /^\d+$/ ) {
    # a program supplied paper width
    $self->{'page_width'} = int $settings{'paper'};
  } else {
    # the width for a user supplied paper type/orientation
    $self->{'page_width'} = PAPER_WIDTH->{lc($settings{'paper'})}->[$settings{'landscape'}]; #adjusted
  }
  # set the default value if no value is found 
  $self->{'page_width'}   = PAPER_WIDTH->{'letter'}->[$settings{'landscape'}] unless $self->{'page_width'};
  $self->{'max_width'}    = $self->{'page_width'} - $settings{'horizontal'};

  $self->{'font_obj'}     = IBEX::PostScript->new();

  $self->{'settings'}     = \%settings;

  $self->{'last_col'}     = scalar @{ $settings{'colwidths'} } - 1 || 0;
  $self->{'vertical'}     = $settings{'vertical'};
  $self->{'min_width'}    = char_length( '----------', $settings{'fontsize'}, 0, $settings{'fontface'}  ); 
  for ( 0 .. ( scalar  @{ $settings{'colwidths'} } - 1 ) ) {
    next unless $settings{'colwidths'}->[$_];
    # The number of chars to use for calculating the width
    # If the inpur is a continuous string of characters char with a weight factor greater
    # than used here, the string will be split
    $self->{'col_fixed'}->[$_] = $settings{'colwidths'}->[$_] * ( 1.250 * EMS_RATIO() );
    # the calculated width for lines of data as calculated by the calling program
    $self->{'col_fixed'}->[$_] = $settings{'collengths'}-[$_] unless $self->{'col_fixed'}->[$_]; 
  }

  $self->{'col_width'}    = [ @{ $self->{'col_fixed'} } ];

  $self->{'current_row'}  = 0;
  $self->{'row_render'}   = []; # cross reference of the row to the first rendered output
  $self->{'row_info'}     = [];
  $self->{'render_count'} = 0;
  $self->{'output'}       = [];
  $self->{'table_width'}  = 0;
  for ( @{ $self->{'col_width'} } ) {
    $self->{'table_width'} += $_ + BORDER_PADDING;
  }
    
  return $self;
}

##
## Method:
##   add_row
##
## Purpose:
##   Adds a row of data to the grid. Will auto-expand the grid both
##   vertically and horizontally depending on number of columns of data.
##
##   Auto wraps lines once the page width is filled
##   Since a good amount of text can fit with postScript, if the table
##   reaches the limit for the page, it is assumed lines will wrap to the
##   cell widths where the adjusting is locked.
##
##   Note: It is best to supply all columns on the first add_row()
##         to assure that the cell will be visible.
##
##   Can handle NOT sending all columns of data (blank cells)
##   Can handle having cells that contain multiple lines (split on '\n')
##   Ccan be called after a call to render_next but don't expect the
##   dynamic cell sizing to work correctly (render needs ALL of the data
##   at once to properly determine maximum column sizing)
##
## Parameters:
##   0 - Reference to an array of values to print in the row. Every
##       element of array becomes a cell.
##   1 - True/false whether the row should be bolded or not
##   2 - Sets the font size of this row (defaults to 10 if not set)
##
## Returns:
##   The row index
##
sub add_row {
  my ($self, $rdata, $bold, $fontsize) = @_;
  
  $rdata = [] unless $rdata && ref $rdata eq ref [];
  my $last_col = scalar @{$rdata} - 1;

  $fontsize ||= $self->{'settings'}->{'fontsize'};
  
  # Adjust for differences in column counts
  if ( $last_col > $self->{'last_col'} ) {
    # received MORE columns of data than on previous add_row's (add data for cols to existing rows)
    for ( @{ $self->{'data'} } ) {
      push @{$_}, '' for ( $last_col .. $self->{'last_col'} );
    }
    $self->{'last_col'} = $last_col;
  } elsif ( $last_col < $self->{'last_col'} ) {
    # received FEWER columns of data than on previous Add_row's (add data for cols to this row)
    $last_col = $self->{'last_col'};
  }

  # Adjust column widths based on supplied inputs
  my @text_width;
  my $extra_sel = 0;
  for my $col ( 0 .. scalar @{$rdata} - 1 ) {
    next if $self->{'col_fixed'}->[$col];
    $rdata->[$col] =~ s/\s$//;
    my @lines = split /\n/, $rdata->[$col];
    for my $line ( @lines ) {
      # Try to use the whole cell for the line unless a fixed length was supplied.
      my $line_length = char_length ( $line.'  ', $fontsize, $bold, $self->{'settings'}->{'fontface'} );
      $text_width[$col] = $line_length if $text_width[$col] < $line_length;
      if ( $line_length > $self->{'col_width'}->[$col] ) {
        my $diff = $line_length - $self->{'col_width'}->[$col];
        $self->{'col_width'}->[$col] = $line_length;
        $self->{'table_width'} += $diff;
      }
    }
  }
  $rdata->[0] ||= ' ';

  $self->_adjust_table_widths();
  
  push @{ $self->{'text_width'} }, \@text_width; # used in re-aligning when merging cells
  push @{ $self->{'data_bold'} }, $bold || 0;
  push @{ $self->{'data_font'} }, $fontsize || $self->{'settings'}->{'fontsize'} ;
  push @{ $self->{'data'} }, $rdata;
  return scalar @{$self->{'data'}}-1;
}

##
## Method:
##   char_length
##
## Purpose:
##   Calculate the length of the actual data of the string
##
## Parameters:
##   0 - String
##   1 - Optional font sizeaize ( defaults to 10 )
##
## Returns:
##   Calculated length of string
##
sub char_length {
  my $string = shift;
  my $fontsize = shift || 10;
  my $bold = shift || 0;
  my $fontface = shift;

  my $len = 0;
  if ( $fontface eq 'Courier' ) {
    $len = FIXED_WEIGHT() * length $string;
  } else {
    foreach my $al (split //, $string) {
      my $w = EMS_RATIO();
      foreach (keys %{VF_WEIGHT()}) {
        if (index($_, $al) > -1) {
          $w = VF_WEIGHT->{$_};
          last;
        }
      }
      $len += $w;
    }
  }
  $len *= 1.2 if $bold;
  # return line length based on the font sizes
  return $len if $fontsize == 10;
  $len *= 1.2; # converts to font size 12;
  return $len if $fontsize == 12;
  return  $len * ( $fontsize / 12 );
}

## Method: get_row
##
## Purpose: Get the current or specified row's postscript data
##
## Parameters: 0 - Optional row number to use (index starts at 0). If not
##                 provided, uses current row.
##
## Returns: String data from row
sub get_row {
  my ( $self, $sel ) = @_;
  $sel = ($self->{'render_count'}-1) unless defined $sel;
  return '' if int $sel < 0;
  return $self->{'output'}->[$sel];
}

## Method: get_vertical
##
## Purpose: Get the vertical position where the current postscript output has
##          stopped while rendering a table. Most useful in a render_next loop.
##
## Parameters: 0 - Optional row number to use (index starts at 0). If not
##                 provided, uses current row.
##
## Returns: Vertical position value
sub get_vertical {
  my ( $self, $sel ) = shift;

  $sel ||= $self->{'render_count'}-1;
  my $top = scalar @{$self->{'output'}} - 1;
  return ($self->{'vert_track'}->[$sel] || $self->{'vert_track'}->[$top] || $self->{'settings'}->{'vertical'});
}

##
## Method:
##   merge_cells
##
## Purpose:
##   Marks 2 or more contiguous cells as being merged or combined (much
##   like merging or joining cells in a spreadsheet program or spanning 
##   columns in HTML tables).
##
##   Multiple calls on the same row are allowed... But can be ineffective
##   if the merged ranges overlap.
##
##   CAN be called after a call to render_next but don't expect the dynamic
##   cell sizing to work correctly (render needs ALL of the data at once to
##   properly determine maximum column sizing).
##
## Parameters:
##   0 - Starting index in data to merge cells from (starting at 0)
##   1 - Ending index in data to merge cells from (starting at 0)
##   2 - (Optional) which row to apply to (starting at 0). Defaults
##       to last added row if left blank.
##
## Returns:
##   Number of rows that the specified cells were merged in (handles
##   potential multi-line cells as passed from the add_row call)
##
sub merge_cells {
  my ($self, $from, $thru, @rows) = @_;
  my $max = scalar @{ $self->{'data'}->[0] } - 1;
  if ($from < 0)    { $from = 0; }
  if ($thru > $max) { $thru = $max; }
  if ($thru < $from) { ($from, $thru) = ($thru, $from); }
  return 0 if $thru - $from == 0;

  @rows = ( scalar @{ $self->{'data'} } - 1 ) unless @rows;
  
  my $ret = 0;
  foreach my $row (@rows) {
    next if $row =~ /\D/ || $row < 0 || !$row;
    my @data_merge;
    for my $col ( $from .. $thru ) {
      last if $self->{'data'}->[$row]->[$col]; # end merge if a cell has data;
      $data_merge[$col] = 1;
    }
    $ret++;
    $self->{'data_merge'}->[$row] = \@data_merge;
  }
  
  # Whenever a merge is done and no rows have been merged, the first of the merged columns
  # will probably be longer than the required length. Re-do the column/table widths based
  # on all current rows skipping the first of the merged columns.
  if ( $ret && $self->{'render_count'} == 0) {
    my $last_col = scalar @{ $self->{'data'}->[0] } - 1;
    my $last_row = scalar @{ $self->{'data'} } - 1;
    for my $col ( 0 .. $last_col ) {
      next if $self->{'col_fixed'}->[$col];
      $self->{'col_width'}->[$col] = 0;
      for my $row ( 0 .. $last_row ) {
        my $cell_width = $self->{'text_width'}->[$row]->[$col];
        if ( $self->{'data_merge'}->[$row]->[$col+1] == 1 ) {
          # Increase the first column of the merge to be the length of the text
          # less the length of the spanned columns to avoid unnecessary wrapping
          for ( my $sel = $col+1; $self->{'data_merge'}->[$row]->[$sel]; $sel++ ) {
            $cell_width -= $self->{'col_width'}->[$sel];
          }
        }
        if ( $self->{'col_width'}->[$col] < $cell_width ) {
          $self->{'col_width'}->[$col] = $cell_width;
        } 
      } 
    }
    $self->_adjust_table_widths();
  }
  return $ret;
}

##
## Method:
##   render_next
##
## Purpose:
##   Render postscript text for one row of the table. Can be used in
##   a while loop.
##
## Parameters:
##   0 - (optional) true/false draw grid lines
##   1 - (optional) alternative font face to use
##
## Returns:
##   Fully rendered postscript text for table row.
##
sub render_next {
  my ($self, $drawlines, $fontface) = @_;
  
  # Build row_info, return when there is nothing to render
  unless ( scalar @{$self->{'row_info'}} ) {
    $fontface ||= $self->{'settings'}->{'fontface'};
    return '' unless _render( $self, $drawlines, $fontface, $self->{'current_row'}++ );
  }
  
  # Build PostScript lines
  my $row_info = shift @{$self->{'row_info'}};
  _ps_row( $self, @{$row_info} );
  return $self->get_row($self->{'render_count'}++);
}

## Method: reset
##
## Purpose: Reset the object's output data for rendering in a different way.
##          Does not modify the input data for the grid.
##
## Parameters: None
##
## Returns: 1
sub reset {
  my $self = shift;

  $self->{'render_count'}     = 0;
  $self->{'last_bottom_line'} = '';
  $self->{'data_count'}       = 0;
  $self->{'output'}           = [];
  $self->{'vert_track'}       = [];

  return 1;
}

## Method: rowcount
##
## Purpose: Get the number of table rows actually rendered
##
## Parameters: None
##
## Returns: Count of rows in the table
sub rowcount {
  my $self = shift;

  return scalar @{ $self->{'data'} };
}

##
## Method:
##   set_vertical
##
## Purpose:
##   Sets the vertical position pointer that next row will render at.
##   Useful for resetting to the top of a page after flipping pages.
##
## Parameters:
##   0 - PostScript coordinate position to set at
##
## Returns:
##   1 for success, 0 for failure
##
sub set_vertical {
  my $self = shift;

  return (0) if ($_[0] =~ /[^0-9.]/);

  $self->{'last_bottom_line'} = '';
  $self->{'vertical'}         = $_[0];

  return 1;
}

##
## Method:
##   _adjust_table_widths
##
## Purpose:
##   Adjust the columns when the table width is longer than the page allows (based on margins
##
## Note:
##   There is a minimum width allowed for cells, and if there are too many columns and/or
##   large fixed width cells, the table may still run off the edge of the page.
##
## Parameters:
##   0 - the selector value of the last column in the table
##
## Returns:
##   None
##
sub _adjust_table_widths {
  my $self = shift;
  my $last_col = $self->{'last_col'};
  
  # Calculate the table width based on the current max column widths
  $self->{'table_width'} = 0;
  for my $col ( 0 .. $last_col ) {
    
    $self->{'table_width'} += 
      ( $self->{'col_fixed'}->[$col] || $self->{'col_width'}->[$col] ) +
      BORDER_PADDING;
  }

  # When in landscape, the program assumes the responsibily handling the page width
  # which is now actually the bottom of the page
  return if $self->{'settings'}->{'landscape'};

  # Adjust the columns to allow the table to fit on the page
  while ( $self->{'table_width'} > $self->{'max_width'} ) {
    # find the longest cell and shrink it
    my $longest_col;
    my $check_length;
    for my $col ( 0 .. $last_col ) {
      next if $self->{'col_fixed'}->[$col];
      if ( $self->{'col_width'}->[$col] > $check_length ) {
        $longest_col = $col;
        $check_length = $self->{'col_width'}->[$col];
      }
    }
    last if $check_length < $self->{'min_width'};
    $self->{'col_width'}->[$longest_col] -= 10;
    $self->{'table_width'} -= 10;
  }
}


## Method: _ps_row
##
## Purpose: 
##   Internal routine to render a single row.
##   This routine CAN scroll off the right side and bottom of the page.
##   Nothing has been done to stop this or warn of it.
##
## Parameters:
##   0 - Font size
##   1 - Font face
##   2 - row sel
##   3 - Last column number
##   4 - Boolean for whether lines should be drawn
##   5 - Reference to a hash of values
##   6 - Output flag
##
## Returns:
##
sub _ps_row {
  my ($self, $fontsize, $fontface, $row_sel, $drawlines, $hline, $rvals) = @_;
   
  my $padding = 2;
  my $vert = $self->{'vertical'};
  my $indent = $self->{'settings'}->{'left_margin'};
  my $firsth = $indent - $padding;
  my $lasth  = $self->{'table_width'} + $padding;
  
  my $font_obj = $fontface ? IBEX::PostScript->new($fontface) : $self->{'font_obj'};
  if ( $self->{'data_bold'}->[$row_sel] ) {
    $fontface = $font_obj->ps_font_bold($fontsize);
  } else {
    $fontface = $font_obj->ps_font($fontsize);
  }
  
  my $out = $fontface;
  $out .= "$firsth $vert moveto\n"; # location of the first char in the first cell
  
  my $ls = $self->{'settings'}->{'landscape'};
  
  if ( $drawlines ) {
    my ( $rot, $urot, $flip ) = $ls ? ( "90 rotate\n", "-90 rotate\n", -1 ) : ( '', '', 1 );
    $out .= (($fontsize * LINE_BASE) / LINE_FONT_BASE) . " setlinewidth\n";
    my $vline = ( $self->{'last_bottom_line'} || $fontsize ) + 3;
    my $base = $vert - ($padding * $flip);
    
    $out .=
        _swap_values($ls, $firsth-$padding, $base, 'moveto')
      . "%box\n"
      . $rot
      . "0 $vline rlineto\n"   # left border vertical column line
      . $urot  
      . $rot
      . ( $hline == TOP_HLINE || $hline == BOTH_HLINE ? "$lasth 0 rlineto\n" : "$lasth 0 rmoveto\n" ) # bottom
      . $urot
      . $rot
      . "0 -$vline rlineto\n"  # right border vertical column line
      . ( $hline == BOTTOM_HLINE || $hline == BOTH_HLINE ? "-$lasth 0 rlineto\n" : "-$lasth 0 rmoveto\n" )
      . "stroke\n"
      . $urot;
    
    foreach my $h (sort { $a <=> $b; } keys %{$rvals}) {
      next if $h == $indent; # no need to overwrite the left table border
      $h -= $padding;
      $out .= 
          "%internal grid lines\n" 
        . _swap_values($ls, $h, $base, 'moveto')
        . " $rot 0 $vline rlineto $urot stroke\n";
    }
    $out .= "1 setlinewidth\n";
    $self->{'last_bottom_line'} = $fontsize;
  }

  foreach my $h (sort { $a <=> $b; } keys %{$rvals}) {
    my ( $_h, $_v ) = $ls ? ( $vert, $h ) : ( $h, $vert );
    my $move = "$_h $_v moveto\n";
    $out .= $move;
    $out .= "90 rotate\n" if ($ls);
    $out .= '(' . IBEX::PostScript::escape($rvals->{$h}) . ') show' . "\n";
    $out .= "-90 rotate\n" if ($ls);
  }
  my $factor = ($ls) ? -1 : 1;
  $vert -= ( ( 12 * ( $fontsize ) / 12 ) + 3 ) * $factor;
  $self->{'vertical'} = $vert;
  
  push @{ $self->{'vert_track'} }, $vert;
  push @{ $self->{'output'} },     $out;
}

##
## Method:
##   _render
##
## Purpose:
##   Internal routine to render a specified row, calculating column width every time.
##   First, create an array containing the information for all rows after wrapping
##   Then, use _ps_row to generate the PostScript code for the first line
##
## Note:
##   The 'render_next' method will format the unprocessed entries in sequence. This
##   is necessary to allow the 'set_vertical' method to control the location of the
##   next row of output after starting a new page.
##
## Parameters:
##   1 - Boolean for whether lines should be drawn
##   2 - Font face
##   3 - Index of line to render (starts at 0)
##   4 - Output flag
##
## Returns:
##
sub _render {
  my ($self, $drawlines, $fontface, $row_sel) = @_;
  
  return 0 unless $self->{'data'}->[$row_sel];
  
  my $data_merge = $self->{'data_merge'}->[$row_sel];
  my $fontsize   = $self->{'data_font'}->[$row_sel] || $self->{'settings'}->{'fontsize'};
  my $bold       = $self->{'data_bold'}->[$row_sel];
  my $total_lines;
  my @rendered_row;
  my $space_width = char_length ( ' ', $fontsize, $bold, $fontface );
  
  for my $col ( 0 .. $self->{'last_col'} ) {
    next if $data_merge->[$col];
  
    # find width of merged cells for this column
    my $col_width = $self->{'col_width'}->[$col];
    for ( my $merge_col = $col+1; $data_merge->[$merge_col]; $merge_col++ ) {
      $col_width  += $self->{'col_width'}->[$merge_col];
    }
    # wrap the data to fit the column width
    for my $line ( split /\n/, $self->{'data'}->[$row_sel]->[$col] ) {
      my ( @rendered_line, $line_width );
      my $line_text;
      for my $word ( split /\s/, $line ) {
        $word = ' '.$word if length $line_text;
        my $word_width = char_length ( $word, $fontsize, $bold, $fontface );
        while ( $line_width + $word_width > $col_width ) {
          if ( $line_text ) {
            push @{$rendered_row[$col]}, $line_text;
          } elsif ( length $word == 1 ) {
            # if a single char is too large for a column, process it as a complete line.
            last;
          } else {
            # A single is word longer than the max cell width
            # This works on a character count for selecting where to split the word.
            # always process at least 1 character
            my $word_adjust = length $word;
            my $diff = int ( $word_adjust / 2 );
            # first, shrink the size until the word to print will fit
            while ( $diff > 1 ) {
              if ( char_length ( substr( $word, 0, $word_adjust ), $fontsize, $bold, $fontface ) > $col_width ) {
                $word_adjust -= $diff;
              } else {
                $word_adjust += $diff;
              }
              $diff = int ( $diff / 2 );
            }
            push @{$rendered_row[$col]}, substr $word, 0, $word_adjust;
            $word = ' ' . substr ( $word, $word_adjust );
            $word_width = char_length ( $word, $fontsize, $bold, $fontface );
          }
          $line_width = 0;
          $line_text = '';
        }
        $line_width += $word_width;
        $line_text .= $word;
      }
      push @{$rendered_row[$col]}, $line_text;
    }
    
    $total_lines = scalar @{$rendered_row[$col]} if $total_lines < scalar @{$rendered_row[$col]};
  }
  
  # create the hash of the text for a column using its start location on the page as the 'key'
  # push them onto an array for selection PostScript creation in render_next()
  for my $sel ( 0 .. $total_lines-1 ) {
    my %vals;
    my $x_loc = $self->{'settings'}->{'left_margin'};
    for my $col ( 0 .. $self->{'last_col'} ) {
      unless ( $data_merge->[$col] ) {
        $vals{$x_loc} = $rendered_row[$col][$sel];
      }
      $x_loc += BORDER_PADDING + $self->{'col_width'}->[$col];
    }
    my $hline = $total_lines == 1        ? BOTH_HLINE :
             $sel == 0                ? TOP_HLINE :
             $sel == $total_lines - 1 ? BOTTOM_HLINE :
                                        NO_HLINE;
    push @{$self->{'row_info'}}, [ $fontsize, $fontface, $row_sel, $drawlines, $hline, \%vals ];
  }
  return 1;
}

## Method: _swap_values
##
## Purpose: Internal routine to swap two values while creating a
##          postscript command
##
## Parameters: 0 - Font size
##             1 - Font face
##             2 - Flags
##             3 - Last column number
##             4 - Boolean for whether lines should be drawn
##             5 - Reference to a hash of values
##             6 - Output flag
##
## Returns: Horizontal position if lines are drawn. Otherwise 0.
#internal routine to swap two values while creating a postscript command
sub _swap_values {
  my ($swap_flag, $value1, $value2, $command) = @_;

  ($value1, $value2) = ($value2, $value1) if $swap_flag;

  return ($value1 . ' ' . $value2 . ' ' . $command . "\n");
}

1;
