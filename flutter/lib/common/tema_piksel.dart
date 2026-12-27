// BeDesk: tema desktop, turunan dari tema gelap RustDesk dengan warna dan huruf LOG-ROK.
import 'package:flutter/material.dart';

import '../common.dart';
import '../desktop/widgets/tabbar_widget.dart';
import 'piksel.dart';

final ThemeData temaPiksel = _buat();

ThemeData _buat() {
  final dasar = MyTheme.darkTheme;
  const ink = Piksel.ink;
  TextTheme huruf(TextTheme t) => t.apply(
      fontFamily: Piksel.huruf,
      fontFamilyFallback: const ['Segoe UI'],
      bodyColor: ink,
      displayColor: ink);
  const bingkai = BentukPiksel(side: BorderSide(color: Piksel.edge, width: 2));
  const garisIsian = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: Piksel.edge, width: 2));
  return dasar.copyWith(
    hoverColor: Piksel.pan2,
    scaffoldBackgroundColor: Piksel.bg,
    dialogBackgroundColor: Piksel.pan,
    cardColor: Piksel.pan,
    canvasColor: Piksel.pan,
    hintColor: Piksel.soft,
    dividerColor: Piksel.line,
    textTheme: huruf(dasar.textTheme),
    primaryTextTheme: huruf(dasar.primaryTextTheme),
    dialogTheme: dasar.dialogTheme.copyWith(
      elevation: 0,
      backgroundColor: Piksel.pan,
      shape: const BentukPiksel(
          side: BorderSide(color: Piksel.gold, width: 2)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      fillColor: Piksel.bg,
      filled: true,
      isDense: true,
      // Only `border`: enabledBorder would also outline fields that ask for none.
      border: garisIsian,
    ),
    tabBarTheme: dasar.tabBarTheme.copyWith(labelColor: Piksel.soft),
    tooltipTheme: MyTheme.tooltipTheme().copyWith(
      decoration: const ShapeDecoration(color: Piksel.pan2, shape: bingkai),
      textStyle: const TextStyle(
          fontFamily: Piksel.huruf, fontSize: 14, color: Piksel.ink),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        splashFactory: NoSplash.splashFactory,
        foregroundColor: Piksel.sun,
        disabledForegroundColor: Piksel.kenop,
        shape: const BentukPiksel(),
        backgroundBuilder: TekanPiksel.tombol,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: Piksel.aktif,
        foregroundColor: Piksel.tintaAktif,
        disabledForegroundColor: Piksel.kenop,
        disabledBackgroundColor: Piksel.tombolRedup,
        textStyle: const TextStyle(
            fontFamily: Piksel.huruf,
            fontSize: 15,
            fontWeight: FontWeight.w700),
        shape: const BentukPiksel(
            side: BorderSide(color: Piksel.tepi, width: 2)),
        backgroundBuilder: TekanPiksel.tombol,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Piksel.tombol,
        foregroundColor: Colors.white,
        disabledForegroundColor: Piksel.kenop,
        textStyle: const TextStyle(
            fontFamily: Piksel.huruf,
            fontSize: 15,
            fontWeight: FontWeight.w700),
        side: const BorderSide(color: Piksel.tepi, width: 2),
        shape: const BentukPiksel(),
        backgroundBuilder: TekanPiksel.tombol,
      ),
    ),
    checkboxTheme: MyTheme.checkboxTheme.copyWith(
      checkColor: const MaterialStatePropertyAll(Piksel.tintaAktif),
      shape: const RoundedRectangleBorder(),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Piksel.sun,
      selectionColor: Color(0x66F2B51E),
      selectionHandleColor: Piksel.sun,
    ),
    menuBarTheme: const MenuBarThemeData(
        style: MenuStyle(
            backgroundColor: MaterialStatePropertyAll(Piksel.pan))),
    colorScheme: dasar.colorScheme.copyWith(
      primary: Piksel.aktif,
      onPrimary: Piksel.tintaAktif,
      secondary: Piksel.aktif,
      onSecondary: Piksel.tintaAktif,
      background: Piksel.pan,
      surface: Piksel.pan,
      onSurface: ink,
    ),
    popupMenuTheme: const PopupMenuThemeData(
        color: Piksel.pan, elevation: 0, shape: bingkai),
    extensions: <ThemeExtension<dynamic>>[
      ColorThemeExtension.dark.copyWith(
        border: Piksel.edge,
        border2: Piksel.soft,
        border3: Piksel.edge,
        highlight: Piksel.pan2,
        divider: Piksel.line,
      ),
      TabbarTheme.piksel,
    ],
  );
}
