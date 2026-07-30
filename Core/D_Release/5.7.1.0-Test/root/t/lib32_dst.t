## lib32_dst Daylight savings time
## Written 5/25/2007
##
##

use strict;
use Test::More 'no_plan';
use_ok('Time::Local');
require_ok('lib32.ibx');

my @dd = ( 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun' );
my @mm = ( 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' );

for my $YY ( 2000 .. 2037 ) {
	my ( $stmon, $stday, $endmon, $endday );
	if ( $YY < 2007 ) {
		$stmon = 3; $stday = 1; $endmon = 9; $endday = 25;
	} else {
		$stmon = 2; $stday = 8; $endmon = 10; $endday = 1;
	}

	ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1,  0, $YY ) ), "Jan  1, $YY is not DST" );
	ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 31,  0, $YY ) ), "Jan 31, $YY is not DST" );
	ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1,  1, $YY ) ), "Feb  1, $YY is not DST" );
	ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 28,  1, $YY ) ), "Feb 28, $YY is not DST" );

	if ( $YY < 2007 ) {
		ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1,  2, $YY ) ), "Mar  1, $YY is not DST" );
		ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 31,  2, $YY ) ), "Mar 31, $YY is DST" );
		ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1,  3, $YY ) ), "Apr  1, $YY is DST" );
		ok (   lib32_isDst ( timelocal ( 59, 59, 23, 30,  3, $YY ) ), "Apr 30, $YY is DST" );
	} else {
		ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1,  2, $YY ) ), "Mar  1, $YY is not DST" );
		ok (   lib32_isDst ( timelocal ( 59, 59, 23, 31,  2, $YY ) ), "Mar 31, $YY is not DST" );
		ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  3, $YY ) ), "Apr  1, $YY is not DST" );
		ok (   lib32_isDst ( timelocal ( 59, 59, 23, 30,  3, $YY ) ), "Apr 30, $YY is DST" );
	}
	ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  4, $YY ) ), "May  1, $YY is DST" );
	ok (   lib32_isDst ( timelocal ( 59, 59, 23, 31,  4, $YY ) ), "May 31, $YY is DST" );
	ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  5, $YY ) ), "Jun  1, $YY is DST" );
	ok (   lib32_isDst ( timelocal ( 59, 59, 23, 30,  5, $YY ) ), "Jun 30, $YY is DST" );
	ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  6, $YY ) ), "Jul  1, $YY is DST" );
	ok (   lib32_isDst ( timelocal ( 59, 59, 23, 31,  6, $YY ) ), "Jul 31, $YY is DST" );
	ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  7, $YY ) ), "Aug  1, $YY is DST" );
	ok (   lib32_isDst ( timelocal ( 59, 59, 23, 31,  7, $YY ) ), "Aug 31, $YY is DST" );
	ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  8, $YY ) ), "Sep  1, $YY is DST" );
	ok (   lib32_isDst ( timelocal ( 59, 59, 23, 30,  8, $YY ) ), "Sep 30, $YY is DST" );

	if ( $YY < 2007 ) {
		ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  9, $YY ) ), "Oct  1, $YY is DST" );
		ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 31,  9, $YY ) ), "Oct 31, $YY is DST" );
		ok ( ! lib32_isDst ( timelocal (  1,  0,  0,  1, 10, $YY ) ), "Nov  1, $YY is not DST" );
		ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 30, 10, $YY ) ), "Nov 30, $YY is not DST" );
	} else {
		ok (   lib32_isDst ( timelocal (  1,  0,  0,  1,  9, $YY ) ), "Oct  1, $YY is DST" );
		ok (   lib32_isDst ( timelocal ( 59, 59, 23, 31,  9, $YY ) ), "Oct 31, $YY is DST" );
		ok (   lib32_isDst ( timelocal (  1,  0,  0,  1, 10, $YY ) ), "Nov  1, $YY is DST" );
		ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 30, 10, $YY ) ), "Nov 30, $YY is not DST" );
	}

	ok ( ! lib32_isDst ( timelocal (  1,  0, 0,  1, 11, $YY ) ), "Dec  1, $YY is not DST" );
	ok ( ! lib32_isDst ( timelocal ( 59, 59, 23, 31, 11, $YY ) ), "Dec 31, $YY is not DST" );

	my @d = localtime(timelocal(0,0,1,$stday,$stmon,$YY));
	my $sun = $stday + ( 7 - ( $d[6] ? $d[6] : 7 ) );

	for ( $stday .. ($stday+6) ) {
		my $s1 = ( $_ > $sun ) ? 1 : 0;
		my $s2 = ( $_ >= $sun ) ? 1 : 0;
		my $p1 = ( $_ > $sun ) ? ' after' : 'before';
		my $p2 = ( $_ >= $sun ) ? ' after' : 'before';
		ok ( lib32_isDst ( timelocal ( 0,  59, 1, $_,  $stmon, $YY ) ) == $s1, "$p1 spring transition on $mm[$stmon] $_, $YY : OK" );
		ok ( lib32_isDst ( timelocal ( 0,   0, 2, $_,  $stmon, $YY ) ) == $s2, "$p2 spring transition on $mm[$stmon] $_, $YY : OK" );

	}

	my @d = localtime(timelocal(0,0,1,$endday,$endmon,$YY));
	my $sun = $endday + ( 7 - ( $d[6] ? $d[6] : 7 ) );

	for ( $endday .. ($endday+6) ) {
		my $s1 = ( $_ > $sun ) ? 0 : 1;
		my $s2 = ( $_ >= $sun ) ? 0 : 1;
		my $p1 = ( $_ > $sun ) ? ' after' : 'before';
		my $p2 = ( $_ >= $sun ) ? ' after' : 'before';
		my @td = localtime ( timelocal ( 0,  59, 1, $_,  $endmon, $YY ) );
		if ( $td[6] == 0 ) { # this is the Sunday where the time changes back to repeat the hour.
			ok ( lib32_isDst ( timelocal ( 0,  59, 1, $_,  $endmon, $YY ) ) == $s1, "during fall transition on $mm[$endmon] $_, $YY : OK" );
			ok ( lib32_isDst ( timelocal ( 0,   0, 2, $_,  $endmon, $YY ) ) == $s2, "during fall transition on $mm[$endmon] $_, $YY : OK" );
			$s1 = 0; # repeating the hour as not on DST
			$p1 = ' after'
		}
		ok ( lib32_isDst ( timelocal ( 0,  59, 1, $_,  $endmon, $YY ) ) == $s1, "$p1 fall transition on $mm[$endmon] $_, $YY : OK" );
		ok ( lib32_isDst ( timelocal ( 0,   0, 2, $_,  $endmon, $YY ) ) == $s2, "$p2 fall transition on $mm[$endmon] $_, $YY : OK" );

	}
}

my $current_is_dst = lib32_isDst(time);
if ($current_is_dst) {
	ok(lib32_isDst(), 'Current time is DST');
} else {
	ok(!lib32_isDst(), 'Current time is not DST');
}
