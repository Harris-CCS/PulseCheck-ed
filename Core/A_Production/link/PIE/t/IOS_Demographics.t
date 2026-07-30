############################################################################
## TEST FIXTURE IOS_Demographics.t
## - a black box test fixture for IOS::Demographics
############################################################################
use strict; 
use warnings;

use Test::More tests => 13;
use Test::Exception;

use Scalar::Util qw(blessed);

my @defined_properties = qw(
    ID                    
    AccountNumber         
    AddressLine           
    AddressLine2          
    AssigningAuthority    
    BusinessPhone         
    City                  
    Country   
);

my @undefined_properties = qw(            
    DateOfBirth           
    EthnicGroup           
    FirstName             
    Gender                
    HomePhone             
    Language              
    LastName              
    MaritalStatus         
    MiddleName            
    MothersMaidenName     
    MedicalRecordNumber   
    PostalCode            
    Race                  
    Religion              
    SocialSecurityNumber  
    Street                
    State                 
    Suffix                      
);

my $bad_property = 'BadProperty';

use_ok('IOS::Demographics');

my $demographics = IOS::Demographics->new();
isa_ok($demographics, 'IOS::Demographics');

my $match = 1;
my @property_names = $demographics->get_property_names();
foreach my $name (sort @property_names) {
    my $found = 0;
    foreach my $known_name (@defined_properties, @undefined_properties) {
        if ($name eq $known_name) {
            $found = 1;
            last;
        }
    }
    if (! $found) {
        $match = 0;
        last;
    }
}
if ($match) {
    foreach my $known_name (@defined_properties, @undefined_properties) {
        my $found = 0;
        foreach my $name (@property_names) {
            if ($name eq $known_name) {
                $found = 1;
                last;
            }
        }
        if (not $found) {
            $match = 0;
            last;
        }
    }
}
ok ($match, 'property names');

ok ($demographics->set('DateOfBirth', '1900/01/01'), 'set property');
ok ($demographics->get('DateOfBirth') eq '1900/01/01', 'get property');

my %args;
foreach my $name (@defined_properties) {
    $args{$name} = 'defined value';
}
my $demographics2 = IOS::Demographics->new(%args);
isa_ok($demographics2, 'IOS::Demographics');

$match = 1;
my @defined_fields = $demographics2->get_defined_fields();
foreach my $name (sort @defined_fields) {
    my $found = 0;
    foreach my $known_name (@defined_properties) {
        if ($name eq $known_name) {
            $found = 1;
            last;
        }
    }
    if (! $found) {
        $match = 0;
        last;
    }
}
if ($match) {
    foreach my $known_name (@defined_properties) {
        my $found = 0;
        foreach my $name (@property_names) {
            if ($name eq $known_name) {
                $found = 1;
                last;
            }
        }
        if (not $found) {
            $match = 0;
            last;
        }
    }
}
ok ($match, 'defined fields');

dies_ok {$demographics->set($bad_property, 'string value')} 'set invalid property';
dies_ok {$demographics->get($bad_property)} 'get invalid property';

## boundary test 1
dies_ok {$demographics->set(undef, 'string value')} 'set invalid property with undefined name';
dies_ok {$demographics->get(undef)} 'get invalid property with undefined name';

## boundary test 2
dies_ok {$demographics->set('', 'string value')} 'set invalid property with empty name';
dies_ok {$demographics->get('')} 'get invalid property with empty name';
