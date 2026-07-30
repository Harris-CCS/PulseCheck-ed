#!perl

use strict; 
use warnings;
use Test::More tests => 9;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";				
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;

require_ok('libcore02.pm');

my $self = PIE::OUTBOUND->new();
isa_ok($self,'PIE::OUTBOUND');

# define needed parms 
#  Need several tests:
#  1)  OBX option (2 tests) - these can be run with a) and b) below
#     a) option 'obx' = y
#     b) option 'obx' = n
#
#  2)  INTERVALTYPE option (4 tests) 
#     a) option 'intervaltype' = Batch  PATH = txt
#     b) option 'intervaltype' = Batch  PATH = chg
#     c) option 'intervaltype' = Real Time  PATH = txt
#     d) option 'intervaltype' = Real Time  PATH = chg
# 

can_ok($self,'set_textoptions');

# TEST a)  Results: changes OPTION obxnum = ''; OPTION copy = 'Y'
$self->{'options'}->{'obx'}->{'val'} = 'Y';
$self->{'options'}->{'intervaltype'}->{'val'} = 'Batch';
$self->{'path'} = 'txt';
$self->{'options'}->{'obxnum'}->{'val'} = '9999';
$self->{'options'}->{'copy'}->{'val'} = 'Y';

$self->set_textoptions();
  my $obxnum1 = $self->{'options'}->{'obxnum'}->{'val'};
  my $copy1 = $self->{'options'}->{'copy'}->{'val'};  
  is($obxnum1,'',"a) obxnum was changed expecting '' got $obxnum1");
  is($copy1,"Y","a) copy was not changed expecting Y got $copy1");

# TEST b)  Results: OPTION obxnum = '9999'; OPTION copy = 'Y'  
$self->{'options'}->{'obx'}->{'val'} = 'N';
$self->{'options'}->{'intervaltype'}->{'val'} = 'Batch';
$self->{'path'} = 'chg';
$self->{'options'}->{'obxnum'}->{'val'} = '9999';
$self->{'options'}->{'copy'}->{'val'} = 'Y';

$self->set_textoptions();
  my $obxnum2 = $self->{'options'}->{'obxnum'}->{'val'};
  my $copy2 = $self->{'options'}->{'copy'}->{'val'};  
  is($obxnum2,"9999","b) obxnum was not changed expecting 9999 got $obxnum2");
  is($copy2,"Y","b) copy was not changed expecting Y got $copy2");
  
# TEST c)  Results: changes OPTION copy = 'N'
$self->{'options'}->{'intervaltype'}->{'val'} = 'Real Time';
$self->{'path'} = 'txt';
$self->{'options'}->{'copy'}->{'val'} = 'Y';

$self->set_textoptions();
  my $copy3 = $self->{'options'}->{'copy'}->{'val'};  
  is($copy3,"N","c) copy was changed expecting N got $copy3");
  
# TEST d) Results: OPTION copy = 'Y'
$self->{'options'}->{'intervaltype'}->{'val'} = 'Real Time';
$self->{'path'} = 'chg';
$self->{'options'}->{'copy'}->{'val'} = 'Y';

$self->set_textoptions();
  my $copy4 = $self->{'options'}->{'copy'}->{'val'};  
  is($copy4,"Y","d) copy was not changed expecting Y got $copy4");
  