package IBEX::Upload::Process;
use strict;
use warnings;


sub new {
	my ($class, $args) = @_;

	my $self = {};

	$self->{'temp_table'} = $args->{'temp_table'} || die "Need temp_table";
	$self->{'number_of_columns'} = $args->{'number_of_columns'} || die "Need number_of_columns";
	$self->{'delete_table'} = $args->{'delete_table'} || 0;
	$self->{'db'} = $args->{'db'} || die "Need db reference";
	$self->{'columns'} = $args->{'columns'} || die "Need columns hash";
	$self->{'sql'} = $args->{'sql'} || die "Need sql hash";
	$self->{'existing_data'} = [];
	$self->{'defaults'} = $args->{'defaults'} || undef;

	for my $index (0 .. $self->{'number_of_columns'} - 1) {
		$self->{'col' . $index} = $args->{'cols'}[$index];
	}

	bless $self, $class;

	return $self;
}

sub process_upload {
	my ($self) = @_;
	my $db = $self->{'db'};

	my $column_mappings = $self->_get_column_mappings();

	if (ref $column_mappings ne 'ARRAY') {
		return $column_mappings;
	}

	$self->{'summary'} = {
		'totalRows' => 0,
		'insertedRows' => 0,
		'failedRows' => 0,
		'lines' => [],
		'columnMapping' => $column_mappings,
		'clearTable' => 0,
		'otherRows' => 0,
		'otherRowName' => $self->{'sql'}->{'other_entry_name'},
	};

	$self->_retrieve_existing_table($self->{'sql'}->{'select_existing'}) if $self->{'sql'}->{'select_existing'};
	$self->_delete_existing_table();

	my @rows;
	my $row;
	my $line = 1;
	# Split into 2 loops because our db object is not smart enough:
	#     -> second query will wipe out the first query resulting in endless loop if a dup row happens
	while ($row = $db->select_rows($self->{'sql'}->{'select'})) {
		push @rows, $row;
	}

	my $line_info;
	my %existing_data;
	my $max_col_element = $self->{'number_of_columns'} - 1;
	my %cols_to_skip = map {$_=>1} grep {$column_mappings->[$_]->{'column'} eq 'skip'} (0 .. $max_col_element);
	for $row (@rows) {
		$line++;

		my @sorted_row;

		for my $index (0 .. $max_col_element) {
			next if $cols_to_skip{$index}; # don't add columns that are to be skipped
			push @sorted_row, {'column' => 'col' . $index, 'value' => $row->{'col' . $index}};
		}

		$line_info = {
			'line' => $line,
			'details' => \@sorted_row,
			'messages' => [],
			'error_columns' => [],
			'result' => 'insert',
		};

		# Validate the data
		$self->_validate_data(\$line_info, $row);

		if ($line_info->{'result'} eq 'error') {
			push @{$self->{'summary'}->{'lines'}}, $line_info;
			$self->{'summary'}->{'failedRows'}++;
			my $num_cols = $self->{'number_of_columns'};                
			foreach my $col (@{$self->{'defaults'}}) {
				push @{$line_info->{'details'}}, {'column' => 'col'.$num_cols, 'value' => ''};
			}
			next;
		}

		# Transform the data as needed
		$self->_transform_data($row);

		# Check for updates - currently only demographics - may need to add hashref check
		if (ref $self->{'sql'}->{'update'} eq 'ARRAY') {
			%existing_data = keys %existing_data ? %existing_data : map {$_->{$self->{'sql'}->{'key'}} => $_} @{$self->{'existing_data'}};
			if ($self->_need_update(\$line_info, $row, $self->{'sql'}, \%existing_data)) {
				foreach my $sql (@{ $self->{'sql'}->{'update'} }) {
					$self->_update_database(\$line_info, $row, $sql);
				}
				push @{$self->{'summary'}->{'lines'}}, $line_info;
				next;
			} elsif ($line_info->{'result'} eq 'error') {
				# Should we do something different here?
				push @{$self->{'summary'}->{'lines'}}, $line_info;
				next;
			}
		}

		# Do the inserts on 1 or more tables
		if (ref $self->{'sql'}->{'insert'} eq 'HASH') {
			$self->_insert_data_into_database(\$line_info, $row, $self->{'sql'}->{'insert'});
		} 
		else {
			for my $sql (@{ $self->{'sql'}->{'insert'} }) {
				$self->_insert_data_into_database(\$line_info, $row, $sql);
			}
		}

		push @{$self->{'summary'}->{'lines'}}, $line_info;

	}

	my $add_column;
	if (@{$self->{'existing_data'}}) {
		my $line_hash = $self->_process_existing_table($self->{'existing_data'}, \@rows, $line, $self->{'columns'});
		$add_column = @{$line_hash};
		$self->{'summary'}->{'otherRows'} = @{$line_hash};
		my @line_array = @{$line_hash};
		push @{$self->{'summary'}->{'lines'}}, @line_array;
	}
	# columnMapping column added inside sub select_existing_processing()
#	if ($add_column) {
#		push @{$self->{'summary'}->{'columnMapping'}}, {'position' => @{$self->{'summary'}->{'columnMapping'}}, 'column' => $self->{'defaults'}->[0]->{'column'}}; 
#	}

	$self->{'summary'}->{'totalRows'} = $db->select_row($self->{'sql'}->{'count_sql'})->{'total'};

	my $return = $db->drop_temp_table($self->{'temp_table'});

	return $self->{'summary'};
}

sub _get_column_mappings {
	my ($self) = @_;

	my @column_mappings = ();

	for my $index (0 .. $self->{'number_of_columns'} - 1) {
		push @column_mappings, { 'position' => $index,
								 'column' => $self->{'col' . $index}
							};
	}

	for my $column (@column_mappings) {
		if ($column->{'column'} eq 'skip') {
			next;
		}

		for my $col (keys $self->{'columns'}) {
			if ($column->{'column'} eq $col) {
				$self->{'columns'}->{$col}->{'position'} = $column->{'position'};
				last;
			}
		}
	}

	for my $column (keys $self->{'columns'}) {
		if ($self->{'columns'}->{$column}->{'position'} == -1) {
			return {
				'error' => 1,
				'error_message' => $column . " column mapping is required."
			};
		}
	}

	return \@column_mappings;
}

sub _validate_data {
	my ($self, $line_info, $row) = @_;

	while(my ($column_name, $column) = each %{ $self->{'columns'} }) {
		unless (exists $column->{'validate'} && $column->{'position'} >= 0) {
			next;
		}

		my $value = $row->{'col' . $column->{'position'}};

		my $error_message = $column->{'validate'}($value);

		if(defined $error_message) {
			push @{$$line_info->{'messages'}}, $error_message;
			push @{$$line_info->{'error_columns'}}, 'col' . $column->{'position'};
			$$line_info->{'result'} = 'error';			
		}

	}
}

sub _transform_data {
	my ($self, $row) = @_;

	while(my ($column_name, $column) = each %{ $self->{'columns'} }) {
		# Remove trailing new line char for the last delimited value
		#   (we don't actually know the last position column so do it on all values)

		next if $column->{'position'} < 0;
		my $value = $row->{'col' . $column->{'position'}};

		if (exists $column->{'get_value'}) {
			$row->{'col' . $column->{'position'}} = $column->{'get_value'}($value);
		}
	}

}

sub _conditional_sql_run {
	my ($self, $sql, $row) = @_;

	if (exists $sql->{'conditional_run'}) {
		return $sql->{'conditional_run'}($self->{'columns'}, $row);
	}

	return 1;
}

sub _get_sql_params {
	my ($self, $sql, $row) = @_;

	my @sql_params;

	for my $param (@{ $sql->{'order'} }) {
		push @sql_params, ($self->{'columns'}->{$param}->{'position'} >= 0 ? $row->{'col' . $self->{'columns'}->{$param}->{'position'}} : undef);
	}

	return @sql_params;
}

sub _delete_existing_table {
	my ($self) = @_;

	if ($self->{'delete_table'} != 1) {
		return;
	}

	$self->{'summary'}->{'clearTable'} = 1;
	$self->{'summary'}->{'deletedRows'} = $self->{'db'}->select_row($self->{'sql'}->{'count_sql'})->{'total'};
	$self->{'db'}->execute($self->{'sql'}->{'delete'});
	
}

sub _insert_data_into_database {
	my ($self, $line_info, $row, $sql) = @_;

	if ($self->_conditional_sql_run($sql, $row) == 0) {
		return;
	}

	my $status = $self->{'db'}->execute($sql->{'sql'}, $self->_get_sql_params($sql, $row));

	if (exists $sql->{'summary_statement'} && $sql->{'summary_statement'} == 1) {
		if ($status == 0) {
			if ($self->{'db'}->error()->{'num'} == 2601) {
				$$line_info->{'result'} = 'duplicate';
			} elsif ($self->{'db'}->error()->{'num'} == 2627 && @{$self->{'existing_data'}}) {
				$self->_handle_constraints($line_info, $self->{'existing_data'}, $row);
			} else {
				$$line_info->{'result'} = 'error';
			}
			unless ($self->{'db'}->error()->{'num'} == 2627 && @{$self->{'existing_data'}}) {
				$self->{'summary'}->{'failedRows'}++;
				my $num_cols = $self->{'number_of_columns'};                
				foreach my $col (@{$self->{'defaults'}}) {
					push @{$$line_info->{'details'}}, {'column' => 'col'.$num_cols, 'value' => ''};
				}
			}
		}
		else {
			if (ref $self->{'defaults'} eq 'ARRAY') {
				my $col_pos = $self->{'number_of_columns'} - 1;                
				foreach my $col (@{$self->{'defaults'}}) {
					push @{$$line_info->{'details'}}, {'column' => 'col'.$col_pos, 'value' => $col->{'value'}};
				}
			}
			$$line_info->{'result'} = 'insert';
			$self->{'summary'}->{'insertedRows'}++;
		}
	}
}

sub _retrieve_existing_table {
	my ($self, $sql) = @_;
	
	my @rows;
	while (my $row = $self->{'db'}->select_rows($sql)) {
		push @rows, $row;
	}

	$self->{'existing_data'} = \@rows;
	return;
}

sub _process_existing_table {
	my ($self, $existing_data, $new_data, $line_num, $columns) = @_;
	
	my $ret;
	my $sub = $self->{'sql'}->{'select_existing_processing'};
	if (@{$existing_data}) {
		$ret = $sub->($existing_data, $new_data, $line_num, $columns);
	}
	return $ret;
}

sub _handle_constraints {
	my ($self, $line_info, $existing_data, $new_data) = @_;

	my (@cols, %skips);
	my $count = 0;
	foreach my $col (@{$self->{'summary'}->{'columnMapping'}}) {
		if ($col->{'column'} eq 'skip') {
			$skips{$count} = 1;
		} else {
			push @cols, $col->{'column'};
		}
		$count++;
	}

	my @new;
	foreach my $colkey (keys %{$new_data}) {
		next if $colkey !~ /^col(\d+)$/;
		next if $skips{$1};
		$new[$1] = $new_data->{$colkey};
	}

	my ($update, $found, $notfound, @old);
	$count = -1;
	foreach my $new (@new) {
		$found = 0;
		$count++;
		foreach my $old (@{$existing_data}) {
			if ( $old->{$cols[$count]} eq $new) {
				$found = 1;
				@old = map {$old->{$_}} @cols;
				last;
			}
		}
		$notfound = 1 unless $found;
		if (defined $old[0] && $notfound) {
			$update = 1;
			last;
		}
	}

	if ($update) {
		my $status = $self->{'db'}->execute($self->{'sql'}->{'update'}, @new, @old);
		if ($status == 0) {
			$$line_info->{'result'} = 'duplicate';
			$self->{'summary'}->{'failedRows'}++;
		} else {
			$self->{'summary'}->{'insertedRows'}++;
		}
	} else { # shouldn't happen but just in case
		$$line_info->{'result'} = 'duplicate';
		$self->{'summary'}->{'failedRows'}++;
	}

	return;
}

sub _need_update {
	my ($self, $line_info, $row, $sql, $existing_data) = @_;

	# Check if there's a matching key field value in the existing data
	# If a match is found, check if all the fields match
	my $found_it;

	my $key_value = $row->{'col' . $self->{'columns'}->{$sql->{'key'}}->{'position'}};
	return unless defined $existing_data->{$key_value};
	my $exist_row = $existing_data->{$key_value};
	my $exact = 1;

	foreach my $param (keys %{$exist_row}) {
		my $position = $self->{'columns'}->{$param}->{'position'};
		if ($position < 0) {
			if ($exist_row->{$param} =~ /\S/) {
				$exact = 0;
				last;
			} else {
				next;
			}
		}

		next if ($exist_row->{$param} eq $row->{'col' . $position})
			|| ($exist_row->{$param} !~ /\S/ && $row->{'col' . $position} !~ /\S/);
		$exact = 0;
		last;
	}
	if ($exact) {
		if (ref $self->{'defaults'} eq 'ARRAY') {
			my $col_pos = $self->{'number_of_columns'} - 1;                
			foreach my $col (@{$self->{'defaults'}}) {
				push @{$$line_info->{'details'}}, {'column' => 'col'.$col_pos, 'value' => $col->{'value'}};
			}
		}
		push @{$$line_info->{'messages'}}, 'Duplicate';
		$$line_info->{'result'} = 'error';
		$self->{'summary'}->{'failedRows'}++;
		return;
	}

	return 1;
}

sub _update_database {
	my ($self, $line_info, $row, $sql) = @_;

	# If there's a delete defined, execute it before the insert (they are paired). No harm if there's nothing to delete.
	if ( $sql->{'delete'} ) {
		my @sql_params = map {$row->{'col' . $self->{'columns'}->{$_}->{'position'}}} @{ $sql->{'delete_order'} };
		my $status = $self->{'db'}->execute($sql->{'delete'}, @sql_params);
	}

	if ($self->_conditional_sql_run($sql, $row) == 0) {
		return;
	}

	my $status = $self->{'db'}->execute($sql->{'sql'}, $self->_get_sql_params($sql, $row));
	
	if (exists $sql->{'summary_statement'} && $sql->{'summary_statement'} == 1) {
		if ($status == 0) {
			$$line_info->{'result'} = 'error';
			unless (@{$self->{'existing_data'}}) {
				$self->{'summary'}->{'failedRows'}++;
			}
		}
		else {
			$$line_info->{'result'} = 'insert';
			$self->{'summary'}->{'insertedRows'}++;
		}
	}
	return;
}

1;