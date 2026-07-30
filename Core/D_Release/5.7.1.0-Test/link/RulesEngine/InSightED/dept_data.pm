use strict;


# Maintenance constants for operational settinge
#
# B = Dept & Patient Chart, C = Dept & Finance, D = Dept
#
our $VALID_DEPT_RULESETTING = 'BCD';

# The IBEX::STATS and its subordinate IBEX::STAT Packages are used to process the 'PulseCheck' screen data and
# store the data for rule analysis as well as maintain periodic historical data for 'trend' analysis.
package IBEX::STATS;
	our $AUTOLOAD;

	use XML::Parser;

	require 'InsightED/utils.pm';

	use constant MAX_TREND => 14400;
	use constant MIN_TREND => 120;

	sub new {
		my ( $class, $rargs ) = @_;
		my $self = bless { }, $class;

		$self->{'rargs'} = $rargs;
		$self->{'log'}   = $rargs->{'log'};
		$self->{'trend'} = $rargs->{'data_handler'}->{'max_trend'} || MAX_TREND;
		$self->{'trend'} = MAX_TREND if $self->{'trend'} > MAX_TREND;
		$self->{'trend'} = MIN_TREND if $self->{'trend'} < MIN_TREND;

		$IBEX::UTILS::log_fp = $rargs->{'log'};
		$rargs->{'log'}->print( "LOCAL_ROOT = '".&IBEX::UTILS::get_local_root()."'" );

		my $site = $rargs->{'data_handler'}->{'site'};
		if(! $site){ die "Invalid configuration: 'site' argument required"; }
		$self->{'site'} = $site;

		# Import historical 'trend' data and delete any that are out of the 'trend' range.
		my %trend;
		my @purge;
		my $now = time();
		my $link_path = &IBEX::UTILS::get_root() . 'link' . $IBEX::DIR;
		opendir ( my $ST, $link_path );
		foreach ( readdir $ST ) {
			if ( /$site\_(\d+)\.dat34/ ) {
				my $time = $1;
				if ( ( ($now - $time) > $self->{'trend'} ) or -s $link_path.$_ == 0 ) {
					push @purge, $link_path . $_;
				} else {
					$trend{$time} = $_;
				}
			}
		}
		closedir $ST;

		# Process 'trend' data files. The most recent (largest timestamp) is the first in the list.
		my $last_trend = $now;
		foreach my $trend_time ( sort{ $b <=> $a } keys %trend ) {
			my $tmp_obj;
			eval { $tmp_obj = IBEX::STAT->new ( $rargs, $trend{$trend_time} ); };
			if ( $@ ) {
				$self->{'log'}->print ( "Bad ${site}_$trend_time 'trend' file: ", $@ );
				push @purge, $link_path . $trend{$trend_time};
				next;
			}
			$tmp_obj->{'timestamp'} = $trend_time;
			push @{$self->{'stats'}}, $tmp_obj;
			$last_trend = $trend_time;
		}
		unlink @purge if @purge;
		$self;
	}

	sub notify {
		my ( $self, $xml ) = @_;

		my $rargs = $self->{'rargs'};
		my $log = $self->{'log'};
		my $site = $self->{'site'};

		$IBEX::UTILS::log_fp = $rargs->{'log'};

		my $org = &IBEX::UTILS::sql_hash ( "SELECT opts FROM org WHERE site=$site" );
		my $site_setting = substr( $org->{'opts'}, 214, 1 );
		return undef if $site_setting !~ /[$VALID_DEPT_RULESETTING]/;

		# The cache is cleared for the current iteration for the current department
		# The evaluators will use the cache to to store results to avoid redundant processing of evaluated rules
		$self->{'rule_cache'} = undef;

		$log->debug ( "Processing Data for '$rargs->{'name'}' on site $site" );

		# 'trend' data objects are stored in order of the timestamp with the most recent in array element [0]
		# If there are 2 or more 'trend' entries and the most recent 'trend' data is within
		# the 'trend' min range of the one previous, remove the most recent.
		if ( exists $self->{'stats'} && @{$self->{'stats'}} > 1 ) {
   		my $link_path = &IBEX::UTILS::get_root() . 'link' . $IBEX::DIR;
			while ( @{$self->{'stats'}} > 1 && ( time - $self->{'stats'}->[-1]->{'timestamp'} ) > $self->{'trend'} ) {
	  	  my $filename = "${site}_$self->{'stats'}->[-1]->{'timestamp'}.dat34";
				unlink $link_path.$filename;
				pop @{$self->{'stats'}};
			}
		}

		# Create the new statistics to be used for the rules checks.
		# It is stored as the first array element of the 'trend' data.
		# When the stat object is created, the file used at system startup is also created.
		my $stats = IBEX::STAT->new($rargs);
		return undef if ! $stats;
		unshift @{$self->{'stats'}}, $stats;
		
		# Collect the count of rules fired for the patients on the tracking board
		my $patient_rules_active = &IBEX::UTILS::sql_list (
		  "SELECT rul.ruleid FROM rul,pat WHERE rul.site=? AND rul.status=? AND rul.ibex=pat.ibex", $site, 'A'
		);
		foreach my $rule ( @{$patient_rules_active} ) {
		  $stats->{'patient_rules'}->{'rule_id'}++;
		}

		$log->debug ( "Processing trend of ".scalar(@{$self->{'stats'}})." statistics" );
		1;
	}

	sub AUTOLOAD {
		my $self = shift;
		die ( 'Bad call to IBEX::STATS: ' . $AUTOLOAD ) if ! $self || ! ref($self);
		my $ret;
		my $obj;
		eval{ $obj = $self->get_current_stat(); };
		die('Bad call 2 to IBEX::STATS::' . $AUTOLOAD . "\n" . $@) if $@;
		my $t = $AUTOLOAD;
		die ( 'Fatal call to IBEX::STATS. Called with wrong paramter 0.' ) unless $t =~ s/^IBEX::STATS:://;
		local *tmp_sub = $IBEX::STAT::{$t};
		$self->{'log'}->debug2 ( "Redirecting to IBEX::STAT method '$t'" );
		&tmp_sub ( $obj, @_ );	# DO NOT PUT IN eval... caused some kind of problem with class calls in compiled rule
	}

	sub DESTROY { }

	sub get_current_stat {
		$_[0]->{'stats'}->[0];
	}

	sub find_time_periods {
		my $self = shift;
		my @tp;
		my $ix;
		for ( $ix = 1; ; $ix++ ) {	#starting with current snapshot, search previous back a ways
			my $t = $self->{'stats'}->[$ix];
			if ( ! $t ) { last; }
			if ( $t->{'runtime'} > $_[0] ) {
				push @tp, $t;
			} else {
				last;
			}
		}
		@tp;
	}
	sub any_trend_field {
		my ( $self, $timeperiod, $change, $rdepts, $grp, $fld ) = @_;
		my $ngrp = &_aa_trend_field(@_);
		if ( $ngrp ) {
			return ( grep{ if($_){ 1; } else { 0; } } map { $self->trend_field($timeperiod,$change,$rdepts,$grp,$_,$fld) } $ngrp->get_item_ids() );
		}
		undef;
	}

	sub all_trend_field {
		my ( $self, $timeperiod, $change, $rdepts, $cd, $grp, $fld ) = @_;
		my $ngrp = &_aa_trend_field ( @_ );
		my $ret = 0;
		if ( $ngrp ) {
			my $ret = grep{ ! $_ } map{ $self->trend_field( $timeperiod, $change, $cd, $grp, $_, $fld ) } $ngrp->get_item_ids();
		}
		if($ret){ 0; } else { 1; }
	}

	sub _aa_trend_field {
		my ( $self, $timeperiod, $change, $rdepts, $grp, $fld ) = @_;
		die ( 'bad call to any_trend_field' ) if ref($rdepts) ne 'ARRAY' || ! $timeperiod || ! $grp || ! $fld;
		my $cd = $self->get_current_stat()->combine(@{$rdepts});
		$cd->{'groups'}->{$grp};
	}

	sub trend_field {
		my ( $self, $timeperiod, $change, $rdepts, $grp, $itm, $fld ) = @_;
		die('bad call to trend_field') if ref($rdepts) ne 'ARRAY' || ! $timeperiod || ! $grp || ! $itm || ! $fld;
		$timeperiod = $self->get_current_stat()->{'runtime'} - $timeperiod;
		my $cd = $self->get_current_stat()->combine(@{ $rdepts });
		my $cf;
		eval{ $cf = $cd->{'groups'}->{$grp}->get_item($itm)->get_field($fld); };
		 return ( undef ) if $@ || ! $cf;
		foreach my $astat ( $self->find_time_periods($timeperiod) ){
			my $d = $astat->combine(@{$rdepts});
			my $f;
			eval { $f = $d->{'groups'}->{$grp}->get_item($itm)->get_field($fld); };
			if ( $f ) {
				my $compare = IBEX::STAT::COMPARE::FIELD->new($cf,$f);
				my $ret;
				if(substr($change,-1) eq '%'){
					$ret = $compare->matches_change_percent(substr($change,0,length($change) - 1));
				} else {
					$ret = $compare->matches_change_value($change);
				}
				return ( $ret ) if $ret;
			}
		}
		0;
	}



# extending XML::Parser and overriding the parse method to provide a way to get to the XML::Parser::Expat object
# from the base object. This code is nearly a straight lift from XML::Parser.
package RULE::XML::Parser;

	use XML::Parser;
	use strict;
	use base qw(XML::Parser);

	sub parse {
		my $self          = shift;
		my $arg           = shift;
		my $rData         = shift;    #pass in data from the outside, a hash
		my @expat_options = ();
		my ( $key, $val );
		while ( ( $key, $val ) = each %{$self} ) {
			push( @expat_options, $key, $val )
				unless exists $self->{Non_Expat_Options}->{$key};
		}

		my $expat = new XML::Parser::Expat( @expat_options, @_ );
		$self->{'expat'} = $expat;
		$self->{'expat'}->{ 'ibex_rules_store' } = $rData if ref($rData) eq 'HASH';
		my %handlers = %{ $self->{Handlers} };
		my $init     = delete $handlers{Init};
		my $final    = delete $handlers{Final};

		$expat->setHandlers(%handlers);

		&$init($expat) if defined($init);

		my @result = ();
		my $result;
		eval { $result = $expat->parse($arg); };
		my $err = $@;
		if ($err) {
			$expat->release;
			die $err;
		}

		if ( $result and defined($final) ) {
			if (wantarray) {
				@result = &$final($expat);
			} else {
				$result = &$final($expat);
			}
		}

		$expat->release;

		return unless defined wantarray;
		return wantarray ? @result : $result;
	}


package IBEX::STAT;
	use Config;

	sub new {
		my ( $class, $rargs, $xml_file ) = @_;
		my $self = bless { }, $class;

		$IBEX::UTILS::log_fp = $rargs->{'log'};

		my ( $tmp_file, $root );
		my $xml = RULE::XML::Parser->new(
			Style    => 'Subs',
			Pkg      => 'parse_stat',
			Handlers => {
				Init  => \&parse_stat::init,
				Char  => \&parse_stat::char,
				Final => \&parse_stat::final
			}
		);
		$self->{'site'} = $rargs->{'data_handler'}->{'site'};
		if ( $xml_file ) {
			$tmp_file = &IBEX::UTILS::get_root() . 'link' . $IBEX::DIR . $xml_file;
		} else {
			$root = &IBEX::UTILS::get_local_root() . 'root';
			$tmp_file = &IBEX::UTILS::get_root() . 'link' . $IBEX::DIR . $self->{'site'} . '_' . time() . '.dat34';
			my $launch = $root . $IBEX::DIR . 'ibex34.ibx ' . $self->{'site'} . ' ' . $tmp_file;
			my $ret = system ( $Config{'perlpath'} . ' -I'. $root .' ' . $launch);
			$ret = $ret >> 8;
			if ( $ret ) {
				unlink ( $tmp_file );
				die ( "Error launching: '$launch' " );
			}
		}
		eval { $xml->parsefile($tmp_file) };
		die ( $@ . ' ' . $tmp_file ) if $@;
		foreach ( @{$xml->{'expat'}->{&parse_stat::get_store()}->{&parse_stat::get_dept_array()}} ) {
			die ( 'Internal error: Addition of department failed' ) if ! $self->add_dept($_);
		}
		$self->{'runtime'} = $parse_stat::RUNTIME;
		$self->{'class'} = $class;
		$self->{'version'} = $parse_stat::VERSION;
		$tmp_file =~ /\d+\_(\d+)\.dat34/;
		$self->{'timestamp'} = $1;
		$self;
	}

	sub get_all_depts {
		keys(%{$_[0]->{'depts'}});
	}

	sub add_dept {
		my $self = shift;
		my $ing = shift;
		return ( 0 ) if ! $ing->isa('IBEX::STAT::DEPT');
		my $key = 'depts';
		$key = 'all_depts' if $ing->{'is_all_depts'};
		$self->{$key}->{$ing->{'name'}} = $ing;
	}

	sub combine_all {
		my $self = shift;
		my $dept = $self->combine( keys(%{$self->{'depts'}}) );
		$dept;
	}

	sub combine {
		my $self = shift;
		my @d;
		foreach ( @_ ) {
			my $td = $self->{'depts'}->{$_};
			push @d, $td if $td;
		}
		my $hash = join('|', sort{ $a cmp $b } @d);
		my $combine_dept = $self->{'dept_cache'}->{$hash};
		if ( ! $combine_dept ) {
			$combine_dept = $self->_combine(@d);
			$self->{'dept_cache'}->{$hash} = $combine_dept if scalar(@d) > 1;
		}
		$combine_dept;
	}

	sub to_xml {
		my $self = shift;
		my $out = '<IBEX_STATISTICS VERSION="' . $self->{'version'} . '" RUNTIME="' . $self->{'runtime'} . '" SITE="' . $self->{'site'} . '"><DEPARTMENTS>';
		foreach ( values %{ $self->{'depts'} } ) {
			$out .= $_->to_xml();
		}
		$out .= '</DEPARTMENTS></IBEX_STATISTICS>';
		$out;
	}

	sub _combine {
		my $self = shift;
		my %gn;
		my @depts = grep { ref($_) && $_->isa('IBEX::STAT::DEPT'); } @_;
		return ( $depts[0] ) if scalar(@depts) == 1;
		my $new_dept = IBEX::STAT::DEPT->new(join('_', map{ $_->{'name'} }@depts));
		foreach ( @depts ) {
			next if ! $_->isa('IBEX::STAT::DEPT');
			foreach my $gn ( keys %{$_->{'groups'}} ) {
				$gn{$gn} = 1;
			}
		}
		foreach my $gn (keys(%gn)) {
			my @groups;
			foreach my $dept (@depts){
				my $tg = $dept->{'groups'}->{$gn};
				if($tg){ push(@groups,$tg); }
			}
			$new_dept->add_group( $new_dept->combine(@groups) );
		}
		$new_dept;
	}



package IBEX::STAT::DEPT;

	sub new {
		my ($class,$dept_name,$is_all_depts) = @_;
		if(! $dept_name){ return(undef); }
		my $self = bless { }, $class;
		$self->{'name'} = $dept_name;
		$self->{'is_all_depts'} = $is_all_depts;
		$self;
	}
	sub add_group {
		my $self = shift;
		my $ing = shift;
		if(! $ing->isa('IBEX::STAT::GROUP') ){ return(0); }
		$self->{'groups'}->{$ing->{'name'}} = $ing;
	}

	sub to_xml {
		my $self = shift;
		my $out = '<DEPARTMENT NAME="' . $self->{'name'} . '">';
		foreach ( keys %{$self->{'groups'}} ) {
			$out .= $self->{'groups'}->{$_}->to_xml();
		}
		$out .= '</DEPARTMENT>';
		$out;
	}

	sub combine {
		my $self = shift;
		my @groups = grep{ ref($_) && $_->isa('IBEX::STAT::GROUP') } @_;
		if(scalar(@groups) == 1){ return($groups[0]); }
		my $name; my $count = scalar(@groups);
		if($groups[0]){ $name = $groups[0]->{'name'}; }
		@groups = grep{ $_->{'name'} eq $name } @groups;
		if(! $count || scalar(@groups) != $count){ return(undef); }
		my $new_group = IBEX::STAT::GROUP->new($name);
		my %iid;
		foreach my $grp ( @groups ) {
			foreach my $id ( $grp->get_item_ids() ) {
				$iid{$id} = 1;
			}
		}
		foreach my $id ( keys %iid ) {
			my @items;
			foreach my $grp ( @groups ) {
				my $ti = $grp->get_item($id);
				push @items, $ti if $ti;
			}
			$new_group->add_item ( $new_group->combine(@items) );
		}
		my $tot = $new_group->get_total();
		if ( $tot && $tot->get_field('percent') ){
			my $n = $tot->get_numerator();
			my $d = $tot->get_denominator();
			if ( $n && $d && $d->get() ) {
				foreach my $ai ( $new_group->get_item_ids() ) {
					my $nv = $new_group->get_item($ai)->get_field($n->{'id'});
					my $dv = $new_group->get_item($ai)->get_field($d->{'id'}) || $d;
					$new_group->get_item($ai)->get_field('percent')->set ( ($nv->get() / $dv->get()) * 100 ) if $nv && $dv->get();
				}
			}
		}
		$new_group;
	}


package IBEX::STAT::GROUP;

	sub new {
		my ( $class, $grp_name ) = @_;
		return ( undef ) if ! $grp_name;
		my $self = bless { }, $class;
		$self->{'name'} = $grp_name;
		$self;
	}

	sub add_item {
		my $self = shift;
		my $ing = shift;
		return ( 0 ) if ! $ing->isa('IBEX::STAT::ITEM');
		return ( 0 ) if $self->{'items'}->{$ing->{'id'}};	#no duplicate item ids
		$self->{'items'}->{$ing->{'id'}} = $ing;
		1;
	}

	sub get_item_ids{
		my $self = shift;
		keys(%{ $self->{'items'} });
	}

	sub get_item{	$_[0]->{'items'}->{$_[1]}; }
	sub get_total { $_[0]->{'items'}->{'total'}; }
	sub any_items_match{ &_item_matches(@_,1); }
	sub all_items_match{ &_item_matches(@_,0); }
	sub _item_matches {
		my($self,$field,$op,$val,$any_or_all) = @_;
		my @matches;
		foreach my $aitem ( grep{ $_ ne 'total' } $self->get_item_ids() ){
			my $fld = $self->get_item($aitem)->get_field($field);
			if( $fld && $fld->matches($op,$val) ){
				push( @matches, $fld );
			} elsif(! $any_or_all) { return(0); }
		}
		if($any_or_all){
			wantarray() ? @matches : scalar(@matches);
		} else {
			1;
		}
	}
	sub to_xml{
		my $self = shift;
		my $out = '<GROUP NAME="' . $self->{'name'} . '">';
		foreach( $self->get_item_ids() ){
			$out .= $self->get_item($_)->to_xml();
		}
		$out .= '</GROUP>';
		$out;
	}
	sub combine {
		my $self = shift;
		my @items = grep{ ref($_) && $_->isa('IBEX::STAT::ITEM') } @_;
		if(scalar(@items) == 1){ return($items[0]); }
		my $id; my $count = scalar(@items); my $name;
		if ( $items[0] ) {
			$id = $items[0]->{'id'};
			$name = $items[0]->{'name'};
		}
		@items = grep{ $_->{'id'} eq $id } @items;
		if(! $count || scalar(@items) != $count){ return(undef); }
		my $new_item = IBEX::STAT::ITEM->new($name,$id);
		my %iid;
		foreach my $itm (@items){ foreach my $id ( $itm->get_field_ids() ){$iid{$id} = 1;} }
		foreach my $id ( keys(%iid) ){
			my @fields;
			foreach my $itm (@items) {
				my $tf = $itm->get_field($id);
				if($tf){ push(@fields,$tf); }
			}
			$new_item->add_field( $new_item->combine(@fields) );
		}
		$new_item;
	}



package IBEX::STAT::ITEM;

	sub new {
		my ( $class, $name, $id, $idtype ) = @_;
		return(undef) if ! length($id);
		my $self = bless { }, $class;
		$self->{'name'} = $name;
		$self->{'id'} = $id;
		$self->{'idtype'} = $idtype || 'string';
		$self;
	}

	sub add_field{
		my $self = shift;
		my $ing = shift;
		if(! $ing || ! $ing->isa('IBEX::STAT::FIELD') ){ return(0); }
		$self->{'fields'}->{$ing->{'id'}} = $ing;
		1;
	}

	sub get_field_ids{
		my $self = shift;
		keys(%{ $self->{'fields'} });
	}

	sub get_field{$_[0]->{'fields'}->{$_[1]};}

	sub get_numerator{ my $self = shift; foreach( $self->get_field_ids() ){ if($self->get_field($_)->{'is_numerator'}){ return($self->get_field($_)); } }  undef; }

	sub get_denominator{ my $self = shift; foreach( $self->get_field_ids() ){ if($self->get_field($_)->{'is_denominator'}){ return($self->get_field($_)); } }  undef; }

	sub to_xml {
		my $self = shift;
		my $out = '<ITEM ID="' . $self->{'id'} . '" NAME="' . $self->{'name'} . '" IDTYPE="' . $self->{'idtype'} . '" >';
		foreach( $self->get_field_ids() ){
			$out .= $self->get_field($_)->to_xml();
		}
		$out .= '</ITEM>';
		$out;
	}

	sub combine {
		my $self = shift;
		my @fields = grep{ ref($_) && $_->isa('IBEX::STAT::FIELD') && $_->is_num() } @_;
		return ( $fields[0] ) if scalar(@fields) == 1;
		my ( $id, $type, $aggregate, $is_numerator, $is_denominator );
		my $count = scalar(@fields);
		if ( $fields[0] ) {
			$id = $fields[0]->{'id'};
			$type = $fields[0]->{'type'};
			$aggregate = $fields[0]->{'aggregate'};
			$is_numerator = $fields[0]->{'is_numerator'};
			$is_denominator = $fields[0]->{'is_denominator'};
		}
		@fields = grep{ $_->{'id'} eq $id } @fields;
		return ( undef ) if ! $aggregate || ! scalar(@fields) || scalar(@fields) != $count;
		my $new_field = IBEX::STAT::FIELD->new ( $id, $type, $aggregate, $is_numerator, $is_denominator );
		my $val = 0;
		if ( $aggregate eq 'sum' ) {
			foreach ( @fields ) {
				$val += $_->get();
			}

		} elsif ( $aggregate eq 'average' ) {
			my $tmp;
			foreach ( @fields ){
				$tmp += $_->get();
			}
			$val = $tmp / scalar(@fields);

		} elsif ( $aggregate eq 'max' ) {
			$val = ( sort { $b <=> $a } map{ $_->get() } @fields )[0];

		} elsif ( $aggregate eq 'min' ) {
			$val = ( sort { $a <=> $b } map{ $_->get() } @fields )[0];

		} elsif ( $aggregate eq 'first' ) {
			$val = $fields[0]->get();

		} else {
			return(undef);
		}
		$new_field->set ( $val );
		$new_field;
	}



package IBEX::STAT::FIELD;

	my %OP_MAP = ('>' => 'gt', '<'=> 'lt', '=='=> 'eq' , '>=' => 'ge', '<=' => 'le');

	sub new {
		my ( $class, $id, $type, $aggregate, $is_numerator, $is_denominator ) = @_;
		return ( undef ) if ! $id;
		my $self = bless { }, $class;
		$self->{'id'} = $id;
		$self->{'type'} = $type;
		$self->{'aggregate'} = $aggregate;
		if ( $self->is_num() ) {
			$self->{'is_numerator'} = $is_numerator;
			$self->{'is_denominator'} = $is_denominator;
		}
		$self;
	}

	sub get { $_[0]->{'value'}; }

	sub set { my $self = shift; if(! $self->_validate_type($_[0]) ){die('Type mismatch: expecting number, found:' . $_[0]);} $self->{'value'} = $_[0]; }

	sub _validate_type {
		my $self = shift;
		if($self->is_num()){
			if($_[0] =~ /[^0-9\-\.]/){ return(0); }
		}
		return(1);
	}

	sub is_num { ($_[0]->{'type'} eq 'int' || $_[0]->{'type'} eq 'float'); }

	sub matches {
		my ( $self, $op, $val ) = @_;
		if($self->{'type'} eq 'string'){ $op = $OP_MAP{$op} || $op; }
		my $out=0;
		my $code = '$out = ($self->get() ' . $op . ' $val );';
		eval( $code );
		die ( $@ ) if $@;
		$out;
	}

	sub to_xml {
		my $self = shift;
		'<FIELD TYPE="' . $self->{'type'} . '" ID="'.$self->{'id'}.'" AGGREGATE="'.$self->{'aggregate'}.'" NUMERATOR="'.$self->{'is_numerator'}.'" DENOMINATOR="'.$self->{'is_denominator'}.'">' . $self->get() . '</FIELD>';
	}




package IBEX::STAT::COMPARE::FIELD;

	sub new {
		my ( $class, $r_obj1, $r_obj2 ) = @_;
		my $self = bless { }, $class;
		if ( ref($r_obj1) && ref($r_obj2) && $r_obj1->isa('IBEX::STAT::FIELD') ) {
			$self->{1} = $r_obj1;
			$self->{2} = $r_obj2;
			return ( $self->_compare_fields ( $r_obj1, $r_obj2 ) );
		}
		0;
	}

	sub _compare_fields {
		my $self = shift;
		foreach ( @_ ) {
			return ( undef ) if ! $_->isa('IBEX::STAT::FIELD');
			return ( undef ) if ! $_->is_num();
		}
		return ( undef ) if $_[0]->{'id'} ne $_[1]->{'id'};
		my @vals = map { $_->get() } @_;
		my $id = $_[0]->{'id'};
		$self->{'diff'} = $vals[0] - $vals[1];
		$vals[0] = .1 if $vals[0] == 0;
		$self->{'percent_diff'} = ( ($self->{'diff'} / $vals[0]) ) * 100;
		$self;
	}

	sub matches_change_value {
		my $self = shift;
		if(_match($self->{'diff'},@_) ){ $self; } else { undef; }
	}

	sub matches_change_percent{
		my $self = shift;
		if(_match($self->{'percent_diff'},@_) ){ $self } else { undef; }
	}

	sub _match{
		my $op = $_[1] < 0 ? '<=' : '>=';
		my $str = '$val = (' . $_[0] . $op . $_[1] . ')';
		my $val; eval($str);
		$val;
	}



package parse_stat;

	use constant STORE => 'ibex_store';
	use constant CURRENT_DEPT => 'CURRENT_DEPT';
	use constant CURRENT_GROUP => 'CURRENT_GROUP';
	use constant CURRENT_STAT => 'CURRENT_STAT';
	use constant CURRENT_ITEM => 'CURRENT_ITEM';
	use constant CURRENT_FIELD => 'CURRENT_FIELD';
	use constant CHAR => 'CHAR';
	use constant DEPTS_ARRAY => 'DEPTS';

	our ( $SITE, $RUNTIME, $RUNTIME_MINS );

	sub init {
		eval { $_[0]->{get_store()}->{'test'} = 1; };
		die "XML parser does not support storage, wrong version" if $@;
		&_clean;
		$SITE = 0;
		$RUNTIME = 0;
		$RUNTIME_MINS = 0;
		&_set( $_[0], DEPTS_ARRAY, [] );
	}

	sub _clean { }

	sub get_store {
		STORE;
	}

	sub get_dept_array {
		DEPTS_ARRAY;
	}

	sub _set {
		$_[0]->{&get_store()}->{$_[1]} = $_[2];
	}

	sub _get {
		$_[0]->{&get_store()}->{$_[1]};
	}

	sub _clear {
		&_set ( $_[0], $_[1], undef );
	}

	sub IBEX_STATISTICS {
		my %prs = @_[2..@_-1];
		die "bad ibex statistics version" if $prs{'VERSION'} ne '1';
		$SITE = $prs{'SITE'};
		$RUNTIME = $prs{'RUNTIME'};
		my ($min,$hour) = (localtime($RUNTIME))[1,2];
		$RUNTIME_MINS = 1 + $min + ($hour * 60);
	}

	sub DEPARTMENT {
		my %prs = @_[2..@_-1];
		&_set ( $_[0], CURRENT_DEPT, IBEX::STAT::DEPT->new($prs{'NAME'},$prs{'NAME'} eq 'all') ) if $prs{'NAME'};
	}
	sub DEPARTMENT_ {
		my $current_dept = &_get ( $_[0], CURRENT_DEPT );
		push ( @{$_[0]->{&get_store()}->{&get_dept_array()}} , $current_dept ) if $current_dept;
		&GROUP ( $_[0], undef, 'NAME', 'runtime' );
			&ITEM ( $_[0], undef, 'NAME', 'runtime', 'ID', 'runtime', 'IDTYPE', 'string' );
				&FIELD ( $_[0], undef, 'ID', 'runtime', 'TYPE', 'int', 'AGGREGATE', 'max' );
					&char ( $_[0], $RUNTIME_MINS );
				&FIELD_ ( $_[0] );
			&ITEM_ ( $_[0] );
		&GROUP_ ( $_[0] );
		&_clear ( $_[0], CURRENT_DEPT );
	}

	sub GROUP {
		my %prs = @_[2..@_-1];
		&_set ($_[0], CURRENT_GROUP, IBEX::STAT::GROUP->new($prs{'NAME'}) ) if $prs{'NAME'};
	}
	sub GROUP_ {
		my $current_dept  = &_get ( $_[0], CURRENT_DEPT );
		my $current_group = &_get ( $_[0], CURRENT_GROUP );
		if ( $current_dept && $current_group ) {
			die 'Internal error: failed to add group to department' if ! $current_dept->add_group($current_group);
		}
		&_clear ( $_[0], CURRENT_GROUP );
	}

	sub ITEM {
		my %prs = @_[2..@_-1];
		&_set ($_[0], CURRENT_ITEM, IBEX::STAT::ITEM->new($prs{'NAME'},$prs{'ID'},$prs{'IDTYPE'}) ) if exists $prs{'ID'};
	}
	sub ITEM_ {
		my $current_group = &_get ( $_[0], CURRENT_GROUP );
		my $current_item  = &_get ( $_[0], CURRENT_ITEM );
		if ( $current_group && $current_item ) {
			die 'Internal error: failed to add item to group' if ! $current_group->add_item($current_item);
		}
		&_clear ( $_[0], CURRENT_ITEM );
	}

	sub FIELD {
		my %prs = @_[2..@_-1];
		if ( $prs{'NUMERATOR'} & $prs{'DENOMINATOR'} ) {
			$prs{'NUMERATOR'} = 0;
			$prs{'DENOMINATOR'} = 0;
		}
		&_set ( $_[0], CURRENT_FIELD, IBEX::STAT::FIELD->new($prs{'ID'},$prs{'TYPE'},$prs{'AGGREGATE'},$prs{'NUMERATOR'}, $prs{'DENOMINATOR'}) );
		&_clear ( $_[0], CHAR );
	}
	sub FIELD_ {
		my $current_item  = &_get ( $_[0], CURRENT_ITEM );
		my $current_field = &_get ( $_[0], CURRENT_FIELD );
		if ( $current_item && $current_field ) {
			$current_field->set ( &_get ( $_[0], CHAR ) );
			die 'Internal error: failed to add field to item' if ! $current_item->add_field($current_field);
		}
		&_clear ( $_[0], CURRENT_FIELD );
	}

	sub TOTAL {
		&_set ( $_[0], CURRENT_ITEM, IBEX::STAT::ITEM->new('Total','total','string') );
	}
	sub TOTAL_ {
		&ITEM_;
	}

	sub char {
		my $in = $_[1];
		$in =~ s/\&lt\;/\</g;
		$in =~ s/\&gt\;/\>/g;
		$in =~ s/^\s+//;
		$in =~ s/\s+$//;
		$in =~ s/^\n+//;
		$in =~ s/\n+$//;
		$_[0]->{&get_store()}->{CHAR()} .= $in;
	}

	sub final {
		&_clean;
	}

1;