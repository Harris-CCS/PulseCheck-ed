############################################################################
## TEST FIXTURE IOS_Document.t
## - a black box test fixture for IOS::Document
############################################################################
use strict; 
use warnings;

use Test::More tests => 19;
use Test::Exception;

use Scalar::Util qw(blessed);

use_ok('IOS::Document');

my %property = (   
    'ID'            => '1.2.3.1000',
    'MimeType'      => 'text/plain',
    'Title'         => 'Test Document 01',        
    'ContentID'     => 'cid:123@picis.com',                    
    'Content'       => 'Test document content 01',                                       
);

my $bad_property = 'BadProperty';

my $document = IOS::Document->new();
isa_ok($document, 'IOS::Document');

foreach my $name (sort keys %property) {
    ok ($document->set($name, $property{$name}), 'set property '.$name);
    ok ($document->get($name) eq $property{$name}, 'get property '.$name);
}

my $document2 = IOS::Document->new(%property);
isa_ok($document2, 'IOS::Document');

dies_ok {$document->set($bad_property, 'string value')} 'set invalid property with bad name';
dies_ok {$document->get($bad_property)} 'get invalid property with bad name';

## boundary test 1
dies_ok {$document->set(undef, 'string value')} 'set invalid property with undefined name';
dies_ok {$document->get(undef)} 'get invalid property with undefined name';

## boundary test 2
dies_ok {$document->set('', 'string value')} 'set invalid property with empty name';
dies_ok {$document->get('')} 'get invalid property with empty name';