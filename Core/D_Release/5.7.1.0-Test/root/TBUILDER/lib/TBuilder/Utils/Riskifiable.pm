package TBuilder::Utils::Riskifiable;
use TBuilder::Utils::RiskMapping;
use strict;

sub get_risk_light_js {
    my $self    = shift;
    my $id      = $self->RLINDEX();
    my $risk_id = $self->markups->[$id]->risk_factor;
    my $widget_id  = $self->name();

    my $code;
    if ( $self->get_part->risk_lights && $risk_id ) {
        $code = 'RiskLights["' . $widget_id . '"] = ' . $risk_id . ';' . "\n";
        $code .= 'addToList(RiskLights, "'.$self->markups->[$id]->risk_factor.'", ["'.$widget_id.'"]);' . "\n";
    }
    return $code;
}

sub get_risk_content_js {
    my $self   = shift;
    my $widget_id = $self->name();

    my $js;
    if ( my $risk_vendor = $self->get_part->risk_vendor ) {
        my @rfs;
        foreach my $markup ( @{ $self->markups } ) {
            my $rm = TBuilder::Utils::RiskMapping->new( $markup );
            if (my $data = $rm->get_info( $risk_vendor )) {
                push @rfs, $data->{'id'};
            }
            else {
                push @rfs, '';
            }
        }
        $js = "RiskAlerts['$widget_id'] = [" . ( join ",", @rfs ) . "];\n";
    }
    return $js;
}

sub get_risk_light_data {
    my $self    = shift;
    my $id      = $self->RLINDEX();
    my $risk_id = $self->markups->[$id]->risk_factor;
    $risk_id = 0 unless ( $risk_id && $self->get_part->risk_lights );
    return $risk_id;
}

sub get_risk_content_data {
    my $self = shift;
    my $id = shift;
    my $risk_vendor = $self->get_part->risk_vendor;

    if ( $risk_vendor && $self->markups->[$id]->risk_alert ) {
        my $rm = TBuilder::Utils::RiskMapping->new( $self->markups->[$id] );

        if ( my $data = $rm->get_info( $risk_vendor )) {
            my $url = '/risk/';
            if ( $data->{'vendor'} == 1 && $data->{'type'} eq 'A' ) {
                $url .= 'risk.ibx?f=';
            }
            elsif ( $data->{'vendor'} == 1 && $data->{'type'} eq 'I' ) {
                $url .= 'risk_key.ibx?f=';
            }
            elsif ( $data->{'vendor'} == 2 && $data->{'type'} eq 'A' ) {
                $url .= 'riskRMC.ibx?f=';
            }
            elsif ( $data->{'vendor'} == 2 && $data->{'type'} eq 'T' ) {
                $url .= 'tut/';
            }
            $url .= $data->{'filename'};
            return {'url'=>$url,'title'=>$data->{'description'},'onclick'=>'openRiskAlert(event)'};
        }
    }
    return;
}

1;
