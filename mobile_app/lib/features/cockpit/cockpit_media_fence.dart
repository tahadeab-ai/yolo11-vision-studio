/// Local Dart admission only. This does not cancel or retire a native call
/// already dispatched, and is not proof of a physical camera or video state.
class CockpitMediaFence {
  bool _retired = false;
  bool? _acknowledgedMode = false; // Initial requested mode is Live.
  Object _selectionRevision = Object();
  CockpitModeClaim? _mode;
  Object? _picker;

  bool get modePending => _mode != null;
  bool get canSelectLive =>
      !_retired && _mode == null && _acknowledgedMode == false;
  bool get canSelectMedia =>
      !_retired && _mode == null && _acknowledgedMode == true;

  void invalidateSelections() {
    _selectionRevision = Object();
  }

  CockpitModeClaim? beginMode(bool media) {
    if (_retired || _mode != null || _acknowledgedMode == media) return null;
    invalidateSelections();
    _acknowledgedMode = null;
    final claim = CockpitModeClaim._(media, _selectionRevision);
    _mode = claim;
    return claim;
  }

  bool settleMode(CockpitModeClaim claim, {required bool acknowledged}) {
    if (!identical(_mode, claim)) return false;
    _mode = null;
    if (_retired || !acknowledged) return false;
    _acknowledgedMode = claim.media;
    return true;
  }

  bool isCurrentSelection(Object claim) =>
      canSelectMedia && identical(_selectionRevision, claim);

  Object? beginSelection() {
    if (!canSelectMedia) return null;
    invalidateSelections();
    return _selectionRevision;
  }

  Object? beginPicker() {
    // A rejected duplicate cannot revoke the first pending owner's authority.
    if (_picker != null) return null;
    final claim = beginSelection();
    if (claim != null) _picker = claim;
    return claim;
  }

  bool settlePicker(Object claim) {
    if (!identical(_picker, claim)) return false;
    _picker = null;
    return isCurrentSelection(claim);
  }

  void retire() {
    _retired = true;
    _acknowledgedMode = null;
    invalidateSelections();
    // Exact pending owners may settle, but no new admission can occur.
  }
}

class CockpitModeClaim {
  final bool media;
  final Object selectionRevision;

  CockpitModeClaim._(this.media, this.selectionRevision);
}

enum CockpitPickedMediaKind { image, video }

enum CockpitMediaRequest {
  camera(CockpitPickedMediaKind.image),
  image(CockpitPickedMediaKind.image),
  video(CockpitPickedMediaKind.video);

  final CockpitPickedMediaKind expectedKind;
  const CockpitMediaRequest(this.expectedKind);

  static CockpitMediaRequest? fromNativeCode(String code) => switch (code) {
    'camera' => camera,
    'image' => image,
    'video' => video,
    _ => null,
  };
}

/// A typed projection of the existing native picker result, not a file proof.
/// The caller must still own its exact selection receipt before dispatch.
class CockpitPickedMedia {
  final String path;
  final CockpitPickedMediaKind kind;

  const CockpitPickedMedia._(this.path, this.kind);

  static CockpitPickedMedia? parse(
    CockpitMediaRequest request,
    Map<String, dynamic>? response,
  ) {
    final path = response?['path'];
    final type = response?['type'];
    if (path is! String ||
        path.trim().isEmpty ||
        type is! String ||
        type != request.expectedKind.name) {
      return null;
    }
    // Valid paths are passed through untouched; trim is validation only.
    return CockpitPickedMedia._(path, request.expectedKind);
  }
}
