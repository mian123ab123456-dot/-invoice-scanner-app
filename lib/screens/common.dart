import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';

void showError(BuildContext context, Object e) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(e is StateError ? AppStrings.t(e.message) : e.toString())));

/// Asks for one value. Null if dismissed.
Future<String?> askValue(BuildContext context, String title) {
  var text = '';
  return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
            title: Text(title),
            content: TextField(
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => text = v),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(c, text),
                  child: Text(AppStrings.t('save'))),
            ],
          ));
}
