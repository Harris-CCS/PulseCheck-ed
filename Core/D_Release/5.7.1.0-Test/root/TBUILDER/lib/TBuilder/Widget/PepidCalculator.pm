use strict;

# Package: TBuilder::Widget::PepeidCalculator
#
# Purpose: Pepid Calculator will replace itself when transform is called
#
# Methods: transform

package TBuilder::Widget::PepidCalculator;
use TBuilder::Utils::Pepid::WS;
use TBuilder::Utils::Pepid::Transformer;
use base qw(TBuilder::Widget);

# Method:  transform
# Purpose: Overwrite TBuilder::Renderable::transform.
#          If pepid is not purchased, transform the widget to a TextField
#          If pepid is not reachable, transform the widget to a SubTitle
#          If pepid returns data, return the created widgets
# Params:  none
# Returns: widgets to replace itself with
sub transform {
    my $self = shift;
    my $site = $self->get_part->site;

    my $ws = TBuilder::Utils::Pepid::WS->new($site);
    if ( !$ws->id || !$ws->addr || !$ws->uri ) {
        my $id = $self->label;
        my $name = $id;
        my $config = TBuilder::Utils::Config->new($site);
        if (open my $calclist, $config->get_config('pep_dir').'med_calc.js') {
            while (my $line = <$calclist>) {
                if ( $line =~ /^\s*$id: '(.*)',$/ ) {
                    $name = $1;
                }
            }
            close $calclist;
        }
        if ($self->label ne $name) {
            $self->label($name);
            $self->markups->[0]->wording($name.':');
        }
        bless $self, 'TBuilder::Widget::TextField';
        return;
    }
    $ws->call( 'GetMedCalcByID', {
            'strCompanyID' => $ws->id,
            'strMedCalcID' => $self->label,
        });
    if ( my $error = $ws->error ) {
        $self->label($error);
        bless $self, 'TBuilder::Widget::SubTitle';
        return;
    }
    my $xfrmer = TBuilder::Utils::Pepid::Transformer->new( $ws->som );
    foreach my $widget ( @{$xfrmer->result} ) {
        my $id = $widget->name();
        $widget->name( $self->name.'.'.$id );
    }
    return $xfrmer->result;
}

1;
