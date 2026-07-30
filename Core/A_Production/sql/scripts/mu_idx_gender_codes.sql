DELETE FROM idx WHERE type='GC' AND site=0;

INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'F',   'A', 'Female',  'GE');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'M',   'A', 'Male',    'GE');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'O',   'A', 'Other',   'GE');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'U',   'A', 'Unknown', 'GE');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'F',   'A', 'Female',  'BS');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'M',   'A', 'Male',    'BS');
INSERT INTO idx (type, site, id, status, name, misc) VALUES ('GC', 0, 'UNK', 'A', 'Unknown', 'BS');
