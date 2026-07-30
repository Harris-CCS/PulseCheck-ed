#!/usr/bin/perl
use File::Find;
use TAP::Harness;
use TAP::Formatter::HTML;
use Mime::Lite;

use lib '..';

no warnings;

my $results_filename = 'test-results-' . time . '.html';

open EMAIL_RESULTS, '>', $results_filename or die $!;
open my $email_content, '<', $results_filename or die $!;

my $formatter = TAP::Formatter::HTML->new({
    'output_fh' => \*EMAIL_RESULTS,
    'verbosity' => 1
});

my $harness = TAP::Harness->new({
    'lib' => ['..', '../tbuilder/lib'],
    'merge' => 1,
    'formatter' => $formatter
});

my $ret = 0;

my @tests;
find(\&get_test_files, '.');


my $test_type;
if( (localtime)[6] == 6 ){
    @tests = grep /^(?:weekly|big)/i ,@tests;
    $test_type = 'single_tests';
} else {
    @tests = grep !/^(?:weekly|big)/i, @tests;
    $test_type = 'daily_tests';
}

my $test_results = $harness->runtests(@tests);


open my $mail_settings, '<', '_email_addresses.bat';

my $email_addresses;
my $mail_server;

while (my $line = <$mail_settings>) {
    chomp $line;
    if ($line =~ /^SET EMAIL=/) {
        $line =~ s/^SET EMAIL=//;
        $email_addresses = $line;
    }
    elsif ($line =~ /^SET MAIL_SERVER/) {
        $line =~ s/^SET MAIL_SERVER=//;
        $mail_server = $line;
    }
}

close $mail_settings;

#`perl _store_tests.pl $test_type`;

my @messageData = <$email_content>;
send_results_email($mail_server, 'gaugustine@harriscomputer.com', $email_addresses, @messageData);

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


    push @tests, $file;
    return;
}



sub get_formatted_time {
    my @time = localtime;

    my $month = $time[4] + 1;
    if ($month < 10) {
        $month = '0' . $month;
    }

    my $day = $time[3];
    if ($day < 10) {
        $day = '0' . $day;
    }

    my $year = $time[5] + 1900;

    my $hour = $time[2];
    if ($hour < 10) {
        $hour = '0' . $hour;
    }

    my $minute = $time[1];
    if ($minute < 10) {
        $minute = '0' . $minute;
    }

    my $second = $time[0];
    if ($second < 10) {
        $second = '0' . $second;
    }
    return "$month/$day/$year $hour:$minute:$second";
}


sub send_results_email {
    my ($mailServer, $fromUser, $toUsers) = @_;

    my $time = get_formatted_time();



    my %html;

    if ($test_results->get_status() eq 'PASS') {
        $html{'status'} = "PASSED";
        $html{'status-color'} = '#15d022';
        $html{'fail-count'} = 0;
    } else {
        $html{'status'} = 'FAILED';
        $html{'status-color'} = '#ee1313';
        $html{'fail-count'} = $test_results->failed;
        $html{'failed-tests'} = '<ul>';
        $html{'failed-tests-header'} = '<h3>Failed test</h3>';

        my @failed_tests = $test_results->failed();


        for my $failed_test (@failed_tests) {
            $failed_test =~ s/\.t$//;
            $html{'failed-tests'} .= "<li><a href='http://$ENV{'COMPUTERNAME'}/t/_web_tests.ibx?$failed_test'>$failed_test</a></li>";
        }

        $html{'failed-tests'} .= '</ul>';
    }


    $html{'total'} = $test_results->total;
    $html{'parse-errors'} = $test_results->parse_errors;
    $html{'passed'} = $test_results->passed;


    my $message = <<"    HTML";
        <html>
            <body>
                <h3 style="color: $html{'status-color'}">$html{'status'}</h3>

                <p><a href="http://$ENV{'COMPUTERNAME'}.picis.com/t/$results_filename" title="Test Results">Test Summary</a></p>

                <p>
                    <strong>Failed test cases: $html{'fail-count'}</strong><br />
                    Parse errors: $html{'parse-errors'}<br />
                    Passed test cases: $html{'passed'}<br />
                    Total test cases: $html{'total'}<br />
                </p>

                $html{'failed-tests-header'}
                $html{'failed-tests'}

            </body>
        </html>
    HTML


    my $Email = MIME::Lite->new(
      From => $fromUser,
      To => $toUsers,
      Subject => "$ENV{'COMPUTERNAME'} - Pulsecheck Testing ($time)",
      Data => $message,
      Type => 'text/html',
    );


    $Email->send('smtp', $mailServer);

}