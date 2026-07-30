# verify module creates find documents query 
# SubmissionSets.pm
# class HIE::SubmissionSet
#
# written by: brad harum 6/22/2010
#
#
use strict; 
use POESIM;
use XML::Simple;
use Test::More qw(no_plan);

my $fd;
use_ok('HIE::SubmissionSets');
eval {
	$fd = HIE::SubmissionSets->new( {
				'person'      => "abcdef6789lmnop^^^&amp;1.3.6.1.4.1.21367.2005.3.7&amp;ISO", 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};
print $@,"\n";
ok(! $@ && ref $fd eq 'HIE::SubmissionSets', 'HIE::SubmissionSet::new() instance created');

my $fdd;
eval {
	$fdd = HIE::SubmissionSets->new( {
				'person'      => "abcdef6789lmnop^^^&amp;1.3.6.1.4.1.21367.2005.3.7&amp;ISO", 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok(ref $fd eq ref $fdd,"Singleton successful");
my $query = $fd->get_meta();
my ($site,$instance,$type,$path,$msg) = (1,1,'outbound','ccd','');
my $kernel  = POESIM->new($type,$path);  
my $session = $kernel;

ok($kernel->check_xml($query),"XML Validated");

eval {
	$fdd = HIE::SubmissionSets->new( {
				'person'      => "abcdef6789lmnop", 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok($@, "Person ID argument check");

eval {
	$fdd = HIE::SubmissionSets->new( {
				'person'      => "abcdef6789lmnop^^^&amp;1.3.6.1.4.1.21367.2005.3.7&amp;ISO", 
				'endpoint'    => '://ihexds.nist.gov:9080/tf6/services/xdsregistry'
	} );
};

ok($@, "Endpoint argument check");

eval {
	$fdd = HIE::SubmissionSets->new( {
				'xca'         => 1,
				'async'       => 1, 
				'replyTo'     => 'http://no.where.com/', 
				'person'      => "abcdef6789lmnop^^^&amp;1.3.6.1.4.1.21367.2005.3.7&amp;ISO", 
				'endpoint'    => 'http://ihexds.nist.gov:9080/tf6/services/xdsregistry',
				'soapelens'   => '',
				'soapenvns'   => '',
				'soapaction'  => '', 
				'lastreqtime' => '20100622151000'
	} );
};

ok($fdd->_set_uuid() =~ /\S/,"UUID generated");
ok($fdd->_get_person() == 'abcdef6789lmnop^^^&amp;1.3.6.1.4.1.21367.2005.3.7&amp;ISO' ,"HIE::SubmissionSets::_get_person()");
ok($fdd->_get_schema() =~ /\S/,"Schema generated");
ok($fdd->_get_endpoint() == "http://ihexds.nist.gov:9080/tf6/services/xdsregistry","Endpoint set");
ok($fdd->_get_lastreqtime() == 20100622151000,"Last request time set");
ok($fdd->_get_async(),"ASYNC set");
ok($fdd->_get_replyto() == 'http://no.where.com/',"ASYNC Reply address set");
ok($fdd->_get_soapenvns(),"Soap envelope name space set");
ok($fdd->_get_soapelens() eq 'wsa',"Soap body name space set");
ok($fdd->_get_soapaction(),"Soap body name space set");
ok($fdd->_get_xca(),"XCA Enabled");

