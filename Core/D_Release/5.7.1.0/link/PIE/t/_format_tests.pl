use constant good    => 'All tests successful';
use constant bad     => 'FAIL on some tests';
use constant subject => 'Interface Testing ('. localtime(time).') for %s';

%TEST_FILES = map{
	my $file = $_;

	my $comments = '';
	open(TEST_FILE, $file);
	my $line;
	while($line = <TEST_FILE>){ if($line =~  /^#/){ chomp($line); $comments .= $line;} }
	close(TEST_FILE);

	$file =~ s/\.t$//i;
	$comments =~ s/\"//g; $comments =~ s/\#/\r\#/g;
	($file, $comments);
} <*.t>;

my $computer_name = $ENV{'COMPUTERNAME'} || $ENV{'SERVER_NAME'};

my @lines = map{  
	my $line = $_;
	if($line =~ /^([a-zA-Z0-9\-_]+)\.{2,40}[a-zA-Z]/){
		my $match = $1;
		if($computer_name && exists $TEST_FILES{$match}){
			my $add_link = '<A TITLE="'.$TEST_FILES{$match}.'" HREF="http://' . $computer_name . ':8600/_web_tests.ibx?' . $match . '">' . $match . '</A>';
			$line =~ s/^$match/$add_link/;
		}
	}
	$line;
} <STDIN>;

my $all_good = grep { index($_,good) > -1 } @lines;
print 'Subject: ',sprintf(subject,$computer_name),': ',$all_good ? good : bad,"\n";
print '<HTML><HEAD><META HTTP-EQUIV=Content-Type CONTENT=text/html>
	</HEAD><BODY><P><FONT SIZE=6 COLOR='
	,$all_good ? 'GREEN' : 'RED'
	,'><B>'
	,$all_good ? good : bad
	, '</B></FONT><P>'
	,"\n"
;
print '<P><PRE>',@lines,'</PRE>';