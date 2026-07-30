############################################################################
## TEST FIXTURE IOS_Patient.t
## - a black box test fixture for IOS::Patient
############################################################################
use strict; 
use warnings;

use Test::More tests => 21;
use Test::Exception;

use Scalar::Util qw(blessed);

my %property = (   
    'ID'            => '50^^^1.2.3.1000',
    'DateOfBirth'   => '1900/01/01',
    'FirstName'     => 'John',        
    'Gender'        => 'Male',                    
    'LastName'      => 'Doe',              
    'MiddleName'    => 'M',                            
);

my $bad_property = 'BadProperty';

use_ok('IOS::Patient');

my $patient = IOS::Patient->new();
isa_ok($patient, 'IOS::Patient');

my $patient2 = IOS::Patient->new(%property);
isa_ok($patient, 'IOS::Patient');

foreach my $name (sort keys %property) {
    ok ($patient->set($name, $property{$name}), 'set property '.$name);
    ok ($patient->get($name) eq $property{$name}, 'get property '.$name);
}

dies_ok {$patient->set($bad_property, 'string value')} 'set invalid property with bad name';
dies_ok {$patient->get($bad_property)} 'get invalid property with bad name';

## boundary test 1
dies_ok {$patient->set(undef, 'string value')} 'set invalid property with undefined name';
dies_ok {$patient->get(undef)} 'get invalid property with undefined name';

## boundary test 2
dies_ok {$patient->set('', 'string value')} 'set invalid property with empty name';
dies_ok {$patient->get('')} 'get invalid property with empty name';