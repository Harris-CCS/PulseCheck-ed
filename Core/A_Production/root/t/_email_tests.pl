#!/usr/bin/perl

# Eric's SMTP Relay Mailer
# This by-passes sendmail to send the mail (in case you are behind a
# firewall or at an unresolvable host) and talks directly to the SMTP server
#
# uses sockets to port 25
# SMTP client
#
# Does virtually no error checking on the SMTP protocol

use Socket;
use constant DELAY => 1;
use constant PASSED_HEADERS => ('To', 'Subject');
$SIG{__DIE__} = \&my_die;
$remote       = $ARGV[0];
$port         = 25;
$mydns        = 'localhost';
$myuser       = $ARGV[1];
$CR           = chr(13) . chr(10);

if ($ARGV[0] =~ /--help|-h/ || !($ARGV[0])) {
  print "Usage: smtpclient [SMTP server] [SMTP user] [Recipient emails (separated by commas)] [subject]\n", "The email message is sent on STDIN\n";
} else {
  my @data;
  if ($ARGV[4]) {
    open TMP, $ARGV[4];
    while (<TMP>) { chomp; push @data, $_ }
    close(TMP);
  } else {
    while (<STDIN>) { chomp; push @data, $_ }
  }

  #look for headers in data stream
  my %extra_headers;
  foreach my $ad (@data) {
    if (index($ad, ':') > -1) {
      my ($h, $v) = split /\:/, $ad, 2;
      if ($v && grep { $_ eq $h } PASSED_HEADERS) {
        $extra_headers{$h} = $v;
        $ad = undef;
      } else {
        last;
      }
    } else {
      last;
    }
  }
  @data = grep { defined($_) } @data;
  exit unless @data;
  foreach my $dest (grep { index($_, '@') > -1 } split /,/, $ARGV[2]) {
    my $subject = $extra_headers{'Subject'} || $ARGV[3];
    foreach(@data) {
      if (/\d{4}\t\d+\s+\((\w+\s+[\'\w]+)\)/      ||
          /\s+(\w+\s+[\'\w]+)\s+seedG77/          ||
          /\(Last Modified by: (\w+\s+[\'\w]+)\)/
        ) {
        my $user_name = $1;
        my $lname = (split(/\s+/, $user_name, 2))[-1];
        if ($dest =~ /_\Q$lname/i) {
          $subject = "$user_name, a test failure is attributed to you! $subject";
          last;
        }
      }
      while(/(\S{300,})/g) {
        my $match = $1;
        my $replace = $match;
        $replace = substr($match, 0, 295) . '... ';
        $replace .= '</a>' if $match =~ /<\/a>/i;
        s/\Q$match/$replace/;
      }
    }
    relaysmtp($dest, \@data, \%extra_headers, $subject);
    sleep(DELAY);
  }
  print map { $_ . "\n" } @data;    #output the input so can be part of chain
}

sub relaysmtp {
  my ($user_to_send_to, $rData, $rHeaders, $subject) = @_;

  $subject ||= $ARGV[3];
  my ($iaddr, $paddr, $proto, $line);

  if ($port =~ /\D/) { $port = getservbyname($port, 'tcp') }
  if (!$port) { my_die("No port"); }
  $iaddr = inet_aton($remote) or my_die("no host: $remote");
  $paddr = sockaddr_in($port, $iaddr);

  $proto = getprotobyname('tcp');
  socket(SOCK, PF_INET, SOCK_STREAM, $proto) or my_die("socket: $!");
  connect(SOCK, $paddr);

  use IO::Handle;
  autoflush SOCK 1;
  while ($sockline = <SOCK>) {
    print STDERR "$sockline";
    chomp($sockline);
    if ($sockline =~ /220/) {
      print SOCK "HELO $mydns$CR";
      print STDERR "HELO $mydns\n";
      $helodone = 1;
    } elsif ($sockline =~ /250/ && $helodone) {
      print SOCK "MAIL From: $myuser$CR";
      print STDERR "MAIL From: $myuser\n";
      undef $helodone;
      $maildone = 1;
    } elsif ($sockline =~ /250/ && $maildone) {
      print SOCK "RCPT To: $user_to_send_to$CR";
      print STDERR "RCPT To: $user_to_send_to$CR";
      undef $maildone;
      $rcptdone = 1;
    } elsif ($sockline =~ /250|251/ && $rcptdone) {
      print SOCK "DATA$CR";
      undef $rcptdone;
      $datadone = 1;
    } elsif ($sockline =~ /354/ && $datadone) {
      my %standard_headers = ('To' => $user_to_send_to, 'From' => $myuser, 'Subject' => $subject);
      if (grep /\<html/i, @{$rData}) { $standard_headers{'Content-type'} = 'text/html'; }
      foreach my $extra_header (keys(%{$rHeaders})) {
        $standard_headers{$extra_header} = $rHeaders->{$extra_header};
      }
      foreach my $ah (keys(%standard_headers)) {
        if ($ah =~ /subject/i) {
          print SOCK $ah, ': ', $subject, $CR;
        } else {
          print SOCK $ah, ': ', $standard_headers{$ah}, $CR;
        }
      }
      print SOCK $CR;
      foreach $line (@{$rData}) {
        print SOCK "$line" . $CR;
      }
      print SOCK "$CR.$CR";
      undef $datadone;
      $data2done = 1;
    } elsif ($sockline =~ /250/ && $data2done) {
      print SOCK "QUIT",   $CR;
      print STDERR "QUIT", $CR;
    } else {
      print SOCK "QUIT", $CR;
    }
  }
  close(SOCK);
}

sub my_die {
  print STDERR @_;
  exit(1);
}
