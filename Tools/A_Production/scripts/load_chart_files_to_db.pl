use IBEX::DB;
use IBEX::EMR;

my $start_date = $ARGV[0];
my $end_date = $ARGV[1];

if ($start_date gt $end_date || $start_date !~ /\S/ || $end_date !~ /\S/) {
    print qq[Proper usage: perl load_chart_files_to_db <<start date>> <<end date>>];
    exit;
}

my $db = IBEX::DB->allocate();
my @patients;
my $sql = 'select ibex, site from hst where ibex between ? and ?';
while (my $res = $db->select_rows($sql, $start_date, $end_date)) {
    push @patients, $res;
}

foreach my $patient (@patients) {
    print "converting patient $patient->{'ibex'}\n";
    my $emr = IBEX::EMR->new($patient->{'site'}, $patient->{'ibex'});
    unless ($emr) {
        print "Failed on conversion for $patient->{'ibex'} from site $patient->{'site'} - " . IBEX::EMR::get_last_error();
        exit;
    }
}

print "Converted " . scalar(@patients) . " charts to the database.";