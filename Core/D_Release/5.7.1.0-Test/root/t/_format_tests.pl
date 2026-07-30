use File::Find;


use constant good => 'All tests successful';
use constant bad => 'FAIL on some tests';

my @tests;
find(\&get_test_files, '.'); 

%TEST_FILES = map{
  my $file = $_;

  my @comments;
  open(TEST_FILE, $file);
  my $line;
  while($line = <TEST_FILE>) {
    if($line =~  /^#.*\S/ && $line !~ /^#+$/) {
      chomp($line);
      push(@comments, $line);
    }
    last if @comments && $line !~ /\S/;
  }
  close(TEST_FILE);

  $file =~ s/\.t$//i;
  $comments = join('\n', @comments);
  $comments =~ s/\"//g;
  ($file, $comments);
} @tests;

my $computer_name = $ENV{'COMPUTERNAME'} || $ENV{'SERVER_NAME'};

open my $test_results_fh, '<', 'test-results.log' or die "Could not open test results log file [test-results.log]: $!";

open my $test_summary_email_fh, '>', 'test-results-email.template' or die "Could not open test results email template: $!";



my @lines = <$test_results_fh>;
my (%test_results, $test_name);
foreach(reverse @lines) {
  chomp;
  
  # Skip the summary reports at the single test level
  if (/^(?:Failed \d+\/\d+|All \d+|No) subtests/i) {
    next;
  }
  
  # Skip input warnings from application_walker.t
  if (/^(?:No checkbox|Input).+application_walker/i) {
    next;
  }
  
  # Skip "constant subroutine redefined" warnings
  if (/^Constant subroutine .+ redefined at/i) {
    next;
  }
  
  # Skip "failed tests: " lines and their failure line numbers in
  # the summary report.
  if (/^\s*Failed tests?:\s+\d+/ || /^\s*(\d+,\s*)+/ || /^\s*Non\-zero exit/ || /^\s*\d+\-\d+/) {
    next;
  }
  
  # Lines like this have the test name. Mark all tests as failed unless
  # this line actually ends with 'ok'.
  if (/^[-\w]+\.{3,}\w/) {
    $test_name = $_;
    $test_results{$test_name}->{'failed'} = 1;
    if (/\.ok$/) {
      $test_results{$test_name}->{'failed'} = 0;
    }
    
  # All other lines are part of some test's output. We probably want to
  # store them.
  } else {    
    # For warnings output lines, do not keep the line in the results if it has
    # already been included
    if ($_ !~ /^#/) {
      next if $test_results{$test_name}->{'seen'}->{$_}++;
    }
    unshift(@{$test_results{$test_name}->{'results'}}, $_);
  }
}

my @new_lines;

# Move the summary to the top and link to failed tests
if (exists $test_results{''} && grep { /Test Summary Report/ } @{$test_results{''}->{'results'}}) {
  push(@new_lines, '<A name="summary_table"></A>');
  foreach(@{$test_results{''}->{'results'}}) {
    if (/^(.+)\.t/) {
      my $test = $1;
      s/\Q$test.t/<A href="#$test">$test<\/A>/;
    }
    push(@new_lines, "$_\n");
  } 
  push(@new_lines, "\n");
  delete $test_results{''};
}


# Show failing tests first, followed by passing tests.
foreach my $test (sort { $test_results{$b}->{'failed'} <=> $test_results{$a}->{'failed'} ||
                        lc $a cmp lc $b } keys %test_results) {
  # Add in test name anchors and a link back to the summary table for failed tests
  my $test_line = $test;
  if ($test =~ /^(.*?)\./) {
    my $name = $1;
    push(@new_lines, qq{<A name="$name"></A>});
    if ($test_results{$test}->{'failed'}) {
      $test_line .= qq{ [<A href="#summary_table">TOP</A>]};
    }
  }  
  push(@new_lines, "$test_line\n");
  if (@{$test_results{$test}->{'results'}}) {
    push(@new_lines, join("\n", @{$test_results{$test}->{'results'}}) . "\n");   
  }
  push(@new_lines, "\n") unless $test =~ /\S/;
}

my @lines = map {
  my $line = $_;
  $line =~ s/<(?!(\/?SPAN|\/?A))/&lt;/gi;
  if($line =~ /^([-\w]+(?:\.t)?)\s*\.{2,40}\s*(?:[a-zA-Z])?/) {
    my $match = $match_url = $1;
    $match_url =~ s/\.t$//i;
    if($computer_name && exists $TEST_FILES{$match_url}) {
      my $add_link = '<A TITLE="'.$TEST_FILES{$match}.'" HREF="http://' . $computer_name . '/t/_web_tests.ibx?' . $match_url . '">' . $match . '</A>';
      $line =~ s/^\Q$match/$add_link/;
    }
  }
  $line;
} @new_lines;

my @results = `ping ross-devmain -n 1`;
my $devmain_ip = 0;
while (my $line = shift @results) {
  unless ($line =~ /^Pinging ross-devmain/) {
    next;
  }

  $line =~ /Pinging ross-devmain.+\[(\d\.)+\]/;
  $devmain_ip = $1;
  last;
}

my $new_computer_name = ($computer_name eq 'ROSS-DEVMAIN') ? $devmain_ip : $computer_name;
foreach(@lines) {
  if ($new_computer_name) {
    s/http:\/\/localhost\//http:\/\/$new_computer_name\//g;
  }
  if (/("?http:\/\/\S+"?)/ && !/="http:\/\//) {
    my $match = $1;
    my $new_str = $match;

    $new_str =~ s/^"//;
    $new_str =~ s/"$//;
    $new_str =~ s/"/%22/g;
    s/\Q$match/<A HREF="$new_str">$new_str<\/A>/g;
  }
}

my $all_good = grep { index($_,good) > -1 } @lines;
print $test_summary_email_fh '<HTML><HEAD><META HTTP-EQUIV=Content-Type CONTENT=text/html>
  </HEAD><BODY><P><FONT SIZE=6 COLOR='
  ,$all_good ? 'GREEN' : 'RED'
  ,'><B>'
  ,$all_good ? good : bad
  , '</B></FONT><P>'
  ,"\n"
;

map { s/\\n/\n/g; } (@lines);
print $test_summary_email_fh '<P><PRE>', @lines, '</PRE>';










sub get_test_files {
    my $file = $File::Find::name;

    unless ($file =~ /\.t$/) {
        return;
    }

    $file =~ s/^\.\///;

    # Skip the following directories for test cases
    my @skip_directories = qw/ChangeSpecific DOTNET_PERL_MODULE Lynx MultumTestCases restapi TEST/;
    for my $skip_directory (@skip_directories) {
        if ($file =~ m/^$skip_directory/) {
            return;
        }
    }

    unless ($file =~ /^spec/) {
        if ($file ne 'IBEX_Vital_signs.t') {
            return;
        }
    }




    push @tests, $file;

    return;
}
