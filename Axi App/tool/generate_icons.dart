import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:axi_app/widgets/mascot.dart';

void main() {
 testWidgets('generate branded launch icons from the native mascot', (tester) async {
  tester.view.physicalSize = const Size(192,192);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final key=GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key:key,child:const Directionality(textDirection:TextDirection.ltr,child:ColoredBox(color:Color(0xFFECE8FF),child:Center(child:Mascot(size:174))))));
  await tester.pump();
  await tester.runAsync(() async { 
  final picture=await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio:3);
  final bytes=(await picture.toByteData(format:ui.ImageByteFormat.png))!.buffer.asUint8List();
  final source=img.decodePng(bytes)!;
  for(final entry in {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}.entries){
   final file=File('android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png');
   await file.parent.create(recursive:true);await file.writeAsBytes(img.encodePng(img.copyResize(source,width:entry.value)));
  }
  for(final size in [192,512]){for(final prefix in ['Icon-','Icon-maskable-']){await File('web/icons/$prefix$size.png').writeAsBytes(img.encodePng(img.copyResize(source,width:size)));}}
  await File('web/favicon.png').writeAsBytes(img.encodePng(img.copyResize(source,width:32)));
  picture.dispose();
  });
 });
}
