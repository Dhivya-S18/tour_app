import 'dart:convert';
import 'dart:io';

void main() async {
  final Map<String, dynamic> bookingFields = {
    'price': {
      'integerValue': '500'
    }
  };
  
  double price = double.tryParse((bookingFields['price']?.values?.first ?? '0').toString()) ?? 0;
  print("Price parsed: $price");
}
