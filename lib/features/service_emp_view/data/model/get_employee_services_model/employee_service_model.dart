import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

class EmployeeServiceModel {
  final int? id;
  final int? parentId;
  final String? name;
  final String? latinName;

  final Uint8List? image;

  EmployeeServiceModel({
    this.id,
    this.name,
    this.latinName,
    this.image,
    this.parentId,
  });

  factory EmployeeServiceModel.fromJson(Map<String, dynamic> json) {
    final fields = json.map((key, value) => MapEntry(key.toLowerCase(), value));
    return EmployeeServiceModel(
      id: fields['serviceid'] ?? 0,
      name: fields['servicename']?.toString() ?? "",
      latinName: fields['servicelatinname']?.toString() ?? "",
      parentId: fields['parentid'] ?? 0,
      image: fields['image'] != null ? base64Decode(fields['image']) : null,
    );
  }
  String getName(BuildContext context) {
    final isArabic = (Localizations.localeOf(context).languageCode == 'ar');

    return isArabic ? (name ?? "") : (latinName ?? "");
  }
}
