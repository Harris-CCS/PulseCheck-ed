IF EXISTS(select * FROM information_schema.columns WHERE table_name = 'bcm' AND column_name = 'multum')
  exec sp_rename 'bcm.multum', 'code'

IF EXISTS(select * FROM information_schema.columns WHERE table_name = 'bcm' AND column_name = 'dnum')
  exec sp_rename 'bcm.dnum', 'drug'
