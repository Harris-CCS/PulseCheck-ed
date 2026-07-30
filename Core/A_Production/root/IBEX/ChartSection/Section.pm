package IBEX::ChartSection::Section;

use strict;

use constant UNSIGNED_SIGNATURE_HTML_BAR => 
              '<span title="Entry not signed" class="notsigned" style="width: 5px; height: 100%; margin-left: -7px; margin-right: 2px;"></span>';

use constant SIGNED_SIGNATURE_HTML_BAR => 
              '<span title="Entry signed" class="signed" style="width: 5px; height: 100%; margin-left: -7px; margin-right: 2px;"></span>';

sub new {
    my ($class, $args) = @_;

    my $self = {};



    bless $self, $class;


    return $self;
}


sub get_current_user {
    my $self = shift;

    return $self->{'user'};
}


sub get_last_signature_time_for_user {
    my ($self, $user) = @_;


    my $time = 0;

    for my $chart_line (@ {$self->{'chart_lines'} }) {

      if (!defined $chart_line->{'part'}) {
        next;
      }

      if ($chart_line->{'part'} ne 'DIGITAL SIGNATURE') {
        next;
      }

      if ($chart_line->{'user'} ne $user) {
        next;
      }


      if ($time < $chart_line->{'sys_time'}) {
        $time = $chart_line->{'sys_time'};
      }
      
    }

    return $time;
}


sub get_signature_bar_html {
    my $self = shift;

    return UNSIGNED_SIGNATURE_HTML_BAR();
}


sub get_signed_bar_html {
    my $self = shift;

    return SIGNED_SIGNATURE_HTML_BAR();
}


sub compare_users {
    my $self = shift;
    my $user = shift;
    my $compare_user = shift;

    if ($user == $compare_user) {
      return 1;
    }
    else {
      return 0;
    }
}


sub filter_lines_by_losecs {
    my $self = shift;
    my $losecs = shift;

    my @lines;

    for my $chart_line (@ {$self->{'chart_lines'}}) {
        if (defined $chart_line->{'losecs'} && $chart_line->{'losecs'} == $losecs) {
            push @lines, $chart_line;
        }
     }

     return @lines;
}


1;