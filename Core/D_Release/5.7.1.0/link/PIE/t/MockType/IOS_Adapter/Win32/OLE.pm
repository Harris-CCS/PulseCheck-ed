############################################################################
## TEST DATA	
############################################################################
my $patient_no_data = '2000&1.3.6.1.4.1.21367.2010.1.2.300.2.6&ISO';
my $patient_single_data = '3000&1.3.6.1.4.1.21367.2010.1.2.300.2.6&ISO';
my $patient_multiple_data = 'M000&1.3.6.1.4.1.21367.2010.1.2.300.2.6&ISO';
	
############################################################################
## PACKAGE Mocked Win32::OLE
############################################################################
{
	package Win32::OLE;
	
	our @EXPORT_OK = qw(in with);
    use Exporter qw(import);
	 
    sub new {
        my ($class, $class_string) = @_;
        if ($class_string eq 'Picis.Ed.InteroperabilityService.InteroperabilityServiceAdapter') {
			return InteroperabiltyServiceAdapter->new();
		}
    }
	
	sub in {
		my ($collection) = @_;
		return @{$collection};
	}
	
	sub with {
		my ($item) = @_;
		return $item;
	}
	
	sub LastError {
		return undef;
	}
}
############################################################################
## PACKAGE Mocked Win32::OLE
############################################################################
{
	package Win32::OLE::Variant;
	
	our @EXPORT_OK = qw(VT_ARRAY);
    use Exporter qw(import);
	 
    sub VT_ARRAY { 0x10000 };
}

############################################################################
## PACKAGE Picis.InteroperabiltyServiceAdapter (Mocked .NET Class)
############################################################################
{
    package InteroperabiltyServiceAdapter;
	
    use Scalar::Util qw(blessed);

    sub new {
        my ($class) = @_;
        return bless ({} => $class);
    }
    
    sub GetDemographics {
        my ($self, $product_id, $patient) = @_;       
        $self->{'_Error'} = undef;
        
        if (! blessed($patient) || ! $patient->isa('InteroperabiltyServiceAdapter::Patient')) {
            die 'not a .NET patient object';
        }
        if ($patient->{'Id'} eq $patient_single_data) {
            my $data_single_demographics = [];
			my $demographics = InteroperabiltyServiceAdapter::Demographics->new();
            $demographics->{'Id'} = 'ANJohn01';
            $demographics->{'FirstName'} = 'John';
            $demographics->{'LastName'} = 'Doe';
            push @{$data_single_demographics}, $demographics;  
            return $data_single_demographics;
        }
        elsif ($patient->{'Id'} eq $patient_multiple_data) {
            my $data_multiple_demographics = [];
            foreach my $name ('John', 'Jane') {
                my $demographics = InteroperabiltyServiceAdapter::Demographics->new();
                $demographics->{'Id'} = 'AN'.$name.'01';
                $demographics->{'FirstName'} = $name;
                $demographics->{'LastName'} = 'Doe';
                push @{$data_multiple_demographics}, $demographics;
            }
            return $data_multiple_demographics;            
        }
        elsif ($patient->{'Id'} eq $patient_no_data) {
            return [];
        }		
        else {
            $self->{'_Error'} = {'Code' => '1000', 'Message' => 'Test Error', 'Detail' => '', 'StackTrace' => ''};
            return [];
        }
    }
    
    sub GetDocuments {
        my ($self, $product_id, $patient) = @_;
        $self->{'_Error'} = undef;
        if (! blessed($patient) || ! $patient->isa('InteroperabiltyServiceAdapter::Patient')) {
			print STDERR "Oops\n";
            die 'not a .NET patient object';
        }
        if ($patient->{'Id'} eq $patient_single_data) {
			my $data_single_document = [];
            my $document = InteroperabiltyServiceAdapter::Document->new();
            $document->{'Id'} = '1.2.3.01';
            $document->{'MimeType'} = 'text/plain';
            $document->{'Content'} = 'Test text content';
			push @{$data_single_document}, $document;
            return $data_single_document;
        }
        elsif ($patient->{'Id'} eq $patient_multiple_data) {
            my $data_multiple_documents = [];
            foreach my $id ('1.2.3.02', '1.2.3.03', '1.2.3.04') {
                my $document = InteroperabiltyServiceAdapter::Document->new();
                $document->{'Id'} = $id;
                $document->{'MimeType'} = 'text/plain';
                $document->{'Content'} = 'Test test content '.$id;
                push @{$data_multiple_documents}, $document;
            }
            return $data_multiple_documents;            
        }        
        elsif ($patient->{'Id'} eq $patient_no_data) {
            return [];    
        }
		else {
            $self->{'_Error'} = {'Code' => '1000', 'Message' => 'Test Error', 'Detail' => '', 'StackTrace' => ''};
            return [];
        }
	}
    
    sub GetError {
        my ($self) = @_;
        return $self->{'_Error'};
    }
    
    sub AddDocument {
        my ($self, $product_id, $patient, $document) = @_;
		$self->{'_Error'} = undef;
		
        if (! blessed($patient) || ! $patient->isa('InteroperabiltyServiceAdapter::Patient')) {
            die 'not a .NET patient object';
        }
        if (! blessed($document) || ! $document->isa('InteroperabiltyServiceAdapter::Document')) {
            die 'not a .NET document object';
        }
        if (($patient->{'Id'} eq $patient_single_data) || ($patient->{'Id'} eq $patient_multiple_data)) {
            return {'DocumentId' => '1.2.3.05', 'SetId' => '1.2.3.06'};            
        }
        elsif ($patient->{'Id'} eq $patient_no_data) {
            return {};    
        }        
        else {
            $self->{'_Error'} = {'Code' => '1000', 'Message' => 'Test Error', 'Detail' => '', 'StackTrace' => ''};
            return {};
        }		
    }
    
    sub Subscribe {
        my ($self, $product_id, $patient_id) = @_;		
		$self->{'_Error'} = undef;
		
        if (($patient_id ne $patient_single_data) &&
			($patient_id ne $patient_multiple_data) &&
			($patient_id ne $patient_no_data)) {
            $self->{'_Error'} = {'Code' => '1000', 'Message' => 'Invalid patient', 'Detail' => '', 'StackTrace' => ''};
        }
    }
    
    sub Unsubscribe {
        my ($self, $product_id, $patient_id) = @_;		
		$self->{'_Error'} = undef;
		
        if (($patient_id ne $patient_single_data) &&
			($patient_id ne $patient_multiple_data) &&
			($patient_id ne $patient_no_data)) {
            $self->{'_Error'} = {'Code' => '1000', 'Message' => 'Invalid patient', 'Detail' => '', 'StackTrace' => ''};
        }
    }
    
    sub CreateDocument {
        my ($self) = @_;
        return InteroperabiltyServiceAdapter::Document->new();
    }
    
    sub CreatePatient {
        my ($self, %args) = @_;
        return InteroperabiltyServiceAdapter::Patient->new();
    }
    
    sub SetDocumentContent {
        my ($self, $document, $content) = @_;
        if (! blessed($document) || ! $document->isa('InteroperabiltyServiceAdapter::Document')) {
            die 'Not a IDocument object';
        }
        $document->{'Content'} = $content;
    }
}

############################################################################
## PACKAGE InteroperabiltyServiceAdapter::Patient (Mocked .NET Class)
############################################################################
package InteroperabiltyServiceAdapter::Patient;
{  
    sub new {
        my ($class) = @_;
        return bless ({} => $class);
    }
}

############################################################################
## PACKAGE InteroperabiltyServiceAdapter::Document (Mocked .NET Class)
############################################################################
package InteroperabiltyServiceAdapter::Document;
{  
    sub new {
        my ($class) = @_;
        return bless ({} => $class);
    }
}

############################################################################
## PACKAGE InteroperabiltyServiceAdapter::Demographics (Mocked .NET Class)
############################################################################
package InteroperabiltyServiceAdapter::Demographics;
{
    sub new {
        my ($class) = @_;
        return bless ({} => $class);
    }
	
	sub GetPropertyByName {
		my ($self, $name) = @_;
		return $self->{$name};
	}
}

1;