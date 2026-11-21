// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'gradus_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class GradusLocalizationsKk extends GradusLocalizations {
  GradusLocalizationsKk([String locale = 'kk']) : super(locale);

  @override
  String get featureTitle => 'Gradus';

  @override
  String get noCourses => 'Әзірге курстар жоқ';

  @override
  String get loadFailed => 'Курстарды жүктеу мүмкін болмады';

  @override
  String get gpaUndefined => 'Есептелетін кредиттер әзірге жеткіліксіз';

  @override
  String gpaValue(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 2,
        );
    final String valueString = valueNumberFormat.format(value);

    return 'GPA $valueString';
  }

  @override
  String gpaNumber(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 2,
        );
    final String valueString = valueNumberFormat.format(value);

    return '$valueString';
  }

  @override
  String courseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count курс',
      one: '$count курс',
      zero: 'Курстар жоқ',
    );
    return '$_temp0';
  }

  @override
  String get addCourse => 'Курс қосу';

  @override
  String get editCourse => 'Курсты өзгерту';

  @override
  String get courseTitle => 'Курс';

  @override
  String get courseCode => 'Курс коды';

  @override
  String get courseCredits => 'Кредиттер';

  @override
  String get courseGrade => 'Баға';

  @override
  String get gradeNotSet => 'Баға әлі қойылмаған';

  @override
  String get save => 'Сақтау';

  @override
  String get back => 'Артқа';

  @override
  String get cancel => 'Бас тарту';

  @override
  String get done => 'Дайын';

  @override
  String get delete => 'Жою';

  @override
  String get titleRequired => 'Курс атауын енгізіңіз';

  @override
  String get creditsRequired => '0 мен 24 аралығындағы кредитті енгізіңіз';

  @override
  String get saveFailed => 'Сақтау мүмкін болмады. Өзгеріс қайтарылды.';

  @override
  String get valueUnavailable => '—';

  @override
  String get allSemesters => 'Барлық семестрлер';

  @override
  String get semesterLabel => 'Семестр';

  @override
  String get addSemester => 'Семестр қосу';

  @override
  String get editSemester => 'Семестрді өзгерту';

  @override
  String get semesterName => 'Семестр атауы';

  @override
  String get semesterNameRequired => 'Семестр атауын енгізіңіз';

  @override
  String get unnamedSemester => 'Атауы жоқ семестр';

  @override
  String deleteSemester(String name) {
    return '$name жою';
  }

  @override
  String get deleteSemesterBlocked =>
      'Алдымен оның курстарын ауыстырыңыз немесе жойыңыз';

  @override
  String get deleteSemesterConfirm => 'Осы семестрді жою керек пе?';

  @override
  String get noSemesters => 'Әзірге семестрлер жоқ';

  @override
  String get semesterGpa => 'Семестр GPA';

  @override
  String get cumulativeGpa => 'Жалпы GPA';

  @override
  String get passFailNote =>
      'Игерілген кредит ретінде саналады, GPA-ға әсер етпейді.';

  @override
  String get assignmentsTitle => 'Тапсырмалар';

  @override
  String get addAssignment => 'Тапсырма қосу';

  @override
  String get editAssignment => 'Тапсырманы өзгерту';

  @override
  String deleteAssignment(String name) {
    return '$name жою';
  }

  @override
  String get deleteAssignmentConfirm => 'Осы тапсырманы жою керек пе?';

  @override
  String deleteCourse(String title) {
    return '$title курсын жою';
  }

  @override
  String get deleteCourseConfirm => 'Осы курсты жою керек пе?';

  @override
  String get assignmentName => 'Тапсырма атауы';

  @override
  String get assignmentNameRequired => 'Тапсырма атауын енгізіңіз';

  @override
  String get assignmentWeight => 'Салмағы';

  @override
  String get assignmentWeightRequired =>
      '0-ден жоғары және 100-ден аспайтын салмақты енгізіңіз';

  @override
  String assignmentWeightOverBudget(double available) {
    final intl.NumberFormat availableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String availableString = availableNumberFormat.format(available);

    return 'Бұл курста тек $availableString% бөлінбей қалды';
  }

  @override
  String get maximumScore => 'Ең жоғары балл';

  @override
  String get maximumScoreRequired => '0-ден жоғары ең жоғары баллды енгізіңіз';

  @override
  String get earnedScore => 'Алынған балл';

  @override
  String get earnedScoreRequired =>
      '0 мен ең жоғары балл аралығындағы баллды енгізіңіз';

  @override
  String get noAssignments => 'Әзірге тапсырмалар жоқ';

  @override
  String get currentGrade => 'Ағымдағы баға';

  @override
  String gradedWeightUnallocated(double percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Бағаланған салмақ ($percentString% бөлінбеген)';
  }

  @override
  String get gradedWeightLabel => 'Бағаланған салмақ';

  @override
  String get maximumPossible => 'Мүмкін болатын ең жоғары';

  @override
  String percentValue(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String valueString = valueNumberFormat.format(value);

    return '$valueString%';
  }

  @override
  String weightPercent(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString%';
  }

  @override
  String scoreOutOf(double earned, double maximum) {
    final intl.NumberFormat earnedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String earnedString = earnedNumberFormat.format(earned);
    final intl.NumberFormat maximumNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String maximumString = maximumNumberFormat.format(maximum);

    return '$earnedString/$maximumString';
  }

  @override
  String get courseUnavailable => 'Бұл курс енді қолжетімді емес.';

  @override
  String get loadFailedBody =>
      'Осы құрылғыдан деректерді оқу кезінде қате шықты.';

  @override
  String get retry => 'Қайталау';

  @override
  String get semesterActions => 'Семестр әрекеттері';

  @override
  String assignmentActions(String name) {
    return '$name: әрекеттер';
  }

  @override
  String creditsCount(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString кредит';
  }

  @override
  String creditsNumber(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString';
  }

  @override
  String creditsEarnedCount(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString кредит алынды';
  }

  @override
  String get importFromSyllabus => 'Силлабустан толтыру';

  @override
  String get importRunning => 'Силлабус оқылуда';

  @override
  String get importStillRunning => 'Әлі оқылуда, бұл біраз уақыт алуы мүмкін';

  @override
  String get importOrEnter => 'Немесе өзіңіз толтырыңыз';

  @override
  String importMissingFields(String fields) {
    return 'Силлабустан табылмады: $fields';
  }

  @override
  String get importDone => 'Силлабустан толтырылды';

  @override
  String importOverBudget(double total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String totalString = totalNumberFormat.format(total);

    return 'Салмақтар қосындысы $totalString%, бұл курсқа сыятыннан көп, сондықтан тапсырмалар қосылмайды. Сақтағаннан кейін оларды курсқа қосыңыз.';
  }

  @override
  String get importNothingFound => 'Бұл силлабустан ештеңе оқылмады';

  @override
  String get importUnsupportedType => 'PDF немесе Word файлы қажет';

  @override
  String get importTooLarge => 'Бұл файл тым үлкен';

  @override
  String get importEncrypted => 'Бұл файл құпия сөзбен қорғалған';

  @override
  String get importNoText =>
      'Бұл файлда оқитын мәтін жоқ; сканды импорттау мүмкін емес';

  @override
  String get importRateLimited => 'Тым көп импорт. Сәлден соң қайталаңыз.';

  @override
  String get importDailyLimit =>
      'Силлабусты импорттаудың күндік лимиті таусылды. Ертең қайталап көріңіз.';

  @override
  String get importCampusAccountRequired =>
      'Силлабусты импорттау үшін расталған @nu.edu.kz поштасымен кіріңіз.';

  @override
  String get importUnavailable => 'Қазір силлабусты оқу мүмкін болмады';

  @override
  String get importNetwork => 'Gradus серверімен байланыс жоқ';

  @override
  String get importFieldCode => 'коды';

  @override
  String get importFieldTitle => 'атауы';

  @override
  String get importFieldCredits => 'кредиттер';

  @override
  String get importFieldAssignments => 'тапсырмалар';
}
