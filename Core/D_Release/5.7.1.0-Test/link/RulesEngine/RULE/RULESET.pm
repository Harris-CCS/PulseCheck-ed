# The RULE::RULESET object contains one or more RULESET objects and essentially constitues an entire xml file
package RULE::RULESET;

# $rs = new RULE::RULESET($xmlstring_or_filename, $include_inactive_rules_from_xml);

	use strict ( 'vars', 'subs' );

	use XML::Parser;
	use vars('$ERROR');

	sub new {
		my ( $class, $xmlstring_or_file, $include_inactive ) = @_;
		my $self = bless { }, $class;

		$ERROR='';
		@rule_parse::RULES = ();
		$rule_parse::VALID = 0;

		if ( $xmlstring_or_file ) {
			my $XML = new XML::Parser(
				Style    => 'Subs',
				Handlers => { Char  => \&rule_parse::char},
				Pkg      => 'rule_parse'
			);
			if ( -e $xmlstring_or_file and -s $xmlstring_or_file ) {
				eval { $XML->parsefile($xmlstring_or_file); };
				$self->{'xml_file'} = $xmlstring_or_file;
			} else {
				eval { $XML->parse ( $xmlstring_or_file ); };
				$self->{'xml_string'} = $xmlstring_or_file;
			}
			if ( $@ ){	# file that should have worked didn't work either
				$ERROR = $@."\nXML:".$xmlstring_or_file;
				die ( $@."\nXML:".$xmlstring_or_file );
			}
			if ( ! $rule_parse::VALID ) {
				$ERROR = 'Missing proper start tag for XML';
				die ( 'Missing proper start tag for XML' );
			}
		}

		my @ruleset;

		my $rule_error = sub {
			my $arg = shift;
			'Bad rule (' . $arg->{'id'} .') ' . $arg->{'name'} . ': ' . $@;
		};

		foreach ( @rule_parse::RULES ) {
			my %flags = %{ $_->{'flags'} };
			my %meta  = %{ $_->{'meta'} };
			delete $_->{'flags'};
			delete $_->{'meta'};

			# Convert old email_msg_hdr to be a non-meta value to allow newlines.
			$_->{'email_msg_hdr'} = $meta{'email_msg_hdr'} if ! $_->{'email_msg_hdr'};
			delete $meta{'email_msg_hdr'} if exists $meta{'email_msg_hdr'};
			$_->{'long_description'} =~ s/^\s+//;

			my $r = RULE::RULE->new ( $_, \%flags, \%meta );
			if ( $r ) {
				next if ! $include_inactive && $r->{'status'} eq 'I';
				$r->{'parent'} = $self;
				push @ruleset, $r;
				$self->{'id_lookup'}->{$r->{'id'}} = $r;
				$self->{'name_lookup'}->{lc $r->{'name'}} = $r;
			} else {
				$ERROR = &{$rule_error}($_);
			}
		}
		$self->{'ruleset'} = \@ruleset;
		return($self);
	}


	# for statistic reporting
	sub query {
		my $self = shift;
		return ( scalar @{$self->{'ruleset'}} ) ;
	}

	sub query_detail {
		my $self = shift;
		my $out = $self->query()." active rules\n";
		my $rcount=0;
		foreach ( @{$self->{'ruleset'}} ) {
			$out .= 'rule ' . sprintf ( '%03d', $rcount ) . ' : ' . $_->{'name'} . "\n";
			$rcount++;
		}
		$out;
	}

	# get number of rules in current ruleset
	sub get_count {
		scalar(@{$_[0]->{'ruleset'}});
	}

	# get an RULE::RULE object from ruleset by name
	sub get_rule_by_name {
		$_[0]->{'name_lookup'}->{lc $_[1]};
	}

	# get an RULE::RULE object from the ruleset by id
	sub get_rule_by_id {
		$_[0]->{'id_lookup'}->{$_[1]};
	}

	# add a properly specified RULE::RULE object to the recordset
	sub add_rule{
		my ( $self, $rule ) = @_;
		return ( 0 ) if ! $rule;
		$rule->{'dirty'} = 1;
		$rule->{'parent'} = $self;
		push @{ $self->{'ruleset'} }, $rule;
		$self->{'id_lookup'}->{$rule->{'id'}} = $rule;
		$self->{'name_lookup'}->{lc $rule->{'name'}} = $rule;
		return ( 1 );
	}

	# remove an RULE::RULE from the ruleset
	sub remove_rule {
		my $self = shift;
		$_[0]->{'status'} = 'D';
		@{ $self->{'ruleset'} } = grep { $_->{'status'} ne 'D' } @{ $self->{'ruleset'} };
		my $i = 0;
		$self->{'id_lookup'} = ();
		for ( $i = 0; $i < @{$self->{'ruleset'}} ; $i++ ) {
			my $r = $self->{'ruleset'}->[$i];
			$self->{'id_lookup'}->{$r->{'id'}} = $i;
		}
		return ( 1 );
	}

	# get a list of all rules (actual RULE::RULE objects)
	sub get_all_rules{
		my $self = shift;
		@{$self->{'ruleset'}};
	}

	# get an xml string representing the entire ruleset and rules
	sub to_xml{
		my $self = shift;
		my $done_by = 'Last updated on ' . scalar(localtime).' by '.$main::USERNAME . ' (' . $main::USER .')';
		my $xml = '<!-- '.$done_by.' -->'."\n".'<ibex_rules version="'.$rule_parse::VERSION.'">'."\n";
		foreach ( @{$self->{'ruleset'}} ) {
			$xml .= $_->to_xml();
		}
		$xml .= '</ibex_rules>';
	}

	# write xml string to file (or update the file version of the recordset)
	sub write_to_file {
		my $self = shift;
		my $file = $_[0] || $self->{'xml_file'};
		if ( ! $file ) {
			$ERROR = 'Filename needed';
			return 0;
		}
		if(! open XML_OUT, '>'.$file){
			$ERROR = 'Can not open '.$file.' for writing';
			return 0;
		}
		print XML_OUT $self->to_xml();
		close XML_OUT;
		1;
	}

	# since we set a reference in each rule to this ruleset... break that relationship
	sub DESTROY {
		my $self = shift;
		foreach ( @{$self->{'ruleset'}} ) {
			$_->{'parent'} = undef;
		}
	}



# routines called by the XML parser during parse of the xml file
package rule_parse;

	our $VERSION = '1';
	our ( @RULES, $VALID, $CHAR, %tmp_rule ) = ();

	sub ibex_rules {
		my %prs = @_[2..@_-1];
		die "Version mismatch in rule defintion" if $prs{'version'} ne $VERSION;
		@RULES = ();
		$VALID = 1;
		$CHAR='';
		%tmp_rule = ();
	}

	sub risk_rule {
		my %prs = @_[2..@_-1];
		%tmp_rule = ('type' => 'risk_rule');
		$tmp_rule{'status'} = $prs{'status'};
		$tmp_rule{'id'} = $prs{'id'}; $tmp_rule{'name'} = $prs{'name'};
	}

	sub risk_rule_ {
		my %t2 = %tmp_rule;
		push @RULES, \%t2;
	}

	sub email_msg_hdr_ {
		$CHAR =~ s/^\s*//;
		$tmp_rule{'email_msg_hdr'} = $CHAR if $tmp_rule{'id'};
		$CHAR = '';
	}

	sub short_description_ {
		$tmp_rule{'short_description'} = $CHAR if $tmp_rule{'id'};
		$CHAR = '';
	}

	sub long_description_ {
		$tmp_rule{'long_description'} = $CHAR if $tmp_rule{'id'};
		$CHAR = '';
	}

	sub rule_ {
		$tmp_rule{'rule'} = $CHAR if $tmp_rule{'id'};
		$CHAR= '';
	}

	sub meta_data {
		my %prs = @_[2..@_-1];
		for ( keys %prs ) {
			if ( $prs{$_} =~ /\|/ ) {
				$tmp_rule{'meta'}->{$_} = [ split /\|/, $prs{$_} ];
			} else {
				$tmp_rule{'meta'}->{$_} = $prs{$_};
			}
		}
	}

	sub change_info {
		if ( $tmp_rule{'id'} ) {
			my %prs = @_[2..@_-1];
			$tmp_rule{"change_$_"} = $prs{$_} for keys %prs;
		}
	}
	sub change_info_ {
		if ( $tmp_rule{'id'} ) {
			chomp($CHAR);
			$tmp_rule{'change_info'} = $CHAR;
		}
		$CHAR='';
	}

	sub create_info {
		if ( $tmp_rule{'id'} ) {
			my %prs = @_[2..@_-1];
			$tmp_rule{"create_$_"} = $prs{$_} for keys %prs;
		}
	}
	sub create_info_ {
		if ( $tmp_rule{'id'} ) {
			chomp($CHAR);
			$tmp_rule{'create_info'} = $CHAR;
		}
		$CHAR='';
	}

	sub flags {
		if ( $tmp_rule{'id'} ) {
			my %prs = @_[2..@_-1];
			foreach ( keys %prs ) {
				$tmp_rule{'flags'}->{$_} = ($prs{$_} && $prs{'flag'} ne 'N') ? 1 : 0;
			}
		}
	}

	sub char {
		my $in = $_[1];
		$in =~ s/&lt;/</g;
		$in =~ s/&gt;/>/g;
		$in =~ s/&quot;/"/g;
		$in =~ s/&apos;/'/g;
		$in =~ s/&amp;/&/g; # The escapeing of the & must be last when doing the unescapes
		$CHAR .= $in;
	}

1;
