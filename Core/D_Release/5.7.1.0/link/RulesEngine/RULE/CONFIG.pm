### Picis Rules Engine 4.1
###
### Copyright Picis 2006
###
###  This module processes and verifies the 'configuration' file for use within the Rules Engine
###
use strict;

package RULE::CONFIG;

	use XML::Simple;
	require 'RULE/LOGGING.pm';

	use constant sections  => (
		'settings', 'config_set', 'service'
	);
	use constant settings  => (
    'root', 'log_root', 'local_root', 'log_suffix', 'server_ip', 'admin_port', 'debug', 'trace', 'priority', 'service', 'reload', 'max_mem'
	);
	use constant required_settings  => (
		'root', 'log_root', 'admin_port'
	);
	use constant cfg_items => (
		'process', 'force', 'grammar_file', 'grammar_handler', 'action_handler', 'data_handler', 'rule_evaluator', 'ruleset_handler'
	);

	use constant SERVER_IP  => '127.0.0.1';
	use constant ADMIN_PORT => 20100;
	use constant LOG_SUFFIX => 'rul';
	use constant PRIORITY   => ( 'low', 'medium', 'high' );
	use constant RELOAD     => ( '', 'daily', 'hourly', '10_min' );
	use constant FALSE      => ( '0', 'off', 'false', 'no' );

	sub load_config {
		my $config_file = shift;

		unless ( $config_file and -e $config_file ) {
			my %config;
			$config{'log'} = RULE::LOGGING->new ( { 'log_root' => '.', 'log_suffix' => 'rul-abort' } );
			return \%config, "No 'config' file specified\n";
		}

		my @errors;

		my $config = XMLin (
			$config_file,
			'ForceArray'    => [ 'config_set' ],
			'ContentKey'    => 'class',
			'KeyAttr'       => {'name' => 'name'},
			'SuppressEmpty' => 1
		);

		# make sure that only expected sections are specified
		foreach my $tag ( keys %{$config} ) {
			push @errors, "Unexpected section '$tag' found in config file '$config_file'" unless grep { $tag eq $_ } sections;
		}

		# make sure that only expected settings are specified
		foreach my $tag ( keys %{$config->{'settings'}} ) {
			push @errors, "Unexpected setting '$tag' found in config file '$config_file'" unless grep { $tag eq $_ } settings;
		}
		# provide the default values where allowed
		$config->{'settings'}->{'debug'} = 0 unless $config->{'settings'}->{'debug'};
		$config->{'settings'}->{'server_ip'}  = SERVER_IP  unless $config->{'settings'}->{'server_ip'};
		$config->{'settings'}->{'admin_port'} = ADMIN_PORT unless $config->{'settings'}->{'admin_port'};
		$config->{'settings'}->{'log_suffix'} = LOG_SUFFIX unless $config->{'settings'}->{'log_suffix'};

		# verify the required settings
		foreach my $tag ( required_settings ) {
			push @errors, "Required setting '$tag' missing in config file '$config_file'" unless exists $config->{'settings'}->{$tag};
		}
		push @errors, "'Priority' must be 'low', 'medium' or 'high'" unless grep { lc( $config->{'settings'}->{'priority'} ) eq $_ } PRIORITY;
		push @errors, "'Reload' must be 'daily', 'hourly' or '10_min' when supplied" unless grep { lc( $config->{'settings'}->{'reload'} ) eq $_ } RELOAD;

		# verify that the config_set values
		foreach my $cfg ( @{$config->{'config_set'}} ) {

			# make sure that only expected config_set items are specified
			foreach my $tag ( keys %{$cfg} ) {
				push @errors, "Unexpected config_set '$tag' found in config file '$config_file'" if grep { $cfg eq $_ } cfg_items;
			}
			# set the 'load' to true unless specifically configured to not load
			$cfg->{'load'} = ( grep { lc( $cfg->{'load'} ) eq $_ } FALSE ) ? 0 : 1;
			# set the status to run (an 'admin' command can set/reset this)
			$cfg->{'status'} = 1;
			if ( ! keys %{$cfg->{'process'}} ) {
				push @errors, "$cfg->{'name'}: Missing 'process' information";
			} else {
				my $name = $cfg->{'name'};
				my $type = $cfg->{'process'}->{'type'};
				if ( $type eq 'queue' || $type eq 'mixed' ) {
					push @errors, "$name: 'dataport' required for '$type' process type" if ! $cfg->{'process'}->{'dataport'};
					push @errors, "$name: 'interval' required for '$type' process type" if ! $cfg->{'process'}->{'interval'};
					push @errors, "$name: 'mixed' process type requires an 'interval_handler' class specified" if $type eq 'mixed' && ! $cfg->{'interval_handler'}->{'class'};
				} elsif ( $type eq 'periodic'  ) {
					push @errors, "$name: 'periodic' process type requires an interval to be set" if ! $cfg->{'process'}->{'interval'};
				} else {
					push @errors, "$name: 'type' ($type) for process must be 'queue', 'mixed' or 'periodic'";
				}
			}

			my %check_handler = (
				'grammar' => 'RULE::DEFAULT::GRAMMAR_HANDLER',
				'ruleset' => 'RULE::DEFAULT::RULESET_HANDLER'
			);
			foreach ( keys %check_handler ) {
				if ( ! $cfg->{$_.'_handler'}->{'class'} ) {
					if ( ! $cfg->{$_.'_file'} ) {
						push @errors, "Either a $_ handler class or a $_ file must be specified";
					} else {
						# set configuration to use the default handler
						$cfg->{$_.'_handler'}->{'class'} = $check_handler{$_};
					}
				}
			}

			# ruleset_file is optional... but if specified, must exist
			push @errors, "Specified ruleset file '$cfg->{'ruleset_file'}' does not exist" if $cfg->{'ruleset_file'} && ! -e $cfg->{'ruleset_file'};

			push @errors, 'No process information' unless $cfg->{'process'};
		}

		# set up the logging
		# if there is no 'log_root' specified, open the log_root as the current directory
		use Cwd;
		$config->{'settings'}->{'log_root'} = cwd() unless $config->{'settings'}->{'log_root'};
		$config->{'log'} = RULE::LOGGING->new ( $config->{'settings'} );

		my @parms;
		foreach ( settings ) {
			push @parms, "$_ = '$config->{'settings'}->{$_}'";
		}
		$config->{'log'}->debug ( 'PARAMETERS', @parms );

		return ( $config, @errors );
	}
1;
