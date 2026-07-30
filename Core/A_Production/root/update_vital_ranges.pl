use strict;

use IBEX::DB;

my $DB  = IBEX::DB::opendb_DBI();
my $idb = IBEX::DB->allocate($DB);

my $basename = $0;
(my $log_file = $basename) =~ s/\.(pl|txt)$/.log/;
open my $log, '>>', $log_file;
print $log "=====\nNew run at ", scalar(localtime), "\n";

my @sites;
while (my $res = $idb->select_rows('SELECT * FROM org')) {
  push @sites, $res->{'site'};
}

my @vital_range_names = ('Panic low', 'Normal low', 'Normal high', 'Panic high');
my %vital_range_types;
for my $type (@vital_range_names) {
  while (my $res = $idb->select_rows(qq{SELECT id FROM vital_range_types WHERE name='$type'})) {
    $vital_range_types{$type} = $res->{'id'};
    print $log "Got id of $vital_range_types{$type} for type '$type'.\n";
    die "No valid id for type $type, " unless $vital_range_types{$type};
  }
}

my @vital_names = ('BP Systolic', 'BP Diastolic', 'Pulse', 'Respiration', 'Temperature', 'Pain', 'O2 Saturation', 'Weight (kg)', 'MAP', 'End-Tidal CO2');
my %vital_types;
for my $type (@vital_names) {
  while (my $res = $idb->select_rows(qq{SELECT id FROM vital_types WHERE name='$type'})) {
    $vital_types{$type} = $res->{'id'};
    print $log "Got id of $vital_types{$type} for type '$type'.\n";
    die "No valid id for type $type, " unless $vital_types{$type};
  }
}

my %vital_data;
my $current_name;
while (<DATA>) {
  next unless /\S/;
  chomp;
  if ($_ =~ /[^0-9. ]/ && $_ !~ /NULL/) {
    die "Default data includes an unrecognized type $_, " unless exists $vital_types{$_};
    $current_name = $_;
    next;
  }
  my @fields = split(' ', $_);
  my $age_range = "$fields[0]-$fields[1]";
  @{$vital_data{$current_name}{$age_range}}{map {$vital_range_types{$_}} @vital_range_names} = @fields[2..5];
}

my @update_fields = qw(site typeId rangeTypeId ageStart ageEnd);

for my $site (@sites) {
  for my $type (keys %vital_data) {
    my %seen_range;
    my @res_list;
    while (my $res = $idb->select_rows(q{SELECT * FROM vital_ranges WHERE site=? AND typeId=? ORDER BY ageStart, rangeTypeId}, $site, $vital_types{$type})) {
      push @res_list, $res;
    }
    for my $res (@res_list) {
      my $age_range = "$res->{'ageStart'}-$res->{'ageEnd'}";
      if (exists $vital_data{$type}{$age_range}) {
        next if $vital_data{$type}{$age_range}{$res->{'rangeTypeId'}} eq 'NULL';
        my $sql = q{UPDATE vital_ranges SET value=? WHERE } . join(' AND ', map {"$_=?"} @update_fields);
        execute_sql($sql, $vital_data{$type}{$age_range}{$res->{'rangeTypeId'}}, map {$res->{$_}} @update_fields);
        $seen_range{$age_range}++;
      } else {
        my $sql = q{DELETE FROM vital_ranges WHERE id=?};
        execute_sql($sql, $res->{'id'});
      }
    }
    for my $age_range (keys %{$vital_data{$type}}) {
      next if $seen_range{$age_range};
      $age_range =~ /(\d+)-(\d+)/;
      my $age_start = $1;
      my $age_end   = $2;
      for my $range_type_id (values %vital_range_types) {
        next if $vital_data{$type}{$age_range}{$range_type_id} eq 'NULL';
        my $sql = q{INSERT INTO vital_ranges (} . join(',', @update_fields, 'value') . q{) VALUES (} . join(',', ('?') x (scalar(@update_fields)+1)) . q{)};
        execute_sql($sql, $site, $vital_types{$type}, $range_type_id, $age_start, $age_end,
                    $vital_data{$type}{$age_range}{$range_type_id});
      }
    }
  }
}

sub execute_sql {
  my $sql = shift;
  my @parameters = @_;

  print $log "Executing sql:\n$sql\nParameters: ", join(', ', @parameters), "\n";
  $idb->execute($sql, @parameters);
  print $log "Error was ", $idb->error(), "\n" if $idb->error();
}

__DATA__
BP Systolic
     0     7 80 100 140 210
     7    14 80 100 140 210
    14    21 80 100 140 210
    21    30 80 100 140 210
    30    90 80 100 140 210
    90   180 80 100 140 210
   180   270 80 100 140 210
   270   365 80 100 140 210
   365   450 80 100 140 210
   450   540 80 100 140 210
   540   630 80 100 140 210
   630   730 80 100 140 210
   730   900 80 100 140 210
   900  1080 80 100 180 210
  1080  1440 80 100 180 210
  1440  2160 80 100 180 210
  2160  2880 80 100 180 210
  2880  3600 80 100 180 210
  3600  4320 80 100 180 210
  4320  5040 80 100 180 210
  5040  5760 80 100 180 210
  5760  6480 80 100 180 210
  6480 47450 80 100 180 210

BP Diastolic
     0     7 50 70 110 130
     7    14 50 70 110 130
    14    21 50 70 110 130
    21    30 50 70 110 130
    30    90 50 70 110 130
    90   180 50 70 110 130
   180   270 50 70 110 130
   270   365 50 70 110 130
   365   450 50 70 110 130
   450   540 50 70 110 130
   540   630 50 70 110 130
   630   730 50 70 110 130
   730   900 50 70 110 130
   900  1080 50 70 110 130
  1080  1440 50 70 110 130
  1440  2160 50 70 110 130
  2160  2880 50 70 110 130
  2880  3600 50 70 110 130
  3600  4320 50 70 110 130
  4320  5040 50 70 110 130
  5040  5760 50 70 110 130
  5760  6480 50 70 110 130
  6480 47450 50 70 110 130

Pulse
     0     7 78  94 160 177
     7    14 85 102 171 187
    14    21 90 107 175 192
    21    30 94 110 177 193
    30    90 96 111 177 192
    90   180 93 109 172 188
   180   270 88 103 166 181
   270   365 84  98 159 174
   365   450 81  95 155 169
   450   540 77  91 152 166
   540   630 74  88 148 163
   630   730 71  86 145 159
   730   900 68  82 141 155
   900  1080 64  79 137 152
  1080  1440 60  75 133 148
  1440  2160 55  69 127 141
  2160  2880 49  63 120 134
  2880  3600 44  58 114 128
  3600  4320 41  54 109 123
  4320  5040 38  51 106 119
  5040  5760 35  48 103 116
  5760  6480 33  46 100 113
  6480 47450 40  50 100 120

Respiration
     0     7 16 25 62 71
     7    14 16 25 62 71
    14    21 16 25 62 71
    21    30 16 25 62 71
    30    90 15 23 60 68
    90   180 14 22 57 65
   180   270 13 21 54 62
   270   365 13 20 52 59
   365   450 13 20 49 56
   450   540 13 19 46 52
   540   630 13 19 43 49
   630   730 13 18 40 44
   730   900 13 18 36 40
   900  1080 14 17 33 36
  1080  1440 14 17 29 32
  1440  2160 13 15 27 29
  2160  2880 12 14 25 28
  2880  3600 11 13 25 27
  3600  4320 10 12 24 26
  4320  5040  9 11 23 25
  5040  5760  8 11 22 24
  5760  6480  8 10 22 24
  6480 47450  8 10 22 24

Temperature
     0     7 93 95 100.3 104
     7    14 93 95 100.3 104
    14    21 93 95 100.3 104
    21    30 93 95 100.3 104
    30    90 93 95 100.3 104
    90   180 93 95 102   104
   180   270 93 95 102   104
   270   365 93 95 102   104
   365   450 93 95 101   104
   450   540 93 95 101   104
   540   630 93 95 101   104
   630   730 92 95 100   104
   730   900 91 95 100   104
   900  1080 90 95 100   105
  1080  1440 90 96 100.4 105
  1440  2160 90 96 100.4 105
  2160  2880 90 96 100.4 105
  2880  3600 90 96 100.4 105
  3600  4320 90 95 101   105
  4320  5040 92 95 101   105
  5040  5760 93 95 101   105
  5760  6480 94 96 101   104
  6480 47450 94 96 102   104

Pain
     0     7 0 0 4 6
     7    14 0 0 4 6
    14    21 0 0 4 6
    21    30 0 0 4 6
    30    90 0 0 4 6
    90   180 0 0 4 6
   180   270 0 0 4 6
   270   365 0 0 4 6
   365   450 0 0 5 7
   450   540 0 0 6 7
   540   630 0 0 6 8
   630   730 0 0 6 8
   730   900 0 0 6 8
   900  1080 0 0 7 9
  1080  1440 0 0 7 9
  1440  2160 0 0 7 9
  2160  2880 0 0 7 9
  2880  3600 0 0 7 9
  3600  4320 0 0 7 9
  4320  5040 0 0 7 9
  5040  5760 0 0 7 9
  5760  6480 0 0 7 9
  6480 47450 0 0 7 9

O2 Saturation
     0     7 90 93 0 0
     7    14 90 93 0 0
    14    21 90 93 0 0
    21    30 90 93 0 0
    30    90 90 93 0 0
    90   180 90 93 0 0
   180   270 90 93 0 0
   270   365 90 93 0 0
   365   450 90 93 0 0
   450   540 90 93 0 0
   540   630 90 93 0 0
   630   730 90 93 0 0
   730   900 90 93 0 0
   900  1080 90 93 0 0
  1080  1440 90 93 0 0
  1440  2160 90 93 0 0
  2160  2880 90 93 0 0
  2880  3600 90 93 0 0
  3600  4320 90 93 0 0
  4320  5040 90 93 0 0
  5040  5760 90 93 0 0
  5760  6480 90 93 0 0
  6480 47450 90 93 0 0

Weight (kg)
     0     7 NULL  1.5   8 NULL
     7    14 NULL  1.5   8 NULL
    14    21 NULL  1.5   8 NULL
    21    30 NULL  1.5   8 NULL
    30    90 NULL  1.5   8 NULL
    90   180 NULL  3.5  11 NULL
   180   270 NULL  3.5  11 NULL
   270   365 NULL  5    13 NULL
   365   450 NULL  5    13 NULL
   450   540 NULL  5    13 NULL
   540   630 NULL  5    13 NULL
   630   730 NULL  5    13 NULL
   730   900 NULL  5    13 NULL
   900  1080 NULL  7    19 NULL
  1080  1440 NULL  7    19 NULL
  1440  2160 NULL 10    35 NULL
  2160  2880 NULL 10    35 NULL
  2880  3600 NULL 10    35 NULL
  3600  4320 NULL 15    75 NULL
  4320  5040 NULL 15    75 NULL
  5040  5760 NULL 15   200 NULL
  5760  6480 NULL 25   230 NULL
  6480 47450 NULL 38   230 NULL
