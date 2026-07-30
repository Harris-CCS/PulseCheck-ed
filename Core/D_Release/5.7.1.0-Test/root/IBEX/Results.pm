use strict;

## Package: IBEX::Results
##
## Purpose: Contain functionality related to patient results information
##
## Methods: new
##          get_results
##          pchart
##          results_file
##          _db
##          _org
##          _result_markup
##          _store_results_post_chart
##          _substitute_and_escape
##          _table_cell
##          _table_row
##          _table_start
##          _table_text
##          _wrap
##
## Tests:   IBEX_Results.t

package IBEX::Results;

use IBEX::AUTH;
use IBEX::Results::Entry;
use IBEX::Results::ProcessResultsFiles;
use IBEX::Time;
use IBEX::Utils;

use constant {
  # Input hash/object property key names
  ACCT_NUM_FIELD => 'account_number',
  IBEX_NUM_FIELD => 'ibex',
  SITE_NUM_FIELD => 'site',

  # Result sources
  LABORATORY_SOURCE_ID => 'LAB',
  RADIOLOGY_SOURCE_ID  => 'RAD',
};

use constant {

  # Valid input hash keys
  INPUT_FIELDS => [
    ACCT_NUM_FIELD(),
    IBEX_NUM_FIELD(),
    SITE_NUM_FIELD(),
  ],

  # Fields in the database to store for particular segment types
  ASSIGNMENT_FIELDS => {
    'OBR' => [
      'name', 'observation_date', 'order_number', 'order_number_1',
      'ordering_provider_fname', 'ordering_provider_lname', 'specimen_date',
      'status_description', 'line_num', 'alternate_code', 'code', 'department',
      'alternate_text', 'alternate_code_system_name',
    ],
    'ORC' => [
      'status', 'line_num',
    ],
  },

  # Supported values for identifying LOINC codes.
  LOINC_IDENTIFIERS => {
    'LN'    => 1,
    'LOINC' => 1,
  }
};

## Method:  new
##
## Purpose: Create a new IBEX::Results object
##
## Params:  0: Input hash reference with keys defined in the INPUT_FIELDS
##             constant, and values that go with those fields.
##
## Returns: A new IBEX::Results object
sub new {
  my $class = shift;
  my $opt   = shift;

  my $self = bless {}, $class;

  foreach my $input_field (@{INPUT_FIELDS()}) {
    if (exists $opt->{$input_field}) {
      $self->{$input_field} = $opt->{$input_field};
    }
  }

  return $self;
}

## Method:  get_results
##
## Purpose: Get results for a particular account number. Note that this routine
##          only deals with results that are stored in the database.
##
## Params:  0: Optional boolean flag. When provided, only results/sub-
##             components that have been posted to the chart will be returned.
##
## Returns: A reference to a list of IBEX::Results::Entry objects, each of
##          which has methods that allow the programmer to request information
sub get_results {
  my $self = shift;
  my $only_posted_results = shift;

  my @results;
  if ($self->{ACCT_NUM_FIELD()} =~ /\S/) {
    my ($result_data, $line_num, @test_fields);

    my $results_table = 'ibex..' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE;
    my $archived_results = $self->_db()->select_row(
      "SELECT DISTINCT($results_table.ibex) FROM $results_table WHERE $results_table.ibex = ? AND $results_table.account_number = ? AND $results_table.site = ?",
      @{$self}{IBEX_NUM_FIELD(), ACCT_NUM_FIELD(), SITE_NUM_FIELD()})->{'ibex'} =~ /\S/ ? 1 : 0;
    unless ( $archived_results ) {
      $results_table = IBEX::Results::ProcessResultsFiles::RESULTS_ARCHIVE_DB . '..' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE;
    }

    my $sql = "SELECT * FROM $results_table WHERE account_number=? AND site=? ORDER BY line_num";
    while(my $res = $self->_db()->select_rows($sql, @{$self}{ACCT_NUM_FIELD(), SITE_NUM_FIELD()})) {
      $line_num = $res->{'line_num'};

      # Start of a message
      if ($res->{'segment'} eq 'MSH') {
        unless (@test_fields) {
          @test_fields = ('line_num', (grep { $_ =~ /^tests_/ } keys %{$res}));
        }

        if ((@results || $line_num > 1) && keys %{$result_data} > 3) {
          push(@results, IBEX::Results::Entry->new($result_data));
        }
        $result_data = {
          'source'     => $res->{'source'},
          'line_feed'  => $res->{'line_feed'},
          'components' => [],
          'archived'   => $archived_results,
        };

      # Component results
      } elsif ($res->{'segment'} eq 'OBX') {

        # Radiology results have text that spans multiple segments, and that's
        # all we need.
        if ($result_data->{'source'} eq RADIOLOGY_SOURCE_ID()) {
          push(@{$result_data->{'text'}}, $res->{'tests_text'});
          $result_data->{'last_line_num'} = $line_num;

        # Other results have differing values across multiple segments
        } elsif (defined $result_data->{'temp_comp'}) {
          my %component_data = %{$result_data->{'temp_comp'}};
          @component_data{'first_line_num','last_line_num'} = ($line_num, $line_num);
          @component_data{@test_fields} = @{$res}{@test_fields};
          my $component_result = IBEX::Results::Entry->new(\%component_data, {'component' => 1});
          push(@{$result_data->{'components'}}, $component_result);
        }

      # Notes/Comments
      } elsif ($res->{'segment'} eq 'NTE') {
        unless (defined $result_data->{'components'}) {
          $result_data->{'components'} = [IBEX::Results::Entry->new({}, {'component' => 1})];
        }
        $result_data->{'components'}->[-1]->add_notes($res->{'tests_comment'});

      # Everything else
      } else {
        if ($res->{'segment'} eq 'OBR') {
          if (defined $result_data->{'components'} && @{$result_data->{'components'}}) {
            push(@results, IBEX::Results::Entry->new($result_data));
            $result_data->{'components'} = [];
          }
          $result_data = {
            'source'         => $result_data->{'source'},
            'line_feed'      => $result_data->{'line_feed'},
            'first_line_num' => $line_num,
            'temp_comp'      => {},
          };
        }
        if (exists ASSIGNMENT_FIELDS->{$res->{'segment'}}) {
          foreach my $field (@{ASSIGNMENT_FIELDS->{$res->{'segment'}}}) {
            next unless exists $res->{$field};
            if ($res->{'segment'} eq 'OBR') {
              $result_data->{$field} = $res->{$field} unless exists $result_data->{$field};
            } else {
              $result_data->{'temp_comp'}->{$field} = $res->{$field};
            }
          }
        }
      }
    }

    if ($line_num && $result_data->{'source'}) {
      push(@results, IBEX::Results::Entry->new($result_data));
    }
  }
  # If desired, remove results that were not posted ot the chart.
  if ($only_posted_results) {
    my $posted_results = IBEX::Results::ProcessResultsFiles::get_posted_results(@{$self}{IBEX_NUM_FIELD(), SITE_NUM_FIELD()});

    # Spin through results and components and remove what was not posted
    my @new_results;
    foreach my $res (@results) {
      my @line_range = $res->get_line_range();
      if ($res->get_source() eq RADIOLOGY_SOURCE_ID()) {
        if (exists $posted_results->{$line_range[0]} || exists $posted_results->{$line_range[1]}) {
          push(@new_results, $res)
        }
      } else {
        my @components;
        foreach my $component (@{$res->get_components()}) {
          my @line_range = $component->get_line_range();
          if (exists $posted_results->{$line_range[0]} || exists $posted_results->{$line_range[1]}) {
            push(@components, $component);
          }
        }
        if (@components) {
          $res->set_components(\@components);
          push(@new_results, $res);
        }
      }
    }

    @results = @new_results;
  }

  return \@results;
}

## Method:  pchart
##
## Purpose: Write results to the chart
##
## Params:  0: Optional IBEX::Results object. New object is created if not
##             provided. This remains for backwards-compatibility.
##          1: Patient's ibex number
##         2+: Lines of result data to write to the chart
##
## Returns: Implicit return of the result from IBEX::CHART::on_chart_write
sub pchart {
  require IBEX::EMR;
  require IBEX::EMR::Line;
  require IBEX::EMR::Line::DataSegment;

  my $self = (ref $_[0] eq __PACKAGE__) ? shift : __PACKAGE__->new();
  my $IBEX   = shift;
  my @PCHART = @_;

  my $USER    = $IBEX::AUTH::USER;
  my $ORG     = $self->_org();
  my $SYSDATE = IBEX::Time::timestamp({'site' => $IBEX::AUTH::USER_SITE}); 

  my $SITE = $IBEX::AUTH::USER_SITE;

  my $ROOT   = IBEX::Utils::get_root();
  my $CONFIG = $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'configresults.xml';
  unless (-e $CONFIG) {
    $CONFIG = $ROOT . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'configresults.xml';
  }

  require IBEX::Results::Config;
  my $config = IBEX::Results::Config->new({ config_file => $CONFIG });
  IBEX::Utils::wlr('K') unless $config;

  my $max_size = $config->get_hl7_entry('tests^result', 'max_size');
  my $SPACELEN = $max_size ? $max_size : 40;
  my $SPACES   = " " x $SPACELEN;
  my ($OLDOBRTESTNAME, $OLDORDNUMBER, $OLDTESTTYPE, $olddate);
  my $TESTTYPE;
  my @lines;
  my $usetable = $config->get_entry('print table format') ? 'Y' : 'N';

  my @labels = (
    undef,
    $config->get_hl7_entry('tests^name',   'column_name'),
    $config->get_hl7_entry('tests^result', 'column_name'),
    $config->get_hl7_entry('tests^units',  'column_name'),
    $config->get_hl7_entry('tests^range',  'column_name'),
  );

  if ($config->get_entry('PRINTSTATUS') eq 'Y') {
    push(@labels, $config->get_hl7_entry('tests^status', 'column_name'));
  }

  my $IX = 0;
  foreach my $TRUR (@PCHART) {
    $TRUR =~ s/\n//g;
    $TRUR =~ tr/\'//d;

    my ($TEST, $RESULT, $UNITS, $RANGE, $OBRTESTNAME, $LINECT, $NORMAL, $DTE,
        $COMMENT, $TESTTYPE, $DEPTNAME, $ORDNUM, $STATUS) = split /\|/, $TRUR;

    # result needs at least one space
    # Does it really?  I question that
    $RESULT = ' ' if $RESULT le '';

    $IX++;
    $RESULT = _substitute_and_escape($RESULT);
    if ($OBRTESTNAME ne $OLDOBRTESTNAME || $ORDNUM ne $OLDORDNUMBER || $DTE ne $olddate) {
      if ($IX > 1) {
        if ($OLDTESTTYPE eq LABORATORY_SOURCE_ID() and $usetable eq 'Y') {
          push(@{$lines[-1]->{'data'}}, _table_start())
        }
      }
      push(@lines, IBEX::EMR::Line->new({
        'sys_time' => $SYSDATE,
        'user'     => $USER,
        'nct'      => IBEX::EMR::NCT_RESULTS(),
        'section'  => 'RESULTS',
        'part'     => $DEPTNAME,
        'data'     => [],
      }));

      if ($TESTTYPE eq LABORATORY_SOURCE_ID() and $usetable eq 'Y') {
        my $LABEL = "$labels[2]" . $SPACES;
        my $header_segment = IBEX::EMR::Line::DataSegment->new();
        $header_segment->type(IBEX::EMR::Line::DataSegment::TYPE_TABLE() . IBEX::EMR::Line::DataSegment::MODIFIER_TABLE_HEADER());
        # Maintain backwards-compatibility by keeping a trailing delimiter.
        # Unit tests should actually fail if this breaks.
        $header_segment->keep_trailing_delimiter(1);
        $header_segment->value('');

        push(@{$lines[-1]->{'data'}},
          $header_segment,
          _table_cell($labels[1]), _table_cell($LABEL),
          _table_cell($labels[3]), _table_cell($labels[4]),
        );
        if ($config->get_entry('PRINTSTATUS') eq 'Y') {
          push(@{$lines[-1]->{'data'}}, _table_cell($labels[5]))
        }
        push(@{$lines[-1]->{'data'}},
          _table_start(),
          _table_cell("$OBRTESTNAME $DTE"),
        );
      }

      push(@{$lines[-1]->{'data'}}, _table_text("$OBRTESTNAME $DTE", 1));
    }

    push(@{$lines[-1]->{'data'}},
      _result_markup($RESULT, $TESTTYPE, ($NORMAL eq 'U'), $usetable, $SPACELEN, $TEST, $UNITS),
    );

    if (($TESTTYPE eq LABORATORY_SOURCE_ID()) && ($usetable eq 'Y')) {
      push(@{$lines[-1]->{'data'}}, _table_cell($RANGE));
    }
    if ($RANGE =~ /\S/) {
      push(@{$lines[-1]->{'data'}}, _table_text(" Range ($RANGE)"));
    }
    if ($config->get_entry('PRINTSTATUS') eq 'Y') {
      if (($TESTTYPE eq LABORATORY_SOURCE_ID()) && ($usetable eq 'Y')) {
        push(@{$lines[-1]->{'data'}}, _table_cell($STATUS));
      }
      if ($STATUS =~ /\S/) {
        push(@{$lines[-1]->{'data'}}, _table_text(" Status ($STATUS)"));
      }
    }

    if ($COMMENT) {
      my $COMMENTLEN = 78;
      $COMMENT = _substitute_and_escape($COMMENT);
      if (($TESTTYPE eq LABORATORY_SOURCE_ID()) && ($usetable eq 'Y')) {
        foreach my $comment (split /<LF>|\n/, $COMMENT) { # These should only come from <BR> via substitute_and_escape (see s/\n//g at beginning of 'foreach my $TRUR'...
          if (length($comment) > $COMMENTLEN) {
            my @parts = ();
            my $tmpln = _wrap($comment, $COMMENTLEN);

            @parts = split /\~/, $tmpln;
            foreach my $part (@parts) {
              push(@{$lines[-1]->{'data'}},
                _table_start(), _table_cell($part), _table_text($part),
              );
            }
          } else {
            push(@{$lines[-1]->{'data'}},
              _table_start(), _table_cell($comment), _table_text($comment),
            );
          }
        }
      } else {
        push(@{$lines[-1]->{'data'}}, _table_text($COMMENT));
      }
    }

    my $line_num_segment = IBEX::EMR::Line::DataSegment->new();
    $line_num_segment->type('M');
    $line_num_segment->value("1-$LINECT");
    push(@{$lines[-1]->{'data'}}, $line_num_segment);

    $OLDOBRTESTNAME = $OBRTESTNAME;
    $OLDORDNUMBER   = $ORDNUM;
    $OLDTESTTYPE    = $TESTTYPE;
    $olddate        = $DTE;

    $self->_store_results_post_chart( $SITE, $IBEX, $LINECT, $ORDNUM );
  }

  if ($TESTTYPE eq LABORATORY_SOURCE_ID() and $usetable eq 'Y') {
    push(@{$lines[-1]->{'data'}}, _table_start());
  }

  my $EMR = IBEX::EMR->new($SITE, $IBEX, {'for_writing' => 1});
  $EMR->write_lines(@lines) if $EMR;

  require 'lib34.ibx';
  IBEX::CHART::on_chart_write($self->_db(), $IBEX, $USER, $SITE, $ORG->get_all_fields());
}

## Method:  results_file
##
## Purpose: Return the full path to a patient's result file.
##
## Params:  0: Optional IBEX::Results object.
##          1: Patient's account number. It is assumed that the patient exists on
##             the site that the user is currently logged in to. Interfaces must
##             set $IBEX::AUTH::USER_SITE accordingly if they intend to use this
##             routine.
##
## Returns: The full path to an existing patient's result file
sub results_file {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my $acct_num = shift;

  my $SITE = $IBEX::AUTH::USER_SITE;
  my $ROOT = IBEX::Utils::get_root();

  my $ord_path = $ROOT . "link" . $IBEX::DIR . "ord" . $IBEX::DIR;

  my $dash    = "$SITE-$acct_num.txt";  # Filename with '-' between site and account num
  my $no_dash = "$SITE$acct_num.txt";   # Filename without '-' between site and account num

  return -e "$ord_path$dash"    ? "$ord_path$dash"    :
         -e "$ord_path$no_dash" ? "$ord_path$no_dash" : undef;
}

## Method:  _db
##
## Purpose: Get the object's database handle
##
## Params:  None
##
## Returns: Allocated DB handle stored for the IBEX::Results object
sub _db {
  my $self = shift;

  unless($self->{'db'}) {
    require IBEX::DB;
    $self->{'db'} = IBEX::DB->allocate();
  }

  return $self->{'db'};
}

## Method:  _org
##
## Purpose: Get the object's org information
##
## Params:  None
##
## Returns: IBEX::Org object stored for the IBEX::Results object
sub _org {
  my $self = shift;

  unless($self->{'org'}) {
    my $site = $IBEX::AUTH::USER_SITE || 1;
    require IBEX::Org;
    $self->{'org'} = IBEX::Org->new($site);
  }

  return $self->{'org'};
}

## Method:  _result_markup
##
## Purpose: Generate the bulk of the DataSegments required for a results
##          entry in the chart.
##
## Params:  0: Result line
##          1: Result type
##          2: Boolean abnormal result flag
##          3: Y/N for whether results should be printed in table format
##          4: Max length of result before wrapping
##          5: Test value from result
##          6: Units value from result
##
## Returns: An array of IBEX::EMR::Line::DataSegment objects
sub _result_markup {
  my ($RESULT, $TESTTYPE, $abnormal, $usetable, $SPACELEN, $TEST, $UNITS) = @_;

  my @segments;
  if ($TESTTYPE eq LABORATORY_SOURCE_ID() and $usetable eq 'Y') {
    my @LINES = split(/<LF>/, $RESULT);
    my $count = 1;

    foreach my $RESULTLINE (@LINES) {
      if (length($RESULTLINE) > $SPACELEN) {
        my $tmpln = _wrap($RESULTLINE, $SPACELEN);
        my @parts = split(/\~/, $tmpln);
        foreach my $part (@parts) {
          push(@segments, _table_row($TEST, $part, $UNITS, $abnormal));
          if (++$count > 1) {
            $TEST = $UNITS = '';
          }
        }
      } else {
        push(@segments, _table_row($TEST, $RESULTLINE, $UNITS, $abnormal));
      }
      if (++$count > 1) {
        $TEST = $UNITS = '';
      }
    }
  } else {
    my $value = "$TEST $RESULT $UNITS";
    $value = '*' . $value if $abnormal;
    push(@segments, _table_text("\n$value"));
  }

  return @segments;
}

## Method:  _store_results_post_chart
##
## Purpose: Stores the result line number and order number in the
##          database when it gets posted to the chart
##
## Params:  0: site id
##          1: ibex number
##          2: line number of the result
##          3: order number of the result
##
## Returns: Result from IBEX::DB::execute
sub _store_results_post_chart {
  my( $self, $site, $ibex, $line_num, $order_number ) = @_;

  my $sql = 'INSERT INTO ord_results_post (site, ibex, line_num, order_number) VALUES (?, ?, ?, ?)';
  return $self->_db()->execute($sql, $site, $ibex, $line_num, $order_number);
}

## Method:  _substitute_and_escape
##
## Purpose: Perform substitution(s) on an input string, then return the result.
##          Note chart_escape should not be called here; data will be sent through
##          EMR::write_lines, which in turn calls chart_escape.
##
## Params:  0: Scalar to operate on
##
## Returns: Scalar resulting from substitution(s)
sub _substitute_and_escape {
  my $string = shift;

  $string =~ s/<BR>/\n/gi;

  return $string;
}

## Method:  _table_cell
##
## Purpose: Generate a table cell DataSegment with a given value
##
## Params:  0: Cell value
##
## Returns: IBEX::EMR::Line::DataSegment object
sub _table_cell {
  my $value = shift;

  my $cell = IBEX::EMR::Line::DataSegment->new();
  $cell->type(IBEX::EMR::Line::DataSegment::TYPE_TABLE_CELL());
  $cell->value($value);

  return $cell;
}

## Method:  _table_row
##
## Purpose: Generate a number of DataSegments for 3-column table row
##
## Params:  0: Column 1 value
##          1: Column 2 value
##          2: Column 3 value
##          3: Boolean flag for whether this row should be abnormal
##
## Returns: An array of IBEX::EMR::Line::DataSegment objects
sub _table_row {
  my ($col1, $col2, $col3, $abnormal) = @_;

  my @segments;
  my $header_segment = IBEX::EMR::Line::DataSegment->new();
  my $type = IBEX::EMR::Line::DataSegment::TYPE_TABLE();
  if ($abnormal) {
    $type .= IBEX::EMR::Line::DataSegment::MODIFIER_TABLE_ABNORMAL();
  }
  $header_segment->type($type);
  push(@segments, $header_segment);
  foreach($col1, $col2, $col3) {
    push(@segments, _table_cell($_));
  }

  my $value = "$col1 $col2 $col3";
  my $segment = IBEX::EMR::Line::DataSegment->new();
  if ($abnormal) {
    $segment->type(IBEX::EMR::Line::DataSegment::TYPE_TEXT());
    $segment->abnormal(1);
    $value = '*' . $value;
  } else {
    # This was a capital 'D' instead of 'd'. Leave it for backwards-compatibility.
    $segment->type('D');
  }
  $segment->value("\n$value");
  push(@segments, $segment);

  return @segments;
}

## Method:  _table_start
##
## Purpose: Generate a DataSegment that represents the start of a table
##
## Params:  None
##
## Returns: IBEX::EMR::Line::DataSegment object
sub _table_start {
  my $table_start = IBEX::EMR::Line::DataSegment->new();
  $table_start->type(IBEX::EMR::Line::DataSegment::TYPE_TABLE());

  # This is necessary in order to get an '=' in the chart line.
  $table_start->value('');

  return $table_start;
}

## Method:  _table_text
##
## Purpose: Generate a ^D DataSegment with a given value for a table
##
## Params:  0: Text value
##          1: Boolean flag for whether this is the start of a row
##
## Returns: IBEX::EMR::Line::DataSegment object
sub _table_text {
  my ($value, $start_of_row) = @_;

  my $segment = IBEX::EMR::Line::DataSegment->new();

  # To maintain backwards-compatibility, we need to use a capital 'D' here,
  # and, if this is the start of a row, keep the trailing delimiter so we end
  # up with '^D^', instead of '^d'.
  $segment->type('D');
  $segment->keep_trailing_delimiter(1) if $start_of_row;
  $segment->value($value);

  return $segment;
}

## Method:  _wrap
##
## Purpose: Wrap content being written to the chart
##
## Params:  0: Scalar to write to the chart
##          1: Maximum line length
##
## Returns: Wrapped content
sub _wrap {
  my ($inline, $MAX_LINE) = @_;

  my $indent;
  my ($tmp_str) = "";
  my $RX;

  $indent = '  ';
  while (length($inline) > $MAX_LINE) {
    my $substr_offset = 1;
    $RX = rindex($inline, ' ', $MAX_LINE);
    if ($RX == -1) {
      $RX            = $MAX_LINE - 2;
      $substr_offset = 0;
    }

    my $tmp_str2 = substr($inline, $RX + $substr_offset);
    $tmp_str = "$tmp_str" . substr($inline, 0, $RX) . "~" . $indent;
    $inline = $tmp_str2;
  }

  $tmp_str = $tmp_str . $inline;

  return ($tmp_str);
}

1;
