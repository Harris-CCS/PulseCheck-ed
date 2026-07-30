package IOS::Adapter;

use strict;
use Win32::OLE qw(in with);
use Win32::OLE::Variant qw(VT_ARRAY);
use Scalar::Util qw(blessed);

use IOS::ErrorCode;
use IOS::Exception;
use IOS::Patient;
use IOS::Demographics;
use IOS::Document;
use IOS::Receipt;

use constant CLASS_STRING => 'Picis.Ed.InteroperabilityService.InteroperabilityServiceAdapter';
use constant DEMOGRAPHICS_CONVERSION_TABLE => {
    'ID' => 'Id',
};

my $ios_adapter;

sub new {
    my ($class, %args) = @_;

    if (not exists $args{'ProductID'}) {
        die IOS::Exception->new(IOSERR_INVALID_ARGUMENT, 'ProductID is not defined');
    }
    if (not defined ($ios_adapter)) {
        _init();
    }
    return bless ({'ProductID' => $args{'ProductID'}} => $class);
}

sub get_demographics {
    my ($self, %args) = @_;
    my $patient = $args{'Patient'};
    
    my @demographics = ();
    
    if (not defined ($ios_adapter)) {
        _init();
    }

    if ((not blessed($patient)) || (not $patient->isa('IOS::Patient'))) {
        die IOS::Exception->new('not a IOS::Patient instance');    
    }
    
    eval {
        my $array_ref = $ios_adapter->GetDemographics($self->{'ProductID'}, _cast_ios_patient($patient));
        if (defined($array_ref)) {
            foreach my $ref (in $array_ref) {
                push @demographics, _cast_ole_demographics($ref); 
            }
        }
    };    
    if ($@) {
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }
    
    return \@demographics;    
}

sub get_documents {
    my ($self, %args) = @_;
    my $patient = $args{'Patient'};
  
    my @documents = ();
    
    if (not defined ($ios_adapter)) {
        _init();
    }
    
    if ((not blessed($patient)) || (not $patient->isa('IOS::Patient'))) {
        die IOS::Exception->new('not a IOS::Patient instance');    
    }
    
    eval {
        my $array_ref = $ios_adapter->GetDocuments($self->{'ProductID'}, _cast_ios_patient($patient));
        if (defined($array_ref)) {
            foreach my $ref (in $array_ref) {
                push @documents, _cast_ole_document($ref);
            }
        }
    };    
    if ($@) {
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }

    my $error = $ios_adapter->GetError();
    if ($error) {        
        die _cast_ole_error($error);
    }
 
    return \@documents;
}

sub add_document {
    my ($self, %args) = @_;
    my $patient = $args{'Patient'};
    my $document = $args{'Document'};
    
    my $receipt;

    if (not defined ($ios_adapter)) {
        _init();
    }
    
    if ((not blessed($patient)) || (not $patient->isa('IOS::Patient'))) {
        die IOS::Exception->new('not a IOS::Patient instance');    
    }
    
    if ((not blessed($document)) || (not $document->isa('IOS::Document'))) {
        die IOS::Exception->new('not a IOS::Document instance');    
    }
    
    eval {
        my $ole_patient = _cast_ios_patient($patient);
        my $ole_document = _cast_ios_document($document);
        my $ole_receipt = $ios_adapter->AddDocument($self->{'ProductID'}, $ole_patient, $ole_document);
        $receipt = _cast_ole_receipt($ole_receipt);
    };    
    if ($@) {
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }
    my $error = $ios_adapter->GetError();
    if ($error) {
        die _cast_ole_error($error);
    }
    
    return $receipt;
}

sub add_patient {
    my ($self, %args) = @_;
    my $patient = $args{'Patient'};
    
    if (not defined ($ios_adapter)) {
        _init();
    }

    if ((not blessed($patient)) || (not $patient->isa('IOS::Patient'))) {
        die IOS::Exception->new('not a IOS::Patient instance');    
    }   
    my $id = $patient->get('ID');
    if (not defined($id)) {
        die "invalid patient\n";
    }
    
    eval {
        $ios_adapter->Subscribe($self->{'ProductID'}, $patient);
        my $error = $ios_adapter->GetError();
        if ($error) {
            die _cast_ole_error($error);
        }
    };    
    if ($@) {
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }
    return 1;    
}

sub remove_patient {
    my ($self, %args) = @_;
    my $patient = $args{'Patient'};

    if (not defined ($ios_adapter)) {
        _init();
    }

    if ((not blessed($patient)) || (not $patient->isa('IOS::Patient'))) {
        die 'not a IOS::Patient instance';    
    }
    
    my $id = $patient->get('ID');
    if (not defined($id)) {
        die "invalid patient\n";
    }
    
    eval {
        $ios_adapter->Unsubscribe($self->{'ProductID'}, $id);
    };    
    if ($@) {
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }
    
    my $error = $ios_adapter->GetError();
    if ($error) {
        die _cast_ole_error($error);
    }
    return 1;
}

sub _cast_ole_error {
    my ($error) = @_;
    ## return IOS::Exception->new(IOSERR_WIN32_OLE, $error, undef);
    return IOS::Exception->new($error->{'Code'}, $error->{'Message'}, $error->{'Detail'}, $error->{'StackTrace'});
}

sub _cast_ole_document {
    my ($document) = @_;
    
    my $ios_document = IOS::Document->new();
    $ios_document->set('ID', $document->{DocumentId});
    $ios_document->set('ContentID', $document->{'ContentId'});
    $ios_document->set('Title', $document->{'Title'});    
    $ios_document->set('MimeType', $document->{'MimeType'});
    $ios_document->set('Content', $document->{'Content'});
    
    return $ios_document;
}

sub _cast_ole_demographics {
    my ($demographics) = @_;
    my $ios_demographics = IOS::Demographics->new();    
    foreach my $name ($ios_demographics->get_property_names()) {
        my $ole_name = DEMOGRAPHICS_CONVERSION_TABLE->{$name} || $name;
        my $value = $demographics->GetPropertyByName($ole_name);
        if ($value) {
            $ios_demographics->set($name, $value);
        }
    }
    
    return $ios_demographics;
}

sub _cast_ole_receipt {
    my ($receipt) = @_;
    
    return IOS::Receipt->new($receipt->{'DocumentId'}, $receipt->{'SetId'});    
}

sub _cast_ios_document {
    my ($ios_document) = @_;
    
    my $document = $ios_adapter->CreateDocument();
    $document->{'Id'} = $ios_document->get('ID');
    $document->{'ContentId'} = $ios_document->get('ContentID');
    $document->{'Title'} = $ios_document->get('Title');
    $document->{'MimeType'} = $ios_document->get('MimeType');
    $ios_adapter->SetDocumentContent($document, $ios_document->get('Content'));
    
    return $document;
}

sub _cast_ios_patient {
    my ($ios_patient) = @_;
    
    my $patient = $ios_adapter->CreatePatient();
    $patient->{'Id'} = $ios_patient->get('ID');
    $patient->{'FirstName'} = $ios_patient->get('FirstName');
    $patient->{'LastName'} = $ios_patient->get('LastName');
    $patient->{'MiddleName'} = $ios_patient->get('MiddleName');
    $patient->{'Gender'} = $ios_patient->get('Gender');
    $patient->{'DateOfBirth'} = $ios_patient->get('DateOfBirth');
    
    return $patient;
}

sub _init {
    $ios_adapter = Win32::OLE->new(CLASS_STRING)
        || die IOS::Exception->new(IOSERR_WIN32_OLE, 'Failed to create InteroperabilityServiceAdapter instance ('.Win32::OLE::LastError.')');
    my $error = $ios_adapter->GetError();
    if ($error) {
        die _cast_ole_error($error);
    }    
    if (Win32::OLE::LastError) {
        undef($ios_adapter);
        die IOS::Exception->new(IOSERR_WIN32_OLE, Win32::OLE::LastError);
    }    
}

1;
