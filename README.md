# {{PROJECT_NAME}}

An opinionated Flutter app starter targeting Flutter 3.50.2 / Dart 3.14.2.
Six platforms scaffolded (Android, iOS, web, Linux, macOS, Windows), one
widget test, opinionated lints, and CI.

## Use this template

1. Click **Use this template** on GitHub and create your repository.
2. Clone it and instantiate the placeholders:

   ```sh
   python init.py my_app --app-name "My App"
   ```

   Run `python init.py` with no arguments for an interactive walkthrough, or
   add `--dry-run` to preview changes.

3. Fetch dependencies and check the project:

   ```sh
   flutter pub get
   flutter analyze
   flutter test
   ```

### Tokens

Tokens are written as a double-braced name (for example, the first name below).

| Token | Meaning | Default |
|-|-|-|
| `PROJECT_NAME` | Dart package name / project slug | `NAME` argument |
| `PACKAGE_NAME` | Android/iOS/macOS bundle identifier | derived from `--module` |
| `PACKAGE_PATH` | package as directory path | `{{PACKAGE_NAME}}` with dots replaced |
| `APP_NAME` | window / launcher title | title-cased slug |
| `{{COPYRIGHT_HOLDER}}`, `{{YEAR}}` | license and generated file metadata | GitHub user, current year |

## Layout

```
lib/main.dart                  MaterialApp entrypoint
test/widget_test.dart          widget test
android/ ios/ web/             platform runners
linux/ macos/ windows/         desktop runners
analysis_options.yaml          lint rules
```

## Toolchain notes

- Android pins are owned by the Flutter toolchain: AGP 9.3.1, Kotlin 2.4.20,
  Gradle 9.5.0. Don't upgrade them independently of a Flutter upgrade.
- `pubspec.lock` is intentionally not committed; `flutter pub get` generates it.

## License

MIT — see [LICENSE](LICENSE).
