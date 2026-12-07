import 'package:flutter/material.dart';

class AlarmModel {
  final String id;
  final String label;
  final TimeOfDay time;
  bool isActive;

  AlarmModel({
    required this.id,
    required this.label,
    required this.time,
    this.isActive = true,
  });
}