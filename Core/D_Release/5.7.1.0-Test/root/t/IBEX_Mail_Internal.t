use strict;

use Test::More qw/no_plan/;

use_ok('IBEX::Mail::Internal');
use_ok('IBEX::DB');

my $db = IBEX::DB->create();
my $site = 255;
my $mailroot = $db->select_row("select top 1 mailroot from org where mailroot <> ''")->{'mailroot'};

my %good_params = ('db' => $db,
                   'site' => $site,
                   'mailroot' => $mailroot,
                  );
my $mail;
foreach my $key (keys %good_params) {
  my %bad_params = %good_params;
  delete $bad_params{$key};
  
  eval { $mail = IBEX::Mail::Internal->new(\%bad_params); };
  
  ok($@, "new() died without $key");   
}
ok($mail = IBEX::Mail::Internal->new(\%good_params), 'can create object IBEX::Mail::Internal');
isa_ok( $mail, 'IBEX::Mail::Internal', 'object $mail' );
can_ok( $mail, 'send_message', 'sendmsg' );

# Create some variables with which to test the IBEX::Mail::Internal objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $user = $db->select_row("select num from drs where site = $site")->{'num'};
ok($user, 'Got a user');

my $subject = 'IBEX_Mail_Internal.t testing';
my %message_params = ('to'      => $user,
                      'subject' => $subject,
                      'from'    => $user,
                     );
                      

foreach my $key (keys %message_params) {
  my %bad_message_params = %message_params;
  delete $bad_message_params{$key};
  ok (!$mail->send_message(\%bad_message_params), "PulseMail not sent when missing $key");
}

$message_params{'message'} = 'This is a test message';
ok ($mail->send_message(\%message_params), "PulseMail sent with all the required values");

$mail->clear_errors();
ok(!$mail->geterrors(), 'No errors for mail object');
$mail->{'mailroot'} = 'B:\\';
ok(!$mail->send_message(\%message_params), "PulseMail not sent with bad mailroot");
ok($mail->geterrors(), 'Error(s) stored for mail object');
$mail->{'mailroot'} = $mailroot;
$mail->clear_errors();

my $othersite = 254;## the othersite number doesn't really matter
$message_params{'othersite'} = $othersite; 
ok ($mail->send_message(\%message_params), "PulseMail sent with othersite");
is ($db->select_row("select site from mal where rec = $user and fr = $user and site = $othersite and subject = '$subject'")->{'site'},
                    $othersite,
                    'othersite was properly used in previous message');

$db->execute("delete from mal where rec = $user and subject = '$subject'");## clean up here

## Test return receipt
$subject = 'Testing returnreceipt as Y';
$message_params{'subject'} = $subject;
my $yesreceipt = 'Y';
$message_params{'returnreceipt'} = 1;
$mail->send_message(\%message_params);
is ($db->select_row("select rr from mal where rec = $user and fr = $user and site = $othersite and subject = '$subject'")->{'rr'},
                    'Y',
                    'return receipt was set to Y');

$db->execute("delete from mal where rec = $user and subject = '$subject'");## clean up here


$subject = 'Testing returnreceipt as not Y';
$message_params{'subject'} = $subject;                    
$message_params{'returnreceipt'} = 0;
$mail->send_message(\%message_params);
isnt ($db->select_row("select rr from mal where rec = $user and fr = $user and site = $othersite and subject = '$subject'")->{'rr'},
                      $yesreceipt,
                      'return receipt was not set to Y');                    

## Test to make sure the old way works, so change "to" and "from" to "recipient" and "sender"
$message_params{'recipient'} = delete $message_params{'to'};
$message_params{'sender'} = delete $message_params{'from'};
ok ($mail->sendmsg(\%message_params), "sendmsg still works with a hash ref");
ok ($mail->sendmsg(%message_params), "sendmsg still works with a hash");

$db->execute("delete from mal where rec = $user and subject = '$subject'");## clean up here