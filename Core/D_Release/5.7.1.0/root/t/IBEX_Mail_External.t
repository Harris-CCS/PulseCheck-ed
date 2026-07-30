use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Time');

my $db = IBEX::DB->create();
my $site = 255;
my $smtp = $db->select_row("select top 1 smtpserver, smtpport from org where smtpserver <> ''");
my $smtpserver;
my $smtpport;
if ($smtpserver = $smtp->{'smtpserver'}) {
  $smtpport = $smtp->{'smtpport'};
}
else {
  ##default
  $smtpserver = 'mailo2.uhc.com';
  $smtpport = 25;
}

my %good_params = (
  'smtpserver' => $smtpserver,
  'smtpport'   => $smtpport,
);
my $mail = test_object('IBEX::Mail::External', \%good_params);

dies_ok { IBEX::Mail::External->new() } 'new dies without params';
dies_ok { IBEX::Mail::External->new({}) } 'new dies with smtpserver missing';

lives_ok { IBEX::Mail::External->new(\%good_params) } 'new lives with smtpport passed in';

# Create some variables with which to test the IBEX::Mail::Internal objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $email_addr = 'cecil_choi@optum.com';

my $subject = 'IBEX_Mail_External.t testing';
my %message_params = ('to'      => $email_addr,
                      'subject' => $subject,
                      'from'    => $email_addr,
                     );
                      

my $log_file = get_root() . '\\temp\\' . substr(IBEX::Time::timestamp(), 0, 8) . '_mail_log.txt';
my $log_file_size = -s $log_file;

foreach my $key (keys %message_params) {
  my %bad_message_params = %message_params;
  delete $bad_message_params{$key};
  ok (!$mail->send_message(\%bad_message_params), "email not sent when missing $key");
  
  ##Test the internal routine failing, but it works if message or subject are missing
  if ($key eq 'subject' || $key eq 'from') {
    ok ($mail->_send_smtp(\%bad_message_params), "_send_smtp works when missing $key");
    cmp_ok(-s $log_file, '=', $log_file_size, 'Output written to log file for successful send');
  }
  else {
    ok (!$mail->_send_smtp(\%bad_message_params), "_send_smtp failed when missing $key");
    cmp_ok(-s $log_file, '>', $log_file_size, 'Output written to log file for send failure');
    $log_file_size = -s $log_file;
  }
}

$message_params{'message'} = 'This is a test message';
ok($mail->send_message(\%message_params), "email sent with all the required values");

# Make sure failures are logged when pre checks pass but actual send fails
$IBEX::AUTH::USER = 100;
my %bad_params = %good_params;
$bad_params{'smtpserver'} = 'foo';
my $bad_mail = IBEX::Mail::External->new(\%bad_params);
ok(!$bad_mail->send_message(\%message_params), "email not sent with bad smtp server");
cmp_ok(-s $log_file, '>', $log_file_size, 'Output written to log file for send failure');

## Test to make sure the old way works, so change "to" and "from" to "recipient" and "sender"
$message_params{'smtpserver'} = $smtpserver;
$message_params{'recipient'} = delete $message_params{'to'};
$message_params{'sender'} = delete $message_params{'from'};
ok ($mail->sendmsg(\%message_params), "sendmsg still works with a hash ref");
ok ($mail->sendmsg(%message_params), "sendmsg still works with a hash");
