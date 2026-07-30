############################################################################
## TEST FIXTURE IOS_Receipt.t
## - a black box test fixture for IOS::Receipt
############################################################################
use strict; 
use warnings;

use Test::More tests => 9;
use Test::Exception;

use Scalar::Util qw(blessed);

use_ok('IOS::Receipt');

my $document_id = '1.2.3.1000';
my $set_id = '1.2.3.2000';

my $receipt = IOS::Receipt->new();
isa_ok($receipt, 'IOS::Receipt');
ok($receipt->set('DocumentID', $document_id), 'set DocumentID');
ok($receipt->get('DocumentID') eq $document_id, 'set DocumentID');
ok($receipt->set('SetID', $set_id), 'set SentID');
ok($receipt->get('SetID') eq $set_id, 'set SetID');

my $receipt2 = IOS::Receipt->new($document_id, $set_id);
isa_ok($receipt2, 'IOS::Receipt');
ok($receipt2->get('DocumentID') eq $document_id, 'property DocumentID set in constructor');
ok($receipt2->get('SetID') eq $set_id, 'property SetID set in constructor');
