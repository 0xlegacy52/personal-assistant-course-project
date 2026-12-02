# Personal Assistant · Software Engineering Course Project

An offline Android workspace for appointments, tasks, goals, event reminders, budgets and expenses.

## Deliverables

| Phase | Material |
| --- | --- |
| 1 | Requirements Specification PDF, Requirements Elicitation PDF and editable sources |
| 2 | Cumulative SRS PDF, 15 editable PlantUML diagrams and their SVG exports |
| 3 | Flutter source, prototype design and verification PDF, and evaluation APK after a successful Android build |

All PDF files begin with an independent Contents page. Each main section begins on a new page. `TA_Name` is a placeholder for the teaching assistant. The filenames include the three students provided by the team.

## Run the app

Install Flutter 3.50.1, Android SDK 36 and JDK 21. Use an Android 8+ device or emulator. From `app/`:

```text
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --debug
```

The evaluation APK uses development signing. Create your own fictional account and password for testing. The app stores data in its private SQLite database. Uninstalling removes that local data.

## Regenerate the reports

With Java, PlantUML, Pandoc, Typst and Python available, run:

```powershell
java -jar plantuml.jar -charset UTF-8 -tsvg -failfast2 -o ..\rendered .\uml\source
python tools/build_reports.py
```

The report generator reads the SRS, use case and test tables in `docs/` and embeds the SVG diagrams. The source does not require a real dataset. See the verification report for the difference between planned and executed checks.

## Source repository

[Personal Assistant on GitHub](https://github.com/0xlegacy52/personal-assistant-course-project) is private. Reviewers need access from the repository owner.