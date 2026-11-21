// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'gradus_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class GradusLocalizationsEn extends GradusLocalizations {
  GradusLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get featureTitle => 'Gradus';

  @override
  String get noCourses => 'No courses yet';

  @override
  String get loadFailed => 'Could not load your courses';

  @override
  String get gpaUndefined => 'Not enough graded credits yet';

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
      other: '$count courses',
      one: '1 course',
      zero: 'No courses',
    );
    return '$_temp0';
  }

  @override
  String get addCourse => 'Add course';

  @override
  String get editCourse => 'Edit course';

  @override
  String get courseTitle => 'Course';

  @override
  String get courseCode => 'Course code';

  @override
  String get courseCredits => 'Credits';

  @override
  String get courseGrade => 'Grade';

  @override
  String get gradeNotSet => 'Not graded yet';

  @override
  String get save => 'Save';

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get delete => 'Delete';

  @override
  String get titleRequired => 'Enter a course name';

  @override
  String get creditsRequired => 'Enter credits between 0 and 24';

  @override
  String get saveFailed => 'Could not save. Your change was undone.';

  @override
  String get valueUnavailable => '—';

  @override
  String get allSemesters => 'All semesters';

  @override
  String get semesterLabel => 'Semester';

  @override
  String get addSemester => 'Add semester';

  @override
  String get editSemester => 'Edit semester';

  @override
  String get semesterName => 'Semester name';

  @override
  String get semesterNameRequired => 'Enter a semester name';

  @override
  String get unnamedSemester => 'Unnamed semester';

  @override
  String deleteSemester(String name) {
    return 'Delete $name';
  }

  @override
  String get deleteSemesterBlocked => 'Move or delete its courses first';

  @override
  String get deleteSemesterConfirm => 'Delete this semester?';

  @override
  String get noSemesters => 'No semesters yet';

  @override
  String get semesterGpa => 'Semester GPA';

  @override
  String get cumulativeGpa => 'Cumulative GPA';

  @override
  String get passFailNote => 'Counts as attempted credit, not toward the GPA.';

  @override
  String get assignmentsTitle => 'Assignments';

  @override
  String get addAssignment => 'Add assignment';

  @override
  String get editAssignment => 'Edit assignment';

  @override
  String deleteAssignment(String name) {
    return 'Delete $name';
  }

  @override
  String get deleteAssignmentConfirm => 'Delete this assignment?';

  @override
  String deleteCourse(String title) {
    return 'Delete $title';
  }

  @override
  String get deleteCourseConfirm => 'Delete this course?';

  @override
  String get assignmentName => 'Assignment name';

  @override
  String get assignmentNameRequired => 'Enter an assignment name';

  @override
  String get assignmentWeight => 'Weight';

  @override
  String get assignmentWeightRequired => 'Enter a weight above 0 and up to 100';

  @override
  String assignmentWeightOverBudget(double available) {
    final intl.NumberFormat availableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String availableString = availableNumberFormat.format(available);

    return 'Only $availableString% is still unallocated in this course';
  }

  @override
  String get maximumScore => 'Max score';

  @override
  String get maximumScoreRequired => 'Enter a max score above 0';

  @override
  String get earnedScore => 'Obtained score';

  @override
  String get earnedScoreRequired => 'Enter a score between 0 and the max score';

  @override
  String get noAssignments => 'No assignments yet';

  @override
  String get currentGrade => 'Current grade';

  @override
  String gradedWeightUnallocated(double percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Graded weight ($percentString% unallocated)';
  }

  @override
  String get gradedWeightLabel => 'Graded weight';

  @override
  String get maximumPossible => 'Max possible';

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
  String get courseUnavailable => 'This course is no longer available.';

  @override
  String get loadFailedBody => 'Something went wrong reading this device.';

  @override
  String get retry => 'Try again';

  @override
  String get semesterActions => 'Semester options';

  @override
  String assignmentActions(String name) {
    return 'Options for $name';
  }

  @override
  String creditsCount(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString credits';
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

    return '$valueString credits earned';
  }

  @override
  String get importFromSyllabus => 'Fill from syllabus';

  @override
  String get importRunning => 'Reading the syllabus';

  @override
  String get importStillRunning => 'Still reading, this can take a moment';

  @override
  String get importOrEnter => 'Or enter it yourself';

  @override
  String importMissingFields(String fields) {
    return 'Not found in the syllabus: $fields';
  }

  @override
  String get importDone => 'Filled from syllabus';

  @override
  String importOverBudget(double total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String totalString = totalNumberFormat.format(total);

    return 'Its weights add up to $totalString%, more than a course can hold, so no assignments will be added. Add them on the course after saving.';
  }

  @override
  String get importNothingFound => 'Nothing could be read from that syllabus';

  @override
  String get importUnsupportedType =>
      'That file must be a PDF or a Word document';

  @override
  String get importTooLarge => 'That file is too large';

  @override
  String get importEncrypted => 'That file is password protected';

  @override
  String get importNoText =>
      'That file has no text to read; a scan cannot be imported';

  @override
  String get importRateLimited =>
      'Too many imports just now. Try again shortly.';

  @override
  String get importDailyLimit =>
      'Daily syllabus import limit reached. Try again tomorrow.';

  @override
  String get importCampusAccountRequired =>
      'To import a syllabus, sign in with a verified @nu.edu.kz account.';

  @override
  String get importUnavailable => 'The syllabus could not be read right now';

  @override
  String get importNetwork => 'No connection to the Gradus server';

  @override
  String get importFieldCode => 'code';

  @override
  String get importFieldTitle => 'title';

  @override
  String get importFieldCredits => 'credits';

  @override
  String get importFieldAssignments => 'assignments';
}
