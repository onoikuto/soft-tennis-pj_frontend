/// アプリの版番号（画面の表示用）
///
/// 正本は pubspec.yaml の version（+ より前）です。版を上げたらここも
/// 同じ値に直してください。ずれると app_version_test が落ちます。
/// （1.0.5 を出したあともマイページに 1.0.2 と出ていたため、試験で縛っています）
class AppVersion {
  AppVersion._(); // インスタンス化を防ぐ

  static const String name = '1.0.6';
}
