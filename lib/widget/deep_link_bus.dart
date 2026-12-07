import 'package:flutter/foundation.dart';

/// ホーム画面ウィジェットからの起動先（封筒ID）。
class DeepLinkBus extends ChangeNotifier {
  String? _pendingEnvelopeId;
  bool _pendingNewYear = false;

  String? get pendingEnvelopeId => _pendingEnvelopeId;

  void openEnvelope(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return;
    _pendingEnvelopeId = trimmed;
    notifyListeners();
  }

  /// App Store イベント「新年の袋分け」(fuutouchokin://event/newyear)
  void openNewYear() {
    _pendingNewYear = true;
    notifyListeners();
  }

  bool takeNewYear() {
    final v = _pendingNewYear;
    _pendingNewYear = false;
    return v;
  }

  void openHome() {
    _pendingEnvelopeId = null;
    notifyListeners();
  }

  /// 消費してクリア。なければ null。
  String? takeEnvelopeId() {
    final id = _pendingEnvelopeId;
    _pendingEnvelopeId = null;
    return id;
  }
}
