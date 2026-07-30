## -------------------------------------------------------------------------
## package HIE::Time
## -------------------------------------------------------------------------
package HIE::Time;

use strict;
use Win32;
use Time::Local;

## -------------------------------------------------------------------------
## Subroutines
## -------------------------------------------------------------------------
sub utc {
    my ($time) = @_;
    my ($second, $minute, $hour, $day, $month, $year, $week) = gmtime($time || time());
    ## 2009-11-16T19:28:00Z
    return sprintf "%d-%02d-%02dT%02d:%02d:%02dZ", $year + 1900, $month + 1, $day, $hour, $minute, $second;
}

sub utc_hl7 {
    my ($time) = @_;
    my ($second, $minute, $hour, $day, $month, $year, $week) = gmtime($time || time());
	## 20100607124303
	return sprintf("%04d%02d%02d%02d%02d%02d", $year + 1900, $month +1 , $day, $hour, $minute, $second);
}

## This will return the local server time
##
sub local {
    my ($second,$minute,$hour,$day,$month,$year,undef,undef,undef) = localtime();
	## 20100607124303
	return sprintf("%04d%02d%02d%02d%02d%02d", $year + 1900, $month +1 , $day, $hour, $minute, $second);
}

sub local_rfc3164 {
    my ($time) = @_;
    my ($second, $minute, $hour, $day, $month, $year, $week) = localtime($time || time());
    ## 2009-11-16T19:28:00.140
    return sprintf "%d-%02d-%02dT%02d:%02d:%02d", $year + 1900, $month + 1, $day, $hour, $minute, $second;
}

sub local_rfc5424 {
    my ($time) = @_;
    my ($second, $minute, $hour, $day, $month, $year, $week) = localtime($time || time());
    ## 2009-11-16T19:28:00.140
    return sprintf "%d-%02d-%02dT%02d:%02d:%02d", $year + 1900, $month + 1, $day, $hour, $minute, $second;
}

sub local_hl7_v3 {
    my ($time) = @_;
	$time ||= time();
    my ($second, $minute, $hour, $day, $month, $year, undef, undef, undef) = localtime($time);
	## YYYYMMDDHHMMSS[+|-ZZzz
    ## 20091116192800-0400
	my $tz = int(($time - Time::Local::timelocal(gmtime($time))) / 60);
    return sprintf "%04d%02d%02d%02d%02d%02d%+.2d%02d", $year + 1900, $month + 1, $day, $hour, $minute, $second,
		int ($tz / 60), abs(int($tz % 60));
}

sub sync {
    my ($ntp_server) = @_;
	my ($exception, $delay, $off);
	my ($socket);	
	eval {
		use IO::Socket;
		use Time::HiRes qw(time);
        
		my $timeout = 2;
		my ($ntp_packet, $local_trans_time, $local_trans_time_frac, $local_recv_time, $recv_time, $trans_time);
        my ($rin, $rout, $eout);
	
		$socket = IO::Socket::INET->new(Proto => "udp",
										PeerAddr => $ntp_server,
										PeerPort => 123,
										Timeout => $timeout) || die "can't connect to \"$ntp_server\"\n";
		$local_trans_time = time();
		$local_trans_time_frac = _frac2bin($local_trans_time - int($local_trans_time));
		$ntp_packet = pack("B8 C3 N10 B32", '00011011', (0)x12, int($local_trans_time + 2208988800), $local_trans_time_frac);
		$socket->send($ntp_packet) || die "failed to send ntp request";
		vec($rin, fileno($socket), 1) = 1;
		select($rout=$rin, undef, $eout=$rin, $timeout) || die "\"$ntp_server\" timeout ($timeout seconds)\n";
		$socket->recv($ntp_packet, length($ntp_packet)) || die "receive error from \"$ntp_server\" ($!)\n";	
		$local_recv_time = time();
		
		my @bin = unpack ("a C3   n B16 n B16 H8   N B32 N B32   N B32 N B32", $ntp_packet);
		$recv_time 	= $bin[13] + _bin2frac($bin[14]) - 2208988800;
		$trans_time = $bin[15] + _bin2frac($bin[16]) - 2208988800;	
		$delay 	= sprintf("%+.4f",(($local_trans_time - $local_recv_time)/2) - ($trans_time - $recv_time));
		$off 	= sprintf("%+.4f",-(($recv_time - $local_trans_time) + ($trans_time - $local_recv_time))/2);	
	};
	if ($socket) {
		$socket->close();
	}
	if ($@) {
		die $@;
	}
    return ($off, $delay);
}

## -------------------------------------------------------------------------
## Local Subroutines
## -------------------------------------------------------------------------
sub _bin2frac {
	# convert a binary string to fraction
	my @bin = split '', shift;
	my $frac = 0;
	while (@bin) {
		$frac = ($frac + pop @bin)/2;
	}
	return $frac;
} 

sub _frac2bin {
	# convert a fraction to binary string (B32)
	my $frac = shift;
	my $bin = "";
	while (length($bin) < 32) {
		$bin = $bin.int($frac*2);
		$frac = $frac*2 - int($frac*2);
	}
	return $bin;
} 

1;