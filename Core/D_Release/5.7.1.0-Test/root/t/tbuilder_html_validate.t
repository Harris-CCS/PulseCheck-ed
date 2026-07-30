###
#	The published HTML output files are checked for
#	HTML errors. The test uses HTML::Lint for the
#	validation of the content. Only files are checked
#	that have a publication_date timestamp and which
#	status is set to active.
###

use strict;
use Win32::ODBC;
use HTML::Lint;
use URI::Escape;
use Test::More qw(no_plan);

# Some delibratetly added non-HTML compliant attributes
$HTML::Lint::HTML4::isKnownAttribute{'span'}->{'onselectstart'} = 1;
$HTML::Lint::HTML4::isKnownAttribute{'span'}->{'oncontextmenu'} = 1;
$HTML::Lint::HTML4::isKnownAttribute{'span'}->{'value'}         = 1;
$HTML::Lint::HTML4::isKnownAttribute{'span'}->{'attach'}        = 1;
$HTML::Lint::HTML4::isKnownAttribute{'div'}->{'onselectstart'}  = 1;
$HTML::Lint::HTML4::isKnownAttribute{'input'}->{'_click'}       = 1;
$HTML::Lint::HTML4::isKnownAttribute{'input'}->{'_mouseup'}     = 1;
$HTML::Lint::HTML4::isKnownAttribute{'textarea'}->{'_click'}    = 1;

my $dbh      = Win32::ODBC->new('ibex');
my $sql_part =
'SELECT name,site FROM tpl_part WHERE status=\'A\' AND publication_date IS NOT NULL';
my $sql_org = 'SELECT site,root FROM org';

$dbh->Sql($sql_part);

my ( @parts, %root );
while ( $dbh->FetchRow ) {
	my %hsh = $dbh->DataHash;
	push @parts, \%hsh;
}

$dbh->Sql($sql_org);
while ( $dbh->FetchRow ) {
	my @rw = $dbh->Data;
	$root{ $rw[0] } = $rw[1];
}

#plan tests => $#parts+1;

foreach my $p (@parts) {
	my $d = '\\\\';
	$p->{'name'} =~ s/ /_/g;
	my $file = $root{ $p->{'site'} } . 'htdocs' . $d    
	  . $p->{'site'} . $d . 'parts' . $d . $p->{'name'} . '.txt';

	my $html;
	open( F, "<$file" ) or next;
	while (<F>) {
		$html .= $_;
	}
	close F;

	my $lint = HTML::Lint->new;
	$lint->parse(uri_escape($html));
	
	unless(ok( !$lint->errors, 'validate_html:' . $p->{'name'} )) {
		foreach my $error ($lint->errors) {
			diag($error->as_string);
		}
    }
}
