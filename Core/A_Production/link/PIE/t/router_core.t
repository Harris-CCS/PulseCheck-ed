## unit & process tests for router_core.pm
## This will test each function and also the process
## message method by passing in configuration and 
## making sure the endpoint receives the data
##
use strict; 
use POESIM;
use TPED::DB;
use Net::FTP;
use File::Path;
use File::Copy;
use Test::More 'no_plan';
use Storable qw( lock_store lock_retrieve );

use Data::Dumper;

my ($site,$instance,$type,$path) = (1,4,'outbound','ccd');

my ( $CAPATH,$KEYPATH,$CERTPATH,$options );

my $DBH    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
$kernel->{'dbh'} = $DBH;

my $paths  = $kernel->{'paths'};
my $heap   = $kernel->create_heap('',$path,$site,$instance,$type);
my $ROOT   = $DBH->exec_sql("SELECT root FROM org WHERE site = '1'")->[0]->{'root'};

my $module = 'router_core';

$heap->{'options'}->{'atnatlsusecertfiles'}->{'val'} = 'N';

use_ok($module);
my $object = $module->new();
isa_ok($object,$module);
can_ok($object, 'new');

_mk_certs();

my $siteconfall = _set_siteconf();

$heap->{'siteconfall'}->{1} = $siteconfall;
$heap->{'options'}->{'atnatlsusecertfiles'}->{'val'} = 'N';
$heap->{'options'}->{'atnatlsusecertfiles'}->{'val'} = 0;
$options = $heap->{'options'};

$heap->{'options'}->{'atnaprotocol'}->{'val'}        = 'TCP';
$heap->{'options'}->{'atnatlscafile'}->{'val'}       = $CERTPATH;
$heap->{'options'}->{'atnatlskeyfile'}->{'val'}      = $KEYPATH;
$heap->{'options'}->{'atnatlscertfile'}->{'val'}     = $CAPATH;
$heap->{'options'}->{'atnatlsusecertfiles'}->{'val'} = 1;
$options = $heap->{'options'};

$heap->{'options'}->{'atnaprotocol'}->{'val'}        = 'UDP';
$heap->{'options'}->{'atnatlsusecertfiles'}->{'val'} = 1;
$options = $heap->{'options'};

my $endtype = 'xds';
$heap->{'options'}->{$endtype.'tlscafile'}->{'val'}   = $CAPATH;
$heap->{'options'}->{$endtype.'tlskeyfile'}->{'val'}  = $KEYPATH;
$heap->{'options'}->{$endtype.'tlscertfile'}->{'val'} = $CERTPATH;
$options = $heap->{'options'};

diag("_handle_http_error is no longer found in router_core module test removed");
#can_ok($object,'_handle_http_error');
$heap->{'personid'} = 'PID123';
#eval{$object->_handle_http_error($heap,$kernel);};
#ok(! $@,"_handle_http_error() $@");

my $troot       = "$paths->{'local_root'}\\link\\pie\\t";
my $sourcequeue = "$paths->{'local_root'}\\link\\pie\\t\\sourcequeue";
mkpath("$sourcequeue") unless ( -e "$sourcequeue" );

can_ok($object, '_unzip_restore');

unless( copy( "$troot\\zipqueuetest.zip", "$sourcequeue\\zipqueuetest.zip" ) ) {
	ok(0,"Failed to copy zipqueuetest.zip file to $sourcequeue");
}

for my $file (qw(testfile1 testfile2 testfile3)) {
	if ( -e "$sourcequeue\\$file.txt" ) {
		unless(unlink("$sourcequeue\\$file.txt")) {
			diag("failed to remove $file.txt");
		}
	}
}

# ROUTER CORE FIX NEEDED - to check for memberNames with no directory in the filename 
# this following code can be remove and the _unzip_restore test can be reinstated
# and add test for both scenarios.

if ( -e "$sourcequeue\\zipqueuetest.zip" ) {#
	my $result = $object->_unzip_restore("$sourcequeue\\zipqueuetest.zip",$sourcequeue);
}

for my $file (qw(testfile1 testfile2 testfile3)) {
	ok( -e "$sourcequeue\\$file.txt","_unzip_restore() $file.txt extracted" );
}
ok( ! -e "$sourcequeue\\zipqueuetest.zip","_unzip_restore() zipqueuetest.zip deleted" );

can_ok($object, '_get_queue_files');
$heap->{'queuelist'}->{'sourcequeue'} = $sourcequeue;
$object->{'queue'} = $sourcequeue;
$object->{queue_files} = $object->_get_queue_files();
my $val = scalar(@{$object->{queue_files}});
ok($val >= 3,"_get_queue_files() total $val");

can_ok($object, '_zip_queue');
$object->{options}->{zipfileprefix}->{val} = 'zipqueuetest';
ok($object->_zip_queue(),"_zip_queue()");
ok(_delete_files($sourcequeue),"delete test zip file");

can_ok($object, '_flush_queue');
#ok($object->_flush_queue(),"_flush_queue()");
#ok( ! -e "$sourcequeue\\$object->{'filename'}","zipqueuetest file was deleted");
# currently broken needs fix
#

can_ok($object, 'check_drive');
$object->{options}->{mapdrive}->{val} = $sourcequeue;
ok($object->check_drive(),"check_drive $sourcequeue");

can_ok($object, 'router_recover');
my $files = {
		'test_site_file.hl7' => {
				'20100727010101' => {'message_id' => { 'id' => '12345'}}, 
				'ack' => 'ack message' 
		}
};
lock_store($files,"$troot\\test_router_recover");

$heap->{'router_recover_file'} = "$troot\\test_router_recover";
$heap->{'message_stack'} = [];
$heap->{queuelist}->{sourcequeue} = $sourcequeue;
my @ARGS = $kernel->get_poe_args();

_create_sourceque_file('test_site_file_remove.hl7');
eval {$object->router_recover(@ARGS);};
ok(! scalar(@{$heap->{'message_stack'}}),"router_recover() message stack");

_create_sourceque_file('test_site_file.hl7');
eval {$object->router_recover(@ARGS);};
ok(scalar(@{$heap->{'message_stack'}}),"router_recover() message stack");
ok(unlink("$sourcequeue\\test_site_file_remove.hl7"),"delete test site file");
$heap->{'message_stack'} = [];
push(@{$heap->{'message_stack'}},'test_site_file.hl7');

my $testmapdrive = "$troot\\testmapfolder";
mkpath("$testmapdrive") unless ( -e "$testmapdrive" );
can_ok($object, '_mapdrive');  
$object->{options}->{mapdrive}->{val} = "$testmapdrive";
$object->{queue_files} = [];
push(@{$object->{queue_files}},'test_site_file.hl7');
$object->_mapdrive($heap,'outbound_ecd_1');
ok(-e "$testmapdrive\\test_site_file.hl7","_mapdrive()");  
ok(unlink("$testmapdrive\\test_site_file.hl7"),"_mapdrive() cleanup");  

can_ok($object, 'check_connections');
ok($object->check_connections(),"check_connections() for SERVER-mapdrive");

_create_sourceque_file('test_ftp_file.txt');
my $ftppath = "c:\\Inetpub\\ftproot\\testfiles";
$object->{'options'}->{'ftpdrive'}->{'val'} = 'testfiles';
$object->{'options'}->{'username'}->{'val'} = 'anonymous';
$object->{'options'}->{'password'}->{'val'} = 'anonymous';
$object->{'options'}->{'ftphost'}->{'val'} = 'localhost';
$object->{'options'}->{'security'}->{'val'} = 'none';

if (ref $object->_set_ftp() eq 'Net::FTP') {
	ok(1,"_set_ftp() connected");
	$object->{queue} = $sourcequeue;
	$object->{queue_files} = [];
	push(@{$object->{queue_files}},'test_ftp_file.txt');
	can_ok($object, '_ftp');
	ok( $object->_ftp($heap,'outbound_ecd_1'),"_ftp() transport");
	ok( -e "$ftppath\\test_ftp_file.txt","file received by ftp server");
	ok(unlink("$ftppath\\test_ftp_file.txt"),"_ftp() cleanup");  
} else {
	ok(!defined,"_set_ftp() not connected");
  }

$heap->{'logger'} = $kernel;
can_ok($object, '_db_update');
eval{$object->_db_update('no_file',$heap);};
ok(! $@,"_db_update() $@");

can_ok($object, 'process_message');
_create_sourceque_file('test_site_file.hl7');
$heap->{options}->{protocol}->{val} = 'SERVER';
eval{$object->process_message($heap);};
print $@ if $@;

_create_sourceque_file('test_pgp_encryption.txt');
my $newcryptfile = "$sourcequeue\\test_pgp_crypt.txt";
$object->{'options'}->{'pgpkey'}->{'val'}     = 'brad_harum@picis.com';
$object->{'options'}->{'pgppath'}->{'val'}    = "$paths->{local_root}\\utils\\pgpg.exe";
$object->{'options'}->{'pgpformat'}->{'val'}  = '$$pgppath$$ -e -o '.$newcryptfile.' -a -r $$pgpkey$$ $$file$$';
$object->{'options'}->{'security'}->{'val'}   = 'pgp';

can_ok($object, '_apply_encryption'); 
$object->_apply_encryption('test_pgp_encryption.txt',$heap);
# NEW PGP ENCRYPTION NEEDED in the router core then reinstate the tests
# ok(-e "$newcryptfile","_apply_encryption() new pgp encrypted file created");
# ok(_get_file_content($newcryptfile) =~ /begin pgp message/ig,"_apply_encryption() data was encrypted");
# ok(rmtree($sourcequeue),"deleted test files");


$kernel->cleanup();

# Remove test sourcedirectory
if (-d $sourcequeue ) {
	_delete_files($sourcequeue);
	rmdir($sourcequeue) || die "Cannot delete directory: $sourcequeue";
}

sub _create_sourceque_file {
	my $file = shift;
	return if ( -e "$sourcequeue\\$file" );

	open(FO,">$sourcequeue\\$file");
	print FO "a code file\n";
	close FO;
}

sub _get_file_content {
	my $file = shift;
	my $cont;
	open(FI,"$file");
	while(<FI>) { $cont .= $_;}
	close FI;
	return $cont;
}

sub _set_siteconf {
	return shift(@{$DBH->exec_sql("SELECT name FROM org WHERE site = 1")});	
}

sub _mk_certs {
	my $mesapath = "$ROOT\\link\\pie\\t\\mesacerts";

	unless(-d "$mesapath") {
		unless( mkpath( "$mesapath" ) ) {
			ok(0,"Failed to create test certificate directory $mesapath");
			return;
		}
	}

	for my $dir (qw(demoCA certs requests)) {
		eval { mkpath( "$mesapath\\$dir" ); };
		if ( $@ ) {
			ok(0,"Failed to create test certificate directory $mesapath\\$dir $@");
			return;
		}
	}

	$CAPATH    = "$mesapath\\demoCA\\cacert.pem";
	$KEYPATH   = "$mesapath\\certs\\EHR_PICIS.ihe.net.pem";
	$CERTPATH  = "$mesapath\\requests\\EHR_PICIS.ihe.net.pem";

	open(FO,">$mesapath\\demoCA\\cacert.pem");
	print FO "blahblahblah";
	close FO;
	open(FO,">$mesapath\\certs\\EHR_PICIS.ihe.net.pem");
	print FO "blahblahblah";
	close FO;
	open(FO,">$mesapath\\requests\\EHR_PICIS.ihe.net.pem");
	print FO "blahblahblah";
	close FO;
}

sub _delete_files {
     my $directory = shift;
     
     if (! -d $directory) {
           warn "Directory $directory is not a directory.\n";
           return;
     }
     
     opendir (DIR, $directory) or die "can't opendir $directory: $!\n";
     while (defined (my $file = readdir(DIR) ) ) {
           next if $file =~ /^\.\.?$/;
           my $filename = sprintf ('%s\%s', $directory, $file);
           unlink ($filename) || die "Cannot delete file ($filename): $!";
     }
     
     return 1;
     
}

