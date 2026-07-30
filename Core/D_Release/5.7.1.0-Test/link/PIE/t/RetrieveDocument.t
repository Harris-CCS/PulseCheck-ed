# verify module creates find retrieve document query 
# RetrieveDocument.pm
# class HIE::RetrieveDocument
#
# written by: brad harum 6/23/2010
#
#
use strict; 
use POESIM;
use XML::Simple;
use Test::More qw(no_plan);

my $fd;
use_ok('HIE::RetrieveDocument');
eval {
	$fd = HIE::RetrieveDocument->new( {
				'xca'         => 1,
				'async'       => 1, 
				'replyTo'     => 'http://no.where.com/', 
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '', 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok(! $@ && ref $fd eq 'HIE::RetrieveDocument', 'HIE::RetrieveDocument::new() instance created');

my $fdd;
eval {
	$fdd = HIE::RetrieveDocument->new( {
				'xca'         => 1,
				'async'       => 1, 
				'schema'     => '', 				
				'replyTo'     => 'http://no.where.com/', 
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '', 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsrepository'
	} );
};

ok(ref $fd eq ref $fdd,"Singleton successful");
my $hash_args = {
	'homeid'=>'1.my.home.id.2.3.4.5',
	'docid'=>'1.a.file.name.2.3.4.5',
	'repuuid'=> '1.repository.hosting.file.2.3.4.5'
};


my $query = $fd->get_meta($hash_args);
my ($site,$instance,$type,$path,$msg) = (1,1,'outbound','ccd','');
my $kernel  = POESIM->new($type,$path);  
my $session = $kernel;

$query =~ /(<\?xml.*>)/s;
ok($kernel->check_xml($1),"XML Validated");

eval {
	$fdd = HIE::RetrieveDocument->new( {
				'xca'         => 1,
				'async'       => 1, 
				'schema'     => '', 
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '', 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok($@, "Singleton object check");

eval {
	$fdd = HIE::RetrieveDocument->new( {
				'xca'         => 1,
				'async'       => 1, 
				'replyTo'     => 'http://no.where.com/', 
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '', 
				'endpoint'    => '://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok($@, "Endpoint argument check");

eval {
	$fdd = HIE::RetrieveDocument->new( {
				'xca'         => 1,
				'async'       => 1, 
				'replyTo'     => 'http://no.where.com/', 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry',
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '' 
	} );
};

ok($fdd->_set_uuid() =~ /\S/,"UUID generated");
ok($fdd->_get_schema() =~ /\S/,"Schema generated");
ok($fdd->_get_endpoint() == "http://ihexds.nist.gov:9080/tf6/services/xdsregistry","Endpoint set");
ok($fdd->_get_async(),"ASYNC set");
ok($fdd->_get_replyto() == 'http://no.where.com/',"ASYNC Reply address set");
ok($fdd->_get_soapenvns(),"Soap envelope name space set");
ok($fdd->_get_soapelens() eq 'wsa',"Soap body name space set");
ok($fdd->_get_soapaction(),"Soap body name space set");
ok($fdd->_get_xca(),"XCA Enabled");

