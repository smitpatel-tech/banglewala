import 'dart:io';

void main() {
  final dir = Directory('lib');
  final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  
  final toUpdate = <String>[];
  for (final file in files) {
    final content = file.readAsStringSync();
    if (content.contains('catch (e)') && content.contains('e.toString()')) {
      toUpdate.add(file.path);
    }
  }
  
  for (final p in toUpdate) {
    print(p);
  }
}
