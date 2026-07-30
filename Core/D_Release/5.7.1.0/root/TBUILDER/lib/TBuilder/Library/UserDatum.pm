package TBuilder::Library::UserDatum;
use strict;
use base qw(TBuilder::Database::Persistent);

use constant {
    TABLE_NAME => 'tpl_library',
};

use constant FIELDS => [
    'name',
    'person',
    'sentence',
    'nct_num'
];

sub new {
	my $class = shift;
	my $self = {};
	bless($self,$class);
	$self->_init;
	return $self;
}

sub order_by {
	return 'sentence';
}

sub _init {
	my $self = shift;
	$self->SUPER::_init;
	
	$self->{'NAME'} = '';
	$self->{'PERSON'} = '';
	$self->{'SENTENCE'} = '';
	$self->{'NCT_NUM'} = '';
    return;
}

# overwrite Persistent's remove
sub remove {
  my $self = shift;

  $self->_execute("DELETE FROM ".$self->TABLE_NAME()." WHERE id = ".$self->_pk);
  return $self->_pk;
}

1;
