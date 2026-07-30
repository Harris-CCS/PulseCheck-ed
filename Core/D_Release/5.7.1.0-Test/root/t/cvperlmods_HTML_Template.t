## NAME
##     HTML::Template - Perl module to use HTML Templates from CGI scripts
## 
## SYNOPSIS
##     First you make a template - this is just a normal HTML file with a few
##     extra tags, the simplest being <TMPL_VAR>
## DESCRIPTION
##     This module attempts to make using HTML templates simple and natural. It
##     extends standard HTML with a few new HTML-esque tags - <TMPL_VAR>,
##     <TMPL_LOOP>, <TMPL_INCLUDE>, <TMPL_IF>, <TMPL_ELSE> and <TMPL_UNLESS>.
##     The file written with HTML and these new tags is called a template. It
##     is usually saved separate from your script - possibly even created by
##     someone else! Using this module you fill in the values for the
##     variables, loops and branches declared in the template. This allows you
##     to separate design - the HTML - from the data, which you generate in the
##     Perl script.
## 
##     This module is licensed under the GPL. See the LICENSE section below for
##     more details.
## 
## TUTORIAL
##     If you're new to HTML::Template, I suggest you start with the
##     introductory article available on the HTML::Template website:
## 
##        http://html-template.sourceforge.net
##--------------------------------------------------------------------##
##
## HTML::Template Module Test Program
##
##  Written by: Brad Harum
##
##  This program will test the USE statment with HTML::Template along
##  with the proper directory path where the Template.pm module is 
##  installed along with calling two New methods.
##
##
##
use Test::Simple tests => 4;
use HTML::Template;

$ENV{'path'} = $ENV{'path'} || $ENV{'PATH'};
my $pre = '';
my @paths = split(/\;/,$ENV{'path'});
foreach my $p (@paths) {
	if ($p =~ /^([a-z]\:\\perl)/i) {
		$pre = $p;
		die "cant find perl path" if (! -e "$pre\\perl.exe");
		$pre =~ s/bin/site/;
		$pre =~ s/\\/\\\\/g;
		$pre =~ s/\\\\$//;
		last;
	}
}

my $titlepath = $pre;
$titlepath =~ s/\\\\/\\/g;

ok(-e "$pre\\lib\\html\\template.pm","TEMPLATE.pm in path=$titlepath\\lib\\html\\template");

ok(HTML::Template::DEFAULT->new(),'HTML::Template::DEFAULT->new()');

ok(HTML::Template::COND->new(),'HTML::Template::COND->new()');

ok($HTML::Template::VERSION == 2.91,'HTML::Template VERSION = 2.91');
