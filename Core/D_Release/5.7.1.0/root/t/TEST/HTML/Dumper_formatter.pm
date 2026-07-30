BEGIN{
	#pull these in now, so I can overrride some methods
	use HTML::Template;
	use HTML::Template::Dumper;

	#override the HTML::Template object creation function to use our new private one
	do 'lib14.ibx';
	*IBEX::HTML::TEMPLATE::create = \&IBEX::Test::html_template_create;

	#store a code reference to the orignal HTML::Template::new method
	our $orig_html_template_new_code_ref = \&HTML::Template::new;
}

#override HTML::Template::new with my own version. This keeps from having to replace all calls to that method with my own
#(wouldn't be able to get all references anyway)
sub HTML::Template::new{ my $class = shift; my %params = @_; IBEX::Test::html_template_create($params{'filename'}); }

#create HTML::Template::Dumper::new method (normally this just inherits from HTML::Template).
#Call the stored code ref to the original HTML::Template new (becuase the current new is already overridden)
sub HTML::Template::Dumper::new{ $orig_html_template_new_code_ref->(@_); }

#This is a formatter for HTML::Template::Dumper. It formats the output parameters so they can be more easily compared.
#This formatter flattens the list of parameters to show only name-value pairs and only those paramters that have actual string values.
#Since loops re-use the same parameters, The parameters here will repeat.
package Test::HTML::Dumper_formatter;
use strict;

#inherit and override from standard HTML::Template::Dumper Data::Dumper module
use base 	'HTML::Template::Dumper::Data_Dumper';

sub new{
	my $class =shift;
	my $self = bless({unroll=>[]},$class);
}

#required by HTML::Template::Dumper::Format
sub parse{
	my $self = shift;
	my $val  = shift || return;
	$val;
}

#required by HTML::Template::Dumper::Format
sub dump{
	my $self = shift;
	my $val = shift || return;
	$self->_reentrant_unroll( $val );
	join("\n",@{$self->{'unroll'}});
}

#internal function that unrolls the paramters into a flat list of name=value
sub _reentrant_unroll{
	my $self = shift;
	my $val = shift;
	if(ref($val) eq 'HASH'){
		my($k,$v);
		while( ($k,$v) = each %{ $val } ){
			$self->_reentrant_unroll($k,$v);
		}
	} elsif(ref($val) eq 'ARRAY'){
		foreach my $ele (@{ $val }){
			$self->_reentrant_unroll($ele);
		}
	} elsif(! ref($val)) {
		my $val2 = shift;
		if(ref($val2) || $val =~ /^__/){ return; }
		$val2 =~ s/\n|=//g;
		my $parsed = $val . '=' . $val2;
		push(@{ $self->{'unroll'} }, $parsed);
	}
}

#package that houses internal test functions
package IBEX::Test;
use strict;

#replaces IBEX::HTML::TEMPLATE::create function... see symbol gloab at top of this file
sub html_template_create { 
	my $file = shift;
	my $obj = HTML::Template::Dumper::new('HTML::Template::Dumper',filename => $file, die_on_bad_params=>0,loop_context_vars=>1);
	$obj->set_output_format('Test::HTML::Dumper_formatter');
	$obj;
}

1;