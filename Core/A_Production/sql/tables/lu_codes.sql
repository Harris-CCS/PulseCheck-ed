IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'lu_codes'))
begin
	CREATE TABLE [dbo].[lu_codes](
		[id] [int] IDENTITY(1,1) NOT NULL,
		[type] [varchar](15) NOT NULL,
		[pc_id] [varchar](25) NOT NULL,
		[name] [varchar](100) NOT NULL,
		[value1] [varchar](50) NULL,
		[value2] [varchar](50) NULL,
	 CONSTRAINT [PK_lu_codes] PRIMARY KEY CLUSTERED 
	(
		[id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]


	SET ANSI_PADDING OFF

	INSERT INTO [dbo].[lu_codes] VALUES
	('COLOR',		'R',	'Red',					'#FF0000',	'#666666'),
	('COLOR',		'Y',	'Yellow',				'#FBEC5D',	'#FFFF00'),
	('COLOR',		'G',	'Green',				'#60D760',	'#DDDDDD'),
	('COLOR',		'B',	'Blue',					'#64AAF5',	'#0000FF'),
	('COLOR',		'X',	'Black',				'#000000',	'#000000'),
	('COLOR',		'P',	'Purple',				'#CC33CC',	NULL),
	('COLOR',		'Z',	'Orange 2',				'#FC9A39',	NULL),
	('COLOR',		'Q',	'Pink',					'#FFC6FF',	NULL),
	('COLOR',		'K',	'Gray',					'#C2C7CC',	NULL),
	('COLOR',		'N',	'None',					'#FFFFFF',	NULL),
	('COLOR',		'O',	'Orange',				'#FC9A39',	NULL),
	('COLOR',		'A',    'Aqua',					'#00FFFF',	NULL),
	('COLOR',		'F',    'Fuchsia',				'#FF00FF',	NULL),
	('COLOR',		'L',	'Lime',					'#00FF00',	NULL),
	('COLOR',		'M',	'Maroon',				'#800000',	NULL),
	('COLOR',		'V',	'Navy',					'#000080',	NULL),
	('COLOR',		'I',	'Olive',				'#808000',	NULL),
	('COLOR',		'S',	'Silver',				'#C0C0C0',	NULL),
	('COLOR',		'T',	'Teal',					'#008080',	NULL),
	('COLOR',		'W',	'White',				'#FFFFFF',	NULL),
	('ORD_CLASS',	'O',	'order_place',			'#FF0000',	'#666666'),
	('ORD_CLASS',   'I',	'order_queue',			'#CC33CC',	'#FFFF00'),
	('ORD_CLASS',	'S',	'order_sent',			'#64AAF5',	NULL),
	('ORD_CLASS',	'D',	'results_rec',			'#60D760',	'#DDDDDD'),
	('ORD_CLASS',	'N',	'work_not_complete',	'#FF0000',	'#DDDDDD'),
	('ORD_CLASS',	'A',	'specimen_rec',			'#FC9A39',	NULL),
	('ORD_CLASS',	'C',	'order_cancel',			'#AEAEAE',	'#808080'),
	('ORD_CLASS',	'Y',	'order_held',			'#FBEC5D',	'#FFFF00')

	/****** Object:  Index [lu_codes_type_pc_id_idx]    Script Date: 8/31/2017 4:28:54 PM ******/
	IF (OBJECT_ID('lu_codes_type_pc_id_idx') IS NOT NULL)
	BEGIN
		DROP INDEX [lu_codes_type_pc_id_idx] ON [dbo].[lu_codes]
	END

	/****** Object:  Index [lu_codes_type_pc_id_idx]    Script Date: 8/31/2017 4:28:54 PM ******/
	CREATE NONCLUSTERED INDEX [lu_codes_type_pc_id_idx] ON [dbo].[lu_codes]
	(
		[type] ASC,
		[pc_id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END