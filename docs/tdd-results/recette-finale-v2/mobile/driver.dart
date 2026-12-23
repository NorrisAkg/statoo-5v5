import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';
Future<void> main() async {
  final path=Platform.environment['RF_NATIVE_OUTPUT']??'/tmp/statoo-native-results';
  await Directory(path).create(recursive:true);
  await integrationDriver(onScreenshot:(String name,List<int> image,[Map<String,Object?>? args])async{await File('$path/$name.png').writeAsBytes(image);return true;},responseDataCallback:(data)async{await File('$path/driver-result.txt').writeAsString('$data');});
}
