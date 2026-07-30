#!/bin/perl

# Update Presenting Problems in Harris PulseCheck
# Author: Jonathan Rudolph
# Date: 2018-03-08


use strict;
use warnings;

use Data::Dumper; $Data::Dumper::Sortkeys = 1; $Data::Dumper::Useqq = 1;
use DBI;

# Data store variables
my %db_content;
my %txt_content;

my %age_groups = (
	 '0' => { 'min' =>     0, 'max' =>     0 }, # Unknown
	 '1' => { 'min' =>     1, 'max' =>    56 }, # Newborn,    0-8wk
	 '2' => { 'min' =>    57, 'max' =>   168 }, # Infant-1,   8-24wk
	 '3' => { 'min' =>   169, 'max' =>   730 }, # Infant-2,   6-24mo
	 '4' => { 'min' =>   731, 'max' =>  2557 }, # Child-1,    2-7yr
	 '5' => { 'min' =>  2558, 'max' =>  4383 }, # Child-2,    7-12yr
	 '6' => { 'min' =>  4384, 'max' =>  6209 }, # Adolescent, 12-17yr
	 '7' => { 'min' =>  6210, 'max' => 14610 }, # Adult-1,    17-40yr
	 '8' => { 'min' => 14611, 'max' => 20088 }, # Adult-2,    40-55yr
	 '9' => { 'min' => 20089, 'max' => 27393 }, # Adult-3,    50-75yr
	'10' => { 'min' => 27394, 'max' => 46355 }, # Elder,      75yr+
);

my $problem_file = 'CC150000/rev_problem.txt';
my $age_file     = 'CC150000/rev_problem_age.txt';
my $sql_file     = 'lynx_problem_list_data.sql';

my $dbh = DBI->connect('dbi:ODBC:ibex') or die "Cannot connect to ibex: $DBI::errstr: $!";


## Read in the data from the ibex database
my $sql = "select problem_id, parent_id, levelone_id, guid, sequence_nbr, title, description,
                  clinical_suggestion, vl_maximum, male, female, min_days, max_days, status
           from   lynx_problem
";
my $sth = $dbh->prepare($sql) or die $dbh->errstr();
$sth->execute() or die $sth->errstr();
while (my $row = $sth->fetchrow_hashref()) {
	#print "row: " . Dumper $row;
	$db_content{$row->{'problem_id'}} = $row;
}
$sth->finish();

## Read in the data from the lynx 'text' TDV. Beware null bytes.
open(my $fh, '<:raw', $problem_file) or die "Couldn't open problem file $problem_file for reading: $!";
my $buffer = '';
while (!eof $fh) {
	my @cols;
	COLS: while (scalar(@cols) < 22) {
		my $char;
		while ($buffer !~ /\t$/) {
			#last if eof($fh);
			if (read($fh, $char, 1) == 0) {
				#print "read returned 0\n";
				last COLS; # eof
			}
			next if $char eq "\0"; # skip null bytes (empty fields)
			last if $char eq "\t"; # Found full field, don't add the \t to the buffer
			$buffer .= $char;
		}
		# Their 'txt' file also contains some extra CRLF chars in fields like descriptions
		# You can see how it affects the file when you open it in Excel
		$buffer =~ s/^[\r\n\s]+//; # trim leading whitespace
		$buffer =~ s/[\r\n\s]+$//; # trim trailing whitespace
		#print "Read a whole field: '$buffer'\n";
		push @cols, $buffer;
		$buffer = ''; # Clear the buffer
	}
	last if !@cols;
	#print "Cols: " . join(', ', @cols) . "\n";
	my ( ## From rev_problem_schema.xml.  Could probably process that file, and make this dynamic...
		$problem_id, $parent_id, $sequence_nbr, $title, $description, $clinical_suggestion, $triage_level_id, $cause_id,
		$vl_maximum, $vl_typical, $protocol_complete, $question_complete, $tips_complete, $guide_complete, $specialist,
		$has_protocol, $male, $female, $enabled, $content, $guid, $icd9_id, $icd9_diff_set_id
	) = @cols;
	if ($problem_id !~ /^\d+$/) { # should always be a number
		print "Problem with record: " . Dumper \@cols;
		print "This could mean the file structure has changed. Please investigate.\n";
		exit 0;
	}
	next if $content ne 'EP'; # Presenting problems only
	my $hashref = {
		'problem_id'          => $problem_id,
		'parent_id'           => $parent_id,
		'guid'                => $guid,
		'sequence_nbr'        => $sequence_nbr,
		'title'               => $title,
		'description'         => $description,
		'clinical_suggestion' => $clinical_suggestion,
		'vl_maximum'          => $vl_maximum || 0, # default to 0 if undef/blank
		'male'                => $male,
		'female'              => $female,
		'status'              => $enabled == 0 ? 'I' : 'A',
	};
	$txt_content{$problem_id} = $hashref;
}
close $fh;

# Calculate the levelone_id (last parent before 0) via recursion
foreach my $problem_id (keys %txt_content) {
	$txt_content{$problem_id}{'levelone_id'} = get_levelone($problem_id);
}

## Read in and assign the age data for these problems
open($fh, '<', $age_file) or die "Couldn't open age file $age_file for reading: $!";
while (my $line = <$fh>) {
	chomp $line; # heh.. important!
	my ($problem_id, $age_group) = split(/\t/, $line);
	next if !exists $txt_content{$problem_id}; # skip ones we don't need (non-EP types)
	if (!exists $txt_content{$problem_id}{'min_days'} || $txt_content{$problem_id}{'min_days'} > $age_groups{$age_group}{'min'}) {
		$txt_content{$problem_id}{'min_days'} = $age_groups{$age_group}{'min'};
	}
	if (!exists $txt_content{$problem_id}{'max_days'} || $txt_content{$problem_id}{'max_days'} < $age_groups{$age_group}{'max'}) {
		$txt_content{$problem_id}{'max_days'} = $age_groups{$age_group}{'max'};
	}
}
close $fh;


print "There are " . scalar(keys %db_content)  . " rows in the database.\n";
print "There are " . scalar(keys %txt_content) . " rows in the text file.\n";

# Compare and see where changes need to be made
my @d_ids = sort {$a <=> $b} keys %db_content;
my @t_ids = sort {$a <=> $b} keys %txt_content;
my @matches; # list of items that are not changed
my %updates; # hash of items that need updates
my @adds;    # list of items that are new
while (scalar @d_ids || scalar @t_ids) {
	my ($d, $t) = (shift @d_ids, shift @t_ids);
	#print "Checking $d against $t...\n";
	if (!defined $d and !defined $t) {
		print "Content exhausted. All done comparing.\n";
		last;
	} elsif ((defined $d && defined $t) && $d == $t)  {
		# IDs match, see if content matches
		if (my %changes = compare_hashes($d)) {
			# compare hashes
			#print "$d has $changes changes.\n";
			foreach my $change (keys %changes) {
				$updates{$d}{$change} = $changes{$change};
			}
		} else {
			push @matches, $d;
		}
	} elsif ((!defined($d) && defined($t)) || $d > $t) {
		# Text content snuck in a new one
		if (!$txt_content{$t}{'description'}) {
			print "Problem ID $t - New Header titled '$txt_content{$t}{'title'}'\n";
		} else {
			print "Problem ID $t - New content titled '$txt_content{$t}{'title'}'\n";
		}
		push @adds, $t;
		unshift @d_ids, $d;
	} elsif ((!defined $t && defined $d) || $d < $t) {
		# TXT seems to have deleted one?
		print "Problem ID $d missing from TXT records. We will inactivate.\n";
		$txt_content{$d} = $db_content{$d}; # Copy the db values to the txt values
		$txt_content{$d}{'status'} = 'I'; # Inactivate it
		$updates{$d}{'status'} = 'I';
		unshift @t_ids, $t;
		next;
	} else {
		print "\nUnknown possibility. Please check for sunspots.\n";
		exit 0;
	}
}

print scalar(@matches) . " record(s) do not need changes.\n";
print scalar(@adds)    . " record(s) set to be added: " . join(', ', @adds) . "\n";
print scalar(scalar keys %updates) . " record(s) set to be updated: " . join(', ', sort {$a <=> $b} keys %updates) . "\n";

open ($fh, '>', $sql_file) or die "Couldn't open $sql_file for writing: $!";
# Write file header info
foreach my $update (sort {$a <=> $b} keys %updates) {
	my $changes = join(', ', keys $updates{$update});
	print $fh "-- Updated: $update: '$txt_content{$update}{'title'}' ($changes)\n";
}
print $fh "\n";
foreach my $add (@adds) {
	print $fh "-- Added: $add: '$txt_content{$add}{'title'}'\n";
}
print $fh "\n\n";

# Write SQL statements to the file
#print $fh "-- Statements for content updates\n";
#foreach my $update (sort {$a <=> $b} keys %updates) {
#	my @sets;
#	foreach my $key (sort keys $updates{$update}) {
#		my $val = $updates{$update}{$key};
#		$val = $dbh->quote($val) if $val !~ /^\d+$/;
#		push @sets, "$key = $val";
#	}
#	print $fh "UPDATE [dbo].[lynx_problem] SET\n  " . join(",\n  ", @sets) . "\nWHERE problem_id = $update;\n";
#}
#print $fh "\n";
#print $fh "-- Statements for content additions\n";
#foreach my $add (@adds) {
#	$txt_content{$add}{'min_days'}   =     1 if !exists $txt_content{$add}{'min_days'};
#	$txt_content{$add}{'max_days'}   = 46355 if !exists $txt_content{$add}{'max_days'};
#	my @columns = sort keys $txt_content{$add};
#	push @columns, 'changedate'; # important for tracking
#	my $cols = join(', ', @columns);
#	my @vals;
#	foreach my $col (@columns) {
#		if (defined $txt_content{$add}{$col}) {
#			if ($txt_content{$add}{$col} !~ /^\d+$/) {
#				push @vals, $dbh->quote( $txt_content{$add}{$col} );
#			} else {
#				push @vals, $txt_content{$add}{$col};
#			}
#		}
#	}
#	push @vals, 'cast(getdate() as date)';
#	my $vals = join(', ', @vals);
#	print $fh "INSERT INTO [dbo].[lynx_problem] ($cols) VALUES ($vals);\n";
#}

print $fh "DELETE FROM [dbo].[lynx_problem]\n";
print $fh "GO\n";
foreach my $problem_id (sort {$a <=> $b} keys %txt_content) {
	$txt_content{$problem_id}{'min_days'}   =     1 if !exists $txt_content{$problem_id}{'min_days'};
	$txt_content{$problem_id}{'max_days'}   = 46355 if !exists $txt_content{$problem_id}{'max_days'};
	my @columns = sort keys $txt_content{$problem_id};
	push @columns, 'changedate'; # important for tracking
	my $cols = join(', ', @columns);
	my @vals;
	foreach my $col (@columns) {
		if (defined $txt_content{$problem_id}{$col}) {
			if ($txt_content{$problem_id}{$col} !~ /^\d+$/) {
				push @vals, $dbh->quote( $txt_content{$problem_id}{$col} );
			} else {
				push @vals, $txt_content{$problem_id}{$col};
			}
		}
	}
	push @vals, 'cast(getdate() as date)';
	my $vals = join(', ', @vals);
	print $fh "INSERT INTO [dbo].[lynx_problem] ($cols) VALUES ($vals);\n";
}

close $fh;
print "Finished writing SQL update file $sql_file\n";

print "Done.\n";
exit 0;


## Support procedures

# Top level 0 is 'E/POINT', which is problem_id 3270
sub get_levelone {
	my $problem_id = shift;
	return 3270 if $problem_id == 3270; # just in case
	if (!defined $txt_content{$problem_id}{'parent_id'}) {
		print "get_levelone: txt content for problem_id $problem_id: " . Dumper $txt_content{$problem_id};
		exit 0;
	}
	return $problem_id if $txt_content{$problem_id}{'parent_id'} == 3270; # Found level one
	#print "Recursing problem_id $problem_id on parent $txt_content{$problem_id}{'parent_id'}..\n";
	return get_levelone($txt_content{$problem_id}{'parent_id'}); # recurse
}

sub compare_hashes {
	my ($problem_id) = shift;
	my %changes; # add keys with changes
	#print "$problem_id from db: " . Dumper $db_content{$problem_id};
	#print "$problem_id from txt: " . Dumper $txt_content{$problem_id};
	foreach my $key (keys %{ $db_content{$problem_id} }) {
		next if $key eq 'problem_id';
		if ("$db_content{$problem_id}{$key}" eq "$txt_content{$problem_id}{$key}") { # coerce to strings so we don't have to do multiple == and eq
			next; # no need to comment
		} else {
			$changes{$key} = $txt_content{$problem_id}{$key};
			# Needs to be changed in the DB
			if ($key eq 'status') {
				print "Problem ID $problem_id status change: $db_content{$problem_id}{$key} to $txt_content{$problem_id}{$key}\n";
			} elsif ($key eq 'clinical_suggestion' || $key eq 'description' || $key eq 'title') {
				print "Problem ID ${problem_id}'s $key has a text change.\n";
			} elsif ($key eq 'vl_maximum') {
				print "Problem ID ${problem_id}'s $key changed from $db_content{$problem_id}{$key} to $txt_content{$problem_id}{$key}.\n";
			} else {
				print "Problem ID $problem_id has a new value for '$key':\n$db_content{$problem_id}{$key}\n-->\n$txt_content{$problem_id}{$key}\n";
			}
		}
	}
	return %changes;
}
