// 聊天視窗的畫面。AI 由 Rust 的管家（src/chat/）負責跑，這裡只顯示和把操作傳回去。
// macOS：側欄（對話清單）和上方工具列是系統元件（MainFlutterWindow.swift 的 ChatWindowParts），
// 這裡只畫右邊的對話，清單資料透過 goku/chat 交給系統側欄。
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'bridge.dart';
import 'glass.dart';
import 'schemes.dart';
import 'glass_menu.dart';
import 'i18n.dart' show tr;
import 'i18n.dart' as i18n;
import 'menu.dart';
import 'ui.dart';
import 'win_frame.dart';
import 'clock.dart';

part 'chat/model.dart';
part 'chat/native.dart';
part 'chat/actions.dart';
part 'chat/app.dart';
part 'chat/pane.dart';
part 'chat/render.dart';
part 'chat/sidebar.dart';
part 'chat/top_bar.dart';
part 'chat/git_panel.dart';
part 'chat/widgets.dart';
part 'chat/backdrop.dart';
part 'chat/quick.dart';
part 'chat/dev.dart';

const _native = MethodChannel('goku/chat');

/// macOS 用系統的側欄、工具列；Windows（或測試時設 KINTOUN_FLUTTER_SIDEBAR）用 Flutter 自己畫
bool get nativeUi => Platform.isMacOS && Platform.environment['KINTOUN_FLUTTER_SIDEBAR'] == null;

/// 上面被系統工具列蓋住的高度
double get topPad => nativeUi ? 52 : 0;

final navKey = GlobalKey<NavigatorState>();
Process? _sayProc;
