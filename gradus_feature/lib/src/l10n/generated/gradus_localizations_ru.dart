// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'gradus_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class GradusLocalizationsRu extends GradusLocalizations {
  GradusLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get featureTitle => 'Gradus';

  @override
  String get noCourses => 'Курсов пока нет';

  @override
  String get loadFailed => 'Не удалось загрузить курсы';

  @override
  String get gpaUndefined => 'Пока недостаточно зачтённых кредитов';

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
      other: '$count курса',
      many: '$count курсов',
      few: '$count курса',
      one: '$count курс',
      zero: 'Нет курсов',
    );
    return '$_temp0';
  }

  @override
  String get addCourse => 'Добавить курс';

  @override
  String get editCourse => 'Изменить курс';

  @override
  String get courseTitle => 'Курс';

  @override
  String get courseCode => 'Код курса';

  @override
  String get courseCredits => 'Кредиты';

  @override
  String get courseGrade => 'Оценка';

  @override
  String get gradeNotSet => 'Оценки пока нет';

  @override
  String get save => 'Сохранить';

  @override
  String get back => 'Назад';

  @override
  String get cancel => 'Отмена';

  @override
  String get done => 'Готово';

  @override
  String get delete => 'Удалить';

  @override
  String get titleRequired => 'Введите название курса';

  @override
  String get creditsRequired => 'Введите кредиты от 0 до 24';

  @override
  String get saveFailed => 'Не удалось сохранить. Изменение отменено.';

  @override
  String get valueUnavailable => '—';

  @override
  String get allSemesters => 'Все семестры';

  @override
  String get semesterLabel => 'Семестр';

  @override
  String get addSemester => 'Добавить семестр';

  @override
  String get editSemester => 'Изменить семестр';

  @override
  String get semesterName => 'Название семестра';

  @override
  String get semesterNameRequired => 'Введите название семестра';

  @override
  String get unnamedSemester => 'Семестр без названия';

  @override
  String deleteSemester(String name) {
    return 'Удалить $name';
  }

  @override
  String get deleteSemesterBlocked =>
      'Сначала перенесите или удалите его курсы';

  @override
  String get deleteSemesterConfirm => 'Удалить этот семестр?';

  @override
  String get noSemesters => 'Семестров пока нет';

  @override
  String get semesterGpa => 'GPA за семестр';

  @override
  String get cumulativeGpa => 'Общий GPA';

  @override
  String get passFailNote =>
      'Считается как пройденный кредит, но не влияет на GPA.';

  @override
  String get assignmentsTitle => 'Задания';

  @override
  String get addAssignment => 'Добавить задание';

  @override
  String get editAssignment => 'Изменить задание';

  @override
  String deleteAssignment(String name) {
    return 'Удалить $name';
  }

  @override
  String get deleteAssignmentConfirm => 'Удалить это задание?';

  @override
  String deleteCourse(String title) {
    return 'Удалить $title';
  }

  @override
  String get deleteCourseConfirm => 'Удалить этот курс?';

  @override
  String get assignmentName => 'Название задания';

  @override
  String get assignmentNameRequired => 'Введите название задания';

  @override
  String get assignmentWeight => 'Вес';

  @override
  String get assignmentWeightRequired => 'Введите вес больше 0 и не больше 100';

  @override
  String assignmentWeightOverBudget(double available) {
    final intl.NumberFormat availableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String availableString = availableNumberFormat.format(available);

    return 'В этом курсе осталось нераспределённым только $availableString%';
  }

  @override
  String get maximumScore => 'Максимум баллов';

  @override
  String get maximumScoreRequired => 'Введите максимум баллов больше 0';

  @override
  String get earnedScore => 'Набрано баллов';

  @override
  String get earnedScoreRequired => 'Введите балл от 0 до максимума';

  @override
  String get noAssignments => 'Заданий пока нет';

  @override
  String get currentGrade => 'Текущая оценка';

  @override
  String gradedWeightUnallocated(double percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Оценённый вес ($percentString% не распределено)';
  }

  @override
  String get gradedWeightLabel => 'Оценённый вес';

  @override
  String get maximumPossible => 'Максимум возможного';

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
  String get courseUnavailable => 'Этот курс больше недоступен.';

  @override
  String get loadFailedBody =>
      'При чтении данных с устройства произошла ошибка.';

  @override
  String get retry => 'Повторить';

  @override
  String get semesterActions => 'Действия с семестром';

  @override
  String assignmentActions(String name) {
    return 'Действия: $name';
  }

  @override
  String creditsCount(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString кредитов';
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

    return '$valueString кредитов получено';
  }

  @override
  String get importFromSyllabus => 'Заполнить из силлабуса';

  @override
  String get importRunning => 'Читаем силлабус';

  @override
  String get importStillRunning => 'Ещё читаем, это может занять время';

  @override
  String get importOrEnter => 'Или заполните сами';

  @override
  String importMissingFields(String fields) {
    return 'Не найдено в силлабусе: $fields';
  }

  @override
  String get importDone => 'Заполнено из силлабуса';

  @override
  String importOverBudget(double total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String totalString = totalNumberFormat.format(total);

    return 'Веса в нём дают $totalString%, больше, чем вмещает курс, поэтому задания не добавятся. Добавьте их в курсе после сохранения.';
  }

  @override
  String get importNothingFound =>
      'Из этого силлабуса ничего не удалось прочитать';

  @override
  String get importUnsupportedType => 'Нужен файл PDF или Word';

  @override
  String get importTooLarge => 'Этот файл слишком большой';

  @override
  String get importEncrypted => 'Этот файл защищён паролем';

  @override
  String get importNoText =>
      'В этом файле нет текста; скан импортировать нельзя';

  @override
  String get importRateLimited =>
      'Слишком много импортов подряд. Повторите чуть позже.';

  @override
  String get importDailyLimit =>
      'Достигнут дневной лимит импорта силлабусов. Попробуйте завтра.';

  @override
  String get importCampusAccountRequired =>
      'Чтобы импортировать силлабус, войдите с подтверждённой почтой @nu.edu.kz.';

  @override
  String get importUnavailable => 'Сейчас не удалось прочитать силлабус';

  @override
  String get importNetwork => 'Нет связи с сервером Gradus';

  @override
  String get importFieldCode => 'код';

  @override
  String get importFieldTitle => 'название';

  @override
  String get importFieldCredits => 'кредиты';

  @override
  String get importFieldAssignments => 'задания';
}
