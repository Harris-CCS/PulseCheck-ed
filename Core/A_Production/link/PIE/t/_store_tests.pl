use Win32::ODBC;
use constant TABLES => ('daily_tests', 'single_tests');
use constant good_daily => 'All tests successful';
use constant single_fail => 'Failed test';

@data = <STDIN>;
#CREATE TABLE [single_tests] (
#	[num] [int] IDENTITY (1, 1) NOT NULL ,
#	[test_run_date] [datetime] NULL CONSTRAINT [DF_single_tests_test_run_date] DEFAULT (getdate()),
#	[test_result] [text] NOT NULL ,
#	[test_name] [varchar] (80) NOT NULL ,
#	[ip_address] [varchar] (20) NOT NULL,
#	[error] int NOT NULL,
#	CONSTRAINT [PK_single_tests] PRIMARY KEY  CLUSTERED 
#	(
#		[num]
#	)  ON [PRIMARY] 
#) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

#CREATE TABLE [daily_tests] (
#	[num] [int] IDENTITY (1, 1) NOT NULL ,
#	[test_run_date] [datetime] NULL CONSTRAINT [DF_daily_tests_test_run_date] DEFAULT (getdate()),
#	[ip_address] [varchar] (20) NOT NULL,
#  	[test_result] [text]  NOT NULL,
#	[error] int NOT NULL,
#	CONSTRAINT [PK_daily_tests] PRIMARY KEY  CLUSTERED 
#	(
#		[num]
#	)  ON [PRIMARY] 
#) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

my $table = $ARGV[0];
my $test_name = $ARGV[1];
$DB = new Win32::ODBC('ibex');
if(! grep{$_ eq $table } TABLES){ $table = ''; }

if($table && $DB){
	$DB->Sql('use interface_unit_testing');
	my $sql = 'INSERT INTO ' . $table . ' (';
		foreach(@data) {
		s/\'//g;
		s/\.t\s*(\.+)\s*/$1/;
	}
	my $data = join('', @data);
	my $ip = $ENV{'REMOTE_ADDR'};
	my $error = -1;
	if($table eq 'daily_tests'){
		$error = 1;
		if(index($data,good_daily) > -1){
			$error = 0;
		}
		$sql .= "test_result,ip_address,error) VALUES ('$data','$ip',$error)"
	} else {
		$error = 0;
		if(index($data,single_fail) > -1){ $error=1; }
		$sql .= "test_name, test_result, ip_address,error) VALUES ('$test_name','$data','$ip',$error)";
	}
	$DB->Sql($sql);
	my ($ern,$ert,$erc) = $DB->Error();
	if($ern){ unshift(@data, "<FONT COLOR=RED>test record insert error: ".$ert."</FONT>\n"); }
	$DB->Close();
} elsif(! $table){
	unshift(@data, "<FONT COLOR=RED>Invalid table spec: ".$ARGV[0]."</FONT>\n");
} else {
	unshift(@data,"<FONT COLOR=RED>Can not open database to store test result: ".$DB->Error()."</FONT>\n"); 
}

#store current test run in a flat file...because pulling the test data from the database is a pain in the butt
#when all you want to see is what happened last time
open my $CURRENT, '>', '_last_test_output.txt';
print $CURRENT @data;
close $CURRENT;

print @data;
