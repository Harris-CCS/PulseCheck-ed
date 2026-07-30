############################################################################
## TEST FIXTURE HIE_ObservableBuffer.t
## - a black box test fixture for HIE::ObservableBuffer
############################################################################
use strict;

use Test::More tests => 8;
use Test::Exception;
use Win32;

use TPED;

my $path = Win32::GetFullPathName(($ENV{'TEMP'} || $ENV{'TMP'} || '.')."\\t_ob");
eval {
    if (-d $path) {
        rmdir ($path);
    }
};
my $notified = 0;

##**************************************************************************
## TESTS START
##**************************************************************************
BEGIN {
## -------------------------------------------------------------------------
## TEST 1 use HIE::ObservableBuffer
## -------------------------------------------------------------------------   
use_ok('HIE::ObservableBuffer');
};

## -------------------------------------------------------------------------
## TEST 2 HIE::ObservableBuffer failed construction because undefined path
## -------------------------------------------------------------------------
my $buffer; 
dies_ok{$buffer = HIE::ObservableBuffer->new()}
   'HIE::ObservableBuffer failed construction because undefined path';

## -------------------------------------------------------------------------
## TEST 3 HIE::ObservableBuffer construction test
## -------------------------------------------------------------------------
$buffer = HIE::ObservableBuffer->new($path);
ok(defined($buffer) && $buffer->isa('HIE::ObservableBuffer'),
   'HIE::ObservableBuffer construction test');

## -------------------------------------------------------------------------
## TEST 4 HIE::ObservableBuffer construction test with new path
## -------------------------------------------------------------------------
$path .= "\\_buffer";
$buffer = HIE::ObservableBuffer->new($path);
ok(defined($buffer) && $buffer->isa('HIE::ObservableBuffer'),
   'HIE::ObservableBuffer construction test with new path');

## -------------------------------------------------------------------------
## TEST 5 HIE::ObservableBuffer enqueue and notification
## -------------------------------------------------------------------------
my $expected = "a test string !123";
my $observer = MockType::Observer->new(\&observer_callback);
$buffer->register_observer($observer);
$buffer->enqueue($expected);
ok($notified, 'HIE::ObservableBuffer enqueue and notification');

## -------------------------------------------------------------------------
## TEST 6 HIE::ObservableBuffer peek
## -------------------------------------------------------------------------
my $object = $buffer->peek();
ok(defined($object) &&
   $object->content() eq $expected &&
   -f $object->path(),
   'HIE::ObservableBuffer peek');

## -------------------------------------------------------------------------
## TEST 7 HIE::ObservableBuffer dequeue
## -------------------------------------------------------------------------
$object = $buffer->dequeue();
ok(defined($object) &&
   $object->content() eq $expected &&
   ! -f $object->path(),
   'HIE::ObservableBuffer dequeue');

## -------------------------------------------------------------------------
## TEST 8 HIE::ObservableBuffer unregister_observer
## -------------------------------------------------------------------------
$notified = 0;
$buffer->unregister_observer($observer);
my $unexpected = "nobody is watching";
$buffer->enqueue($unexpected);
ok($notified == 0, 'HIE::ObservableBuffer unregister_observer');

##**************************************************************************
## TESTS STOP
##**************************************************************************
eval {
    if (-d $path) {
        rmdir ($path);
    }
};

##**************************************************************************
## SUBROUTINES
##**************************************************************************
my @contents;
if (opendir (my $dh, $path)) {
    @contents = grep !/^\.+$/, readdir($dh);
    closedir($dh);
}
foreach (@contents) {
    unlink ($path.'\\'.$_);
}
rmdir ($path);
## -------------------------------------------------------------------------
## SUBROUTINE observer_callback
## -------------------------------------------------------------------------
sub observer_callback {
    $notified = 1;    
}

## -------------------------------------------------------------------------
## SUBROUTINE observer_callback2
## -------------------------------------------------------------------------
sub observer_callback2 {
    $notified = 2;    
}

############################################################################
## CLASS MockType::Observer
############################################################################
package MockType::Observer;

##**************************************************************************
## CONSTRUCTOR MockType::Observer->new()
##**************************************************************************
sub new {
    my ($class, $callback) = @_;
    return bless($callback => $class);
}

##**************************************************************************
## PUBLIC METHOD MockType::Stringify->observe()
##**************************************************************************
sub observe {
    my ($self) = @_;
    $self->();
}

############################################################################
## CLASS MockType::Stringify
############################################################################
package MockType::Stringify;

##**************************************************************************
## CONSTRUCTOR MockType::Stringify->new($string)
##**************************************************************************
sub new {
    my ($class, $string) = @_;
    return bless(\$string => $class);
}

##**************************************************************************
## PUBLIC METHOD MockType::Stringify->stringify()
##**************************************************************************
sub stringify {
    my ($self) = @_;
    return $$self;
}

1;

__END__