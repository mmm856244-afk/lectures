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
const String kDesigner = 'Mahmoud Ahmed Hassan';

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

String kindText(Item it) =>
    it.lecture ? tr('محاضرة', 'Lecture') : tr('سكشن', 'Section');

String leadText(int m) {
  if (m == 60) return tr('ساعة', '1 hour');
  if (m == 0) return tr('في الميعاد', 'at start time');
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
    final parts = <String>[
      if (it.room.isNotEmpty) '${tr('القاعة', 'Room')}: ${it.room}',
      '${fmt(it.sh, it.sm)} - ${fmt(it.eh, it.em)}',
      if (it.person.isNotEmpty) personText(it.person),
    ];
    final title = it.course;
    final body = parts.join(' • ');
    final big = parts.join('\n');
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
  try {
    final pending = await plugin.pendingNotificationRequests();
    ScheduleStatus.count = pending.length;
  } catch (_) {
    ScheduleStatus.count = 0;
  }
  if (ScheduleStatus.count >= list.length) ScheduleStatus.error = null;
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
              pageHeader(context, tr('اختار جروبك', 'Choose your group')),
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
                          tr('المنبه هيرن قبل كل محاضرة أو سكشن في جروبك. تقدر تغيّر الجروب في أي وقت.',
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
                          ? tr('بتتلغي النهارده وترجع تلقائي بعد ما اليوم يخلص',
                              'Cancelled today, then it returns automatically after the day ends')
                          : tr('بتتلغي في ميعادها الجاي (${dayName(it.day)}) وترجع بعدها تلقائي',
                              'Cancelled on its next day (${dayName(it.day)}), then returns automatically'),
                      'day'),
                  _opt(
                      c,
                      Icons.delete_forever,
                      tr('إلغاء نهائي', 'Remove permanently'),
                      tr('المحاضرة دي مش عندي، تتشال من جدولي (تقدر ترجعها من الإعدادات)',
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
          content: Text(tr('تشيل "${it.course}" من جدولك؟',
              'Remove "${it.course}" from your schedule?')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('رجوع', 'Back'))),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('أيوه، شيلها', 'Yes, remove'))),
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
                    child: const Text('Timetable AI',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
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
                          Text('${tr('الجروب', 'Group')}: ${AppSettings.group}',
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
                          '${fmt(it.sh, it.sm)}  -  ${fmt(it.eh, it.em)}'),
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
                            ? tr('ملغاة اليوم، وترجع تلقائي بعده',
                                'Cancelled today, returns automatically after')
                            : tr('ملغاة مرة واحدة (${dayName(it.day)} الجاي)',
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
                child: TextButton.icon(
                  onPressed: () => _edit(it),
                  icon: const Icon(Icons.edit, size: 18),
                  label: Text(tr('تعديل', 'Edit')),
                ),
              ),
              Container(width: 1, height: 22, color: p.line),
              Expanded(
                child: cancelled
                    ? TextButton.icon(
                        onPressed: () => _restore(it),
                        icon: const Icon(Icons.restore, size: 18),
                        label: Text(tr('استرجاع', 'Restore')),
                      )
                    : TextButton.icon(
                        onPressed: () => _cancel(it),
                        icon: const Icon(Icons.event_busy, size: 18),
                        label: Text(tr('إلغاء', 'Cancel')),
                      ),
              ),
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
              child: Text(tr('مفيش محاضرات في الجدول', 'No lectures in the schedule'),
                  style: TextStyle(color: p.faint, fontSize: 16))),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: FilledButton.icon(
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add),
          label: Text(tr('إضافة محاضرة', 'Add a lecture')),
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
      confirmText: tr('تمام', 'OK'),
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
          'وقت المنبه لازم يكون في نص الساعة اللي قبل المحاضرة: من ${fmtMin(lo)} لحد ${fmtMin(startMin)}',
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
      setState(() => error = tr('اكتب اسم المادة', 'Enter the course name'));
      return;
    }
    if (endMin <= startMin) {
      setState(() => error = tr('نهاية المحاضرة لازم تكون بعد بدايتها',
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
            TextField(
                controller: course,
                decoration: _dec(p, tr('اسم المادة', 'Course name'), Icons.book)),
            const SizedBox(height: 10),
            TextField(
                controller: person,
                decoration: _dec(p, tr('اسم الدكتور / المعيد', 'Doctor / TA name'),
                    Icons.person)),
            const SizedBox(height: 10),
            TextField(
                controller: room,
                decoration:
                    _dec(p, tr('رقم القاعة', 'Room number'), Icons.location_on)),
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
                  child: Text(tr('رجّع وقت المنبه الافتراضي', 'Use the default alarm time')),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  tr('المنبه شغال دايمًا ومينفعش يتلغي. تقدر تضبطه في نص الساعة اللي قبل المحاضرة بالكتير.',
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

class _SoundPickerPageState extends State<SoundPickerPage> {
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
    _load();
  }

  @override
  void dispose() {
    _ch.invokeMethod('stopPreview').catchError((_) {});
    super.dispose();
  }

  List<Map<String, String>> _conv(dynamic l) => ((l as List?) ?? const [])
      .map((e) => Map<String, String>.from(e as Map))
      .toList();

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final r = await _ch.invokeMethod<Map>('listSounds');
      if (!mounted) return;
      setState(() {
        music = _conv(r?['music']);
        musicAllowed = (r?['musicAllowed'] as bool?) ?? false;
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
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

  Future<void> _pickFile() async {
    try {
      final r = await _ch.invokeMethod<Map>('pickFile');
      if (r == null) return;
      await _select(r['uri'] as String?,
          (r['title'] as String?) ?? tr('صوت مخصص', 'Custom sound'));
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
            tr('الموسيقى والنغمات اللي على الموبايل', 'Music and tones on your phone')));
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
      if (!musicAllowed) {
        rows.add(_label(p, tr('الموسيقى والنغمات', 'Music and tones')));
        rows.add(Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(14),
          decoration: p.cardDeco(r: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  tr('عشان تظهر الموسيقى والنغمات اللي على الموبايل لازم تسمح للتطبيق يوصل للصوتيات. لو الطلب مش بيظهر، افتح إعدادات التطبيق من الموبايل واسمح بالوصول للموسيقى والصوتيات.',
                      "To list the music and tones on your phone, allow the app to access audio. If the request doesn't appear, open the app's settings on your phone and allow access to music and audio."),
                  style: TextStyle(color: p.sub)),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: _load,
                  child: Text(tr('السماح بالأغاني', 'Allow music access'))),
            ],
          ),
        ));
      }
      if (query.isEmpty && !loading) {
        rows.add(_label(p, tr('مش لاقي أغنيتك؟', "Can't find your song?")));
        rows.add(_tile(context,
            sel: false,
            icon: Icons.folder_open,
            title: tr('دوّر في الملفات', 'Browse files'),
            onTap: _pickFile));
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
        ? tr('جاري ضبط المنبهات...', 'Setting alarms...')
        : ScheduleStatus.expected == 0
            ? tr('مفيش محاضرات في الجدول', 'No lectures in the schedule')
            : ok
                ? tr('المنبهات شغالة (${ScheduleStatus.count} منبه)',
                    'Alarms are on (${ScheduleStatus.count})')
                : tr('المنبهات مش متضبطة كلها (${ScheduleStatus.count} من ${ScheduleStatus.expected})',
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

  Future<void> _resetSchedule() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('استرجاع الجدول الأصلي', 'Restore original schedule')),
        content: Text(tr('ترجّع الجدول الأصلي لجروبك؟ تعديلاتك هتتمسح.',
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
                      subtitle: Text(AppSettings.group ?? '-'),
                      trailing: Icon(chevron()),
                      onTap: _changeGroup,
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
                                    label: Text(tr('حسب الموبايل', 'System'),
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
                              tr('المنبه هيرن قبل كل محاضرة بالمدة دي (حد أقصى نص ساعة)، إلا لو ضبطت لمحاضرة وقت خاص. مينفعش يتلغي.',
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
                          ? tr('تمام، الموبايل مش هيوقف المنبه',
                              "All good, the phone won't stop the alarm")
                          : tr('مهم: اضغط واسمح عشان المنبه يشتغل والتطبيق مقفول',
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
                    _box(ListTile(
                      leading: Icon(Icons.restore, color: p.accent),
                      title: Text(
                          tr('استرجاع الجدول الأصلي', 'Restore original schedule')),
                      subtitle: Text(tr(
                          'بيمسح تعديلاتك وبيرجّع المحاضرات اللي شيلتها',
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
                              tr('عن التطبيق', 'About the app')),
                          const SizedBox(height: 10),
                          Text(
                              tr('Timetable AI: جدول محاضرات BUA بيفكّرك بمنبه قبل كل محاضرة وسكشن، وتقدر تعدّل الجدول على كيفك.',
                                  'Timetable AI: your BUA lecture schedule with an alarm before every lecture and section, fully editable.'),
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
                              Text('${tr('تصميم', 'Designed by')}: ',
                                  style: TextStyle(color: p.faint)),
                              const Text(kDesigner,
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
