############################################################################
## CLASS ATNA::Constant
############################################################################
package ATNA::Constant;

use strict;
use Exporter qw(import);

##**************************************************************************
## STATIC VARIABLES 
##**************************************************************************
## Perl can only bless reference of variables into class instance.
## refer to RFC 3881

my $OBJECT_PERSON       = 1;
my $OBJECT_SYSTEM       = 2;

my $TYPE_MACHINE_NAME   = 1;
my $TYPE_IP_ADDRESS     = 2;

my $ROLE_PATIENT        = 1;
my $ROLE_REPORT         = 3;
my $ROLE_JOB            = 20;
my $ROLE_QUERY          = 24;

my $ACTION_CREATE       = 'C';
my $ACTION_EXECUTE      = 'E';
my $ACTION_READ         = 'R';

##**************************************************************************
## CONSTANTS
##**************************************************************************
## refer to RFC 3881

use constant {
    OBJECT_PERSON       => \$OBJECT_PERSON,
    OBJECT_SYSTEM       => \$OBJECT_SYSTEM,
    
    TYPE_MACHINE_NAME   => \$TYPE_MACHINE_NAME,
    TYPE_IP_ADDRESS     => \$TYPE_IP_ADDRESS,
    
    ROLE_PATIENT        => \$ROLE_PATIENT,
    ROLE_REPORT         => \$ROLE_REPORT,
    ROLE_JOB            => \$ROLE_JOB,
    ROLE_QUERY          => \$ROLE_QUERY,
    
    ACTION_CREATE       => \$ACTION_CREATE,
    ACTION_EXECUTE      => \$ACTION_EXECUTE,
    ACTION_READ         => \$ACTION_READ,
};

## refer to IHE ITI TF-2
use constant {
    ACTION_APPLICATION_ACTIVITY => ACTION_EXECUTE,
    ACTION_EXPORT               => ACTION_READ,
    ACTION_IMPORT               => ACTION_CREATE,
    ACTION_QUERY                => ACTION_EXECUTE,
    ACTION_SECURITY_ALERT       => ACTION_EXECUTE,
};

##**************************************************************************
## GLOBAL VARIABLES;
##**************************************************************************
our @RFC_3881 = (
    'OBJECT_PERSON', 'OBJECT_SYSTEM', 'TYPE_MACHINE_NAME', 'TYPE_IP_ADDRESS',
    'ROLE_PATIENT', 'ROLE_REPORT', 'ROLE_JOB', 'ROLE_QUERY');

our @ITI_TF2 = (
    'ACTION_APPLICATION_ACTIVITY', 'ACTION_EXPORT', 'ACTION_IMPORT',
    'ACTION_QUERY', 'ACTION_SECURITY_ALERT'
);

our @EXPORT_OK = ( @RFC_3881, @ITI_TF2 );

our %EXPORT_TAGS = (
    'rfc-3881'  => [ @RFC_3881 ], 'iti-tf2' =>  [ @ITI_TF2 ],
);

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $constant) = @_;
    my $export = undef;
    foreach my $symbol (@EXPORT_OK) {
        if (__PACKAGE__->$symbol eq $constant) {
            $export++;
            last;
        }
    }
    $export || die __PACKAGE__.":: not an instance of ".__PACKAGE__;
    my $value = $$constant;
    return bless($constant => $class);
}

##**************************************************************************
## OPERATORS
##**************************************************************************
use overload q("") => 'stringify';
use overload q(eq) => 'equals';

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD ATNA::Constant->stringify()
## -------------------------------------------------------------------------
sub stringify {
    my ($self) = @_;
    return $$self;
}

## -------------------------------------------------------------------------
## METHOD ATNA::Constant->equals(ATNA::Constant::<constant>)
## -------------------------------------------------------------------------
sub equals {
    my ($self, $constant) = @_;
    return $$self eq $$constant;
}

1;

__END__

=pod

=head1 NAME

ATNA::Constant represents a constant value.

=head1 REFERENCE

=back

=item 1. IHE ITI TF-2

=item 2. DICOM SUP95

=over

=head1 SYNOPSIS

use ATNA::Constant qw(:rfc-3881 :iti-tf2);

my $action_code = ATNA::Constant->new(ACTION_EXPORT);

The constructor will validate the value, and throw an exception in case the
value is not defined and exported from this class.

=head1 DESCRIPTION

=back

ATNA::Constant contains DICOM SUP95 / RFC-3881 predefined constant values:

=item OBJECT_PERSON

=item OBJECT_SYSTEM
    
=item TYPE_MACHINE_NAME

=item TYPE_IP_ADDRESS
    
=item ROLE_PATIENT

=item ROLE_REPORT 

=item ROLE_JOB    

=item ROLE_QUERY  
    
These aliases of EventActionCode are defined for convenience, complaint with
IHE ITI-TF2 specifications:

=item ACTION_APPLICATION_ACTIVITY

=item ACTION_EXPORT

=item ACTION_IMPORT

=item ACTION_QUERY

=item ACTION_SECURITY_ALERT       

=over

=head1 METHODS

=item ATNA::Constant->stringify
    
The method returns the string value of the object. The class overloaded the
string operator "", therefore usually this method does not need to be called
explicitly.

=cut