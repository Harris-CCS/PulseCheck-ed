package IBEX::Settings::Site;
use strict;


sub new {

	my ($class, $args) = @_;

	my $self = {};

	$self->{'site'} = $args->{'site'};
	$self->{'db'} = $args->{'db'};
	$self->{'settings'} = {};



	bless $self, $class;

	$self->_init();

	return $self;
}


sub _init {
	my $self = shift;

	my $sql = "SELECT [key], [value], [site] FROM site_settings WHERE site IN (0, ?) ORDER BY site";

	while (my $setting = $self->{'db'}->select_rows($sql, $self->{'site'})) {

		$self->{'settings'}->{$setting->{'key'}} = { 
													 'value' => $setting->{'value'},
													 'site' => $setting->{'site'}
												   };

	}

}



sub get {
	my $self = shift;
	my $key = shift;

	return $self->{'settings'}->{$key}->{'value'};
}

sub set {
	my $self = shift;
	my $key = shift;
	my $value = shift;
	my $site = shift; # Optional argument -> defaults to current site

	unless (defined $site) {
		$site = $self->{'site'};
	}

	my $status = undef;
	if (!exists $self->{'settings'}->{$key} || $self->{'settings'}->{$key}->{'site'} == 0) {
		$status = 'new';
	}
	elsif ($value ne $self->{'settings'}->{$key}->{'value'} || $site ne $self->{'settings'}->{$key}->{'site'}){
		$status = 'modified';
	}

	$self->{'settings'}->{$key} = {
		'value' => $value,
		'site' => $site,
		'status' => $status
	};

}


sub save {
	my $self = shift;

	$self->{'db'}->execute('BEGIN TRANSACTION');

	my $insert_sql = "INSERT INTO site_settings
				   ([key], [value], [site])
				   VALUES (?, ? ,?)";

    my $save_sql = "UPDATE site_settings
				   SET [value] = ?
				   WHERE [key] = ? AND [site] = ?";

    for my $setting (keys %{$self->{'settings'}}) {
    	# setting was not created or changed, skip
    	if (!defined $self->{'settings'}->{$setting}->{'status'}) {
    		next;
    	}

    	my $site = $self->{'settings'}->{$setting}->{'site'};
    	my $status = $self->{'settings'}->{$setting}->{'status'};

    	if ($status eq 'new') {
	    	if (!$self->{'db'}->execute($insert_sql, 
	    									$setting, 
	    									$self->get($setting), 
	    									$site)) {
	  	 		$self->{'db'}->execute('ROLLBACK TRANSACTION');
	  	 		return 0;
    		}
    	}
    	else {
	    	if (!$self->{'db'}->execute($save_sql, $self->get($setting), $setting, $site)) {
	  	 		$self->{'db'}->execute('ROLLBACK TRANSACTION');
	  	 		return 0;
	    	}
    	}


    }

    $self->{'db'}->execute('COMMIT TRANSACTION');
    return 1;
}

1;
