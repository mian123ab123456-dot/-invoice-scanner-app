import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppStrings {
  static final locale = ValueNotifier<Locale>(const Locale('ur'));

  static bool get isUrdu => locale.value.languageCode == 'ur';
  static TextDirection get direction =>
      isUrdu ? TextDirection.rtl : TextDirection.ltr;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    locale.value = Locale(prefs.getString('lang') ?? 'ur');
  }

  static Future<void> toggle() async {
    locale.value = Locale(isUrdu ? 'en' : 'ur');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', locale.value.languageCode);
  }

  /// Unknown keys are shown as they are.
  static String t(String key) {
    final v = _v[key];
    return v == null ? key : v[isUrdu ? 1 : 0];
  }

  /// Label for a bill language: 'en', 'ur' or 'both'.
  static String label(String key, String lang) {
    final v = _v[key];
    if (v == null) return key;
    if (lang == 'en') return v[0];
    return lang == 'ur' ? v[1] : '${v[1]} / ${v[0]}';
  }

  // key: [English, Urdu]
  static const _v = <String, List<String>>{
    'invoice': ['Invoice', 'بل'],
    'date': ['Date', 'تاریخ'],
    'due_date': ['Due date', 'ادائیگی کی آخری تاریخ'],
    'name': ['Name', 'نام'],
    'original': ['Original', 'اصل'],
    'clean': ['Clean', 'صاف کاغذ'],
    'gray': ['Gray', 'سیاہ و سفید'],
    'receipt': ['Receipt size', 'رسید سائز'],
    'camera': ['Camera', 'کیمرہ'],
    'gallery': ['Gallery', 'گیلری'],
    'name_en': ['Name (English)', 'نام (انگریزی)'],
    'name_ur': ['Name (Urdu)', 'نام (اردو)'],
    'barcode': ['Barcode', 'بارکوڈ'],
    'cost_price': ['Cost price', 'خریداری ریٹ'],
    'min_wholesale': ['Min wholesale qty', 'کم از کم تھوک مقدار'],
    'low_alert': ['Low stock alert', 'کم اسٹاک الرٹ'],
    'duplicate_barcode': ['Barcode already used', 'یہ بارکوڈ پہلے سے موجود ہے'],
    'printer': ['Printer', 'پرنٹر'],
    'test_print': ['Test print', 'ٹیسٹ پرنٹ'],
    'privacy': ['Privacy policy', 'پرائیویسی پالیسی'],
    'done': ['Done', 'ہو گیا'],
    'replace_all': ['Replace all current data?', 'موجودہ سارا ڈیٹا بدل دیں؟'],
    'restore': ['Restore backup', 'بیک اپ بحال کریں'],
    'backup': ['Make backup', 'بیک اپ بنائیں'],
    'shop_name': ['Shop name', 'دکان کا نام'],
    'shop_name_ur': ['Shop name (Urdu)', 'دکان کا نام (اردو)'],
    'shop_phone': ['Shop phone', 'دکان کا فون'],
    'shop_address': ['Shop address', 'دکان کا پتہ'],
    'shop_pay': ['JazzCash / Easypaisa / Bank', 'جاز کیش / ایزی پیسہ / بینک'],
    'logo': ['Logo', 'لوگو'],
    'signature': ['Signature / stamp', 'دستخط / مہر'],
    'negative_stock': ['Allow negative stock', 'منفی اسٹاک کی اجازت'],
    'clean_temp': ['Delete temporary files', 'عارضی فائلیں صاف کریں'],
    'app_title': ['Invoice Maker', 'انوائس میکر'],
    'scan': ['Scan Document', 'کاغذ اسکین کریں'],
    'new_invoice': ['New Invoice', 'نیا بل بنائیں'],
    'stock': ['Stock & Items', 'اسٹاک و آئٹمز'],
    'khata': ['Customer Ledger', 'گاہک کھاتہ'],
    'settings': ['Settings', 'سیٹنگز'],
    'search': ['Search', 'تلاش کریں'],
    'all': ['All', 'سب'],
    'scans': ['Scans', 'اسکینز'],
    'invoices': ['Invoices', 'انوائسز'],
    'returns': ['Returns', 'واپسی'],
    'today_sales': ['Today’s sales', 'آج کی فروخت'],
    'received': ['Received', 'وصول شدہ'],
    'balance': ['Balance due', 'بقایا'],
    'paid': ['Paid', 'ادا شدہ'],
    'partial': ['Partial', 'جزوی'],
    'unpaid': ['Unpaid', 'ادھار'],
    'customer': ['Customer', 'گاہک'],
    'phone': ['Phone', 'فون نمبر'],
    'address': ['Address', 'پتہ'],
    'item': ['Item', 'آئٹم'],
    'qty': ['Qty', 'مقدار'],
    'unit': ['Unit', 'اکائی'],
    'rate': ['Rate', 'ریٹ'],
    'discount': ['Discount', 'ڈسکاؤنٹ'],
    'subtotal': ['Subtotal', 'ذیلی کل'],
    'tax': ['Tax', 'ٹیکس'],
    'delivery': ['Delivery', 'ڈیلیوری چارجز'],
    'total': ['Grand total', 'کل رقم'],
    'retail': ['Retail', 'پرچون'],
    'wholesale': ['Wholesale', 'تھوک'],
    'cash': ['Cash', 'نقد'],
    'bank': ['Bank transfer', 'بینک ٹرانسفر'],
    'notes': ['Notes', 'نوٹس'],
    'save': ['Save', 'محفوظ کریں'],
    'cancel': ['Cancel', 'منسوخ'],
    'delete': ['Delete', 'حذف کریں'],
    'share': ['Share', 'شیئر کریں'],
    'print': ['Print', 'پرنٹ'],
    'retry': ['Retry', 'دوبارہ کوشش'],
    'discard': ['Discard unsaved bill?', 'غیر محفوظ بل چھوڑ دیں؟'],
    'no_items': ['Add at least one item', 'کم از کم ایک آئٹم شامل کریں'],
    'bad_item': ['Check item qty and rate', 'آئٹم کی مقدار اور ریٹ چیک کریں'],
    'bad_totals': ['Check discount and charges', 'ڈسکاؤنٹ اور چارجز چیک کریں'],
    'bad_payment': ['Invalid payment amount', 'ادائیگی کی رقم درست نہیں'],
    'has_returns': ['A returned bill cannot be edited', 'واپسی والے بل میں ترمیم نہیں ہو سکتی'],
    'bad_return_qty': ['Invalid return quantity', 'واپسی کی مقدار درست نہیں'],
    'low_stock': ['Not enough stock', 'اسٹاک کافی نہیں'],
    'preview': ['Preview', 'پری ویو'],
    'edit': ['Edit', 'ترمیم'],
    'duplicate': ['Duplicate', 'ڈپلیکیٹ'],
    'bad_image': ['Cannot read this image', 'یہ تصویر نہیں کھل سکی'],
    'bad_backup': ['Invalid backup file', 'بیک اپ فائل درست نہیں'],
    'wrong_pin': ['Wrong PIN', 'غلط PIN'],
    'pin_wait': ['Wait 30 seconds', '30 سیکنڈ انتظار کریں'],
    'permission': ['Allow Nearby devices permission', 'قریبی ڈیوائسز کی اجازت دیں'],
    'bluetooth_off': ['Turn Bluetooth on', 'بلوٹوتھ آن کریں'],
    'connect_failed': ['Printer not connected', 'پرنٹر سے رابطہ نہیں ہوا'],
    'write_failed': ['Printing failed', 'پرنٹ نہیں ہو سکا'],
  };
}
