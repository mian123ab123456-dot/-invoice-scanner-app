import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'invoice_renderer.dart';

class ShopService {
  Future<ShopProfile> load() async {
    final p = await SharedPreferences.getInstance();
    final logo = p.getString('shop_logo');
    return ShopProfile(
      name: p.getString('shop_name') ?? '',
      nameUr: p.getString('shop_name_ur') ?? '',
      phone: p.getString('shop_phone') ?? '',
      address: p.getString('shop_address') ?? '',
      payInfo: p.getString('shop_pay') ?? '',
      logo: logo == null ? null : base64Decode(logo),
    );
  }
}
