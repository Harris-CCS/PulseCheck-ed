# the RULE::RULE object contains the data elements for a rule and essentially constitutes the <risk_rule> tag in the xml
package RULE::RULE;

	use constant MAX_RULE_NAME => 60;

	# $rule = new RULE::RULE( {
	#   name => 'my rule', rule => $rule_text, type => 'risk_rule', short_description => $short_description,
	#   long_description => $long_description, flag_at_remove => $flag_at_remove, flag_on_tracking => $flag_on_tracking_board,
	#   notify_attending => $notify_attending, notify_primarynurse => $notify_primarynurse, notify_other => $notify_other
	# );

	sub new {

		return undef, 'Invalid rule specification on first parameter (rule)'   if ref($_[1]) ne 'HASH';
		return undef, 'Invalid rule specification on second parameter (flags)' if $_[2] && ref($_[2]) ne 'HASH';
		return undef, 'Invalid rule specification on third parameter (meta)'   if $_[3] && ref($_[3]) ne 'HASH';

		# Generate local values to be assigned to the object
		my %rule = %{$_[1]};
		my %flags = %{$_[2]};
		my %meta = %{$_[3]};

		foreach ( qw(name rule type) ) {
			return undef, "'$_' parameter required for rule creation" if ! $rule{$_};
		}

		$rule{'status'} = $rule{'status'} || 'A';
		$rule{'id'}     = &crand() if ! $rule{'id'};
		$rule{'id'}     = lc($rule{'id'});
		$rule{'rule'}   = uc $rule{'rule'};
		$rule{'rule'}   =~ s/^\s*|\s*$//g;
		$rule{'rule'}   =~ s/\s+/ /g;
	  unless ( exists $rule{'create_info'} ) {
			$rule{'create_info'}   = 'Created on ' . scalar(localtime).' by '.$main::USERNAME;
			$rule{'create_userid'} = $main::USER || 0;
			$rule{'create_utime'}  = time;
		}

		# Create the elements of the object
		my $rule = \%rule;
		my $self = bless $rule, $_[0];
		$self->{'flags'} = \%flags;
		$self->{'meta'} = \%meta;

		$self;
	}

	sub query {
		my $self = shift;
		my $f  = $self->{'stat_fired'};
		my $nf = $self->{'stat_notfired'};
		$nf += $f;
		my $out = "$self->{'name'} ($self->{'id'}): $f/$nf\n";
		foreach ( keys %{ $self } ) {
			my $d = $self->{$_};
			if ( ref($d) eq 'HASH' ) {
				my %td = %{ $d };
				foreach ( values %td ) {
					_clean_data($_);
				}
				$d = join(';', map{ $_ . '=' . $td{$_} } keys(%td) );
			} else {
				_clean_data ( $d );
			}
			$out .= "$_: $d\n";
		}
		$out;
	}

	sub _clean_data {
		$_[0] =~ s/^\s+//;
		$_[0] =~ s/\s+$//;
		chomp($_[0]);
		$_[0];
	}

	sub to_xml {
		# Convert the Rule to XML format for storage in the Ruleset file
		my $self = shift;
		if ( ! $self->{'change_info'} || $self->{'dirty'} ) {
      $self->{'change_info'}   = 'Last updated on ' . scalar(localtime).' by '.$main::USERNAME;
      $self->{'change_userid'} = $main::USER;
      $self->{'change_utime'}  = time;
    }
		my $xml = '<' . $self->{'type'}.' ';
		foreach('name', 'status', 'id'){ $xml .= ' ' . $_ . ' = "' . &escape($self->{$_}) . '" ' }
		$xml .=
			">\n" .
			'  <flags ' .  _build_attr($self->{'flags'}) . "/>\n" .
			'  <meta_data ' . _build_attr($self->{'meta'}) . "/>\n";
		foreach( 'long_description', 'short_description', 'rule', 'email_msg_hdr', 'change_info', 'create_info'){
			$xml .= '  <' . $_;
			$xml .= ' userid = "' . $self->{'change_userid'} . '" utime = "' . $self->{'change_utime'} . '"' if /change_info/;
			$xml .= ' userid = "' . $self->{'create_userid'} . '" utime = "' . $self->{'create_utime'} . '"' if /create_info/;
	    $xml .= '>' . _clean_data(&escape($self->{$_})) . '</' . $_ . ">\n";
		}
		$xml .= '</'. $self->{'type'} . '>'."\n";
		$xml;
	}

	sub _build_attr{
		my $aref = shift;
		my @xml;
		for my $k ( keys %{$aref} ) {
		  my $attr;
		  if ( ref $aref->{$k} eq 'ARRAY' or ref $aref->{$k} eq 'HASH' ) {
		    my @t = (ref $aref->{$k} eq 'ARRAY') ? @{ $aref->{$k} } : %{ $aref->{$k} };
		    &escape( $_ ) for @t;
		    $attr = $k . '="' . (join '|', @t) . '"';
		  } else {
		    $attr = $k . '="' . &escape($aref->{$k}) . '"';
		  }
		  push @xml, $attr;
		}
		join ' ', @xml;
	}

	# intenal routine to calculate unique id
	sub crand {
		my ($numchar) = @_;
		$numchar = $numchar || 12;
		my ( $i, $tmpNum, $tmpChar, $buildChar );
		for ( $i = 0; $i <= ($numchar/2)-1; $i++ ) {
			RAND: { $tmpNum = int(rand(255));
				$tmpChar = chr($tmpNum);
				$buildChar = "$buildChar" . "$tmpChar";
			}
		}
		$buildChar = unpack('H*', $buildChar);
		$buildChar;
	}

	sub escape {
		my $in = $_[0];
		$in =~ s/&/&amp;/g; # The escapeing of the & must be first when doing the escapes
		$in =~ s/</&lt;/g;
		$in =~ s/>/&gt;/g;
		$in =~ s/"/&quot;/g;
		$in =~ s/'/&apos;/g;
		$in;
	}

		# Methods used by ibex5p.ibx (do not delete)
	sub get_name {
		$_[0]->{'name'};
	}
	sub set_name {
		$_[0]->{'dirty'} = 1;
		$_[0]->{'name'}  = $_[1];
	}
	sub get_status {
		$_[0]->{'status'};
	}
	sub set_status {
		$_[0]->{'dirty'}  = 1;
		$_[0]->{'status'} = $_[1];
	}
	sub get_long_description {
		$_[0]->{'long_description'};
	}
	sub set_long_description {
		$_[0]->{'dirty'} = 1;
		$_[0]->{'long_description'} = $_[1];
	}
	sub get_rule {
		my $d = $_[0]->{'rule'};
	}
	sub set_rule {
		$_[0]->{'dirty'} = 1;
		$_[1] =~ s/^\s+//;
		$_[0]->{'rule'}  = $_[1];
	}
	sub get_id {
		$_[0]->{'id'};
	}
	sub get_create_info {
		$_[0]->{'create_info'};
	}
	sub get_change_info {
		$_[0]->{'change_info'};
	}
	sub get_flag {
		$_[0]->{'flags'}->{$_[1]} ? 1 : 0;
	}
	sub set_flag{
		$_[0]->{'flags'}->{$_[1]} = ($_[2]) ? 1 : 0;
	}
	sub get_meta_data{
		my ( $self, $meta ) = @_;
		if ( wantarray() ) {
			if ( ref $self->{'meta'}->{$meta} ) {
				return ( @{$self->{'meta'}->{$meta}} );
			} else {
				return ( $self->{'meta'}->{$meta} );
			}
		} else {
			$self->{'meta'}->{$meta};
		}
	}
	sub set_meta_data{
		$_[0]->{'dirty'} = 1;
		$_[0]->{'meta'}->{$_[1]} = $_[2];
	}
	sub set_field {
		$_[0]->{'dirty'} = 1;
		$_[0]->{$_[1]} = $_[2] if $_[1];
	}
	sub _set_field {
		$_[0]->{'dirty'} = 1;
		$_[0]->{$_[1]} = $_[2] if $_[1];
	}

1;