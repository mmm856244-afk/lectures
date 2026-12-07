// ============================================================
//  Timetable AI
//  Designed and developed by Mahmoud Ahmed Hassan
//  (c) 2026 Mahmoud Ahmed Hassan. All rights reserved.
//  Copying, redistributing or republishing this code or the app
//  without the author's written permission is prohibited.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const String kVersion = '1.1.0';
// علامة المصمم: مخزّنة بترميز بسيط (لا تظهر نصًا صريحًا في الكود)
const List<int> _kOwnerCodes = [90, 118, 127, 122, 120, 98, 115, 55, 86, 127, 122, 114, 115, 55, 95, 118, 100, 100, 118, 121];
String get kDesigner =>
    String.fromCharCodes(_kOwnerCodes.map((c) => c ^ 23));

// الألوان مأخوذة من جدول الـ PDF نفسه
const Color kLecture = Color(0xFFE4DFEC); // المحاضرات (بنفسجي فاتح)
const Color kSection = Color(0xFFD9EAD3); // السكاشن (أخضر فاتح)
const Color kNavy = Color(0xFF0B2A6F); // الأزرق الكحلي
const Color kNavyDark = Color(0xFF06133F); // الكحلي الغامق

// ---------------- اللغة ----------------
bool get isAr => AppSettings.lang == 'ar';
String tr(String ar, String en) => isAr ? ar : en;

String dayName(int d) {
  const ar = {
    6: 'السبت',
    7: 'الأحد',
    1: 'الاثنين',
    2: 'الثلاثاء',
    3: 'الأربعاء',
    4: 'الخميس',
    5: 'الجمعة'
  };
  const en = {
    6: 'Saturday',
    7: 'Sunday',
    1: 'Monday',
    2: 'Tuesday',
    3: 'Wednesday',
    4: 'Thursday',
    5: 'Friday'
  };
  return (isAr ? ar : en)[d] ?? '';
}

// أسماء الدكاترة والمعيدين بالإنجليزي (لو الاسم اتعدّل بإيدك بيظهر زي ما كتبته)
const Map<String, String> _enNames = {
  'د. نبيل': 'Dr. Nabil',
  'د. ظافر': 'Dr. Zafer',
  'د. لؤى': 'Dr. Loay',
  'د. منة': 'Dr. Menna',
  'د. علاء فرح': 'Dr. Alaa Farah',
  'د. باسم': 'Dr. Basem',
  'د. معتز': 'Dr. Moataz',
  'م. فاطمة': 'Eng. Fatma',
  'م. خالد': 'Eng. Khaled',
  'م. هبة ممدوح': 'Eng. Heba Mamdouh',
  'م. آلاء حمادة': 'Eng. Alaa Hamada',
  'م. سارة حيدر': 'Eng. Sara Haidar',
  'م. هالة': 'Eng. Hala',
  'م. محمد حسام': 'Eng. Mohamed Hossam',
  'م. أحمد': 'Eng. Ahmed',
  'م. إنجي': 'Eng. Engy',
  'م. مورا': 'Eng. Mora',
  'م. شهد محمد': 'Eng. Shahd Mohamed',
  'م. شهد إبراهيم': 'Eng. Shahd Ibrahim',
  'م. وفاء': 'Eng. Wafaa',
  'م. مونيكا': 'Eng. Monica',
  'م. رنا': 'Eng. Rana',
  'م. منار': 'Eng. Manar',
};
String personText(String p) => isAr ? p : (_enNames[p] ?? p);

// ---------------- الألوان حسب الوضع (نهاري / ليلي) ----------------
class Pal {
  final bool dark;
  const Pal(this.dark);
  static Pal of(BuildContext c) =>
      Pal(Theme.of(c).brightness == Brightness.dark);

  Color get bg1 => dark ? const Color(0xFF070D22) : const Color(0xFFE3EAF9);
  Color get bg2 => dark ? const Color(0xFF0D1633) : const Color(0xFFF7F9FD);
  Color get card1 => dark ? const Color(0xFF18264F) : Colors.white;
  Color get card2 => dark ? const Color(0xFF101B3D) : const Color(0xFFE4EBF8);
  Color get text => dark ? Colors.white : kNavyDark;
  Color get sub => dark ? const Color(0xFFC3CDEA) : const Color(0xFF39425C);
  Color get faint => dark ? const Color(0xFF93A0C9) : Colors.black54;
  Color get line => dark ? const Color(0xFF2B3A6B) : const Color(0xFFC9D3EA);
  Color get accent => dark ? const Color(0xFF9DB8FF) : kNavy;
  Color get lecture => dark ? const Color(0xFF3F3870) : kLecture;
  Color get section => dark ? const Color(0xFF2F5A44) : kSection;

  BoxDecoration get page => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg1, bg2],
        ),
      );

  BoxDecoration cardDeco({double r = 22, bool sel = false}) => BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: sel ? const [kNavyDark, kNavy] : [card1, card2],
        ),
        border: dark
            ? Border.all(color: line, width: 1)
            : Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: (dark ? Colors.black : kNavy)
                  .withOpacity(dark ? 0.35 : 0.13),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      );
}

// ---------------- بيانات الموعد ----------------
class Item {
  final int id; // رقم ثابت للموعد (بيتحدد وقت التحميل)
  final int day; // نفس ترقيم ديارت: الاثنين 1 ... السبت 6، الأحد 7
  final int sh, sm, eh, em;
  final String course, person, room;
  final bool lecture;
  final int? lead; // قبل البداية بكام دقيقة (null = الافتراضي من الإعدادات)
  final String? cancelDate; // تاريخ الإلغاء لمرة واحدة yyyy-mm-dd
  const Item(this.day, this.sh, this.sm, this.eh, this.em, this.course,
      this.person, this.room, this.lecture,
      {this.id = 0, this.lead, this.cancelDate});

  Item copy({
    int? id,
    int? lead,
    bool clearLead = false,
    String? cancelDate,
    bool clearCancel = false,
  }) =>
      Item(day, sh, sm, eh, em, course, person, room, lecture,
          id: id ?? this.id,
          lead: clearLead ? null : (lead ?? this.lead),
          cancelDate: clearCancel ? null : (cancelDate ?? this.cancelDate));

  Map<String, dynamic> toJson() => {
        'id': id,
        'day': day,
        'sh': sh,
        'sm': sm,
        'eh': eh,
        'em': em,
        'course': course,
        'person': person,
        'room': room,
        'lecture': lecture,
        'lead': lead,
        'cancel': cancelDate,
      };

  factory Item.fromJson(Map<String, dynamic> j) => Item(
        j['day'] as int,
        j['sh'] as int,
        j['sm'] as int,
        j['eh'] as int,
        j['em'] as int,
        j['course'] as String,
        (j['person'] as String?) ?? '',
        (j['room'] as String?) ?? '',
        (j['lecture'] as bool?) ?? true,
        id: j['id'] as int,
        lead: j['lead'] as int?,
        cancelDate: j['cancel'] as String?,
      );
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// الموعد ملغي لو تاريخ الإلغاء لسه ماجاش أو هو النهارده
bool isCancelled(Item it) {
  final c = it.cancelDate;
  if (c == null) return false;
  return c.compareTo(dateKey(DateTime.now())) >= 0;
}

// تاريخ أقرب مرة هيحصل فيها الموعد (النهارده لو يومه النهارده)
DateTime nextOccurrence(Item it) {
  final n = DateTime.now();
  final add = (it.day - n.weekday) % 7;
  return DateTime(n.year, n.month, n.day + add);
}

int startMinOf(Item it) => it.sh * 60 + it.sm;

// قبل البداية بكام دقيقة (مستحيل يكون بعد ميعاد المحاضرة)
const int kMaxLead = 30; // أقصى مدة للمنبه قبل المحاضرة (نص ساعة)

int clampLead(int l, int start) {
  if (l < 0) return 0;
  if (l > kMaxLead) return kMaxLead;
  return l > start ? start : l;
}

int leadOf(Item it) => clampLead(it.lead ?? AppSettings.defLead, startMinOf(it));


// جدول المستوى الأول كامل: 16 جروب (الوقت بنظام 24 ساعة)
// الجروبات: A1..A4 / B1..B4 / C1..C4 / D1..D4
const Map<String, List<Item>> allSchedules = {
  'A1': [
    Item(6, 9, 0, 11, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 11, 0, 12, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 12, 0, 13, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 13, 0, 15, 0, 'Math 0', 'م. فاطمة', 'AI413', false),
    Item(7, 9, 0, 11, 0, 'Computer Fundamentals', 'م. آلاء حمادة', 'AI107', false),
    Item(1, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'م. خالد', 'AI303', false),
    Item(1, 13, 0, 15, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(2, 9, 0, 11, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(2, 15, 0, 17, 0, 'Electronics I', 'م. هبة ممدوح', 'AI303', false),
  ],
  'A2': [
    Item(6, 9, 0, 11, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 11, 0, 12, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 12, 0, 13, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 15, 0, 17, 0, 'Computer Fundamentals', 'م. سارة حيدر', 'AI111', false),
    Item(7, 9, 0, 11, 0, 'Pure Math', 'م. هالة', 'AI207', false),
    Item(7, 11, 0, 13, 0, 'Electronics I', 'م. محمد حسام', 'AI110', false),
    Item(1, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(1, 13, 0, 15, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(2, 9, 0, 11, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(2, 13, 0, 15, 0, 'Math 0', 'م. أحمد', 'AI110', false),
  ],
  'A3': [
    Item(6, 9, 0, 11, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 11, 0, 12, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 12, 0, 13, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 13, 0, 15, 0, 'Math 0', 'م. أحمد', 'AI207', false),
    Item(7, 9, 0, 11, 0, 'Pure Math', 'م. خالد', 'AI205', false),
    Item(7, 11, 0, 13, 0, 'Computer Fundamentals', 'م. مورا', 'AI112', false),
    Item(7, 13, 0, 15, 0, 'Electronics I', 'م. إنجي', 'AI413', false),
    Item(1, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(1, 13, 0, 15, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(2, 9, 0, 11, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI101', true),
  ],
  'A4': [
    Item(6, 9, 0, 11, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 11, 0, 12, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 12, 0, 13, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(7, 9, 0, 11, 0, 'Computer Fundamentals', 'م. شهد محمد', 'AI302', false),
    Item(7, 13, 0, 15, 0, 'Electronics I', 'م. وفاء', 'AI304', false),
    Item(1, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(1, 11, 0, 13, 0, 'Math 0', 'م. فاطمة', 'B303', false),
    Item(1, 13, 0, 15, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(2, 9, 0, 11, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(2, 13, 0, 15, 0, 'Pure Math', 'م. هالة', 'AI413', false),
  ],
  'B1': [
    Item(6, 9, 0, 10, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 10, 0, 11, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'Math 0', 'م. فاطمة', 'AI110', false),
    Item(7, 11, 0, 13, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 13, 0, 15, 0, 'Pure Math', 'م. شهد إبراهيم', 'AI205', false),
    Item(1, 9, 0, 11, 0, 'Computer Fundamentals', 'م. آلاء حمادة', 'AI107', false),
    Item(1, 11, 0, 13, 0, 'Electronics I', 'م. محمد حسام', 'AI110', false),
    Item(1, 15, 0, 17, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 9, 0, 11, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(2, 11, 0, 13, 0, 'Math 0', 'د. باسم', 'AI102', true),
  ],
  'B2': [
    Item(6, 9, 0, 10, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 10, 0, 11, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'Math 0', 'م. وفاء', 'AI304', false),
    Item(7, 11, 0, 13, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 15, 0, 17, 0, 'Electronics I', 'م. وفاء', 'AI304', false),
    Item(1, 9, 0, 11, 0, 'Computer Fundamentals', 'م. سارة حيدر', 'AI111', false),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'م. مونيكا', 'B304', false),
    Item(1, 15, 0, 17, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 9, 0, 11, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(2, 11, 0, 13, 0, 'Math 0', 'د. باسم', 'AI102', true),
  ],
  'B3': [
    Item(6, 9, 0, 10, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 10, 0, 11, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 13, 0, 15, 0, 'Electronics I', 'م. شهد محمد', 'AI110', false),
    Item(7, 9, 0, 11, 0, 'Computer Fundamentals', 'م. مورا', 'AI112', false),
    Item(7, 11, 0, 13, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 13, 0, 15, 0, 'Math 0', 'م. رنا', 'AI110', false),
    Item(1, 9, 0, 11, 0, 'Pure Math', 'م. هالة', 'AI207', false),
    Item(1, 15, 0, 17, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 9, 0, 11, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(2, 11, 0, 13, 0, 'Math 0', 'د. باسم', 'AI102', true),
  ],
  'B4': [
    Item(6, 9, 0, 10, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 10, 0, 11, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 13, 0, 15, 0, 'Pure Math', 'م. مونيكا', 'AI205', false),
    Item(7, 9, 0, 11, 0, 'Computer Fundamentals', 'م. سارة حيدر', 'AI111', false),
    Item(7, 11, 0, 13, 0, 'English', 'د. منة', 'AI101', true),
    Item(1, 9, 0, 11, 0, 'Math 0', 'م. أحمد', 'AI205', false),
    Item(1, 13, 0, 15, 0, 'Electronics I', 'م. محمد حسام', 'AI207', false),
    Item(1, 15, 0, 17, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 9, 0, 11, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(2, 11, 0, 13, 0, 'Math 0', 'د. باسم', 'AI102', true),
  ],
  'C1': [
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'م. آلاء حمادة', 'AI107', false),
    Item(6, 13, 0, 15, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 15, 0, 16, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 16, 0, 17, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(7, 11, 0, 13, 0, 'Electronics I', 'م. إنجي', 'AI413', false),
    Item(7, 13, 0, 15, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 15, 0, 17, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(1, 9, 0, 11, 0, 'Math 0', 'م. رنا', 'AI110', false),
    Item(1, 11, 0, 13, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 13, 0, 15, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 15, 0, 17, 0, 'Pure Math', 'م. هالة', 'AI413', false),
  ],
  'C2': [
    Item(6, 11, 0, 13, 0, 'Electronics I', 'م. وفاء', 'AI304', false),
    Item(6, 13, 0, 15, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 15, 0, 16, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 16, 0, 17, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(7, 11, 0, 13, 0, 'Pure Math', 'م. شهد إبراهيم', 'AI205', false),
    Item(7, 13, 0, 15, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 15, 0, 17, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(1, 9, 0, 11, 0, 'Computer Fundamentals', 'م. شهد محمد', 'AI112', false),
    Item(1, 11, 0, 13, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 13, 0, 15, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 15, 0, 17, 0, 'Math 0', 'م. وفاء', 'AI304', false),
  ],
  'C3': [
    Item(6, 13, 0, 15, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 15, 0, 16, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 16, 0, 17, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(7, 13, 0, 15, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 15, 0, 17, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(1, 9, 0, 11, 0, 'Computer Fundamentals', 'م. منار', 'AI305', false),
    Item(1, 11, 0, 13, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(1, 13, 0, 15, 0, 'Pure Math', 'م. شهد إبراهيم', 'AI205', false),
    Item(2, 11, 0, 13, 0, 'Math 0', 'م. وفاء', 'AI304', false),
    Item(2, 13, 0, 15, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 15, 0, 17, 0, 'Electronics I', 'م. شهد محمد', 'AI207', false),
  ],
  'C4': [
    Item(6, 11, 0, 13, 0, 'Computer Fundamentals', 'م. مورا', 'AI111', false),
    Item(6, 13, 0, 15, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(6, 15, 0, 16, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 16, 0, 17, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(7, 13, 0, 15, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 15, 0, 17, 0, 'Pure Math', 'د. معتز', 'AI101', true),
    Item(1, 9, 0, 11, 0, 'Math 0', 'م. مورا', 'AI304', false),
    Item(1, 11, 0, 13, 0, 'Electronics I', 'د. علاء فرح', 'AI101', true),
    Item(2, 11, 0, 13, 0, 'Electronics I', 'م. هبة ممدوح', 'B303', false),
    Item(2, 13, 0, 15, 0, 'Math 0', 'د. باسم', 'AI101', true),
    Item(2, 15, 0, 17, 0, 'Pure Math', 'م. مونيكا', 'AI110', false),
  ],
  'D1': [
    Item(6, 13, 0, 14, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 14, 0, 15, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 15, 0, 17, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 13, 0, 15, 0, 'Computer Fundamentals', 'م. آلاء حمادة', 'AI107', false),
    Item(7, 15, 0, 17, 0, 'Electronics I', 'م. شهد محمد', 'AI110', false),
    Item(1, 9, 0, 11, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(1, 13, 0, 15, 0, 'Pure Math', 'م. خالد', 'B304', false),
    Item(2, 13, 0, 15, 0, 'Math 0', 'م. وفاء', 'AI304', false),
    Item(2, 15, 0, 17, 0, 'Math 0', 'د. باسم', 'AI101', true),
  ],
  'D2': [
    Item(6, 11, 0, 13, 0, 'Pure Math', 'م. شهد إبراهيم', 'AI205', false),
    Item(6, 13, 0, 14, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 14, 0, 15, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 15, 0, 17, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 13, 0, 15, 0, 'Computer Fundamentals', 'م. سارة حيدر', 'AI111', false),
    Item(7, 15, 0, 17, 0, 'Math 0', 'م. فاطمة', 'AI207', false),
    Item(1, 9, 0, 11, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(2, 13, 0, 15, 0, 'Electronics I', 'م. هبة ممدوح', 'AI303', false),
    Item(2, 15, 0, 17, 0, 'Math 0', 'د. باسم', 'AI101', true),
  ],
  'D3': [
    Item(6, 9, 0, 11, 0, 'Computer Fundamentals', 'م. آلاء حمادة', 'AI107', false),
    Item(6, 13, 0, 14, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 14, 0, 15, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 15, 0, 17, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 11, 0, 13, 0, 'Pure Math', 'م. هالة', 'AI207', false),
    Item(7, 15, 0, 17, 0, 'Electronics I', 'م. شهد إبراهيم', 'AI205', false),
    Item(1, 9, 0, 11, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(1, 13, 0, 15, 0, 'Math 0', 'م. أحمد', 'AI303', false),
    Item(2, 15, 0, 17, 0, 'Math 0', 'د. باسم', 'AI101', true),
  ],
  'D4': [
    Item(6, 11, 0, 13, 0, 'Math 0', 'م. أحمد', 'AI207', false),
    Item(6, 13, 0, 14, 0, 'Information Technology', 'د. لؤى', 'AI102', true),
    Item(6, 14, 0, 15, 0, 'Problem Solving', 'د. ظافر', 'AI102', true),
    Item(6, 15, 0, 17, 0, 'Computer Fundamentals', 'د. نبيل', 'AI101', true),
    Item(7, 9, 0, 11, 0, 'English', 'د. منة', 'AI101', true),
    Item(7, 11, 0, 13, 0, 'Electronics I', 'م. هبة ممدوح', 'B303', false),
    Item(7, 15, 0, 17, 0, 'Computer Fundamentals', 'م. مورا', 'AI112', false),
    Item(1, 9, 0, 11, 0, 'Electronics I', 'د. علاء فرح', 'AI102', true),
    Item(1, 11, 0, 13, 0, 'Pure Math', 'د. معتز', 'AI102', true),
    Item(1, 13, 0, 15, 0, 'Pure Math', 'م. مونيكا', 'AI110', false),
    Item(2, 15, 0, 17, 0, 'Math 0', 'د. باسم', 'AI101', true),
  ],
};

// ---------------- اسم الكلية والجدول المخصص ----------------
const String kCustomGroup = 'CUSTOM';
bool get isCustom => AppSettings.group == kCustomGroup;

String appTitle() {
  final t = AppSettings.title;
  return (t == null || t.trim().isEmpty) ? 'Timetable AI' : t.trim();
}

String groupLabel() =>
    isCustom ? tr('جدول مخصص', 'Custom schedule') : (AppSettings.group ?? '-');

String groupChipText() => isCustom
    ? tr('جدول مخصص', 'Custom schedule')
    : '${tr('الجروب', 'Group')}: ${AppSettings.group}';

// ---------------- المواعيد (اختبارات وتكليفات) ----------------
const List<String> taskKinds = ['assignment', 'quiz', 'midterm', 'final'];

String taskLabel(String k) {
  const ar = {
    'assignment': 'تكليف (Assignment)',
    'quiz': 'اختبار قصير (Quiz)',
    'midterm': 'اختبار نصفي (Midterm)',
    'final': 'اختبار نهائي (Final)',
  };
  const en = {
    'assignment': 'Assignment',
    'quiz': 'Quiz',
    'midterm': 'Midterm',
    'final': 'Final',
  };
  return (isAr ? ar : en)[k] ?? k;
}

IconData taskIcon(String k) {
  switch (k) {
    case 'assignment':
      return Icons.assignment;
    case 'quiz':
      return Icons.quiz;
    case 'midterm':
      return Icons.fact_check;
    default:
      return Icons.workspace_premium;
  }
}

String monthName(int m) {
  const ar = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];
  const en = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];
  return (isAr ? ar : en)[m - 1];
}

String dateText(DateTime d) =>
    '${dayName(d.weekday)} ${d.day} ${monthName(d.month)} ${d.year}';

String dateTimeText(DateTime d) =>
    '${dateText(d)}  •  ${fmt(d.hour, d.minute)}';

// مدة "قبل كذا" بصياغة سليمة
String beforeText(int m) {
  const ar = {
    15: 'قبل 15 دقيقة',
    30: 'قبل 30 دقيقة',
    60: 'قبل ساعة',
    120: 'قبل ساعتين',
    180: 'قبل 3 ساعات',
    360: 'قبل 6 ساعات',
    720: 'قبل 12 ساعة',
    1440: 'قبل يوم',
    2880: 'قبل يومين',
    4320: 'قبل 3 أيام',
    10080: 'قبل أسبوع',
  };
  const en = {
    15: '15 min before',
    30: '30 min before',
    60: '1 hour before',
    120: '2 hours before',
    180: '3 hours before',
    360: '6 hours before',
    720: '12 hours before',
    1440: '1 day before',
    2880: '2 days before',
    4320: '3 days before',
    10080: '1 week before',
  };
  return (isAr ? ar : en)[m] ?? (isAr ? 'قبل $m دقيقة' : '$m min before');
}

const List<int> taskAlarmPresets = [15, 30, 60, 120, 180, 1440];
const List<int> taskStudyPresets = [180, 360, 720, 1440, 2880, 4320, 10080];

class Task {
  final int id;
  final String kind; // assignment / quiz / midterm / final
  final String course;
  final int ms; // وقت الموعد (بالملي ثانية)
  final String note;
  final int alarmLead; // المنبّه الأول قبل الموعد بكم دقيقة
  final int studyLead; // تذكير المذاكرة قبل الموعد بكم دقيقة (0 = بدون)
  const Task({
    required this.id,
    required this.kind,
    required this.course,
    required this.ms,
    required this.note,
    required this.alarmLead,
    required this.studyLead,
  });

  DateTime get when => DateTime.fromMillisecondsSinceEpoch(ms);

  Task withId(int newId) => Task(
      id: newId,
      kind: kind,
      course: course,
      ms: ms,
      note: note,
      alarmLead: alarmLead,
      studyLead: studyLead);

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'course': course,
        'ms': ms,
        'note': note,
        'alarm': alarmLead,
        'study': studyLead,
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as int,
        kind: (j['kind'] as String?) ?? 'quiz',
        course: (j['course'] as String?) ?? '',
        ms: j['ms'] as int,
        note: (j['note'] as String?) ?? '',
        alarmLead: (j['alarm'] as int?) ?? 60,
        studyLead: (j['study'] as int?) ?? 0,
      );
}

// ---------------- استيراد جدول جديد من نص ----------------
class ParsedSchedule {
  final List<Item> items;
  final List<String> errors;
  ParsedSchedule(this.items, this.errors);
}

int? parseDayName(String s) {
  var t = s.trim().toLowerCase();
  t = t.replaceFirst(RegExp(r'^يوم\s+'), '');
  const map = {
    'السبت': 6, 'سبت': 6, 'sat': 6, 'saturday': 6,
    'الأحد': 7, 'الاحد': 7, 'أحد': 7, 'احد': 7, 'sun': 7, 'sunday': 7,
    'الاثنين': 1, 'الإثنين': 1, 'الأثنين': 1, 'اثنين': 1, 'إثنين': 1,
    'mon': 1, 'monday': 1,
    'الثلاثاء': 2, 'ثلاثاء': 2, 'tue': 2, 'tuesday': 2,
    'الأربعاء': 3, 'الاربعاء': 3, 'أربعاء': 3, 'اربعاء': 3,
    'wed': 3, 'wednesday': 3,
    'الخميس': 4, 'خميس': 4, 'thu': 4, 'thursday': 4,
    'الجمعة': 5, 'جمعة': 5, 'fri': 5, 'friday': 5,
  };
  return map[t];
}

// يقبل: 9:00 / 09:00 / 9:00 ص / 1:00 م / 1:00 PM / أرقام عربية
int? parseClock(String s) {
  var t = s.trim().toLowerCase();
  const ad = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ad[i], '$i');
  }
  final pm = RegExp(r'(pm|م)\s*$').hasMatch(t);
  final am = RegExp(r'(am|ص)\s*$').hasMatch(t);
  final m = RegExp(r'^(\d{1,2})(?:[:.](\d{2}))?').firstMatch(t);
  if (m == null) return null;
  var h = int.parse(m.group(1)!);
  final mi = int.parse(m.group(2) ?? '0');
  if (h > 23 || mi > 59) return null;
  if (pm && h < 12) h += 12;
  if (am && h == 12) h = 0;
  return h * 60 + mi;
}

// يتعرف على أسماء الأعمدة في أول سطر (عربي أو إنجليزي) ويرجع مواضعها
Map<String, int>? headerMap(List<String> f) {
  const names = {
    'day': ['اليوم', 'يوم', 'day', 'days'],
    'start': ['البداية', 'بداية', 'من', 'وقت البداية', 'start', 'from', 'start time', 'begin'],
    'end': ['النهاية', 'نهاية', 'إلى', 'الى', 'وقت النهاية', 'end', 'to', 'end time'],
    'course': ['المادة', 'مادة', 'اسم المادة', 'الكورس', 'course', 'subject', 'course name'],
    'person': ['الدكتور', 'دكتور', 'المحاضر', 'المعيد', 'الدكتور / المعيد', 'الدكتور/المعيد', 'المدرس', 'اسم الدكتور', 'doctor', 'instructor', 'teacher', 'lecturer', 'ta', 'professor'],
    'room': ['القاعة', 'قاعة', 'المكان', 'room', 'hall', 'location', 'place'],
    'kind': ['النوع', 'نوع', 'type', 'kind'],
  };
  final m = <String, int>{};
  for (var i = 0; i < f.length; i++) {
    final t = f[i].trim().toLowerCase();
    for (final e in names.entries) {
      if (e.value.contains(t) && !m.containsKey(e.key)) m[e.key] = i;
    }
  }
  if (m.containsKey('day') &&
      m.containsKey('start') &&
      m.containsKey('end') &&
      m.containsKey('course')) {
    return m;
  }
  return null;
}

ParsedSchedule parseSchedule(String text) {
  final items = <Item>[];
  final errors = <String>[];
  final lines = text.split('\n');
  var id = 1000;
  // الترتيب الافتراضي للأعمدة إن لم توجد أسماء أعمدة
  var cDay = 0, cStart = 1, cEnd = 2, cCourse = 3;
  var cPerson = 4, cRoom = 5, cKind = 6;
  var first = true;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].replaceAll('\r', '');
    if (line.trim().isEmpty || line.trim().startsWith('#')) continue;
    final f = (line.contains('\t')
            ? line.split('\t')
            : line.split(RegExp(r'[,،;|]')))
        .map((e) => e.trim())
        .toList();
    if (first) {
      first = false;
      final hm = headerMap(f);
      if (hm != null) {
        cDay = hm['day']!;
        cStart = hm['start']!;
        cEnd = hm['end']!;
        cCourse = hm['course']!;
        cPerson = hm['person'] ?? -1;
        cRoom = hm['room'] ?? -1;
        cKind = hm['kind'] ?? -1;
        continue;
      }
    }
    String at(int k) => (k >= 0 && k < f.length) ? f[k] : '';
    final day = parseDayName(at(cDay));
    if (day == null &&
        (line.trim().startsWith('اليوم') ||
            line.trim().toLowerCase().startsWith('day'))) {
      continue;
    }
    final st = parseClock(at(cStart));
    final en = parseClock(at(cEnd));
    final course = at(cCourse);
    if (day == null || st == null || en == null || course.isEmpty || en <= st) {
      errors.add(tr('السطر ${i + 1}: بيانات غير مفهومة',
          'Line ${i + 1}: unreadable data'));
      continue;
    }
    final k = at(cKind).toLowerCase();
    final isSection = k.contains('سكشن') ||
        k.contains('section') ||
        k.contains('lab') ||
        k.contains('عملي') ||
        k.contains('تطبيق');
    items.add(Item(day, st ~/ 60, st % 60, en ~/ 60, en % 60, course,
        at(cPerson), at(cRoom), !isSection,
        id: id++));
  }
  return ParsedSchedule(items, errors);
}

String sampleSchedule() => isAr
    ? 'اليوم, البداية, النهاية, المادة, الدكتور, القاعة, النوع\n'
        'السبت, 9:00 ص, 11:00 ص, Pure Math, د. أحمد, AI101, محاضرة\n'
        'السبت, 11:00 ص, 1:00 م, Pure Math, م. منى, AI102, سكشن\n'
        'الأحد, 1:00 م, 3:00 م, English, د. خالد, AI103, محاضرة'
    : 'Day, Start, End, Course, Doctor, Room, Type\n'
        'Saturday, 9:00 AM, 11:00 AM, Pure Math, Dr. Ahmed, AI101, Lecture\n'
        'Saturday, 11:00 AM, 1:00 PM, Pure Math, Eng. Mona, AI102, Section\n'
        'Sunday, 1:00 PM, 3:00 PM, English, Dr. Khaled, AI103, Lecture';

Future<int?> pickClock(BuildContext context, int initial, String help) async {
  final r = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    helpText: help,
    cancelText: tr('إلغاء', 'Cancel'),
    confirmText: tr('موافق', 'OK'),
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: AppSettings.use24),
      child: child!,
    ),
  );
  if (r == null) return null;
  return r.hour * 60 + r.minute;
}

// خانة إدخال احترافية: بطاقة فيها العنوان وحقل الكتابة
Widget fieldBox(Pal p, String label, IconData icon, TextEditingController c,
    String hint,
    {int maxLines = 1}) {
  OutlineInputBorder bd(Color col, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: col, width: w));
  return Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: p.cardDeco(r: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(icon, size: 18, color: p.accent),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.bold, color: p.accent)),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: c,
          minLines: 1,
          maxLines: maxLines,
          style: TextStyle(fontSize: 16, color: p.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: p.faint),
            filled: true,
            fillColor: p.dark ? const Color(0xFF0D1633) : const Color(0xFFF1F4FB),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: bd(p.line, 1),
            enabledBorder: bd(p.line, 1),
            focusedBorder: bd(p.accent, 1.8),
          ),
        ),
      ],
    ),
  );
}

// يرسل إشعارًا لمرة واحدة بأكثر وضع مضمون
Future<bool> oneShot(int id, String title, String body, String big,
    String kind, tz.TZDateTime when) async {
  for (final mode in <AndroidScheduleMode>[
    AndroidScheduleMode.alarmClock,
    AndroidScheduleMode.exactAllowWhileIdle,
    AndroidScheduleMode.inexactAllowWhileIdle,
  ]) {
    try {
      await plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        buildDetails(title, big, kind),
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (e) {
      ScheduleStatus.error = '$e';
    }
  }
  return false;
}

const List<String> groupLetters = ['A', 'B', 'C', 'D'];

// الأيام بالترتيب اللي في الجدول (ويظهر منها اللي فيه مواعيد بس)
const List<int> dayOrder = [6, 7, 1, 2, 3, 4, 5];

// ---------------- الإعدادات ----------------
class AppSettings {
  static String? group; // null = لسه ما اخترتش جروب
  static String? soundUri; // null = الصوت الافتراضي
  static String soundTitle = '';
  static bool vibrate = true;
  static bool use24 = false;
  static int chan = 0; // رقم قناة الإشعارات (بيتغير لما الصوت أو الاهتزاز يتغير)
  static String lang = 'ar'; // ar / en
  static int themeMode = 0; // 0 حسب الموبايل، 1 نهاري، 2 ليلي
  static int defLead = 5; // المنبه قبل المحاضرة بكام دقيقة (الافتراضي)

  static String? title; // اسم الكلية / عنوان الشاشة (null = الافتراضي)
  static List<Task> tasks = []; // الاختبارات والتكليفات
  static int nextTaskId = 1;

  static List<Item> sched = []; // جدول المستخدم (بعد تعديلاته)
  static int nextId = 1000;

  // بيتغير كل ما إعداد يتغير عشان الشاشات كلها تتحدث
  static final ValueNotifier<int> rev = ValueNotifier<int>(0);
  static void notify() => rev.value++;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    group = p.getString('group');
    soundUri = p.getString('soundUri');
    soundTitle = p.getString('soundTitle') ?? '';
    vibrate = p.getBool('vibrate') ?? true;
    use24 = p.getBool('use24') ?? false;
    chan = p.getInt('chan') ?? 0;
    lang = p.getString('lang') ?? 'ar';
    themeMode = p.getInt('themeMode') ?? 0;
    defLead = p.getInt('defLead') ?? 5;
    title = p.getString('title');
    tasks = [];
    final rawTasks = p.getString('tasks');
    if (rawTasks != null) {
      try {
        tasks = (jsonDecode(rawTasks) as List)
            .map((e) => Task.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        tasks = [];
      }
    }
    final cutoff =
        DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    tasks.removeWhere((e) => e.ms < cutoff);
    var mx = 0;
    for (final e in tasks) {
      if (e.id > mx) mx = e.id;
    }
    nextTaskId = mx + 1;
  }

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    if (group == null) {
      await p.remove('group');
    } else {
      await p.setString('group', group!);
    }
    if (soundUri == null) {
      await p.remove('soundUri');
    } else {
      await p.setString('soundUri', soundUri!);
    }
    await p.setString('soundTitle', soundTitle);
    await p.setBool('vibrate', vibrate);
    await p.setBool('use24', use24);
    await p.setInt('chan', chan);
    await p.setString('lang', lang);
    await p.setInt('themeMode', themeMode);
    await p.setInt('defLead', defLead);
    if (title == null) {
      await p.remove('title');
    } else {
      await p.setString('title', title!);
    }
  }

  static Future<void> saveTasks() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('tasks', jsonEncode(tasks.map((e) => e.toJson()).toList()));
  }

  // الجدول الأصلي للجروب (مع أرقام ثابتة)
  static List<Item> original(String g) {
    final l = allSchedules[g] ?? const <Item>[];
    return [for (var i = 0; i < l.length; i++) l[i].copy(id: i + 1)];
  }

  static Future<void> loadSchedule() async {
    final g = group;
    if (g == null) {
      sched = [];
      return;
    }
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('sched_$g');
    List<Item>? parsed;
    if (raw != null) {
      try {
        parsed = (jsonDecode(raw) as List)
            .map((e) => Item.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        parsed = null;
      }
    }
    sched = parsed ?? original(g);
    var maxId = 999;
    for (final e in sched) {
      if (e.id > maxId) maxId = e.id;
    }
    nextId = maxId + 1;
  }

  static Future<void> saveSchedule() async {
    final g = group;
    if (g == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'sched_$g', jsonEncode(sched.map((e) => e.toJson()).toList()));
  }

  static Future<void> resetSchedule() async {
    final g = group;
    if (g == null) return;
    final p = await SharedPreferences.getInstance();
    await p.remove('sched_$g');
    sched = original(g);
    nextId = 1000;
  }
}

List<Item> get items => AppSettings.sched;

String fmt(int h, int m) {
  final mm = m.toString().padLeft(2, '0');
  if (AppSettings.use24) {
    return '${h.toString().padLeft(2, '0')}:$mm';
  }
  final h12 = (h % 12 == 0) ? 12 : h % 12;
  final suffix = h < 12 ? tr('ص', 'AM') : tr('م', 'PM');
  return '$h12:$mm $suffix';
}

String fmtMin(int total) => fmt(total ~/ 60, total % 60);

// عزل اتجاه النص عشان ترتيب الأجزاء ما يتلخبطش في الإشعار
String iso(String t) => isAr ? '\u2067$t\u2069' : t;

String rangeText(Item it) => isAr
    ? 'من ${fmt(it.sh, it.sm)} إلى ${fmt(it.eh, it.em)}'
    : '${fmt(it.sh, it.sm)} - ${fmt(it.eh, it.em)}';

String kindText(Item it) =>
    it.lecture ? tr('محاضرة', 'Lecture') : tr('سكشن', 'Section');

String leadText(int m) {
  if (m == 60) return tr('ساعة', '1 hour');
  if (m == 0) return tr('في الموعد', 'at start time');
  return tr('$m دقيقة', '$m min');
}

// ---------------- الإشعارات والمنبهات ----------------
final FlutterLocalNotificationsPlugin plugin =
    FlutterLocalNotificationsPlugin();

AndroidFlutterLocalNotificationsPlugin? androidImpl() => plugin
    .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

String channelId() => 'bua_alarm_${AppSettings.chan}';

Int64List vibrationPattern() =>
    Int64List.fromList(<int>[0, 900, 450, 900, 450, 900, 450, 900]);

const MethodChannel sysCh = MethodChannel('bua/sound');

Future<void> initNotifications() async {
  tzdata.initializeTimeZones();
  // بنستخدم توقيت الموبايل نفسه عشان المنبه يرن في الميعاد الصح
  var zone = 'Africa/Cairo';
  try {
    final z = await sysCh.invokeMethod<String>('timezone');
    if (z != null && z.isNotEmpty) zone = z;
  } catch (_) {}
  try {
    tz.setLocalLocation(tz.getLocation(zone));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  }
  const init = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'));
  await plugin.initialize(init);
}

Future<void> askPermissions() async {
  final a = androidImpl();
  await a?.requestNotificationsPermission();
  await a?.requestExactAlarmsPermission();
}

AndroidNotificationSound? currentSound() => AppSettings.soundUri == null
    ? null
    : UriAndroidNotificationSound(AppSettings.soundUri!);

NotificationDetails buildDetails(String title, String big, String kind) {
  return NotificationDetails(
    android: AndroidNotificationDetails(
      channelId(),
      'تنبيهات المحاضرات',
      channelDescription: 'منبه قبل المحاضرة أو السكشن',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      playSound: true,
      sound: currentSound(),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      enableVibration: AppSettings.vibrate,
      vibrationPattern: AppSettings.vibrate ? vibrationPattern() : null,
      additionalFlags: Int32List.fromList(<int>[4]), // الصوت يتكرر لحد ما تقفله
      timeoutAfter: 60000,
      autoCancel: true,
      subText: kind,
      styleInformation: BigTextStyleInformation(big, contentTitle: title),
    ),
  );
}

// أقرب ميعاد للمنبه (بيتخطى المرة اللي المستخدم لغاها)
tz.TZDateTime nextAlarm(Item it) {
  final now = tz.TZDateTime.now(tz.local);
  final total = startMinOf(it) - leadOf(it);
  final hh = total ~/ 60, mm = total % 60;
  var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, hh, mm);
  while (d.weekday != it.day || !d.isAfter(now)) {
    d = tz.TZDateTime(tz.local, d.year, d.month, d.day + 1, hh, mm);
  }
  final c = it.cancelDate;
  if (c != null && c == dateKey(d)) {
    d = tz.TZDateTime(tz.local, d.year, d.month, d.day + 7, hh, mm);
  }
  return d;
}

// حالة ضبط المنبهات (بتظهر في الإعدادات عشان تتأكد إنها اتضبطت)
class ScheduleStatus {
  static int count = 0; // عدد المنبهات اللي اتضبطت فعلًا
  static int expected = 0; // عدد المواعيد المفروض تتضبط
  static String? error; // آخر خطأ لو حصل
  static String? next; // أقرب منبه
}

// بنرتب عمليات ضبط المنبهات ورا بعض عشان ما تتخانقش مع بعض
Future<void> _lastSchedule = Future<void>.value();
Future<void> scheduleAll() {
  _lastSchedule =
      _lastSchedule.catchError((_) {}).then((_) => _scheduleAllNow());
  return _lastSchedule;
}

Future<void> _scheduleAllNow() async {
  ScheduleStatus.error = null;
  try {
    await plugin.cancelAll();
    await androidImpl()?.createNotificationChannel(AndroidNotificationChannel(
      channelId(),
      'تنبيهات المحاضرات',
      description: 'منبه قبل المحاضرة أو السكشن',
      importance: Importance.max,
      playSound: true,
      sound: currentSound(),
      enableVibration: AppSettings.vibrate,
      vibrationPattern: AppSettings.vibrate ? vibrationPattern() : null,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
  } catch (e) {
    ScheduleStatus.error = 'تجهيز الإشعارات: $e';
  }
  final list = List<Item>.from(items);
  ScheduleStatus.expected = list.length;
  tz.TZDateTime? soonest;
  String? soonestText;
  for (final it in list) {
    final kind = kindText(it);
    // الترتيب: اسم المادة، رقم القاعة، الميعاد، اسم الدكتور
    final who = it.lecture ? tr('المحاضر', 'Lecturer') : tr('المعيد', 'TA');
    final shortParts = <String>[
      if (it.room.isNotEmpty) iso('${tr('القاعة', 'Room')}: ${it.room}'),
      iso(rangeText(it)),
      if (it.person.isNotEmpty) iso(personText(it.person)),
    ];
    final bigParts = <String>[
      if (it.room.isNotEmpty) iso('${tr('القاعة', 'Room')}: ${it.room}'),
      iso('${tr('الموعد', 'Time')}: ${rangeText(it)}'),
      if (it.person.isNotEmpty) iso('$who: ${personText(it.person)}'),
    ];
    final title = it.course;
    final body = shortParts.join('   |   ');
    final big = bigParts.join('\n');
    final when = nextAlarm(it);
    Future<void> go(AndroidScheduleMode mode) => plugin.zonedSchedule(
          it.id,
          title,
          body,
          when,
          buildDetails(title, big, kind),
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
    var ok = false;
    // alarmClock: أضمن وضع، بيصحّي الموبايل حتى في توفير الطاقة
    for (final mode in <AndroidScheduleMode>[
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ]) {
      try {
        await go(mode);
        ok = true;
        break;
      } catch (e) {
        ScheduleStatus.error = '$e';
      }
    }
    if (ok && (soonest == null || when.isBefore(soonest))) {
      soonest = when;
      soonestText =
          '${it.course} • ${dayName(it.day)} ${fmtMin(startMinOf(it) - leadOf(it))}';
    }
  }
  // منبّهات الاختبارات والتكليفات (منبّه قبل الموعد + تذكير مذاكرة اختياري)
  final nowTz = tz.TZDateTime.now(tz.local);
  for (final tk in List<Task>.from(AppSettings.tasks)) {
    final at = tz.TZDateTime.from(tk.when, tz.local);
    final label = taskLabel(tk.kind);
    final lines = <String>[
      iso('${tr('الموعد', 'Date')}: ${dateTimeText(tk.when)}'),
      if (tk.note.isNotEmpty) iso('${tr('ملاحظة', 'Note')}: ${tk.note}'),
    ];
    final examAt = at.subtract(Duration(minutes: tk.alarmLead));
    if (examAt.isAfter(nowTz)) {
      ScheduleStatus.expected++;
      final title = tk.course.isEmpty ? label : '$label: ${tk.course}';
      await oneShot(100000 + tk.id * 2, title, lines.join('   |   '),
          lines.join('\n'), label, examAt);
    }
    if (tk.studyLead > 0) {
      final studyAt = at.subtract(Duration(minutes: tk.studyLead));
      if (studyAt.isAfter(nowTz)) {
        ScheduleStatus.expected++;
        final head = tr('تذكير بالمذاكرة', 'Study reminder');
        final title = tk.course.isEmpty ? head : '$head: ${tk.course}';
        final sl = <String>[iso(label), ...lines];
        await oneShot(100000 + tk.id * 2 + 1, title, sl.join('   |   '),
            sl.join('\n'), tr('مذاكرة', 'Study'), studyAt);
      }
    }
  }
  try {
    final pending = await plugin.pendingNotificationRequests();
    ScheduleStatus.count = pending.length;
  } catch (_) {
    ScheduleStatus.count = 0;
  }
  if (ScheduleStatus.count >= ScheduleStatus.expected) ScheduleStatus.error = null;
  ScheduleStatus.next = soonestText;
}

// ---------------- الواجهة ----------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: kNavyDark,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await AppSettings.load();
  await AppSettings.loadSchedule();
  await initNotifications();
  runApp(MyApp(first: AppSettings.group == null));
}

IconData iconFor(Item it) {
  switch (it.course) {
    case 'Computer Fundamentals':
      return it.lecture ? Icons.memory : Icons.code;
    case 'Information Technology':
      return Icons.public;
    case 'Problem Solving':
      return Icons.extension;
    case 'English':
      return Icons.menu_book;
    case 'Pure Math':
      return Icons.calculate;
    case 'Math 0':
      return Icons.functions;
    case 'Electronics I':
      return Icons.electrical_services;
    default:
      return it.lecture ? Icons.school : Icons.edit_note;
  }
}

// بيعيد بناء الشاشة كل ما إعداد (لغة/وضع) يتغير
Widget live(Widget Function(BuildContext) b) => ValueListenableBuilder<int>(
      valueListenable: AppSettings.rev,
      builder: (c, _, __) => b(c),
    );

IconData chevron() => isAr ? Icons.chevron_left : Icons.chevron_right;

// ثيم واحد بألوان التطبيق (الكحلي) لكل الأزرار والعناصر
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final primary = dark ? const Color(0xFF3E6BFF) : kNavy;
  final accent = dark ? const Color(0xFF9DB8FF) : kNavy;
  final scheme = ColorScheme.fromSeed(seedColor: kNavy, brightness: b).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    secondaryContainer: dark ? const Color(0xFF2F4FA8) : kNavy,
    onSecondaryContainer: Colors.white,
    surface: dark ? const Color(0xFF0D1633) : const Color(0xFFF7F9FD),
    surfaceContainerHigh:
        dark ? const Color(0xFF18264F) : const Color(0xFFFFFFFF),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: accent, width: 1.4),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent),
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool first;
  const MyApp({super.key, required this.first});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppSettings.rev,
      builder: (context, _, __) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Timetable AI',
          locale: Locale(AppSettings.lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          themeMode: AppSettings.themeMode == 1
              ? ThemeMode.light
              : AppSettings.themeMode == 2
                  ? ThemeMode.dark
                  : ThemeMode.system,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          // بنحدد أقصى تكبير للخط عشان الشكل ما يبوظش لو الموبايل خطه كبير
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                  textScaler: mq.textScaler
                      .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15)),
              child: child!,
            );
          },
          home: first ? const GroupPickerPage(first: true) : const HomePage(),
        );
      },
    );
  }
}

Widget bottomBar(BuildContext context) {
  final bottom = MediaQuery.of(context).padding.bottom;
  Widget line() => Container(width: 70, height: 1.5, color: Colors.white54);
  return Container(
    height: 58 + bottom,
    padding: EdgeInsets.only(bottom: bottom),
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [kNavyDark, kNavy, kNavyDark]),
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        line(),
        const SizedBox(width: 14),
        const Icon(Icons.school, color: Colors.white, size: 30),
        const SizedBox(width: 14),
        line(),
      ],
    ),
  );
}

Widget pageHeader(BuildContext context, String title) {
  final top = MediaQuery.of(context).padding.top;
  return Container(
    height: 80 + top,
    padding: EdgeInsets.fromLTRB(12, top, 12, 0),
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [kNavyDark, kNavy]),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
    ),
    child: Row(
      children: [
        if (Navigator.of(context).canPop())
          const BackButton(color: Colors.white)
        else
          const SizedBox(width: 12),
        const SizedBox(width: 6),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
}

// ---------------- اختيار الجروب ----------------
class GroupPickerPage extends StatefulWidget {
  final bool first;
  const GroupPickerPage({super.key, this.first = false});
  @override
  State<GroupPickerPage> createState() => _GroupPickerPageState();
}

class _GroupPickerPageState extends State<GroupPickerPage> {
  bool _busy = false;

  Future<void> _choose(String g) async {
    if (_busy) return;
    _busy = true;
    final changed = AppSettings.group != g;
    setState(() => AppSettings.group = g); // العلامة الزرقاء تظهر فورًا
    if (changed) await AppSettings.loadSchedule();
    await AppSettings.save();
    // ضبط الصلاحيات والمنبهات في الخلفية من غير ما نعلّق الشاشة
    askPermissions().then((_) => scheduleAll());
    await Future.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    if (widget.first) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomePage()));
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Widget _chip(BuildContext context, String g) {
    final p = Pal.of(context);
    final sel = AppSettings.group == g;
    return Expanded(
      child: GestureDetector(
        onTap: () => _choose(g),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 16),
          alignment: Alignment.center,
          decoration: p.cardDeco(r: 18, sel: sel),
          child: Text(g,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: sel ? Colors.white : p.text)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return live((context) {
      final p = Pal.of(context);
      return Scaffold(
        body: Container(
          decoration: p.page,
          child: Column(
            children: [
              pageHeader(context, tr('اختر جروبك', 'Choose your group')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 18, 12, 24),
                  children: [
                    for (final l in groupLetters) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                        child: Text(tr('مجموعة $l', 'Set $l'),
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: p.accent)),
                      ),
                      Row(children: [
                        for (var i = 1; i <= 4; i++) _chip(context, '$l$i')
                      ]),
                      const SizedBox(height: 14),
                    ],
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                          tr('يرنّ المنبّه قبل كل محاضرة أو سكشن في جروبك، ويمكنك تغيير الجروب في أي وقت.',
                              'The alarm rings before every lecture or section of your group. You can change the group at any time.'),
                          style: TextStyle(color: p.faint)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: bottomBar(context),
      );
    });
  }
}

// ---------------- الشاشة الرئيسية ----------------
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // لما ترجع للتطبيق: الإلغاء المؤقت بيتحدث والمنبهات بتتجدد
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() {});
      scheduleAll();
    }
  }

  Future<void> _setup() async {
    await askPermissions();
    await scheduleAll();
  }

  Future<void> _commit() async {
    await AppSettings.saveSchedule();
    if (mounted) setState(() {});
    scheduleAll();
  }

  Future<void> _changeGroup() async {
    final r = await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const GroupPickerPage()));
    if (r == true && mounted) setState(() {});
  }

  Future<void> _edit(Item? it) async {
    final r = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditSheet(item: it),
    );
    if (r == null) return;
    final list = AppSettings.sched;
    if (it == null) {
      list.add(r.copy(id: AppSettings.nextId++));
    } else {
      final i = list.indexWhere((e) => e.id == it.id);
      if (i >= 0) list[i] = r;
    }
    await _commit();
  }

  Widget _opt(BuildContext c, IconData icon, String title, String sub,
      String value, {bool danger = false}) {
    final p = Pal.of(c);
    final col = danger ? Colors.red.shade400 : p.accent;
    return GestureDetector(
      onTap: () => Navigator.pop(c, value),
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(14),
        decoration: p.cardDeco(r: 18),
        child: Row(
          children: [
            Icon(icon, color: col, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: p.text)),
                  const SizedBox(height: 3),
                  Text(sub, style: TextStyle(fontSize: 13, color: p.faint)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancel(Item it) async {
    final nextDate = nextOccurrence(it);
    final isToday = dateKey(nextDate) == dateKey(DateTime.now());
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) {
        final p = Pal.of(c);
        return Container(
          decoration: BoxDecoration(
            color: p.bg2,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('إلغاء المحاضرة', 'Cancel this lecture'),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: p.text)),
                  const SizedBox(height: 4),
                  Text(it.course,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 15, color: p.faint)),
                  _opt(
                      c,
                      Icons.event_busy,
                      tr('إلغاء اليوم فقط', 'Cancel for today only'),
                      isToday
                          ? tr('تُلغى محاضرة اليوم وتُستأنف تلقائيًا بعد انتهاء اليوم',
                              'Cancelled today, then it returns automatically after the day ends')
                          : tr('تُلغى في موعدها القادم (${dayName(it.day)}) وتُستأنف تلقائيًا بعده',
                              'Cancelled on its next day (${dayName(it.day)}), then returns automatically'),
                      'day'),
                  _opt(
                      c,
                      Icons.delete_forever,
                      tr('إلغاء نهائي', 'Remove permanently'),
                      tr('هذه المحاضرة ليست ضمن جدولي، فتُحذف منه (يمكن استرجاعها من الإعدادات)',
                          "This isn't in my schedule, remove it (you can bring it back from Settings)"),
                      'forever',
                      danger: true),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    final list = AppSettings.sched;
    final i = list.indexWhere((e) => e.id == it.id);
    if (i < 0) return;
    if (choice == 'day') {
      list[i] = it.copy(cancelDate: dateKey(nextDate));
      await _commit();
    } else if (choice == 'forever') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('إلغاء نهائي', 'Remove permanently')),
          content: Text(tr('هل تريد حذف "${it.course}" من جدولك؟',
              'Remove "${it.course}" from your schedule?')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('رجوع', 'Back'))),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('نعم، احذفها', 'Yes, remove'))),
          ],
        ),
      );
      if (yes == true) {
        list.removeWhere((e) => e.id == it.id);
        await _commit();
      }
    }
  }

  Future<void> _restore(Item it) async {
    final list = AppSettings.sched;
    final i = list.indexWhere((e) => e.id == it.id);
    if (i < 0) return;
    list[i] = it.copy(clearCancel: true);
    await _commit();
  }

  Widget _header(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    const radius = BorderRadius.vertical(bottom: Radius.circular(36));
    return Container(
      height: 150 + top,
      decoration: const BoxDecoration(
        color: kNavyDark,
        borderRadius: radius,
        image: DecorationImage(
          image: AssetImage('assets/header.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, top + 8, 20, 10),
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              kNavyDark.withOpacity(0.35),
              kNavyDark.withOpacity(0.88),
            ],
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(appTitle(),
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                        )),
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: _changeGroup,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: kNavyDark.withOpacity(0.75),
                        border: Border.all(
                            color: const Color(0xFF3E6BFF), width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(groupChipText(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(width: 6),
                          const Icon(Icons.expand_more,
                              color: Colors.white, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SettingsPage()));
                if (mounted) setState(() {});
              },
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kNavyDark.withOpacity(0.75),
                  border: Border.all(color: const Color(0xFF3E6BFF), width: 2),
                ),
                child: const Icon(Icons.settings, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayBar(String name) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [kNavyDark, kNavy]),
        boxShadow: [
          BoxShadow(
              color: kNavy.withOpacity(0.25),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // سطر معلومة (أيقونة + نص) بيلف على أكتر من سطر لو المكان ضيق
  Widget _info(Pal p, IconData icon, String text, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 17, color: color ?? p.accent),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 15, color: color ?? p.sub)),
          ),
        ],
      ),
    );
  }

  Widget _act(IconData icon, String label, VoidCallback onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(height: 2),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: const TextStyle(fontSize: 13))),
          ],
        ),
      );

  Future<void> _editTask(Task? t, {String? course}) async {
    final r = await showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TaskSheet(task: t, course: course),
    );
    if (r == null) return;
    final list = AppSettings.tasks;
    if (t == null) {
      list.add(r.withId(AppSettings.nextTaskId++));
    } else {
      final i = list.indexWhere((e) => e.id == t.id);
      if (i >= 0) list[i] = r.withId(t.id);
    }
    await AppSettings.saveTasks();
    if (mounted) setState(() {});
    scheduleAll();
  }

  Future<void> _deleteTask(Task t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('حذف الموعد', 'Delete the date')),
        content: Text(tr('هل تريد حذف هذا الموعد؟ سيُحذف منبّهه أيضًا.',
            'Delete this date? Its alarms will be removed too.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('رجوع', 'Back'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('حذف', 'Delete'))),
        ],
      ),
    );
    if (yes != true) return;
    AppSettings.tasks.removeWhere((e) => e.id == t.id);
    await AppSettings.saveTasks();
    if (mounted) setState(() {});
    scheduleAll();
  }

  Widget _taskCard(BuildContext context, Task t) {
    final p = Pal.of(context);
    final past = t.when.isBefore(DateTime.now());
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: p.cardDeco(),
      child: Column(
        children: [
          Opacity(
            opacity: past ? 0.5 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: p.dark
                        ? const Color(0xFF4A3A1A)
                        : const Color(0xFFFFEBC8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(taskIcon(t.kind), size: 30, color: p.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(taskLabel(t.kind),
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              color: p.text)),
                      if (t.course.isNotEmpty)
                        _info(p, Icons.book, t.course),
                      _info(p, Icons.event, dateTimeText(t.when)),
                      if (t.note.isNotEmpty) _info(p, Icons.notes, t.note),
                      _info(p, Icons.alarm,
                          '${tr('المنبّه', 'Alarm')}: ${beforeText(t.alarmLead)}',
                          color: p.faint),
                      if (t.studyLead > 0)
                        _info(p, Icons.menu_book,
                            '${tr('تذكير المذاكرة', 'Study reminder')}: ${beforeText(t.studyLead)}',
                            color: p.faint),
                      if (past)
                        _info(p, Icons.check_circle,
                            tr('انتهى الموعد', 'Finished'),
                            color: p.faint),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Divider(height: 1, color: p.line),
          Row(
            children: [
              Expanded(
                  child: _act(Icons.edit, tr('تعديل', 'Edit'),
                      () => _editTask(t))),
              Container(width: 1, height: 36, color: p.line),
              Expanded(
                  child: _act(Icons.delete_outline, tr('حذف', 'Delete'),
                      () => _deleteTask(t))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, Item it) {
    final p = Pal.of(context);
    final cancelled = isCancelled(it);
    final isToday = it.cancelDate == dateKey(DateTime.now());
    final alarmMin = startMinOf(it) - leadOf(it);
    final who = it.person.isEmpty
        ? kindText(it)
        : '${kindText(it)} • ${personText(it.person)}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: p.cardDeco(),
      child: Column(
        children: [
          Opacity(
            opacity: cancelled ? 0.5 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: it.lecture ? p.lecture : p.section,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(iconFor(it), size: 30, color: p.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.course,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              color: p.text)),
                      if (it.room.isNotEmpty)
                        _info(p, Icons.location_on,
                            '${tr('القاعة', 'Room')}: ${it.room}'),
                      _info(p, Icons.schedule,
                          rangeText(it)),
                      _info(p, Icons.person, who),
                      _info(p, Icons.alarm,
                          '${tr('المنبه', 'Alarm')}: ${fmtMin(alarmMin)}',
                          color: p.faint),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (cancelled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(Icons.event_busy, size: 18, color: Colors.red.shade400),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                        isToday
                            ? tr('قمت بإلغاء محاضرة اليوم وتُستأنف تلقائيًا في موعدها القادم.',
                                'Cancelled today, returns automatically after')
                            : tr('قمت بإلغاء محاضرة يوم ${dayName(it.day)} القادم وتُستأنف تلقائيًا بعده.',
                                'Cancelled once (next ${dayName(it.day)})'),
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade400)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Divider(height: 1, color: p.line),
          Row(
            children: [
              Expanded(
                  child: _act(Icons.edit, tr('تعديل', 'Edit'), () => _edit(it))),
              Container(width: 1, height: 36, color: p.line),
              Expanded(
                child: cancelled
                    ? _act(Icons.restore, tr('استرجاع', 'Restore'),
                        () => _restore(it))
                    : _act(Icons.event_busy, tr('إلغاء', 'Cancel'),
                        () => _cancel(it)),
              ),
              Container(width: 1, height: 36, color: p.line),
              Expanded(
                  child: _act(Icons.add_alarm, tr('إضافة موعد', 'Add date'),
                      () => _editTask(null, course: it.course))),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return live((context) {
      final p = Pal.of(context);
      final children = <Widget>[];
      final list = items;
      final nowT = DateTime.now();
      final upcoming = AppSettings.tasks
          .where((t) => t.when.isAfter(nowT.subtract(const Duration(days: 1))))
          .toList()
        ..sort((a, b) => a.ms.compareTo(b.ms));
      if (upcoming.isNotEmpty) {
        children.add(_dayBar(
            tr('الاختبارات والمواعيد القادمة', 'Upcoming exams and deadlines')));
        for (final t in upcoming) {
          children.add(_taskCard(context, t));
        }
      }
      for (final d in dayOrder) {
        final dayItems = list.where((e) => e.day == d).toList()
          ..sort((a, b) => startMinOf(a).compareTo(startMinOf(b)));
        if (dayItems.isEmpty) continue;
        children.add(_dayBar(dayName(d)));
        for (final it in dayItems) {
          children.add(_card(context, it));
        }
      }
      if (list.isEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.all(30),
          child: Center(
              child: Text(tr('لا توجد محاضرات في الجدول', 'No lectures in the schedule'),
                  style: TextStyle(color: p.faint, fontSize: 16))),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _edit(null),
                icon: const Icon(Icons.add),
                label: Text(tr('إضافة محاضرة', 'Add a lecture')),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _editTask(null),
                icon: const Icon(Icons.add_alarm),
                label: Text(tr('إضافة اختبار أو تكليف', 'Add an exam or assignment')),
              ),
            ),
          ],
        ),
      ));
      children.add(const SizedBox(height: 24));
      return Scaffold(
        body: Container(
          decoration: p.page,
          child: Column(
            children: [
              _header(context),
              Expanded(
                  child: ListView(
                      padding: EdgeInsets.zero, children: children)),
            ],
          ),
        ),
        bottomNavigationBar: bottomBar(context),
      );
    });
  }
}


// ---------------- شاشة تعديل / إضافة محاضرة ----------------
class EditSheet extends StatefulWidget {
  final Item? item;
  const EditSheet({super.key, this.item});
  @override
  State<EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<EditSheet> {
  late final TextEditingController course;
  late final TextEditingController person;
  late final TextEditingController room;
  late bool lecture;
  late int day;
  late int startMin;
  late int endMin;
  int? lead;
  String? error;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    course = TextEditingController(text: it?.course ?? '');
    person = TextEditingController(text: it?.person ?? '');
    room = TextEditingController(text: it?.room ?? '');
    lecture = it?.lecture ?? true;
    day = it?.day ?? 6;
    startMin = it != null ? startMinOf(it) : 9 * 60;
    endMin = it != null ? it.eh * 60 + it.em : 11 * 60;
    lead = it?.lead;
  }

  @override
  void dispose() {
    course.dispose();
    person.dispose();
    room.dispose();
    super.dispose();
  }

  int get effLead => clampLead(lead ?? AppSettings.defLead, startMin);

  Future<int?> _pickTime(int initial, String help) async {
    final r = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: help,
      cancelText: tr('إلغاء', 'Cancel'),
      confirmText: tr('موافق', 'OK'),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c)
            .copyWith(alwaysUse24HourFormat: AppSettings.use24),
        child: child!,
      ),
    );
    if (r == null) return null;
    return r.hour * 60 + r.minute;
  }

  Future<void> _pickStart() async {
    final m = await _pickTime(startMin, tr('بداية المحاضرة', 'Start time'));
    if (m == null) return;
    final dur = endMin - startMin;
    setState(() {
      startMin = m;
      endMin = (m + (dur > 0 ? dur : 60)).clamp(0, 1439).toInt();
      error = null;
    });
  }

  Future<void> _pickEnd() async {
    final m = await _pickTime(endMin, tr('نهاية المحاضرة', 'End time'));
    if (m == null) return;
    setState(() {
      endMin = m;
      error = null;
    });
  }

  // المنبه لازم يكون قبل ميعاد المحاضرة (أو في ميعادها)، مينفعش بعدها
  Future<void> _pickAlarm() async {
    final m = await _pickTime(startMin - effLead, tr('وقت المنبه', 'Alarm time'));
    if (m == null) return;
    final lo = startMin - kMaxLead < 0 ? 0 : startMin - kMaxLead;
    if (m > startMin || m < lo) {
      setState(() => error = tr(
          'يجب أن يكون وقت المنبّه خلال النصف ساعة التي تسبق المحاضرة: من ${fmtMin(lo)} إلى ${fmtMin(startMin)}',
          'The alarm must be within the half hour before the lecture: from ${fmtMin(lo)} to ${fmtMin(startMin)}'));
      return;
    }
    setState(() {
      lead = startMin - m;
      error = null;
    });
  }

  void _save() {
    final name = course.text.trim();
    if (name.isEmpty) {
      setState(() => error = tr('يرجى كتابة اسم المادة', 'Enter the course name'));
      return;
    }
    if (endMin <= startMin) {
      setState(() => error = tr('يجب أن يكون وقت النهاية بعد وقت البداية',
          'The end time must be after the start time'));
      return;
    }
    final old = widget.item;
    Navigator.pop(
      context,
      Item(day, startMin ~/ 60, startMin % 60, endMin ~/ 60, endMin % 60, name,
          person.text.trim(), room.text.trim(), lecture,
          id: old?.id ?? 0,
          lead: lead,
          cancelDate: (old != null && old.day == day) ? old.cancelDate : null),
    );
  }

  InputDecoration _dec(Pal p, String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: p.accent),
        filled: true,
        fillColor: p.card1,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
      );

  Widget _field(Pal p, String label, IconData icon,
          TextEditingController c, String hint) =>
      fieldBox(p, label, icon, c, hint);

  Widget _label(Pal p, String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: p.accent)),
      );

  Widget _timeTile(Pal p, IconData icon, String label, String value,
      VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: p.cardDeco(r: 16),
        child: Row(
          children: [
            Icon(icon, color: p.accent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12.5, color: p.faint)),
                  Text(value,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: p.text)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final alarmMin = startMin - effLead;
    return Container(
      decoration: BoxDecoration(
        color: p.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 14 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                      color: p.line, borderRadius: BorderRadius.circular(4))),
            ),
            const SizedBox(height: 14),
            Text(
                widget.item == null
                    ? tr('إضافة محاضرة', 'Add a lecture')
                    : tr('تعديل المحاضرة', 'Edit lecture'),
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.bold, color: p.text)),
            const SizedBox(height: 14),
            _field(p, tr('اسم المادة', 'Course name'), Icons.book, course,
                tr('مثال: Pure Math', 'e.g. Pure Math')),
            const SizedBox(height: 10),
            _field(p, tr('اسم الدكتور / المعيد', 'Doctor / TA name'),
                Icons.person, person, tr('مثال: د. أحمد', 'e.g. Dr. Ahmed')),
            const SizedBox(height: 10),
            _field(p, tr('رقم القاعة', 'Room number'), Icons.location_on, room,
                tr('مثال: AI101', 'e.g. AI101')),
            _label(p, tr('النوع', 'Type')),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(tr('محاضرة', 'Lecture'))),
                  ButtonSegment(value: false, label: Text(tr('سكشن', 'Section'))),
                ],
                selected: {lecture},
                onSelectionChanged: (s) => setState(() => lecture = s.first),
              ),
            ),
            _label(p, tr('اليوم', 'Day')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final d in dayOrder)
                  ChoiceChip(
                    label: Text(dayName(d)),
                    selected: day == d,
                    onSelected: (_) => setState(() => day = d),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                    child: _timeTile(p, Icons.play_circle_outline,
                        tr('البداية', 'Start'), fmtMin(startMin), _pickStart)),
                const SizedBox(width: 10),
                Expanded(
                    child: _timeTile(p, Icons.stop_circle_outlined,
                        tr('النهاية', 'End'), fmtMin(endMin), _pickEnd)),
              ],
            ),
            const SizedBox(height: 10),
            _timeTile(
                p,
                Icons.alarm,
                '${tr('وقت المنبه', 'Alarm time')}  (${lead == null ? tr('الافتراضي', 'default') : leadText(effLead)})',
                fmtMin(alarmMin),
                _pickAlarm),
            if (lead != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() => lead = null),
                  child: Text(tr('استعادة وقت المنبّه الافتراضي', 'Use the default alarm time')),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  tr('المنبّه يعمل دائمًا ولا يمكن إلغاؤه، ويمكنك ضبطه خلال النصف ساعة التي تسبق المحاضرة كحدٍّ أقصى.',
                      "The alarm is always on and can't be turned off. You can set it anywhere in the half hour before the lecture."),
                  style: TextStyle(fontSize: 13, color: p.faint)),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!,
                    style: TextStyle(
                        color: Colors.red.shade400,
                        fontWeight: FontWeight.bold)),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(tr('إلغاء', 'Cancel'))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                      onPressed: _save, child: Text(tr('حفظ', 'Save'))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- اختيار نغمة المنبه (شاشة واحدة) ----------------
class SoundPickerPage extends StatefulWidget {
  const SoundPickerPage({super.key});
  @override
  State<SoundPickerPage> createState() => _SoundPickerPageState();
}

class _SoundPickerPageState extends State<SoundPickerPage>
    with WidgetsBindingObserver {
  static const MethodChannel _ch = MethodChannel('bua/sound');
  List<Map<String, String>> music = [];
  bool loading = true;
  bool musicAllowed = true;
  bool _busy = false;
  String? playing; // الصوت اللي بيتسمع كمعاينة
  String query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ch.invokeMethod('stopPreview').catchError((_) {});
    super.dispose();
  }

  // لما ترجع من إعدادات الموبايل بعد ما تسمح بالصلاحية، القائمة بتتحدث
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (!musicAllowed || music.isEmpty)) {
      _load(silent: true);
    }
  }

  List<Map<String, String>> _conv(dynamic l) => ((l as List?) ?? const [])
      .map((e) => Map<String, String>.from(e as Map))
      .toList();

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final r = await _ch.invokeMethod<Map>('listSounds');
      if (!mounted) return;
      setState(() {
        music = _conv(r?['music']);
        musicAllowed = (r?['musicAllowed'] as bool?) ?? false;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        if (!silent) musicAllowed = false;
      });
    }
  }

  // الاختيار بيتفعل على طول وبترجع للإعدادات
  Future<void> _select(String? uri, String title) async {
    if (_busy) return;
    _busy = true;
    _ch.invokeMethod('stopPreview').catchError((_) {});
    setState(() {
      AppSettings.soundUri = uri;
      AppSettings.soundTitle = title;
      AppSettings.chan += 1; // قناة جديدة عشان الصوت الجديد يتطبق
      playing = null;
    });
    await AppSettings.save();
    scheduleAll();
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _preview(String uri) async {
    if (playing == uri) {
      _ch.invokeMethod('stopPreview').catchError((_) {});
      setState(() => playing = null);
      return;
    }
    setState(() => playing = uri);
    try {
      await _ch.invokeMethod('preview', {'uri': uri});
    } catch (_) {
      if (mounted) setState(() => playing = null);
      return;
    }
    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && playing == uri) setState(() => playing = null);
    });
  }

  Future<void> _pickSystemTone() async {
    try {
      final r = await _ch.invokeMethod<Map>(
          'pickSystemTone', {'current': AppSettings.soundUri});
      if (r == null) return;
      await _select(r['uri'] as String?,
          (r['title'] as String?) ?? tr('نغمة النظام', 'System tone'));
    } catch (_) {}
  }

  Widget _tile(BuildContext c,
      {required bool sel,
      required IconData icon,
      required String title,
      String sub = '',
      VoidCallback? onTap,
      List<Widget> trailing = const []}) {
    final p = Pal.of(c);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: p.cardDeco(r: 18, sel: sel),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: sel ? Colors.white24 : p.lecture,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: sel ? Colors.white : p.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: sel ? Colors.white : p.text)),
                  if (sub.isNotEmpty)
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            color: sel ? Colors.white70 : p.faint)),
                ],
              ),
            ),
            ...trailing,
          ],
        ),
      ),
    );
  }

  Widget _label(Pal p, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
        child: Text(t,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: p.accent)),
      );

  bool _match(Map<String, String> e) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return (e['title'] ?? '').toLowerCase().contains(q) ||
        (e['artist'] ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return live((context) {
      final p = Pal.of(context);
      final rows = <Widget>[];
      if (query.isEmpty) {
        final su = AppSettings.soundUri;
        final sysSel = su == null || su.contains('/internal/');
        rows.add(_tile(context,
            sel: sysSel,
            icon: Icons.notifications,
            title: tr('نغمات النظام الافتراضية', 'System default tones'),
            sub: sysSel
                ? (su == null
                    ? tr('الافتراضي', 'Default')
                    : AppSettings.soundTitle)
                : '',
            onTap: _pickSystemTone,
            trailing: [
              Icon(chevron(), color: sysSel ? Colors.white : p.accent)
            ]));
      }
      final m = music.where(_match).toList();
      if (m.isNotEmpty) {
        rows.add(_label(p,
            tr('الموسيقى والنغمات الموجودة على الجهاز', 'Music and tones on your phone')));
        for (final e in m) {
          final uri = e['uri'];
          final sel = AppSettings.soundUri == uri;
          rows.add(_tile(context,
              sel: sel,
              icon: Icons.music_note,
              title: e['title'] ?? '',
              sub: e['artist'] ?? '',
              onTap: () => _select(uri, e['title'] ?? ''),
              trailing: [
                if (uri != null)
                  IconButton(
                    onPressed: () => _preview(uri),
                    icon: Icon(
                        playing == uri
                            ? Icons.stop_circle_outlined
                            : Icons.play_circle_outline,
                        size: 30,
                        color: sel ? Colors.white : p.accent),
                  ),
                if (sel) const Icon(Icons.check_circle, color: Colors.white),
              ]));
        }
      }
      if (!loading && query.isEmpty && (!musicAllowed || music.isEmpty)) {
        rows.add(_label(p, tr('الموسيقى والنغمات', 'Music and tones')));
        rows.add(Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(14),
          decoration: p.cardDeco(r: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  musicAllowed
                      ? tr('لم يُعثر على ملفات صوتية على الجهاز. تأكد من منح التطبيق إذن «الموسيقى والصوتيات» من إعداداته.',
                          'No audio files were found. Make sure the "Music and audio" permission is allowed in the app settings.')
                      : tr('لعرض الملفات الصوتية الموجودة على جهازك، يلزم السماح للتطبيق بالوصول إلى الموسيقى والصوتيات. إن لم يظهر طلب الإذن، افتح إعدادات التطبيق واسمح بالوصول.',
                      'To list the audio files on your device, the app needs permission to access music and audio. If no permission prompt appears, open the app settings and allow access.'),
                  style: TextStyle(color: p.sub, height: 1.4)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton(
                      onPressed: _load,
                      child: Text(tr('السماح بالوصول', 'Allow access'))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                      onPressed: () {
                        sysCh.invokeMethod('openSettings').catchError((_) {});
                      },
                      child: Text(tr('إعدادات التطبيق', 'App settings'))),
                ),
              ]),
            ],
          ),
        ));
      }
      rows.add(const SizedBox(height: 20));

      return Scaffold(
        body: Container(
          decoration: p.page,
          child: Column(
            children: [
              pageHeader(context, tr('نغمة المنبه', 'Alarm tone')),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  onChanged: (v) => setState(() => query = v.trim()),
                  decoration: InputDecoration(
                    hintText: tr('ابحث عن نغمة أو أغنية', 'Search for a tone or song'),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: p.card1,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 4),
                        itemCount: rows.length,
                        itemBuilder: (_, i) => rows[i],
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: bottomBar(context),
      );
    });
  }
}

// ---------------- الإعدادات ----------------
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _batteryOk = true;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  // بيراجع حالة المنبهات وإعدادات البطارية
  Future<void> _refresh() async {
    try {
      _batteryOk = (await sysCh.invokeMethod<bool>('batteryIgnored')) ?? true;
    } catch (_) {}
    if (mounted) setState(() => _checking = true);
    await scheduleAll();
    if (mounted) setState(() => _checking = false);
  }

  Widget _statusTile() {
    final ok = !_checking && ScheduleStatus.count >= ScheduleStatus.expected;
    final title = _checking
        ? tr('جارٍ ضبط المنبّهات...', 'Setting alarms...')
        : ScheduleStatus.expected == 0
            ? tr('لا توجد محاضرات في الجدول', 'No lectures in the schedule')
            : ok
                ? tr('المنبّهات تعمل (${ScheduleStatus.count})',
                    'Alarms are on (${ScheduleStatus.count})')
                : tr('لم تُضبط جميع المنبّهات (${ScheduleStatus.count} من ${ScheduleStatus.expected})',
                    'Not all alarms are set (${ScheduleStatus.count} of ${ScheduleStatus.expected})');
    final lines = <String>[
      if (ok && ScheduleStatus.next != null)
        '${tr('أقرب منبه', 'Next alarm')}: ${ScheduleStatus.next}',
      if (!_checking && ScheduleStatus.error != null)
        '${tr('السبب', 'Reason')}: ${ScheduleStatus.error}',
    ];
    return ListTile(
      leading: _checking
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5))
          : Icon(ok ? Icons.alarm_on : Icons.alarm_off,
              color: ok ? Colors.green : Colors.red),
      title: Text(title),
      subtitle: lines.isEmpty ? null : Text(lines.join('\n')),
      isThreeLine: lines.length > 1,
      trailing: IconButton(
          onPressed: _refresh,
          icon: Icon(Icons.refresh, color: Pal.of(context).accent)),
    );
  }

  Future<void> _openSounds() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const SoundPickerPage()));
    if (mounted) setState(() {});
  }

  Future<void> _setVibrate(bool v) async {
    setState(() {
      AppSettings.vibrate = v;
      AppSettings.chan += 1; // الاهتزاز بيتحدد في القناة، فلازم قناة جديدة
    });
    await AppSettings.save();
    scheduleAll();
  }

  Future<void> _setClock(bool v) async {
    setState(() => AppSettings.use24 = v);
    await AppSettings.save();
    scheduleAll(); // الوقت جوه نص الإشعار بيتحدث
  }

  Future<void> _setLang(String l) async {
    AppSettings.lang = l;
    await AppSettings.save();
    AppSettings.notify();
    scheduleAll(); // نص الإشعار بيتحدث باللغة الجديدة
  }

  Future<void> _setTheme(int m) async {
    AppSettings.themeMode = m;
    await AppSettings.save();
    AppSettings.notify();
  }

  Future<void> _setDefLead(int m) async {
    setState(() => AppSettings.defLead = m);
    await AppSettings.save();
    scheduleAll();
  }

  Future<void> _changeGroup() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const GroupPickerPage()));
    if (mounted) setState(() {});
  }

  Future<void> _openImport() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const ImportSchedulePage()));
    if (mounted) setState(() {});
  }

  Future<void> _editTitle() async {
    final c = TextEditingController(text: AppSettings.title ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(
            tr('اسم الكلية / عنوان الشاشة', 'College name / screen title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: c,
              maxLength: 30,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Timetable AI'),
            ),
            const SizedBox(height: 6),
            Text(tr('اتركه فارغًا للعودة إلى الاسم الافتراضي.',
                'Leave it empty to return to the default name.')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(tr('رجوع', 'Back'))),
          FilledButton(
              onPressed: () => Navigator.pop(d, c.text.trim()),
              child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    if (r == null) return;
    AppSettings.title = r.isEmpty ? null : r;
    await AppSettings.save();
    AppSettings.notify();
    if (mounted) setState(() {});
  }

  Future<void> _resetSchedule() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('استرجاع الجدول الأصلي', 'Restore original schedule')),
        content: Text(tr('هل تريد استرجاع الجدول الأصلي لجروبك؟ ستُحذف تعديلاتك.',
            'Restore the original schedule for your group? Your edits will be erased.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('رجوع', 'Back'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('استرجاع', 'Restore'))),
        ],
      ),
    );
    if (yes != true) return;
    await AppSettings.resetSchedule();
    scheduleAll();
    if (mounted) setState(() {});
  }

  Widget _box(Widget child) {
    final p = Pal.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: p.cardDeco(),
      child: child,
    );
  }

  Widget _boxTitle(IconData icon, String title) => Row(children: [
        Icon(icon, color: Pal.of(context).accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return live((context) {
      final p = Pal.of(context);
      return Scaffold(
        body: Container(
          decoration: p.page,
          child: Column(
            children: [
              pageHeader(context, tr('الإعدادات', 'Settings')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 12, bottom: 24),
                  children: [
                    _box(ListTile(
                      leading: Icon(Icons.groups, color: p.accent),
                      title: Text(tr('الجروب', 'Group')),
                      subtitle: Text(groupLabel()),
                      trailing: Icon(chevron()),
                      onTap: _changeGroup,
                    )),
                    _box(ListTile(
                      leading: Icon(Icons.school, color: p.accent),
                      title: Text(tr('اسم الكلية / عنوان الشاشة',
                          'College name / screen title')),
                      subtitle: Text(appTitle()),
                      trailing: Icon(Icons.edit, size: 20, color: p.accent),
                      onTap: _editTitle,
                    )),
                    _box(ListTile(
                      leading: Icon(Icons.swap_horiz, color: p.accent),
                      title: Text(tr('استبدال الجدول بالكامل',
                          'Replace the whole schedule')),
                      subtitle: Text(tr(
                          'أضف جدولًا جديدًا فيُضبط التطبيق والمنبّهات عليه تلقائيًا',
                          'Add a new schedule and the app and alarms adapt to it')),
                      trailing: Icon(chevron()),
                      onTap: _openImport,
                    )),
                    _box(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _boxTitle(Icons.language, tr('اللغة', 'Language')),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'ar', label: Text('العربية')),
                                ButtonSegment(value: 'en', label: Text('English')),
                              ],
                              selected: {AppSettings.lang},
                              onSelectionChanged: (s) => _setLang(s.first),
                            ),
                          ),
                        ],
                      ),
                    )),
                    _box(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _boxTitle(Icons.dark_mode, tr('المظهر', 'Appearance')),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<int>(
                              segments: [
                                ButtonSegment(
                                    value: 0,
                                    label: Text(tr('حسب الجهاز', 'System'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                                ButtonSegment(
                                    value: 1, label: Text(tr('نهاري', 'Light'))),
                                ButtonSegment(
                                    value: 2, label: Text(tr('ليلي', 'Dark'))),
                              ],
                              selected: {AppSettings.themeMode},
                              onSelectionChanged: (s) => _setTheme(s.first),
                            ),
                          ),
                        ],
                      ),
                    )),
                    _box(ListTile(
                      leading: Icon(Icons.music_note, color: p.accent),
                      title: Text(tr('صوت المنبه', 'Alarm sound')),
                      subtitle: Text(AppSettings.soundUri == null ||
                              AppSettings.soundTitle.isEmpty
                          ? tr('الافتراضي', 'Default')
                          : AppSettings.soundTitle),
                      trailing: Icon(chevron()),
                      onTap: _openSounds,
                    )),
                    _box(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _boxTitle(Icons.alarm,
                              tr('وقت المنبه الافتراضي', 'Default alarm time')),
                          const SizedBox(height: 4),
                          Text(
                              tr('يرنّ المنبّه قبل كل محاضرة بهذه المدة (بحدٍّ أقصى نصف ساعة)، ما لم تضبط وقتًا خاصًا لمحاضرة معيّنة. ولا يمكن إلغاؤه.',
                                  "The alarm rings this long before every lecture (half an hour at most), unless you set a custom time for one. It can't be turned off."),
                              style: TextStyle(fontSize: 13, color: p.faint)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final m in const [5, 10, 15, 20, 30])
                                ChoiceChip(
                                  label: Text(leadText(m)),
                                  selected: AppSettings.defLead == m,
                                  onSelected: (_) => _setDefLead(m),
                                ),
                            ],
                          ),
                        ],
                      ),
                    )),
                    _box(SwitchListTile(
                      secondary: Icon(Icons.vibration, color: p.accent),
                      title: Text(tr('الاهتزاز مع المنبه', 'Vibrate with alarm')),
                      value: AppSettings.vibrate,
                      onChanged: _setVibrate,
                    )),
                    _box(_statusTile()),
                    _box(ListTile(
                      leading: Icon(Icons.battery_charging_full,
                          color: _batteryOk ? Colors.green : Colors.orange),
                      title: Text(tr('السماح بالعمل في الخلفية',
                          'Allow background activity')),
                      subtitle: Text(_batteryOk
                          ? tr('ممتاز، لن يوقف الجهاز المنبّه',
                              "All good, the phone won't stop the alarm")
                          : tr('مهم: اضغط واسمح ليعمل المنبّه حتى والتطبيق مغلق',
                              'Important: tap and allow so the alarm works while the app is closed')),
                      trailing: _batteryOk ? null : Icon(chevron()),
                      onTap: _batteryOk
                          ? null
                          : () async {
                              try {
                                await sysCh.invokeMethod('requestBattery');
                              } catch (_) {}
                              await Future.delayed(const Duration(seconds: 1));
                              _refresh();
                            },
                    )),
                    _box(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _boxTitle(Icons.access_time,
                              tr('نظام الساعة', 'Clock format')),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              segments: [
                                ButtonSegment(
                                    value: false,
                                    label: Text(tr('12 ساعة', '12-hour'))),
                                ButtonSegment(
                                    value: true,
                                    label: Text(tr('24 ساعة', '24-hour'))),
                              ],
                              selected: {AppSettings.use24},
                              onSelectionChanged: (s) => _setClock(s.first),
                            ),
                          ),
                        ],
                      ),
                    )),
                    if (!isCustom)
                      _box(ListTile(
                      leading: Icon(Icons.restore, color: p.accent),
                      title: Text(
                          tr('استرجاع الجدول الأصلي', 'Restore original schedule')),
                      subtitle: Text(tr(
                          'يحذف تعديلاتك ويعيد المحاضرات التي أزلتها',
                          'Erases your edits and brings back removed lectures')),
                      onTap: _resetSchedule,
                    )),
                    // ---------- عن التطبيق ----------
                    _box(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _boxTitle(Icons.info_outline,
                              tr('تفاصيل التطبيق', 'App details')),
                          const SizedBox(height: 10),
                          const Text('Timetable AI',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text(
                              tr('جدول محاضرات يذكّرك بمنبّه قبل كل محاضرة وسكشن، ويمكنك تعديل الجدول كما تشاء.',
                                  'Your lecture schedule with an alarm before every lecture and section, fully editable.'),
                              style: TextStyle(color: p.sub, height: 1.4)),
                          const SizedBox(height: 12),
                          Divider(height: 1, color: p.line),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text('${tr('رقم الإصدار', 'Version')}: ',
                                  style: TextStyle(color: p.faint)),
                              Text(kVersion,
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            children: [
                              Text('${tr('المصمّم', 'Designed by')}: ',
                                  style: TextStyle(color: p.faint)),
                              Text(kDesigner,
                                  textDirection: TextDirection.ltr,
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: bottomBar(context),
      );
    });
  }
}

// ---------------- إضافة / تعديل موعد (اختبار أو تكليف) ----------------
class TaskSheet extends StatefulWidget {
  final Task? task;
  final String? course;
  const TaskSheet({super.key, this.task, this.course});
  @override
  State<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<TaskSheet> {
  late final TextEditingController course;
  late final TextEditingController note;
  late String kind;
  late DateTime date;
  late int timeMin;
  late int alarmLead;
  late int studyLead;
  String? error;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    course = TextEditingController(text: t?.course ?? widget.course ?? '');
    note = TextEditingController(text: t?.note ?? '');
    kind = t?.kind ?? 'quiz';
    final base = t?.when ?? DateTime.now().add(const Duration(days: 1));
    date = DateTime(base.year, base.month, base.day);
    timeMin = t != null ? base.hour * 60 + base.minute : 9 * 60;
    alarmLead = t?.alarmLead ?? 60;
    studyLead = t?.studyLead ?? 1440;
    if (studyLead != 0 && studyLead <= alarmLead) studyLead = 0;
  }

  @override
  void dispose() {
    course.dispose();
    note.dispose();
    super.dispose();
  }

  DateTime get when =>
      DateTime(date.year, date.month, date.day, timeMin ~/ 60, timeMin % 60);

  Future<void> _pickDate() async {
    final r = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      helpText: tr('تاريخ الموعد', 'Date'),
      cancelText: tr('إلغاء', 'Cancel'),
      confirmText: tr('موافق', 'OK'),
    );
    if (r == null) return;
    setState(() {
      date = DateTime(r.year, r.month, r.day);
      error = null;
    });
  }

  Future<void> _pickTime() async {
    final m = await pickClock(context, timeMin, tr('وقت الموعد', 'Time'));
    if (m == null) return;
    setState(() {
      timeMin = m;
      error = null;
    });
  }

  void _save() {
    final name = course.text.trim();
    if (name.isEmpty) {
      setState(() => error = tr('يرجى كتابة اسم المادة', 'Enter the course name'));
      return;
    }
    final w = when;
    final now = DateTime.now();
    if (!w.isAfter(now)) {
      setState(() => error = tr('يجب أن يكون الموعد في المستقبل',
          'The date must be in the future'));
      return;
    }
    if (!w.subtract(Duration(minutes: alarmLead)).isAfter(now)) {
      setState(() => error = tr(
          'وقت المنبّه قد فات، اختر مدة أقصر أو موعدًا لاحقًا',
          'The alarm time has already passed. Choose a shorter lead or a later date.'));
      return;
    }
    final old = widget.task;
    Navigator.pop(
      context,
      Task(
        id: old?.id ?? 0,
        kind: kind,
        course: name,
        ms: w.millisecondsSinceEpoch,
        note: note.text.trim(),
        alarmLead: alarmLead,
        studyLead: studyLead,
      ),
    );
  }

  Widget _label(Pal p, String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: p.accent)),
      );

  Widget _tile(Pal p, IconData icon, String label, String value,
      VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: p.cardDeco(r: 16),
        child: Row(
          children: [
            Icon(icon, color: p.accent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12.5, color: p.faint)),
                  Text(value,
                      style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: p.text)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final courses = <String>{for (final e in items) e.course}.toList();
    final studyOptions = taskStudyPresets.where((m) => m > alarmLead).toList();
    return Container(
      decoration: BoxDecoration(
        color: p.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 14 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                      color: p.line, borderRadius: BorderRadius.circular(4))),
            ),
            const SizedBox(height: 14),
            Text(
                widget.task == null
                    ? tr('إضافة موعد', 'Add a date')
                    : tr('تعديل الموعد', 'Edit the date'),
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.bold, color: p.text)),
            _label(p, tr('النوع', 'Type')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final k in taskKinds)
                  ChoiceChip(
                    avatar: Icon(taskIcon(k),
                        size: 18,
                        color: kind == k ? Colors.white : p.accent),
                    label: Text(taskLabel(k)),
                    selected: kind == k,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => kind = k),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            fieldBox(p, tr('اسم المادة', 'Course name'), Icons.book, course,
                tr('مثال: Pure Math', 'e.g. Pure Math')),
            if (courses.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 0,
                children: [
                  for (final c in courses)
                    ActionChip(
                      label: Text(c, textDirection: TextDirection.ltr),
                      onPressed: () => setState(() => course.text = c),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                    child: _tile(p, Icons.event, tr('التاريخ', 'Date'),
                        dateText(date), _pickDate)),
                const SizedBox(width: 10),
                Expanded(
                    child: _tile(p, Icons.schedule, tr('الوقت', 'Time'),
                        fmtMin(timeMin), _pickTime)),
              ],
            ),
            const SizedBox(height: 14),
            fieldBox(p, tr('ملاحظة (اختياري)', 'Note (optional)'), Icons.notes,
                note, tr('مثال: الفصل الثالث والرابع', 'e.g. Chapters 3 and 4'),
                maxLines: 3),
            _label(p, tr('المنبّه والإشعار قبل الموعد', 'Alarm and notification')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in taskAlarmPresets)
                  ChoiceChip(
                    label: Text(beforeText(m)),
                    selected: alarmLead == m,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      alarmLead = m;
                      if (studyLead != 0 && studyLead <= m) studyLead = 0;
                      error = null;
                    }),
                  ),
              ],
            ),
            _label(p, tr('تذكير بالمذاكرة (منبّه ثانٍ أبكر)',
                'Study reminder (an earlier second alarm)')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(tr('بدون', 'None')),
                  selected: studyLead == 0,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => studyLead = 0),
                ),
                for (final m in studyOptions)
                  ChoiceChip(
                    label: Text(beforeText(m)),
                    selected: studyLead == m,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => studyLead = m),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  tr('يرنّ المنبّه ويظهر الإشعار قبل الموعد بالمدة المختارة، ولا يمكن إلغاؤه. وإن اخترت تذكيرًا بالمذاكرة فسيصلك منبّه آخر في وقت أبكر.',
                      'The alarm and notification fire before the date by the chosen time and cannot be turned off. If you choose a study reminder, a second earlier alarm will ring.'),
                  style: TextStyle(fontSize: 13, color: p.faint, height: 1.4)),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!,
                    style: TextStyle(
                        color: Colors.red.shade400,
                        fontWeight: FontWeight.bold)),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(tr('إلغاء', 'Cancel'))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                      onPressed: _save, child: Text(tr('حفظ', 'Save'))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- استبدال الجدول بالكامل ----------------
class ImportSchedulePage extends StatefulWidget {
  const ImportSchedulePage({super.key});
  @override
  State<ImportSchedulePage> createState() => _ImportSchedulePageState();
}

class _ImportSchedulePageState extends State<ImportSchedulePage> {
  final TextEditingController ctrl = TextEditingController();
  String? msg;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData('text/plain');
    final t = d?.text;
    if (t == null || t.trim().isEmpty) {
      setState(() => msg = tr('الحافظة فارغة', 'The clipboard is empty'));
      return;
    }
    setState(() {
      ctrl.text = t;
      msg = null;
    });
  }

  Future<void> _pickFile() async {
    try {
      final r = await sysCh.invokeMethod<Map>('pickSchedule');
      if (r == null) return;
      setState(() => msg = null);
      await _apply(empty: false, text: (r['text'] as String?) ?? '');
    } catch (_) {
      if (!mounted) return;
      setState(() => msg = tr(
          'تعذّرت قراءة الملف. استخدم ملف Excel بصيغة xlsx أو ملف CSV أو ملفًا نصيًا.',
          'Could not read the file. Use an xlsx, CSV or plain text file.'));
    }
  }

  Future<void> _apply({required bool empty, String? text}) async {
    var its = <Item>[];
    var errs = <String>[];
    if (!empty) {
      final r = parseSchedule(text ?? ctrl.text);
      its = r.items;
      errs = r.errors;
      if (its.isEmpty) {
        setState(() => msg = tr(
                'لم يُتعرَّف على أي موعد. تأكد من وجود الأعمدة: اليوم، البداية، النهاية، المادة (والدكتور والقاعة والنوع اختياريًا).',
                'No entries were recognised. Make sure the columns exist: day, start, end, course (doctor, room and type are optional).') +
            (errs.isEmpty ? '' : '\n' + errs.take(4).join('\n')));
        return;
      }
    }
    final head = empty
        ? tr('سيتم البدء بجدول فارغ.', 'A blank schedule will be created.')
        : tr('تم التعرّف على ${its.length} موعد.',
            '${its.length} entries recognised.');
    var body = head;
    if (errs.isNotEmpty) {
      body += '\n\n' +
          tr('تعذّر فهم ${errs.length} سطر:', '${errs.length} lines were skipped:') +
          '\n' +
          errs.take(5).join('\n');
    }
    body += '\n\n' +
        tr('سيُحذف جدولك الحالي ويُستبدل بهذا الجدول، وتُضبط المنبّهات تلقائيًا. هل تريد المتابعة؟',
            'Your current schedule will be replaced and the alarms will be set automatically. Continue?');
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('استبدال الجدول بالكامل', 'Replace the whole schedule')),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('رجوع', 'Back'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('استبدال', 'Replace'))),
        ],
      ),
    );
    if (yes != true) return;
    AppSettings.group = kCustomGroup;
    AppSettings.sched = its;
    var mx = 999;
    for (final e in its) {
      if (e.id > mx) mx = e.id;
    }
    AppSettings.nextId = mx + 1;
    await AppSettings.save();
    await AppSettings.saveSchedule();
    scheduleAll();
    AppSettings.notify();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return live((context) {
      final p = Pal.of(context);
      return Scaffold(
        body: Container(
          decoration: p.page,
          child: Column(
            children: [
              pageHeader(context,
                  tr('استبدال الجدول بالكامل', 'Replace the whole schedule')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: p.cardDeco(r: 18),
                      child: Text(
                          tr('اختر ملف الجدول الجديد (Excel بصيغة xlsx أو CSV أو نص)، فيقرأ التطبيق بياناته ويبني الجدول ويضبط المنبّهات تلقائيًا. يلزم أن يحتوي الملف على أعمدة: اليوم، البداية، النهاية، المادة، الدكتور، القاعة، النوع.',
                              'Choose the new schedule file (Excel xlsx, CSV or text). The app reads it, builds the schedule and sets the alarms automatically. The file needs these columns: day, start, end, course, doctor, room, type.'),
                          style: TextStyle(color: p.sub, height: 1.5)),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _pickFile,
                      icon: const Icon(Icons.upload_file),
                      label: Text(tr('اختيار ملف الجدول', 'Choose the schedule file')),
                    ),
                    const SizedBox(height: 18),
                    Text(tr('أو الصق نص الجدول', 'Or paste the schedule text'),
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: p.accent)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _paste,
                            icon: const Icon(Icons.content_paste, size: 18),
                            label: Text(tr('لصق من الحافظة', 'Paste')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                setState(() => ctrl.text = sampleSchedule()),
                            icon: const Icon(Icons.article, size: 18),
                            label: Text(tr('عرض مثال', 'Example')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    fieldBox(
                        p,
                        tr('نص الجدول', 'Schedule text'),
                        Icons.table_chart,
                        ctrl,
                        tr('السبت, 9:00 ص, 11:00 ص, Pure Math, د. أحمد, AI101, محاضرة',
                            'Saturday, 9:00 AM, 11:00 AM, Pure Math, Dr. Ahmed, AI101, Lecture'),
                        maxLines: 12),
                    if (msg != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(msg!,
                            style: TextStyle(
                                color: Colors.red.shade400,
                                fontWeight: FontWeight.bold)),
                      ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _apply(empty: false),
                      icon: const Icon(Icons.check),
                      label: Text(tr('تطبيق الجدول الجديد', 'Apply the new schedule')),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _apply(empty: true),
                      icon: const Icon(Icons.note_add),
                      label: Text(tr('البدء بجدول فارغ', 'Start with a blank schedule')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: bottomBar(context),
      );
    });
  }
}
