import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'gradus_localizations_en.dart';
import 'gradus_localizations_kk.dart';
import 'gradus_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of GradusLocalizations
/// returned by `GradusLocalizations.of(context)`.
///
/// Applications need to include `GradusLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/gradus_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: GradusLocalizations.localizationsDelegates,
///   supportedLocales: GradusLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the GradusLocalizations.supportedLocales
/// property.
abstract class GradusLocalizations {
  GradusLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static GradusLocalizations of(BuildContext context) {
    return Localizations.of<GradusLocalizations>(context, GradusLocalizations)!;
  }

  static const LocalizationsDelegate<GradusLocalizations> delegate =
      _GradusLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('kk'),
    Locale('ru'),
  ];

  /// The product name, shown as the screen title
  ///
  /// In en, this message translates to:
  /// **'Gradus'**
  String get featureTitle;

  /// Empty state on the GPA screen
  ///
  /// In en, this message translates to:
  /// **'No courses yet'**
  String get noCourses;

  /// Error state on the GPA screen
  ///
  /// In en, this message translates to:
  /// **'Could not load your courses'**
  String get loadFailed;

  /// Shown when nothing counts toward the average yet
  ///
  /// In en, this message translates to:
  /// **'Not enough graded credits yet'**
  String get gpaUndefined;

  /// The computed grade point average
  ///
  /// In en, this message translates to:
  /// **'GPA {value}'**
  String gpaValue(double value);

  /// A grade point average with no label, for a dense row
  ///
  /// In en, this message translates to:
  /// **'{value}'**
  String gpaNumber(double value);

  /// Number of courses counted; exercises plural categories
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No courses} =1{1 course} other{{count} courses}}'**
  String courseCount(int count);

  /// Button that opens the new-course form
  ///
  /// In en, this message translates to:
  /// **'Add course'**
  String get addCourse;

  /// No description provided for @editCourse.
  ///
  /// In en, this message translates to:
  /// **'Edit course'**
  String get editCourse;

  /// No description provided for @courseTitle.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get courseTitle;

  /// No description provided for @courseCode.
  ///
  /// In en, this message translates to:
  /// **'Course code'**
  String get courseCode;

  /// No description provided for @courseCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get courseCredits;

  /// No description provided for @courseGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get courseGrade;

  /// No description provided for @gradeNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not graded yet'**
  String get gradeNotSet;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Semantics label for the icon-only back control
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a course name'**
  String get titleRequired;

  /// No description provided for @creditsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter credits between 0 and 24'**
  String get creditsRequired;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Your change was undone.'**
  String get saveFailed;

  /// Placeholder for a figure that has no value yet; an em dash rather than a zero
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get valueUnavailable;

  /// No description provided for @allSemesters.
  ///
  /// In en, this message translates to:
  /// **'All semesters'**
  String get allSemesters;

  /// No description provided for @semesterLabel.
  ///
  /// In en, this message translates to:
  /// **'Semester'**
  String get semesterLabel;

  /// No description provided for @addSemester.
  ///
  /// In en, this message translates to:
  /// **'Add semester'**
  String get addSemester;

  /// No description provided for @editSemester.
  ///
  /// In en, this message translates to:
  /// **'Edit semester'**
  String get editSemester;

  /// No description provided for @semesterName.
  ///
  /// In en, this message translates to:
  /// **'Semester name'**
  String get semesterName;

  /// No description provided for @semesterNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a semester name'**
  String get semesterNameRequired;

  /// No description provided for @unnamedSemester.
  ///
  /// In en, this message translates to:
  /// **'Unnamed semester'**
  String get unnamedSemester;

  /// Semantics label for the semester delete control
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteSemester(String name);

  /// No description provided for @deleteSemesterBlocked.
  ///
  /// In en, this message translates to:
  /// **'Move or delete its courses first'**
  String get deleteSemesterBlocked;

  /// No description provided for @deleteSemesterConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this semester?'**
  String get deleteSemesterConfirm;

  /// No description provided for @noSemesters.
  ///
  /// In en, this message translates to:
  /// **'No semesters yet'**
  String get noSemesters;

  /// No description provided for @semesterGpa.
  ///
  /// In en, this message translates to:
  /// **'Semester GPA'**
  String get semesterGpa;

  /// No description provided for @cumulativeGpa.
  ///
  /// In en, this message translates to:
  /// **'Cumulative GPA'**
  String get cumulativeGpa;

  /// No description provided for @passFailNote.
  ///
  /// In en, this message translates to:
  /// **'Counts as attempted credit, not toward the GPA.'**
  String get passFailNote;

  /// No description provided for @assignmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Assignments'**
  String get assignmentsTitle;

  /// No description provided for @addAssignment.
  ///
  /// In en, this message translates to:
  /// **'Add assignment'**
  String get addAssignment;

  /// No description provided for @editAssignment.
  ///
  /// In en, this message translates to:
  /// **'Edit assignment'**
  String get editAssignment;

  /// Semantics label for the assignment delete control
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteAssignment(String name);

  /// No description provided for @deleteAssignmentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this assignment?'**
  String get deleteAssignmentConfirm;

  /// Semantics label for the icon-only delete control
  ///
  /// In en, this message translates to:
  /// **'Delete {title}'**
  String deleteCourse(String title);

  /// No description provided for @deleteCourseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this course?'**
  String get deleteCourseConfirm;

  /// No description provided for @assignmentName.
  ///
  /// In en, this message translates to:
  /// **'Assignment name'**
  String get assignmentName;

  /// No description provided for @assignmentNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an assignment name'**
  String get assignmentNameRequired;

  /// No description provided for @assignmentWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get assignmentWeight;

  /// No description provided for @assignmentWeightRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a weight above 0 and up to 100'**
  String get assignmentWeightRequired;

  /// No description provided for @assignmentWeightOverBudget.
  ///
  /// In en, this message translates to:
  /// **'Only {available}% is still unallocated in this course'**
  String assignmentWeightOverBudget(double available);

  /// No description provided for @maximumScore.
  ///
  /// In en, this message translates to:
  /// **'Max score'**
  String get maximumScore;

  /// No description provided for @maximumScoreRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a max score above 0'**
  String get maximumScoreRequired;

  /// No description provided for @earnedScore.
  ///
  /// In en, this message translates to:
  /// **'Obtained score'**
  String get earnedScore;

  /// No description provided for @earnedScoreRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a score between 0 and the max score'**
  String get earnedScoreRequired;

  /// No description provided for @noAssignments.
  ///
  /// In en, this message translates to:
  /// **'No assignments yet'**
  String get noAssignments;

  /// No description provided for @currentGrade.
  ///
  /// In en, this message translates to:
  /// **'Current grade'**
  String get currentGrade;

  /// The graded-weight label when the weights do not add up to 100
  ///
  /// In en, this message translates to:
  /// **'Graded weight ({percent}% unallocated)'**
  String gradedWeightUnallocated(double percent);

  /// No description provided for @gradedWeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Graded weight'**
  String get gradedWeightLabel;

  /// No description provided for @maximumPossible.
  ///
  /// In en, this message translates to:
  /// **'Max possible'**
  String get maximumPossible;

  /// A percentage rounded for display
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String percentValue(double value);

  /// A weight, which students enter as a whole number far more often than not
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String weightPercent(double value);

  /// A mark as obtained over maximum, shown beside its percentage
  ///
  /// In en, this message translates to:
  /// **'{earned}/{maximum}'**
  String scoreOutOf(double earned, double maximum);

  /// No description provided for @courseUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This course is no longer available.'**
  String get courseUnavailable;

  /// No description provided for @loadFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong reading this device.'**
  String get loadFailedBody;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @semesterActions.
  ///
  /// In en, this message translates to:
  /// **'Semester options'**
  String get semesterActions;

  /// Semantics label for the per-assignment overflow menu
  ///
  /// In en, this message translates to:
  /// **'Options for {name}'**
  String assignmentActions(String name);

  /// A credit total in words, for a row that has room for them
  ///
  /// In en, this message translates to:
  /// **'{value} credits'**
  String creditsCount(double value);

  /// A credit total with no unit, where a label supplies it
  ///
  /// In en, this message translates to:
  /// **'{value}'**
  String creditsNumber(double value);

  /// Credits earned, as a line under the average it was earned over
  ///
  /// In en, this message translates to:
  /// **'{value} credits earned'**
  String creditsEarnedCount(double value);

  /// Heads the card that picks a syllabus and fills the course form
  ///
  /// In en, this message translates to:
  /// **'Fill from syllabus'**
  String get importFromSyllabus;

  /// Shown while the chosen file is being read
  ///
  /// In en, this message translates to:
  /// **'Reading the syllabus'**
  String get importRunning;

  /// Replaces importRunning once a read has gone on long enough to look stuck
  ///
  /// In en, this message translates to:
  /// **'Still reading, this can take a moment'**
  String get importStillRunning;

  /// Divides the syllabus card from the fields a student fills in by hand; shown in capitals
  ///
  /// In en, this message translates to:
  /// **'Or enter it yourself'**
  String get importOrEnter;

  /// Names the fields the syllabus did not state
  ///
  /// In en, this message translates to:
  /// **'Not found in the syllabus: {fields}'**
  String importMissingFields(String fields);

  /// Heads the import card once a syllabus has filled the form
  ///
  /// In en, this message translates to:
  /// **'Filled from syllabus'**
  String get importDone;

  /// Imported weights exceed what a course allows, so none of them are kept
  ///
  /// In en, this message translates to:
  /// **'Its weights add up to {total}%, more than a course can hold, so no assignments will be added. Add them on the course after saving.'**
  String importOverBudget(double total);

  /// No description provided for @importNothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing could be read from that syllabus'**
  String get importNothingFound;

  /// No description provided for @importUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'That file must be a PDF or a Word document'**
  String get importUnsupportedType;

  /// No description provided for @importTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That file is too large'**
  String get importTooLarge;

  /// No description provided for @importEncrypted.
  ///
  /// In en, this message translates to:
  /// **'That file is password protected'**
  String get importEncrypted;

  /// No description provided for @importNoText.
  ///
  /// In en, this message translates to:
  /// **'That file has no text to read; a scan cannot be imported'**
  String get importNoText;

  /// No description provided for @importRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many imports just now. Try again shortly.'**
  String get importRateLimited;

  /// No description provided for @importDailyLimit.
  ///
  /// In en, this message translates to:
  /// **'Daily syllabus import limit reached. Try again tomorrow.'**
  String get importDailyLimit;

  /// No description provided for @importCampusAccountRequired.
  ///
  /// In en, this message translates to:
  /// **'To import a syllabus, sign in with a verified @nu.edu.kz account.'**
  String get importCampusAccountRequired;

  /// No description provided for @importUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The syllabus could not be read right now'**
  String get importUnavailable;

  /// No description provided for @importNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection to the Gradus server'**
  String get importNetwork;

  /// No description provided for @importFieldCode.
  ///
  /// In en, this message translates to:
  /// **'code'**
  String get importFieldCode;

  /// No description provided for @importFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'title'**
  String get importFieldTitle;

  /// No description provided for @importFieldCredits.
  ///
  /// In en, this message translates to:
  /// **'credits'**
  String get importFieldCredits;

  /// No description provided for @importFieldAssignments.
  ///
  /// In en, this message translates to:
  /// **'assignments'**
  String get importFieldAssignments;
}

class _GradusLocalizationsDelegate
    extends LocalizationsDelegate<GradusLocalizations> {
  const _GradusLocalizationsDelegate();

  @override
  Future<GradusLocalizations> load(Locale locale) {
    return SynchronousFuture<GradusLocalizations>(
      lookupGradusLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'kk', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_GradusLocalizationsDelegate old) => false;
}

GradusLocalizations lookupGradusLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return GradusLocalizationsEn();
    case 'kk':
      return GradusLocalizationsKk();
    case 'ru':
      return GradusLocalizationsRu();
  }

  throw FlutterError(
    'GradusLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
