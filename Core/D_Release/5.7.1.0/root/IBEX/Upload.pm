package IBEX::Upload;
use strict;


# Purpose: Take in a file uploaded and parse it (default tab delimited)
#  			In memory read and store the parsed lines in a temp table in 
#			the database instead of storing it in a temp file on disk
#


# ARGUMENTS:  * -> optional args
#
#		filehandle	- file handle (traditionally or via CGI)
#		temp_table  - temp table name for storing parsed lines
#		mapping_selection	- Mapping selection that the user can map columns to
#		min_column_count	- Number of columns the data needs at least
#	  * delimiter			- Column delimiter (default tab)
#		db 					- Database handle
#
sub new {
	my $class = shift;
	my $args = shift;

	my $self = {};

	$self->{'filehandle'} = $args->{'filehandle'} || die "Need filehandle";
	$self->{'temp_table'} = $args->{'temp_table'} || die "Need temp table name";
	$self->{'mapping_selection'} = $args->{'mapping_selection'} || die "Need mapping dropdown options";
	$self->{'clear_existing_data'} = $args->{'clear_existing_data'} || 0;
	$self->{'min_column_count'} = $args->{'min_column_count'} || die "Need minimum column count";
	$self->{'db'} = $args->{'db'} || die "Need reference to database";
	$self->{'delimiter'} = $args->{'delimiter'} || "\t";


	bless $self, $class;

	return $self;
}


# Parse the data supplied and load it into a temporary table in 
#	the database for later migration
# ARGUMENTS:   0  - mapping options [array ref of hash refs]
# RETURNS:     response details [hash ref]
sub parse_and_load_data {
	my $self = shift;
	my $options = shift;

	my $result_status = $self->_parse_data();

	if (defined $result_status) {
		return $result_status;
	}

	if ($self->{'file_details'}->{'number_of_rows'} < 1) {
		my $response = {
			'error' => 1,
			'error_message' => 'No data in file',
		};

		return $response;
	}

	return $self->_load_data();
}


# Open the filehandle and read in all the data
# ARGUMENTS:	NONE
# RETURNS		0  - file details [hash ref]
#				1  - parsed lines [array]
sub _parse_data {
	my $self = shift;

	unless ($self->{'filehandle'}) {
		my $response = {
			'error' => 1,
			'error_message' => 'Could not process file.',
		};

		return $response;
	}

	my $read_header_line = 0;
	$self->{'file_details'} = {};
	my @lines;

	my $delimiter = $self->{'delimiter'};

	my $filehandle = $self->{'filehandle'};

	while (my $line = <$filehandle>) {
		my @columns = split $delimiter, $line;
		chomp $columns[-1];

		if (!$read_header_line) {
			$read_header_line = 1;
			$self->{'file_details'}->{'number_of_columns'} = scalar @columns;
			$self->{'file_details'}->{'header_columns'} = \@columns;
			$self->{'file_details'}->{'column_length'} = ();

			# Need a minimum number of columns to insert
			if ($self->{'file_details'}->{'number_of_columns'} < $self->{'min_column_count'}) {
				my $response = {
					'error' => 1,
					'error_message' => "Column count is incorrect, need more columns",
				};
				return $response;
			}

			next; # No need to add the header lines for insert
		}

		if (scalar @columns < $self->{'file_details'}->{'number_of_columns'}) {
			# Number of items does not match number of columns
			next;
		}

		# remove leading and trailing spaces
		foreach my $count (0 .. $#columns) {
			$columns[$count] =~ s/^\s+|\s+$//g;
		}
		my $index = 0;
		for my $column (@columns) {
			# If the column is empty, make sure that the length is at least one otherwise table create error
			if (!defined $self->{'file_details'}->{'column_length'}[$index] || 
						$self->{'file_details'}->{'column_length'}[$index] < length($column)) {
				$self->{'file_details'}->{'column_length'}[$index] = length($column) || 1;
			}

			$index++;
		}

		push @lines, \@columns;
	}

	close $filehandle;

	$self->{'file_details'}->{'number_of_rows'} = scalar @lines;

	$self->{'lines'} = \@lines;

	return undef;
}


# Insert the parsed data into the temporary table in the database
# ARGUMENTS:  0  - file details [hash ref]
#			  1  - parsed lines [array ref]
# RETURNS:   response details [hash ref]
sub _load_data {
	my $self = shift;
	my @lines = @{$self->{'lines'}};

	my $table = $self->{'temp_table'};

	$self->{'db'}->drop_temp_table($table);

	my $sql = "CREATE TABLE " . $self->{'temp_table'} . " ( ";

	my @columns_sql;
	for my $index (0 .. ($self->{'file_details'}->{'number_of_columns'}-1)) {
		my $length = $self->{'file_details'}->{'column_length'}[$index];
		push @columns_sql, "\ncol$index VARCHAR($length) NOT NULL";
	}

	$sql .= join(',', @columns_sql);
	$sql .= "\n)";

	$self->{'db'}->execute($sql);

	my $insert_sql = "INSERT INTO $table VALUES(" . '?,' x $self->{'file_details'}->{'number_of_columns'};
	$insert_sql =~ s/,\s*$//;

	$insert_sql .= ')';

	for my $line (@lines) {
		$self->{'db'}->execute($insert_sql, @{$line});
	}

	my $mappingOptions = [];

	for my $index (0 .. ($self->{'file_details'}->{'number_of_columns'}-1)) {
		my $dropdown = {};

		$dropdown->{'options'} = $self->{'mapping_selection'};
		$dropdown->{'header'} = $self->{'file_details'}->{'header_columns'}->[$index];

		push @{$mappingOptions}, $dropdown;
	}

	my $response = {
		'error' => 0,
		'rowCount' => $self->{'file_details'}->{'number_of_rows'},
		'rows' => [splice @lines, 0, ($self->{'file_details'}->{'number_of_rows'} < 20) ? $self->{'file_details'}->{'number_of_rows'} : 20],
		'columnCount' => $self->{'file_details'}->{'number_of_columns'},
		'mappingOptions' => $mappingOptions,
		'deleteTable' => $self->{'clear_existing_data'},
	};

	return $response;

}


1;