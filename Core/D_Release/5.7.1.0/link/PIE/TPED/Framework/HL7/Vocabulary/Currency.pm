###########################################################################
## FILE HL7::Vocabulary::Currency
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::Currency
## OID: 2.16.840.1.113883.11.17388
## vocSet: D17388 (C-0-D17388-cpt) 
## ************************************************************************
package HL7::Vocabulary::Currency;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ARS' => 'Argentine Peso',
			'AUD' => 'Australian Dollar',
			'BRL' => 'Brazilian Real',
			'CAD' => 'Canadian Dollar',
			'CHF' => 'Swiss Franc',
			'CLF' => 'Unidades De Formento',
			'CNY' => 'Yuan Renminbi',
			'DEM' => 'Deutsche Mark',
			'ESP' => 'Spanish Peseta',
			'EUR' => 'Euro',
			'FIM' => 'Markka',
			'FRF' => 'French Franc',
			'GBP' => 'Pound Sterling',
			'ILS' => 'Shekel',
			'INR' => 'Indian Rupee',
			'JPY' => 'Yen',
			'KRW' => 'Won',
			'MXN' => 'Mexican Nuevo Peso',
			'NLG' => 'Netherlands Guilder',
			'NZD' => 'New Zealand Dollar',
			'PHP' => 'Philippine Peso',
			'RUR' => 'Russian Ruble',
			'THB' => 'Baht',
			'TRL' => 'Lira',
			'TWD' => 'Taiwan Dollar',
			'USD' => 'US Dollar',
			'ZAR' => 'Rand',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
