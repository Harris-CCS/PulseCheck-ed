############################################################################
## CLASS HIE::ObservableBuffer
############################################################################
package HIE::ObservableBuffer;

use strict;

use Win32;
use File::Path qw(mkpath);
use Fcntl qw(:flock);

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $path) = @_;
    
    defined($path)
        || die __PACKAGE__."::new: buffer path is not defined";    
    $path = Win32::GetFullPathName($path."\\");
    if (! -d $path) {
        mkpath ($path) || die __PACKAGE__.":: failed to mkpath '$path'";
    }
    
    my $self = bless({
        '_buffer'       => [],
        '_observers'    => [],
        '_path'         => $path,
    } => $class);
        
    if (opendir (my $dh, $path)) {
        flock($dh, LOCK_EX);
        foreach my $file (sort readdir($dh)) {
            if (-f $path.$file && substr($file, 0, 3) eq 'obo') {
                my $object = $self->_read($path.$file);
                push @{$self->{'_buffer'}}, $object;
            }
        }
        flock($dh, LOCK_UN);
        closedir($dh);
    }

    return $self;
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->dequeue
## -------------------------------------------------------------------------
sub dequeue {
    my ($self) = @_;
    my $object = shift @{$self->{'_buffer'}};
    if (defined($object)) {
        if (opendir (my $dh, $self->{'_path'})) {
            flock($dh, LOCK_EX);
            unlink ($object->path());
            flock($dh, LOCK_UN);
            closedir($dh);
        }
        return $object;
    }
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->enqueue
## -------------------------------------------------------------------------
sub enqueue {
    my ($self, $object, $time) = @_;
    $time ||= time();
    if (ref $object) {
        if (! $object->can('stringify')) {
            die __PACKAGE__."::enqueue: don't know how to stringify object";
        }
        $object = $object->stringify();
    }
    if (opendir (my $dh, $self->{'_path'})) {
        flock($dh, LOCK_EX);    
        push @{$self->{'_buffer'}}, $self->_write($object, $time);
        flock($dh, LOCK_UN);
        closedir($dh);
    }
    $self->_notify();
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->has_more
## -------------------------------------------------------------------------
sub has_more {
    my ($self) = @_;
    return scalar (@{$self->{'_buffer'}});
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->peek
## -------------------------------------------------------------------------
sub peek {
    my ($self) = @_;
    
    return $self->{'_buffer'}->[0];
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->register_observer
## -------------------------------------------------------------------------
sub register_observer {
    my ($self, $observer) = @_;
    if ($observer->can('observe')) {
        push @{$self->{'_observers'}}, $observer;
        if ($self->has_more()) {
            $self->_notify();
        }
    }
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->unregister_observer
## -------------------------------------------------------------------------
sub unregister_observer {
    my ($self, $observer) = @_;
    my $observers = $self->{'_observers'};
    for (my $i = 0; $i < scalar(@{$observers}); $i++) {
        if ($observers->[$i] eq $observer) {
            splice (@{$observers}, $i, 1);
            last;
        }
    }
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->_notify
## -------------------------------------------------------------------------
sub _notify {
    my ($self) = @_;
    foreach my $observer(@{$self->{'_observers'}}) {
        $observer->observe($self);
    }        
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->_write
## -------------------------------------------------------------------------
sub _write {
    my ($self, $stringified, $time) = @_;
    
    my $seq = 1;
    my $path = sprintf "%sobo%d_", $self->{'_path'}, $time;
    while (-f $path.sprintf("%04d", $seq)) {
        $seq++;
    }
    $path .= sprintf("%04d", $seq);
    open (my $fh, '>', $path) ||
        die __PACKAGE__.."::_write: failed to write file '$path' to the buffer";
    printf $fh "%s", $stringified;
    close $fh;
    return HIE::ObservableBuffer::Object->new($path, $time, $stringified);
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->_read
## -------------------------------------------------------------------------
sub _read {
    my ($self, $path) = @_;
    my $object;
    open (my $fh, '<', $path) ||
        die __PACKAGE__."::_read: failed to read file '$path' from the buffer";
    while (my $line = <$fh>) {
        $object .= $line;
    }
    close $fh;
    my ($timestamp) = $path =~ /obo_(.+?)_....$/;
    return HIE::ObservableBuffer::Object->new($path, $timestamp, $object);
}

############################################################################
## CLASS HIE::ObservableBuffer::Object
############################################################################
package HIE::ObservableBuffer::Object;

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $path, $timestamp, $content) = @_;
    return bless ([$path, $timestamp, $content] => $class);
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->content
## -------------------------------------------------------------------------
sub content : lvalue {
    my ($self) = @_;
    $self->[2];
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->path
## -------------------------------------------------------------------------
sub path : lvalue {
    my ($self) = @_;
    $self->[0];
}

## -------------------------------------------------------------------------
## METHOD HIE::ObservableBuffer->timestamp
## -------------------------------------------------------------------------
sub timestamp : lvalue {
    my ($self) = @_;
    $self->[1];
}

1;

__END__
