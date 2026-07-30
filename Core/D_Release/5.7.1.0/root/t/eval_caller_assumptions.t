use Test::More tests => 7;
#test assumptions about the eval and caller() functions

eval{
	is( (caller(0))[3],"(eval)", "block eval caller(0) calling sub is (eval)");
};

eval('is( (caller(0))[3],"(eval)", "string eval caller(0) calling sub is (eval)");');

eval{
	my $runsub = sub {
		is( (caller(1))[3],"(eval)", "block eval caller(1) calling sub is (eval)");
	};
	&$runsub();
};

eval('my $runsub = sub { is( (caller(1))[3],"(eval)", "string eval caller(1) calling sub is (eval)"); }; &$runsub();');


#test stack traces
is(insub(),1,"called from base");
is(insub2(),2,"called from 1 sub");
is(subroot(),2,"called from subroot");

sub subroot{
	ModPerl1();
}

sub ModPerl1{
	insub2();
}


sub insub2{
	insub();
}

sub insub {
	my $stack=1;
	my $stack_count++;
	my $caller_sub;
	my $in_eval = 0;
	while( ($caller_sub = (caller($stack++))[3])  && $caller_sub !~ /ModPerl/o){	#if we find an eval anywhere between my caller and ModPerl, we in in an eval
		$stack_count++;
		#if($caller_sub eq '(eval')'){ $in_eval=1; last; }
 	}
	$stack_count;
}