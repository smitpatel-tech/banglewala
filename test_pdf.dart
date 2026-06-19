import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

void main() async {
  final doc = pw.Document();
  
  final logoImage = await networkImage('https://via.placeholder.com/150');
  
  doc.addPage(
    pw.Page(
      build: (pw.Context context) {
        return pw.Center(
          child: pw.Container(
            width: 60, height: 60,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              image: pw.DecorationImage(image: logoImage, fit: pw.BoxFit.cover),
            ),
          ),
        );
      },
    ),
  );
  
  final file = File('test.pdf');
  await file.writeAsBytes(await doc.save());
  print('Done');
}
