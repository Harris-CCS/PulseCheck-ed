use strict;

use Test::More qw/no_plan/;
use Test::Exception;

use_ok('IBEX::Mail');

## cheat to make an object
my $mail = {};
bless $mail, 'IBEX::Mail';

ok(!$mail->geterrors(), 'geterrors returns nothing without error');
ok(!$mail->get_last_error(), 'get_last_error returns nothing without error');

# And now to test the methods/subroutines.
my $errmsg  = 'error 1';
$mail->_build_errors($errmsg);
is($mail->get_last_error(), $errmsg, 'get_last_error returns error when only one exists');
like($mail->geterrors(), qr/$errmsg/, 'geterrors contains error when only one exists');

my $errmsg2  = 'error 2';
$mail->_build_errors($errmsg2);
is($mail->get_last_error(), $errmsg2, 'get_last_error returns error when more than one exists');
like($mail->geterrors(), qr/$errmsg2/, 'geterrors contains error when more than one exists');

$ENV{'REQUEST_METHOD'} = 1;
like($mail->geterrors(), qr/$errmsg2/, 'geterrors contains error with $ENV{REQUEST_METHOD} existing');

lives_ok { $mail->clear_errors() } 'Can call clear_errors()';
my $errors = $mail->geterrors();
is($mail->geterrors(), undef, 'errors were cleared out after call to clear_errors()');

my $vals = {'subject' => '', 'message' => 'Test IBEX::Mail'};
ok(!$mail->_check_subject(\$vals->{'subject'}, $vals->{'message'}), '_check_subject fails without subject');

$vals->{'subject'} = 'a' x 85;
ok($mail->_check_subject(\$vals->{'subject'}, $vals->{'message'}), '_check_subject works with subject > 80 and message');
is(length($vals->{'subject'}), 80, 'subject was substringged to 80');

ok($mail->_check_subject(\$vals->{'subject'}, $vals->{'message'}), '_check_subject works with subject == 80 and message');
is(length($vals->{'subject'}), 80, 'subject was substringged to 80');

dies_ok { $mail->sendmsg() } '$mail->sendmsg() properly dies without params';
dies_ok { $mail->sendmsg('' => '') } '$mail->sendmsg() properly dies with hash';
dies_ok { $mail->sendmsg({}) } '$mail->sendmsg() properly dies with hash reference';