use strict;

# Package: TBuilder::Database::RiskData
#
# Purpose: Exporter/importer for the tpl_risk_mapping table
#          This is different than the other *Data.pm modules because it uses bcp to export and import
#
# Methods: new
#          export_table
#          import_row
#          import_table

package TBuilder::Database::RiskData;
use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use base qw(TBuilder::Database::TableData);

# Method:  new
# Purpose: Create a new TBuilder::Database::RiskData object
# Params:  none
# Returns: self
sub new {
    my $class = shift;
    my $self = $class->SUPER::new({'table'=>'tpl_risk_mapping'});
    bless $self, $class;
    return $self;
}

# Method:  export_table
# Purpose: bcp out the table and store it in a zip file
# Params:  0: zip file
# Returns: true if file was added
sub export_table {
    my $self = shift;
    my $zip = shift;

    my $file = $self->_exp_dir.$self->table.'.bcp';
    my $run = 'bcp ibex.dbo.'.$self->table.' out '.$file.' -kcTE';
    my $output = `$run`;
    if (open my $bcplog, '>', $file.'log') {
        print $bcplog $output;
        close $bcplog;
    }
    if ($zip->addFile($file)) {
        return 1;
    }
    return;
}

# Method:  import_row
# Purpose: Import risk mapping row
# Params:  0: hashref of data
# Returns: true if successful
sub import_row {
  my $self = shift;
  my $data = shift;

  return 1 if $self->select_row({'where'=>$data});
  
  if ($self->select_row({'where'=>{'id'=>$data->{'id'}}})) {
    my $id = delete $data->{'id'};
    return $self->update_rows({'data'=>$data,'where'=>{'id'=>$id}});
  }

  my @columns;
  my @values;
  foreach my $field (@{$self->fields()}) {
    if (exists $data->{$field}) {
      push @columns, $field;
      push @values, $data->{$field};
    }
  }
  my $table = $self->table();

  my $sql = 'SET IDENTITY_INSERT '.$table.' ON; INSERT INTO '.$table.' ('.join(', ', @columns ).") VALUES ('".join("', '", @values)."'); SET IDENTITY_INSERT ".$table.' OFF;';
  return $self->run($sql);
}

# Method:  import_table
# Purpose: extract the bcp file from the zip file and bcp in the table
# Params:  0: zip file
# Returns: true if bcp'ed in
sub import_table {
    my $self = shift;
    my $zip = shift;

    my $file = $self->table.'.bcp';
    if (my @members = $zip->membersMatching($file)) {
        $file = $self->_exp_dir.$file;
        if ($members[0]->extractToFileNamed($file) == AZ_OK) {
            my $sql = 'TRUNCATE TABLE ibex.dbo.'.$self->table;
            $self->run($sql);
            my $run = 'bcp ibex.dbo.'.$self->table.' in '.$file.' -kcTE';
            my $output = `$run`;
            if (open my $bcplog, '>', $file.'log') {
                print $bcplog $output;
                close $bcplog;
            }
            return 1;
        }
    }
    return;
}

1;
