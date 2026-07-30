#################################################################################
##                                                                             ##
##               This tests the IBEX::OE::Codeset object.                      ##
#
# Verify for each interface type that the mfu_complete() routine will set only those 'searchable' values
# that are new 'svc' entries and of appropriate interface types.

use strict;
use Test::More tests => 15;
use DBI;
use TestMethods;

require_ok('lib12.ibx');

my $user = 9999;
my $site = 255;

my $dbh = DBI->connect('dbi:ODBC:ibex');

my %svc = (
	'code'          => 'XXX',
	'status'        => 'A',
	'site'          => $site,
	'name'          => 'Searchable Test',
	'dateadd'       => '',
	'datechg'       => '',
	'usradd'        => $user,
	'usrchg'        => 0,
	'amt'           => '.00',
	'svctype'       => 0,
	'chgcode'       => 'ZZZ',
	'face'          => '',
	'apc'           => '',
	'cpt'           => '',
	'prompt'        => '',
	'promptreq'     => '',
	'lrreq'         => '',
	'billto'        => '',
	'maxqty'        => '',
	'repeat'        => '',
	'repeatby'      => '',
	'specimens'     => '',
	'multi'         => '',
	'hcpcs'         => '',
	'blood'         => '',
	'micro'         => '',
	'timereq'       => '',
	'datereq'       => '',
	'task'          => '',
	'lvlpts'        => '',
	'lvlmin'        => '',
	'department'    => 'ED',
	'timeout'       => 0,
	'checkde'       => '',
	'cptmods'       => '',
	'pervisit'      => '',
	'cmt'           => '',
	'Lynx_Category' => '',
	'searchable'    => ''
);

# Initialize the default value to 'Y'
# Clear any unwanted entries that could affect testing
{
	my $sth = $dbh->prepare( "UPDATE org SET opts=substring(opts,1,87)+'Y'+substring(opts,89,255) WHERE site=$site" );
 	my @svc_list;
	$sth->execute();
	$sth = $dbh->prepare( "SELECT svc FROM svc WHERE site=$site AND name='$svc{'name'}'");
	$sth->execute();
	while ( my $row = $sth->fetchrow_hashref() ) {
		push @svc_list, $row->{'svc'};
	}
	if ( @svc_list ) {
		$sth = $dbh->prepare( 'DELETE FROM svc WHERE svc IN (' . join ( ',', @svc_list ) . ')' );
		$sth->execute();
	}
}

# Verify that the mfu_complete routine does not update existing entries.
$svc{'searchable'} = 'N';
{
	my $sql = 'INSERT INTO svc (' . join ( ',', map { "$_" } keys %svc ) . ') VALUES (' . join ( ',', map { "'$_'" } values %svc ) . ')';
	my $sth = $dbh->prepare( $sql );
	$sth->execute();
	IBEX::OE::mfu_complete($site);
	$sth = $dbh->prepare( "SELECT svc,searchable FROM svc WHERE site=$site AND name='$svc{'name'}'");
	$sth->execute();
	my $row = $sth->fetchrow_hashref();
	is ( $row->{'searchable'}, 'N', "'searchable' NOT changed for existing entry" );
	$sql = "DELETE FROM svc WHERE svc = $row->{'svc'}";
	$sth = $dbh->prepare( $sql );
	$sth->execute();
}

# Verify that the mfu_complete routine updates the 'searchable' status properly
$svc{'searchable'} = '';
my $sth = $dbh->prepare("SELECT opts FROM org WHERE site=$site");
$sth->execute();
my $row = $sth->fetchrow_hashref();
my $searchable = substr( $row->{ 'opts' }, 87, 1 );	
for my $face ( '', 'C', 'D', 'E', 'H', 'L', 'N', 'P', 'Q', 'R', 'S', 'X', 'Z' ) {
	$svc{'face'} = $face;
	my $exp =  ( $face ne 'S' && $face ne '' ) ? 'Y' : ' ';
	my $sql = 'INSERT INTO svc (' . join ( ',', map { "$_" } keys %svc ) . ') VALUES (' . join ( ',', map { "'$_'" } values %svc ) . ')';
	my $sth = $dbh->prepare( $sql );
	$sth->execute();
	IBEX::OE::mfu_complete($site, $searchable);
	$sth = $dbh->prepare( "SELECT svc,searchable FROM svc WHERE site=$site AND name='$svc{'name'}'");
	$sth->execute();
	my $row = $sth->fetchrow_hashref();
	is ( $row->{'searchable'}, $exp, "'searchable' value for face='$face'" );
	$sql = "DELETE FROM svc WHERE svc = $row->{'svc'}";
	$sth = $dbh->prepare( $sql );
	$sth->execute();
}
