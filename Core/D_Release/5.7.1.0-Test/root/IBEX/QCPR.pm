use strict;

## Package: IBEX::QCPR
##
## Purpose: Methods to get data from the FDB drug database
##
## Methods:
##
## Tests:

package IBEX::QCPR;

use HTTP::Tiny;
use IBEX::AUTH;
use IBEX::Escape;
use JSON;

sub get_product_by_id {
  my $product_id = shift;
  my $product = _invoke_api("/api/qcpr/product/$product_id", undef, "GET");
  return ref $product eq ref [] ? $product->[0] : {};
}

sub get_products_by_procedure_id {
  my $procedure_id = shift;

  my $products = _invoke_api("/api/qcpr/procedure/$procedure_id/products", undef, "GET");
  foreach my $product (@{$products}) {
    $product->{'primary_drug_id'} = $product->{'DDID'};
  }
  return $products;
}

sub _invoke_api {
  my ( $api_selector, $api_data, $api_type ) = @_;

  my $url = 'http://localhost' . $api_selector;

  if ( $api_type eq 'GET' && %{$api_data || {}}) {
    $url .= '?' . join '&', map { "$_=" . IBEX::Escape::url_escape( $api_data->{$_} ) } keys %{$api_data};
  }

  my ($session_type, $cookie_data) = IBEX::AUTH::cookietype();
  my %options = (
    'headers' => {
      'Cookie' => IBEX::AUTH::get_cookie_name() . '=' . $session_type . $cookie_data,
      'Content-Type' => 'application/json',
    }
  );
  if ( $api_type eq 'POST' ) {
    $options{'content'} = encode_json($api_data);
  }

  my $ua = HTTP::Tiny->new();
  my $response = $ua->request($api_type, $url, \%options);

  if ($response->{'success'}) {
    return decode_json($response->{'content'});
  }

  require Data::Dumper;
  die "IIS ERROR: " . $response->{'status'} . "\n" . Data::Dumper::Dumper($response);
}


1;
