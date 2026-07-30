use strict;

# Package: TBuilder::Utils::Config
#
# Purpose: Return paths used by TBuilder
#
# Methods: new
#          get_config

package TBuilder::Utils::Config;
use IBEX::DB;

# store these globally for the class
my $ROOT = '';
my $CONFIG = {};

# Method:  new
# Purpose: Create a new config object (actually, just a place holder)
# Params:  0: site
# Returns: self
sub new {
    my $class = shift;
    my $site = shift;
    my $self = bless {}, $class;

    if (!$ROOT) {
        $ROOT = IBEX::DB->allocate()->select_row('SELECT root FROM org WHERE site=?',$site)->{'root'};
        $CONFIG = {
            'pub_dir' => $ROOT . "htdocs\\$site\\parts\\",
            'tpl_dir' => $ROOT . "root\\tbuilder\\tmpl\\",
            'exp_dir' => $ROOT . "root\\tbuilder\\exp\\",
            'dbm_dir' => $ROOT . "root\\tbuilder\\schema\\",
            'pep_dir' => $ROOT . "root\\tbuilder\\htdocs\\main\\pepid\\",
        };
    }

    return $self;
}

# Method:  get_config
# Purpose: Get config path or all paths
# Params:  0: config item (optional)
# Returns: path or hashref of paths
sub get_config {
    my $self = shift;
    my $opt = shift;

    if ( $opt ) {
        return $CONFIG->{ $opt };
    }
    else {
        return $CONFIG;
    }
}

1;
